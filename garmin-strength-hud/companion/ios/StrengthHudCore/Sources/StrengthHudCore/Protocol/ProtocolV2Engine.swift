import Foundation

public enum SyncStatus: Equatable {
    case idle
    case syncing(current: Int, total: Int)
    case completed(planCount: Int)
    case failed(String)
}

public struct WatchPongInfo: Equatable {
    public let appVer: String
    public let watchId: String
    public let planCount: Int
    public let pendingLogs: Int
    public let unit: String
    public let timestamp: Date

    public init(
        appVer: String,
        watchId: String = "",
        planCount: Int,
        pendingLogs: Int,
        unit: String,
        timestamp: Date
    ) {
        self.appVer = appVer
        self.watchId = watchId
        self.planCount = planCount
        self.pendingLogs = pendingLogs
        self.unit = unit
        self.timestamp = timestamp
    }
}

public protocol ProtocolV2Transport: AnyObject {
    func sendToWatch(_ payload: [String: Any], completion: @escaping (Bool) -> Void)
}

public protocol ProtocolV2Delegate: AnyObject {
    func protocolEngine(_ engine: ProtocolV2Engine, didUpdateSyncStatus status: SyncStatus)
    func protocolEngine(_ engine: ProtocolV2Engine, didReceivePong pong: WatchPongInfo)
    func protocolEngine(_ engine: ProtocolV2Engine, didReceiveVoiceEvent event: VoiceEventPayload)
    func protocolEngine(_ engine: ProtocolV2Engine, didReceiveWorkoutLog log: WorkoutLog)
}

/// Half-Duplex Protocol v2 BLE Sync & Message Engine (matches companion/PROTOCOL.md).
public final class ProtocolV2Engine {

    public static let protocolVersion = 2
    public static let catalogChunkSize = 15
    public static let maxRetriesPerChunk = 3

    public weak var transport: ProtocolV2Transport?
    public weak var delegate: ProtocolV2Delegate?

    public private(set) var status: SyncStatus = .idle {
        didSet {
            delegate?.protocolEngine(self, didUpdateSyncStatus: status)
        }
    }

    private var activeSyncId: String?
    private var pendingChunks: [[String: Any]] = []
    private var currentSeq: Int = 0
    private var retryCount: Int = 0
    private var planCountInFlight: Int = 0
    private var ackTimeoutWorkItem: DispatchWorkItem?
    private let ackTimeoutSec: TimeInterval

    public init(ackTimeoutSec: TimeInterval = 5.0) {
        self.ackTimeoutSec = ackTimeoutSec
    }

    // MARK: - Outbound Commands

    public func sendPing() {
        let payload: [String: Any] = [
            "v": Self.protocolVersion,
            "type": "ping",
            "ts": Int(Date().timeIntervalSince1970)
        ]
        transport?.sendToWatch(payload) { _ in }
    }

    public func requestOfflineLogs() {
        let payload: [String: Any] = [
            "v": Self.protocolVersion,
            "type": "request_logs",
            "ts": Int(Date().timeIntervalSince1970)
        ]
        transport?.sendToWatch(payload) { _ in }
    }

    public func sendLogAck(logId: String) {
        let payload: [String: Any] = [
            "v": Self.protocolVersion,
            "type": "log_ack",
            "logId": logId
        ]
        transport?.sendToWatch(payload) { _ in }
    }

    /// Build ordered Half-Duplex BLE chunks for Protocol v2:
    /// sync_begin (0) -> sync_plan (1..N) -> sync_catalog (N+1..N+M) -> sync_end (final)
    public static func buildSyncChunks(
        plans: [WorkoutPlan],
        catalog: [CatalogExercise],
        unitPref: WeightUnitPref,
        lang: String,
        syncId: String = "s_\(Int(Date().timeIntervalSince1970))"
    ) -> [[String: Any]] {
        let cappedCatalog = Array(catalog.prefix(45)) // 3 chunks max (45 exercises) keeps watch storage fast
        var catChunks: [[[String: Any]]] = []
        var idx = 0
        while idx < cappedCatalog.count {
            let end = min(idx + catalogChunkSize, cappedCatalog.count)
            let slice = cappedCatalog[idx..<end].map { $0.toWatchDict(lang: lang) }
            catChunks.append(slice)
            idx = end
        }

        var chunks: [[String: Any]] = []
        var seq = 0

        chunks.append([
            "v": protocolVersion,
            "type": "sync_begin",
            "syncId": syncId,
            "seq": seq,
            "planCount": plans.count,
            "catChunks": catChunks.count,
            "defaultRestSec": 90,
            "transitionRestSec": 90,
            "warmupSec": 0,
            "cooldownSec": 0,
            "unitPref": unitPref.rawValue
        ])
        seq += 1

        for plan in plans {
            chunks.append([
                "v": protocolVersion,
                "type": "sync_plan",
                "syncId": syncId,
                "seq": seq,
                "plan": plan.toWatchDict()
            ])
            seq += 1
        }

        for (chunkIdx, items) in catChunks.enumerated() {
            chunks.append([
                "v": protocolVersion,
                "type": "sync_catalog",
                "syncId": syncId,
                "seq": seq,
                "chunkIdx": chunkIdx,
                "items": items
            ])
            seq += 1
        }

        chunks.append([
            "v": protocolVersion,
            "type": "sync_end",
            "syncId": syncId,
            "seq": seq,
            "planIds": plans.map { $0.id }
        ])

        return chunks
    }

    /// Start chunked Half-Duplex transfer to Garmin Watch.
    public func startPlanSync(
        plans: [WorkoutPlan],
        catalog: [CatalogExercise],
        unitPref: WeightUnitPref,
        lang: String
    ) {
        guard !plans.isEmpty else {
            status = .failed("No workouts to sync")
            return
        }
        guard transport != nil else {
            status = .failed("Watch not connected")
            return
        }

        cancelActiveSync()

        let syncId = "s_\(Int(Date().timeIntervalSince1970))_\(Int.random(in: 10...99))"
        let chunks = Self.buildSyncChunks(
            plans: plans,
            catalog: catalog,
            unitPref: unitPref,
            lang: lang,
            syncId: syncId
        )

        activeSyncId = syncId
        pendingChunks = chunks
        currentSeq = 0
        retryCount = 0
        planCountInFlight = plans.count
        status = .syncing(current: 0, total: chunks.count)

        sendCurrentChunk()
    }

    public func cancelActiveSync() {
        ackTimeoutWorkItem?.cancel()
        ackTimeoutWorkItem = nil
        activeSyncId = nil
        pendingChunks = []
        currentSeq = 0
        retryCount = 0
    }

    private func sendCurrentChunk() {
        guard let syncId = activeSyncId, currentSeq < pendingChunks.count else { return }
        let chunk = pendingChunks[currentSeq]
        let expectedSeq = currentSeq

        scheduleAckTimeout(syncId: syncId, seq: expectedSeq)

        transport?.sendToWatch(chunk) { [weak self] success in
            guard let self else { return }
            if !success {
                self.handleChunkFailure(syncId: syncId, seq: expectedSeq, reason: "BLE send error")
            }
        }
    }

    private func scheduleAckTimeout(syncId: String, seq: Int) {
        ackTimeoutWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.handleChunkFailure(syncId: syncId, seq: seq, reason: "Watch ACK timeout")
        }
        ackTimeoutWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + ackTimeoutSec, execute: work)
    }

    private func handleChunkFailure(syncId: String, seq: Int, reason: String) {
        guard activeSyncId == syncId, currentSeq == seq else { return }
        ackTimeoutWorkItem?.cancel()
        if retryCount < Self.maxRetriesPerChunk {
            retryCount += 1
            sendCurrentChunk()
        } else {
            cancelActiveSync()
            status = .failed(reason)
        }
    }

    // MARK: - Inbound Message Router (Watch -> Phone)

    public func handleIncomingMessage(_ message: [String: Any]) {
        guard let type = message["type"] as? String else { return }

        switch type {
        case "ack":
            handleAck(message)
        case "pong":
            handlePong(message)
        case "voice_event", "voice_prompt":
            if let evt = Self.parseVoiceEvent(message) {
                delegate?.protocolEngine(self, didReceiveVoiceEvent: evt)
            }
        case "workout_log":
            if let log = Self.parseWorkoutLog(message) {
                delegate?.protocolEngine(self, didReceiveWorkoutLog: log)
                sendLogAck(logId: log.id)
            }
        default:
            break
        }
    }

    private func handleAck(_ dict: [String: Any]) {
        guard let activeId = activeSyncId else { return }
        let syncId = dict["syncId"] as? String ?? ""
        let seq = Self.asInt(dict["seq"]) ?? -1
        let ok = Self.asBool(dict["ok"]) ?? false
        let err = dict["err"] as? String ?? "Watch rejected packet"

        guard syncId == activeId, seq == currentSeq else { return }

        ackTimeoutWorkItem?.cancel()
        if !ok {
            handleChunkFailure(syncId: activeId, seq: seq, reason: err.isEmpty ? "Watch ACK error" : err)
            return
        }

        retryCount = 0
        currentSeq += 1
        status = .syncing(current: currentSeq, total: pendingChunks.count)

        if currentSeq >= pendingChunks.count {
            let count = planCountInFlight
            cancelActiveSync()
            status = .completed(planCount: count)
        } else {
            sendCurrentChunk()
        }
    }

    private func handlePong(_ dict: [String: Any]) {
        let pong = WatchPongInfo(
            appVer: dict["appVer"] as? String ?? "2.0.0",
            watchId: dict["watchId"] as? String ?? "",
            planCount: Self.asInt(dict["planCount"]) ?? 0,
            pendingLogs: Self.asInt(dict["pendingLogs"]) ?? 0,
            unit: dict["unit"] as? String ?? "kg",
            timestamp: Date()
        )
        delegate?.protocolEngine(self, didReceivePong: pong)
        if pong.pendingLogs > 0 && activeSyncId == nil {
            requestOfflineLogs()
        }
    }

    // MARK: - Parsers & JSON Export

    public static func parseVoiceEvent(_ dict: [String: Any]) -> VoiceEventPayload? {
        let type = dict["type"] as? String ?? ""
        if type == "voice_prompt" {
            // Backwards compatibility with v1 watch messages
            guard let text = dict["text"] as? String, !text.isEmpty else { return nil }
            return VoiceEventPayload(
                event: dict["event"] as? String ?? "prompt",
                timestamp: asInt(dict["ts"]) ?? 0,
                legacyText: text,
                legacyLang: dict["lang"] as? String ?? "ru-RU"
            )
        }

        guard let event = dict["event"] as? String, !event.isEmpty else { return nil }
        return VoiceEventPayload(
            event: event,
            exName: dict["exName"] as? String ?? "",
            nextEx: dict["nextEx"] as? String ?? "",
            setNum: asInt(dict["set"]) ?? 0,
            totalSets: asInt(dict["sets"]) ?? 0,
            reps: asInt(dict["reps"]) ?? 0,
            weightKg: asDouble(dict["weightKg"]) ?? 0,
            bodyweight: asBool(dict["bw"]) ?? false,
            unit: dict["unit"] as? String ?? "kg",
            restSec: asInt(dict["restSec"]) ?? 0,
            targetSec: asInt(dict["targetSec"]) ?? 0,
            isWarmup: asBool(dict["isWarmup"]) ?? false,
            isTimed: asBool(dict["isTimed"]) ?? false,
            toCooldown: asBool(dict["toCooldown"]) ?? false,
            totalVolumeKg: asDouble(dict["totalVolKg"]) ?? 0,
            timestamp: asInt(dict["ts"]) ?? 0
        )
    }

    public static func parseWorkoutLog(_ dict: [String: Any]) -> WorkoutLog? {
        guard let logId = dict["logId"] as? String, !logId.isEmpty else { return nil }
        let planId = dict["planId"] as? String ?? "unknown"
        let title = dict["title"] as? String ?? "Workout"
        let startedAtTs = asInt(dict["startedAt"]) ?? Int(Date().timeIntervalSince1970)
        let durSec = asInt(dict["durSec"]) ?? 0
        let totalSets = asInt(dict["totalSets"]) ?? 0
        let totalReps = asInt(dict["totalReps"]) ?? 0
        let totalVolKg = asDouble(dict["totalVolKg"]) ?? 0
        let unit = dict["unit"] as? String ?? "kg"

        var parsedSets: [CompletedSetLog] = []
        if let rawSets = dict["sets"] as? [[String: Any]] {
            for item in rawSets {
                parsedSets.append(CompletedSetLog(
                    exerciseId: item["exId"] as? String ?? "",
                    exerciseName: item["exName"] as? String ?? "",
                    setNumber: asInt(item["set"]) ?? 1,
                    reps: asInt(item["reps"]) ?? 0,
                    weightKg: asDouble(item["w"]) ?? 0,
                    durationSec: asInt(item["dur"]) ?? 0,
                    restBeforeSec: asInt(item["rest"]) ?? 0,
                    bodyweight: asBool(item["bw"]) ?? false,
                    isWarmup: asBool(item["wu"]) ?? false,
                    timed: asBool(item["tm"]) ?? false
                ))
            }
        }

        return WorkoutLog(
            id: logId,
            planId: planId,
            title: title,
            startedAt: Date(timeIntervalSince1970: TimeInterval(startedAtTs)),
            durationSec: durSec,
            totalSets: totalSets > 0 ? totalSets : parsedSets.count,
            totalReps: totalReps,
            totalVolumeKg: totalVolKg,
            unit: unit,
            sets: parsedSets
        )
    }

    /// Export v2 schedule JSON compatible with Watch App HTTPS fallback & sharing.
    public static func exportV2ScheduleJSON(
        plans: [WorkoutPlan],
        catalog: [CatalogExercise],
        lang: String = "en"
    ) throws -> Data {
        let root: [String: Any] = [
            "version": 2,
            "defaultRestSec": 90,
            "transitionRestSec": 90,
            "warmupSec": 0,
            "cooldownSec": 0,
            "catalog": Array(catalog.prefix(35)).map { $0.toWatchDict(lang: lang) },
            "workouts": plans.map { $0.toWatchDict() }
        ]
        return try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
    }

    // MARK: - Safe Type Coercion

    private static func asInt(_ val: Any?) -> Int? {
        if let i = val as? Int { return i }
        if let n = val as? NSNumber { return n.intValue }
        if let d = val as? Double { return Int(d) }
        return nil
    }

    private static func asDouble(_ val: Any?) -> Double? {
        if let d = val as? Double { return d }
        if let f = val as? Float { return Double(f) }
        if let i = val as? Int { return Double(i) }
        if let n = val as? NSNumber { return n.doubleValue }
        return nil
    }

    private static func asBool(_ val: Any?) -> Bool? {
        if let b = val as? Bool { return b }
        if let n = val as? NSNumber { return n.boolValue }
        return nil
    }
}
