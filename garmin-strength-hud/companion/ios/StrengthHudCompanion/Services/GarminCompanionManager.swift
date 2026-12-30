import ConnectIQ
import Foundation
import StrengthHudCore

struct WatchEventLogItem: Identifiable {
    let id = UUID()
    let timestamp: Date
    let event: String
    let text: String
}

final class GarminCompanionManager: NSObject, ObservableObject, IQDeviceEventDelegate, IQAppMessageDelegate, ProtocolV2Transport, ProtocolV2Delegate {

    static let watchAppUUIDString = "8e3f9a1c-4d2b-47e5-a16c-9b8f2e4d7c10"
    static let urlScheme = "strengthhud-ciq"
    private static let savedDevicesKey = "saved_garmin_devices_v2"

    @Published var statusText: String = NSLocalizedString("watch.not_connected", comment: "")
    @Published var connectedDeviceName: String? = nil
    @Published var isConnected: Bool = false
    @Published var syncStatus: SyncStatus = .idle
    @Published var lastPong: WatchPongInfo? = nil
    @Published var lastProgressionNotice: String? = nil
    @Published var pendingPairCode: String? = nil
    @Published var pendingImportURL: URL? = nil
    @Published var eventLog: [WatchEventLogItem] = []

    let speaker: VoiceSpeaker
    let store: WorkoutStore
    private let protocolEngine: ProtocolV2Engine

    private var devices: [IQDevice] = []
    private var registeredApps: [IQApp] = []
    private var lastEventKey: String = ""

    init(speaker: VoiceSpeaker, store: WorkoutStore) {
        self.speaker = speaker
        self.store = store
        self.protocolEngine = ProtocolV2Engine(ackTimeoutSec: 5.0)
        super.init()
        self.protocolEngine.transport = self
        self.protocolEngine.delegate = self
        initializeConnectIQ()
        restoreSavedDevices()
    }

    private func initializeConnectIQ() {
        ConnectIQ.sharedInstance().initialize(withUrlScheme: Self.urlScheme, uiOverrideDelegate: nil)
        statusText = NSLocalizedString("watch.sdk_ready", comment: "")
    }

    func openGarminDevicePicker() {
        ConnectIQ.sharedInstance().showDeviceSelection()
    }

    func handleIncomingURL(_ url: URL) -> Bool {
        if url.isFileURL {
            DispatchQueue.main.async {
                self.pendingImportURL = url
            }
            return true
        }
        if let code = CloudSyncClient.extractPairCode(from: url.absoluteString) {
            DispatchQueue.main.async {
                self.pendingPairCode = code
            }
            return true
        }
        guard url.scheme == Self.urlScheme else { return false }
        guard let selected = ConnectIQ.sharedInstance().parseDeviceSelectionResponse(from: url) as? [IQDevice],
              !selected.isEmpty else {
            return false
        }
        registerDevices(selected)
        saveDevices(selected)
        return true
    }

    // MARK: - User Actions

    func pingWatch() {
        protocolEngine.sendPing()
    }

    func requestOfflineLogs() {
        protocolEngine.requestOfflineLogs()
    }

    func syncPlansToWatch() {
        guard !registeredApps.isEmpty else {
            syncStatus = .failed(NSLocalizedString("watch.disconnected", comment: ""))
            return
        }
        protocolEngine.startPlanSync(
            plans: store.plans,
            catalog: store.allCatalogExercises,
            unitPref: store.unitPref,
            lang: store.appLanguage.resolvedCode
        )
    }

    // MARK: - ProtocolV2Transport

    func sendToWatch(_ payload: [String: Any], completion: @escaping (Bool) -> Void) {
        guard let app = registeredApps.first else {
            completion(false)
            return
        }
        ConnectIQ.sharedInstance().sendMessage(payload, to: app, progress: nil) { result in
            DispatchQueue.main.async {
                completion(result == .success)
            }
        }
    }

    // MARK: - ProtocolV2Delegate

    func protocolEngine(_ engine: ProtocolV2Engine, didUpdateSyncStatus status: SyncStatus) {
        DispatchQueue.main.async {
            self.syncStatus = status
        }
    }

    func protocolEngine(_ engine: ProtocolV2Engine, didReceivePong pong: WatchPongInfo) {
        DispatchQueue.main.async {
            self.lastPong = pong
            self.appendLog(event: "pong", text: "v\(pong.appVer) · \(pong.planCount) plans · \(pong.pendingLogs) pending logs")
        }
    }

    func protocolEngine(_ engine: ProtocolV2Engine, didReceiveVoiceEvent event: VoiceEventPayload) {
        let dedupKey = "\(event.event)_\(event.timestamp)_\(event.exName)_\(event.setNum)"
        guard dedupKey != lastEventKey else { return }
        lastEventKey = dedupKey

        guard store.voiceFilter.allows(event: event.event) else { return }

        let phrase = VoicePhraseBuilder.buildPhrase(
            for: event,
            language: store.appLanguage,
            unitOverride: store.unitPref
        )
        speaker.speak(phrase.text, language: phrase.bcp47)

        DispatchQueue.main.async {
            self.appendLog(event: event.event, text: phrase.text)
        }
    }

    func protocolEngine(_ engine: ProtocolV2Engine, didReceiveWorkoutLog log: WorkoutLog) {
        DispatchQueue.main.async {
            let progressed = self.store.ingestWorkoutLog(log)
            let summary = "\(log.title) · \(log.totalSets) sets · \(self.store.unitPref.formatVolume(log.totalVolumeKg))"
            self.appendLog(event: "workout_log", text: summary)
            if !progressed.isEmpty {
                self.lastProgressionNotice = "+\(self.store.unitPref.isImperial ? "5 lb" : "2.5 kg"): \(progressed.joined(separator: ", "))"
            }
        }
    }

    private func appendLog(event: String, text: String) {
        let item = WatchEventLogItem(timestamp: Date(), event: event, text: text)
        eventLog.insert(item, at: 0)
        if eventLog.count > 60 {
            eventLog.removeLast()
        }
    }

    // MARK: - Device Registration

    private func registerDevices(_ newDevices: [IQDevice]) {
        unregisterAll()
        devices = newDevices

        guard let appUUID = UUID(uuidString: Self.watchAppUUIDString) else { return }

        for device in devices {
            ConnectIQ.sharedInstance().register(forDeviceEvents: device, delegate: self)
            if let iqApp = IQApp(uuid: appUUID, store: nil, device: device) {
                registeredApps.append(iqApp)
                ConnectIQ.sharedInstance().register(forAppMessages: iqApp, delegate: self)
            }
            let currentStatus = ConnectIQ.sharedInstance().getDeviceStatus(device)
            updateDeviceStatus(device, status: currentStatus)
        }
    }

    private func unregisterAll() {
        ConnectIQ.sharedInstance().unregister(forAllDeviceEvents: self)
        ConnectIQ.sharedInstance().unregister(forAllAppMessages: self)
        registeredApps.removeAll()
    }

    private func updateDeviceStatus(_ device: IQDevice, status: IQDeviceStatus) {
        DispatchQueue.main.async {
            let name = device.friendlyName ?? device.modelName ?? "Garmin Watch"
            self.connectedDeviceName = name
            switch status {
            case .connected:
                self.isConnected = true
                self.statusText = String(format: NSLocalizedString("watch.connected", comment: ""), name)
                self.pingWatch()
            case .notConnected:
                self.isConnected = false
                self.statusText = String(format: NSLocalizedString("watch.waiting", comment: ""), name)
            case .bluetoothNotReady:
                self.isConnected = false
                self.statusText = NSLocalizedString("watch.bt_off", comment: "")
            case .invalidDevice:
                self.isConnected = false
                self.statusText = NSLocalizedString("watch.not_connected", comment: "")
            @unknown default:
                self.isConnected = false
                self.statusText = NSLocalizedString("watch.not_connected", comment: "")
            }
        }
    }

    // MARK: - IQDeviceEventDelegate & IQAppMessageDelegate

    func deviceStatusChanged(_ device: IQDevice, status: IQDeviceStatus) {
        updateDeviceStatus(device, status: status)
    }

    func receivedMessage(_ message: Any, from app: IQApp) {
        guard let dict = message as? [String: Any] else { return }
        protocolEngine.handleIncomingMessage(dict)
    }

    // MARK: - Device Persistence

    private func saveDevices(_ list: [IQDevice]) {
        if let data = try? NSKeyedArchiver.archivedData(withRootObject: list, requiringSecureCoding: false) {
            UserDefaults.standard.set(data, forKey: Self.savedDevicesKey)
        }
    }

    private func restoreSavedDevices() {
        guard let data = UserDefaults.standard.data(forKey: Self.savedDevicesKey),
              let restored = try? NSKeyedUnarchiver.unarchiveTopLevelObjectWithData(data) as? [IQDevice],
              !restored.isEmpty else { return }
        registerDevices(restored)
    }
}
