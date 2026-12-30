import XCTest
@testable import StrengthHudCore

private final class MockBleTransport: ProtocolV2Transport {
    var sentPayloads: [[String: Any]] = []
    var shouldSucceed = true

    func sendToWatch(_ payload: [String: Any], completion: @escaping (Bool) -> Void) {
        sentPayloads.append(payload)
        completion(shouldSucceed)
    }
}

private final class MockProtocolDelegate: ProtocolV2Delegate {
    var statuses: [SyncStatus] = []
    var pongs: [WatchPongInfo] = []
    var voiceEvents: [VoiceEventPayload] = []
    var workoutLogs: [WorkoutLog] = []

    func protocolEngine(_ engine: ProtocolV2Engine, didUpdateSyncStatus status: SyncStatus) {
        statuses.append(status)
    }
    func protocolEngine(_ engine: ProtocolV2Engine, didReceivePong pong: WatchPongInfo) {
        pongs.append(pong)
    }
    func protocolEngine(_ engine: ProtocolV2Engine, didReceiveVoiceEvent event: VoiceEventPayload) {
        voiceEvents.append(event)
    }
    func protocolEngine(_ engine: ProtocolV2Engine, didReceiveWorkoutLog log: WorkoutLog) {
        workoutLogs.append(log)
    }
}

final class StrengthHudCoreTests: XCTestCase {

    // MARK: - 1. Units & Models

    func testWeightUnitConversionAndFormatting() {
        XCTAssertEqual(WeightUnitPref.kg.formatWeight(50, isBodyweight: false), "50 kg")
        XCTAssertEqual(WeightUnitPref.kg.formatWeight(17.5, isBodyweight: false), "17.5 kg")
        XCTAssertEqual(WeightUnitPref.kg.formatWeight(0, isBodyweight: true, lang: "ru"), "Собств.")
        XCTAssertEqual(WeightUnitPref.kg.formatWeight(0, isBodyweight: true, lang: "pl"), "Własny")
        XCTAssertEqual(WeightUnitPref.kg.formatWeight(0, isBodyweight: true, lang: "de"), "EG")
        XCTAssertEqual(WeightUnitPref.kg.formatWeight(0, isBodyweight: true, lang: "es"), "PC")
        XCTAssertEqual(WeightUnitPref.kg.formatWeight(0, isBodyweight: true, lang: "fr"), "PDC")
        XCTAssertEqual(WeightUnitPref.kg.formatWeight(0, isBodyweight: true, lang: "en"), "BW")

        let kgFor45Lb = WeightUnitPref.lb.displayToKg(45.0)
        XCTAssertEqual(WeightUnitPref.lb.kgToDisplay(kgFor45Lb), 45.0, accuracy: 0.01)
        XCTAssertEqual(WeightUnitPref.lb.formatWeight(kgFor45Lb, isBodyweight: false), "45 lb")

        let volLb = WeightUnitPref.lb.formatVolume(100.0)
        XCTAssertEqual(volLb, "220 lb")
    }

    // MARK: - 2. Built-in Exercise Library (100+ exercises) & Templates

    func testBuiltInCatalogAndStarterTemplates() {
        XCTAssertGreaterThanOrEqual(BuiltInCatalog.exercises.count, 100)
        let ids = Set(BuiltInCatalog.exercises.map(\.id))
        XCTAssertEqual(ids.count, BuiltInCatalog.exercises.count, "Catalog IDs must be unique")

        for ex in BuiltInCatalog.exercises {
            XCTAssertFalse(ex.name.isEmpty)
            XCTAssertFalse(ex.localizedName(lang: "ru").isEmpty)
            XCTAssertFalse(ex.localizedName(lang: "pl").isEmpty)
        }

        let starters = BuiltInCatalog.starterPlans(lang: "en")
        XCTAssertEqual(starters.count, 4)
        XCTAssertTrue(starters.contains { $0.exercises.contains { $0.timed } })
        XCTAssertTrue(starters.contains { $0.exercises.contains { !$0.supersetId.isEmpty } })
        XCTAssertTrue(starters.contains { $0.exercises.contains { $0.warmupSets > 0 } })
        XCTAssertTrue(starters.contains { $0.exercises.contains { $0.unilateral } })

        let extras = BuiltInCatalog.extraGalleryTemplates(lang: "pl")
        XCTAssertEqual(extras.count, 2)
    }

    // MARK: - 3. Protocol v2 Half-Duplex Chunked Sync + Retry + ACK

    func testProtocolV2ChunkedSyncAndRetry() {
        let transport = MockBleTransport()
        let delegate = MockProtocolDelegate()
        let engine = ProtocolV2Engine(ackTimeoutSec: 30.0)
        engine.transport = transport
        engine.delegate = delegate

        let plans = Array(BuiltInCatalog.starterPlans().prefix(2))
        let catalog = Array(BuiltInCatalog.exercises.prefix(20)) // 2 catalog chunks (15 + 5)

        engine.startPlanSync(plans: plans, catalog: catalog, unitPref: .kg, lang: "en")

        // Expected chunks: 1 begin + 2 plans + 2 catalog + 1 end = 6 packets
        XCTAssertEqual(transport.sentPayloads.count, 1, "Must only send 1st chunk before ACK")
        let syncId = transport.sentPayloads[0]["syncId"] as? String ?? ""
        XCTAssertFalse(syncId.isEmpty)
        XCTAssertEqual(transport.sentPayloads[0]["type"] as? String, "sync_begin")

        // ACK seq 0 -> triggers seq 1 (sync_plan)
        engine.handleIncomingMessage(["v": 2, "type": "ack", "syncId": syncId, "seq": 0, "ok": true])
        XCTAssertEqual(transport.sentPayloads.count, 2)
        XCTAssertEqual(transport.sentPayloads[1]["type"] as? String, "sync_plan")

        // Reject seq 1 once (ok: false) -> engine must retry seq 1!
        engine.handleIncomingMessage(["v": 2, "type": "ack", "syncId": syncId, "seq": 1, "ok": false, "err": "busy"])
        XCTAssertEqual(transport.sentPayloads.count, 3)
        XCTAssertEqual(transport.sentPayloads[2]["seq"] as? Int, 1)

        // Now ACK remaining chunks (seq 1..5)
        for seq in 1...5 {
            engine.handleIncomingMessage(["v": 2, "type": "ack", "syncId": syncId, "seq": seq, "ok": true])
        }

        XCTAssertEqual(engine.status, .completed(planCount: 2))
        XCTAssertEqual(transport.sentPayloads.last?["type"] as? String, "sync_end")
    }

    // MARK: - 4. Protocol v2 Inbound Pong, Voice Event, Workout Log + Auto log_ack

    func testProtocolV2InboundPongVoiceAndWorkoutLog() {
        let transport = MockBleTransport()
        let delegate = MockProtocolDelegate()
        let engine = ProtocolV2Engine()
        engine.transport = transport
        engine.delegate = delegate

        // Pong with pendingLogs=2 -> should automatically send request_logs
        engine.handleIncomingMessage([
            "v": 2, "type": "pong", "appVer": "2.0.0", "planCount": 4, "pendingLogs": 2, "unit": "kg"
        ])
        XCTAssertEqual(delegate.pongs.count, 1)
        XCTAssertEqual(delegate.pongs[0].pendingLogs, 2)
        XCTAssertEqual(transport.sentPayloads.last?["type"] as? String, "request_logs")

        // Structured voice_event (v2)
        engine.handleIncomingMessage([
            "v": 2, "type": "voice_event", "event": "superset_next",
            "exName": "Triceps Pushdown", "set": 2, "sets": 3, "unit": "kg", "ts": 1700000100
        ])
        XCTAssertEqual(delegate.voiceEvents.count, 1)
        XCTAssertEqual(delegate.voiceEvents[0].event, "superset_next")
        XCTAssertEqual(delegate.voiceEvents[0].exName, "Triceps Pushdown")

        // Legacy v1 voice_prompt backwards compatibility
        engine.handleIncomingMessage([
            "v": 1, "type": "voice_prompt", "event": "pause", "lang": "ru-RU", "text": "Пауза.", "ts": 1700000101
        ])
        XCTAssertEqual(delegate.voiceEvents.count, 2)
        XCTAssertEqual(delegate.voiceEvents[1].legacyText, "Пауза.")

        // Workout log -> parsed & auto log_ack transmitted back to watch
        engine.handleIncomingMessage([
            "v": 2, "type": "workout_log", "logId": "log_999", "planId": "push_day",
            "title": "Push", "startedAt": 1700000000, "durSec": 2400,
            "totalSets": 2, "totalReps": 20, "totalVolKg": 1200.0, "unit": "kg",
            "sets": [
                ["exId": "bench_press", "exName": "Bench Press", "set": 1, "reps": 10, "w": 60.0, "dur": 35, "rest": 90, "bw": false, "wu": false, "tm": false]
            ]
        ])
        XCTAssertEqual(delegate.workoutLogs.count, 1)
        XCTAssertEqual(delegate.workoutLogs[0].id, "log_999")
        XCTAssertEqual(transport.sentPayloads.last?["type"] as? String, "log_ack")
        XCTAssertEqual(transport.sentPayloads.last?["logId"] as? String, "log_999")
    }

    // MARK: - 5. Voice Coach 2.0 Multilingual Phrase Builder (EN / DE / ES / FR / PL / RU)

    func testVoicePhraseBuilderSixLanguages() {
        let restEvt = VoiceEventPayload(event: "rest_start", setNum: 2, totalSets: 4, unit: "kg", restSec: 90)
        let enRest = VoicePhraseBuilder.buildPhrase(for: restEvt, language: .en)
        let deRest = VoicePhraseBuilder.buildPhrase(for: restEvt, language: .de)
        let esRest = VoicePhraseBuilder.buildPhrase(for: restEvt, language: .es)
        let frRest = VoicePhraseBuilder.buildPhrase(for: restEvt, language: .fr)
        let plRest = VoicePhraseBuilder.buildPhrase(for: restEvt, language: .pl)
        let ruRest = VoicePhraseBuilder.buildPhrase(for: restEvt, language: .ru)

        XCTAssertEqual(enRest.bcp47, "en-US")
        XCTAssertTrue(enRest.text.contains("Set 2 complete"))
        XCTAssertTrue(enRest.text.contains("1 min 30 sec"))

        XCTAssertEqual(deRest.bcp47, "de-DE")
        XCTAssertTrue(deRest.text.contains("Satz 2 fertig"))

        XCTAssertEqual(esRest.bcp47, "es-ES")
        XCTAssertTrue(esRest.text.contains("Serie 2 completada"))

        XCTAssertEqual(frRest.bcp47, "fr-FR")
        XCTAssertTrue(frRest.text.contains("Série 2 terminée"))

        XCTAssertEqual(plRest.bcp47, "pl-PL")
        XCTAssertTrue(plRest.text.contains("Seria 2 zakończona"))

        XCTAssertEqual(ruRest.bcp47, "ru-RU")
        XCTAssertTrue(ruRest.text.contains("Подход 2 завершён"))

        // Timed warmup set
        let timedEvt = VoiceEventPayload(
            event: "set_start", exName: "Plank", setNum: 1, totalSets: 3, targetSec: 60, isWarmup: false, isTimed: true
        )
        let enTimed = VoicePhraseBuilder.buildPhrase(for: timedEvt, language: .en)
        XCTAssertTrue(enTimed.text.contains("Plank"))
        XCTAssertTrue(enTimed.text.contains("1 minute"))

        // Imperial lb override on workout_done
        let doneEvt = VoiceEventPayload(event: "workout_done", totalSets: 12, totalVolumeKg: 1000.0)
        let doneLb = VoicePhraseBuilder.buildPhrase(for: doneEvt, language: .en, unitOverride: .lb)
        XCTAssertTrue(doneLb.text.contains("2205 pounds"))

        // Event filter check
        var filter = VoiceEventFilter()
        filter.restStart = false
        XCTAssertFalse(filter.allows(event: "rest_start"))
        XCTAssertTrue(filter.allows(event: "warn_10s"))
    }

    // MARK: - 6. Smart Text Workout Importer

    func testWorkoutImporterTextParsing() throws {
        let text = """
        Push & Core
        Warmup 5 min
        1. Bench Press 4x10 60kg rest 120s
        2. 1-Arm DB Row 3x12 45lb
        A1. Lateral Raise 3х15 8 кг
        A2. Push-Ups 3x20 BW
        Plank Hold 3x60s
        Cooldown 10m
        """

        let plan = try WorkoutImporter.parseText(text)
        XCTAssertEqual(plan.title, "Push & Core")
        XCTAssertEqual(plan.warmupSec, 300)
        XCTAssertEqual(plan.cooldownSec, 600)
        XCTAssertEqual(plan.exercises.count, 5)

        XCTAssertEqual(plan.exercises[0].sets, 4)
        XCTAssertEqual(plan.exercises[0].reps, 10)
        XCTAssertEqual(plan.exercises[0].weightKg, 60.0, accuracy: 0.1)
        XCTAssertEqual(plan.exercises[0].restSec, 120)

        XCTAssertTrue(plan.exercises[1].unilateral)
        XCTAssertEqual(plan.exercises[1].weightKg, 45.0 / WeightUnitPref.kgToLb, accuracy: 0.2)

        XCTAssertEqual(plan.exercises[2].supersetId, "A")
        XCTAssertEqual(plan.exercises[2].weightKg, 8.0, accuracy: 0.1)

        XCTAssertEqual(plan.exercises[3].supersetId, "A")
        XCTAssertTrue(plan.exercises[3].bodyweight)

        XCTAssertTrue(plan.exercises[4].timed)
        XCTAssertEqual(plan.exercises[4].targetSec, 60)
    }

    // MARK: - 7. Binary Garmin .FIT Workout File Parser

    func testWorkoutImporterBinaryFitFile() throws {
        // Construct a minimal valid little-endian Garmin FIT workout binary:
        // Local msg 0 = Global 26 (workout: field 8 wkt_name[16])
        // Local msg 1 = Global 27 (workout_step: field 0 name[16], field 1 durType[1], field 2 durVal[4], field 7 intensity[1])
        var body: [UInt8] = []

        // Definition for Local 0 (Global 26)
        body += [0x40, 0x00, 0x00, 26, 0x00, 1] // 1 field
        body += [8, 16, 0x07] // field 8 (wkt_name), 16 bytes, string

        // Data for Local 0 ("Fit Bench Day")
        body += [0x00]
        body += paddedAscii("Fit Bench Day", length: 16)

        // Definition for Local 1 (Global 27)
        body += [0x41, 0x00, 0x00, 27, 0x00, 4] // 4 fields
        body += [0, 16, 0x07] // field 0: step name (16B)
        body += [1, 1, 0x00]  // field 1: duration_type (1B)
        body += [2, 4, 0x86]  // field 2: duration_value (4B uint32)
        body += [7, 1, 0x00]  // field 7: intensity (1B)

        // Step 1: Warmup 5 min (intensity=2, durType=0 time, durVal=300000 ms)
        body += [0x01]
        body += paddedAscii("Warmup", length: 16)
        body += [0]
        body += leUInt32(300_000)
        body += [2]

        // Step 2: Bench Press 10 reps (intensity=0 active, durType=29 reps, durVal=10)
        body += [0x01]
        body += paddedAscii("Bench Press", length: 16)
        body += [29]
        body += leUInt32(10)
        body += [0]

        // Step 3: Rest 90s (intensity=1 rest, durType=0 time, durVal=90000 ms)
        body += [0x01]
        body += paddedAscii("Rest", length: 16)
        body += [0]
        body += leUInt32(90_000)
        body += [1]

        // 14-byte FIT header
        var header: [UInt8] = [14, 0x20, 0x00, 0x08]
        header += leUInt32(UInt32(body.count))
        header += [0x2E, 0x46, 0x49, 0x54] // ".FIT"
        header += [0x00, 0x00] // Header CRC placeholder

        let fitData = Data(header + body + [0x00, 0x00])
        let plan = try WorkoutImporter.parseFitWorkout(fitData)

        XCTAssertEqual(plan.title, "Fit Bench Day")
        XCTAssertEqual(plan.warmupSec, 300)
        XCTAssertEqual(plan.exercises.count, 1)
        XCTAssertEqual(plan.exercises[0].name, "Bench Press")
        XCTAssertEqual(plan.exercises[0].reps, 10)
        XCTAssertEqual(plan.exercises[0].restSec, 90)
    }

    // MARK: - 8. JSON v2 Export/Import Roundtrip + Legacy v1

    func testJsonExportAndImportRoundtrip() throws {
        let plans = BuiltInCatalog.starterPlans()
        let data = try ProtocolV2Engine.exportV2ScheduleJSON(plans: plans, catalog: BuiltInCatalog.exercises)
        let imported = try WorkoutImporter.parseJsonBundle(data)
        XCTAssertEqual(imported.count, plans.count)
        XCTAssertEqual(imported[0].title, plans[0].title)
        XCTAssertEqual(imported[1].exercises.last?.supersetId, "A")

        // Legacy v1 days{}
        let legacyJson = """
        {"version":1,"catalog":[{"id":"bp","name":"Bench","weight":50}],"days":{"1":{"title":"Day 1","exercises":[{"id":"bp","sets":4,"targetReps":10}]}}}
        """.data(using: .utf8)!
        let legacyPlans = try WorkoutImporter.parseJsonBundle(legacyJson)
        XCTAssertEqual(legacyPlans.count, 1)
        XCTAssertEqual(legacyPlans[0].title, "Day 1")
        XCTAssertEqual(legacyPlans[0].exercises[0].weightKg, 50.0, accuracy: 0.1)
    }

    // MARK: - 9. WorkoutStore Persistence, Smart Progression, 1RM, PR & CSV

    func testWorkoutStorePersistenceSmartProgressionAndAnalytics() throws {
        let tmpFile = FileManager.default.temporaryDirectory
            .appendingPathComponent("strengthhud_test_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmpFile) }

        let store = WorkoutStore(storageURL: tmpFile)
        store.unitPref = .kg
        store.smartProgressionEnabled = true

        let plan = WorkoutPlan(
            id: "prog_test",
            title: "Bench Day",
            exercises: [
                PlannedExercise(exerciseId: "bench_press", name: "Bench Press", group: "Chest", sets: 3, reps: 10, weightKg: 60.0),
                PlannedExercise(exerciseId: "lat_raise", name: "Lateral Raise", group: "Shoulders", sets: 3, reps: 15, weightKg: 10.0),
                PlannedExercise(exerciseId: "leg_press", name: "Leg Press", group: "Legs", sets: 3, reps: 12, weightKg: 80.0)
            ]
        )
        store.addPlan(plan)

        // Ingest log where all working sets hit target reps -> +2.5 kg Chest, +1.0 kg Shoulders, +5.0 kg Heavy Legs!
        var sets: [CompletedSetLog] = (1...3).map { n in
            CompletedSetLog(
                exerciseId: "bench_press", exerciseName: "Bench Press",
                setNumber: n, reps: 10, weightKg: 60.0, durationSec: 35, restBeforeSec: 90
            )
        }
        sets += (1...3).map { n in
            CompletedSetLog(
                exerciseId: "lat_raise", exerciseName: "Lateral Raise",
                setNumber: n, reps: 15, weightKg: 10.0, durationSec: 30, restBeforeSec: 60
            )
        }
        sets += (1...3).map { n in
            CompletedSetLog(
                exerciseId: "leg_press", exerciseName: "Leg Press",
                setNumber: n, reps: 12, weightKg: 80.0, durationSec: 40, restBeforeSec: 120
            )
        }
        let log = WorkoutLog(
            id: "log_prog_1", planId: "prog_test", title: "Bench Day",
            startedAt: Date(), durationSec: 1200,
            totalSets: 9, totalReps: 111, totalVolumeKg: 5130.0, sets: sets
        )

        let progressed = store.ingestWorkoutLog(log)
        XCTAssertEqual(progressed, ["Bench Press", "Lateral Raise", "Leg Press"])

        // Idempotent duplicate ingestion returns empty
        XCTAssertTrue(store.ingestWorkoutLog(log).isEmpty)
        XCTAssertEqual(store.logs.count, 1)

        // Verify Smart Progression updated plan weights (+2.5 / +1.0 / +5.0 kg) and persisted across reload!
        let reloaded = WorkoutStore(storageURL: tmpFile)
        let updatedPlan = reloaded.plans.first { $0.id == "prog_test" }
        XCTAssertEqual(updatedPlan?.exercises[0].weightKg ?? 0, 62.5, accuracy: 0.05)
        XCTAssertEqual(updatedPlan?.exercises[1].weightKg ?? 0, 11.0, accuracy: 0.05)
        XCTAssertEqual(updatedPlan?.exercises[2].weightKg ?? 0, 85.0, accuracy: 0.05)

        // Verify Epley 1RM: 60 * (1 + 10/30) = 80.0 kg
        let pr = reloaded.personalRecord(for: "bench_press")
        XCTAssertNotNil(pr)
        XCTAssertEqual(pr?.maxWeightKg ?? 0, 60.0, accuracy: 0.05)
        XCTAssertEqual(pr?.best1RMKg ?? 0, 80.0, accuracy: 0.1)

        let series = reloaded.progressSeries(for: "bench_press")
        XCTAssertEqual(series.count, 1)
        XCTAssertEqual(series[0].totalVolumeKg, 1800.0, accuracy: 0.1)

        // Verify CSV export contains header + 9 set rows
        let csvLines = reloaded.exportHistoryCSV().components(separatedBy: .newlines)
        XCTAssertEqual(csvLines.count, 10)
        XCTAssertTrue(csvLines[0].contains("est_1rm_kg"))
        XCTAssertTrue(csvLines[1].contains("bench_press"))
    }

    // MARK: - 10. CloudSyncClient Fallback Payload & Response Parsing

    func testCloudSyncClientPayloadAndResponse() throws {
        let plans = BuiltInCatalog.starterPlans()
        let data = try CloudSyncClient.buildUploadPayload(
            plans: plans,
            catalog: BuiltInCatalog.exercises,
            lang: "en",
            existingCode: "K7M2P9",
            editToken: "tok_123"
        )
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        XCTAssertEqual(json?["version"] as? Int, 2)
        XCTAssertEqual(json?["code"] as? String, "K7M2P9")
        XCTAssertEqual(json?["editToken"] as? String, "tok_123")
        XCTAssertEqual((json?["workouts"] as? [[String: Any]])?.count, plans.count)

        let okBody = """
        {"code":"K7M2P9","editToken":"tok_123","byteSize":1420,"workoutCount":4,"watchUrl":"https://api.strengthhud.app/v1/sync-bundle/K7M2P9","shareUrl":"https://api.strengthhud.app/?share=K7M2P9","updatedAt":"2026-12-25T19:00:00Z"}
        """.data(using: .utf8)!
        let parsed = try CloudSyncClient.parseUploadResponse(data: okBody, statusCode: 200)
        XCTAssertEqual(parsed.code, "K7M2P9")
        XCTAssertEqual(parsed.workoutCount, 4)

        let errBody = #"{"error":"Payload too large"}"#.data(using: .utf8)!
        XCTAssertThrowsError(try CloudSyncClient.parseUploadResponse(data: errBody, statusCode: 400))

        // Watch-First Pairing claim payload & response
        let claimData = try CloudSyncClient.buildPairClaimPayload(pairCode: "k7m-2p9")
        let claimJson = try JSONSerialization.jsonObject(with: claimData) as? [String: Any]
        XCTAssertEqual(claimJson?["pairCode"] as? String, "K7M2P9")

        let claimResp = #"{"workspaceId":"ws_abc12345","editToken":"tok_ws","watchId":"garmin_hw_12345678"}"#.data(using: .utf8)!
        let pairRes = try CloudSyncClient.parsePairClaimResponse(data: claimResp, statusCode: 200)
        XCTAssertEqual(pairRes.workspaceId, "ws_abc12345")
        XCTAssertEqual(pairRes.watchId, "garmin_hw_12345678")

        // QR URL & raw code extraction
        XCTAssertEqual(CloudSyncClient.extractPairCode(from: "3z2-mtt"), "3Z2MTT")
        XCTAssertEqual(CloudSyncClient.extractPairCode(from: "https://api.strengthhud.app/p/3Z2MTT"), "3Z2MTT")
        XCTAssertEqual(CloudSyncClient.extractPairCode(from: "https://api.strengthhud.app/?pair=3Z2MTT"), "3Z2MTT")
        XCTAssertEqual(CloudSyncClient.extractPairCode(from: "strengthhud-ciq://pair?code=3Z2MTT"), "3Z2MTT")
        XCTAssertNil(CloudSyncClient.extractPairCode(from: "https://example.com/nope"))
    }

    // MARK: - 11. Cloud URL Resolution, Single/Array JSON, & Categorized Gallery

    func testCloudUrlResolutionAndCategorizedGallery() throws {
        // Google Drive, Dropbox, GitHub URL conversion
        XCTAssertEqual(
            WorkoutImporter.resolveCloudDownloadURL("https://drive.google.com/file/d/1AbC_dEf-99/view?usp=sharing"),
            "https://drive.google.com/uc?export=download&id=1AbC_dEf-99"
        )
        XCTAssertEqual(
            WorkoutImporter.resolveCloudDownloadURL("https://drive.google.com/open?id=XYZ123"),
            "https://drive.google.com/uc?export=download&id=XYZ123"
        )
        XCTAssertEqual(
            WorkoutImporter.resolveCloudDownloadURL("https://www.dropbox.com/s/abc/plan.json?dl=0"),
            "https://www.dropbox.com/s/abc/plan.json?dl=1"
        )

        // Single-plan JSON object & top-level JSON array
        let singleJson = #"{"title":"Quick Push","exercises":[{"id":"bench_press","name":"Bench","sets":4,"reps":8,"weight":70}]}"#.data(using: .utf8)!
        let single = try WorkoutImporter.parseAutoData(singleJson)
        XCTAssertEqual(single.count, 1)
        XCTAssertEqual(single[0].title, "Quick Push")

        let arrJson = #"[{"title":"Day A","exercises":[{"id":"bench_press","sets":3,"reps":10}]}]"#.data(using: .utf8)!
        let arrPlans = try WorkoutImporter.parseJsonBundle(arrJson)
        XCTAssertEqual(arrPlans.count, 1)
        XCTAssertEqual(arrPlans[0].title, "Day A")

        // Categorized gallery templates cover all 6 categories
        let gallery = BuiltInCatalog.galleryTemplates(lang: "ru")
        XCTAssertGreaterThanOrEqual(gallery.count, 12)
        let categories = Set(gallery.map(\.category))
        XCTAssertEqual(categories.count, BuiltInCatalog.TemplateCategory.allCases.count)
    }

    // MARK: - Binary FIT test helpers

    private func paddedAscii(_ text: String, length: Int) -> [UInt8] {
        var bytes = Array(text.utf8.prefix(length - 1))
        while bytes.count < length { bytes.append(0) }
        return bytes
    }

    private func leUInt32(_ value: UInt32) -> [UInt8] {
        [
            UInt8(value & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 24) & 0xFF)
        ]
    }
}
