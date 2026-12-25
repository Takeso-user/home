import ConnectIQ
import Foundation

struct VoicePromptLogItem: Identifiable {
    let id = UUID()
    let timestamp: Date
    let event: String
    let text: String
}

final class GarminCompanionManager: NSObject, ObservableObject, IQDeviceEventDelegate, IQAppMessageDelegate {

    static let watchAppUUIDString = "8e3f9a1c-4d2b-47e5-a16c-9b8f2e4d7c10"
    static let urlScheme = "strengthhud-ciq"
    private static let savedDevicesKey = "saved_garmin_devices_v1"

    @Published var statusText: String = "Не подключено"
    @Published var connectedDeviceName: String? = nil
    @Published var isConnected: Bool = false
    @Published var eventLog: [VoicePromptLogItem] = []

    let speaker: VoiceSpeaker

    private var devices: [IQDevice] = []
    private var registeredApps: [IQApp] = []
    private var lastEventKey: String = ""

    init(speaker: VoiceSpeaker) {
        self.speaker = speaker
        super.init()
        initializeConnectIQ()
        restoreSavedDevices()
    }

    private func initializeConnectIQ() {
        ConnectIQ.sharedInstance().initialize(withUrlScheme: Self.urlScheme, uiOverrideDelegate: nil)
        statusText = "SDK готов · Выберите часы"
    }

    func openGarminDevicePicker() {
        ConnectIQ.sharedInstance().showDeviceSelection()
    }

    func handleIncomingURL(_ url: URL) -> Bool {
        guard url.scheme == Self.urlScheme else { return false }
        guard let selected = ConnectIQ.sharedInstance().parseDeviceSelectionResponse(from: url) as? [IQDevice],
              !selected.isEmpty else {
            statusText = "Устройство не выбрано"
            return false
        }

        registerDevices(selected)
        saveDevices(selected)
        return true
    }

    private func registerDevices(_ newDevices: [IQDevice]) {
        unregisterAll()
        devices = newDevices

        guard let appUUID = UUID(uuidString: Self.watchAppUUIDString) else {
            statusText = "Неверный UUID приложения"
            return
        }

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
            self.connectedDeviceName = device.friendlyName ?? device.modelName ?? "Garmin Watch"
            switch status {
            case .connected:
                self.isConnected = true
                self.statusText = "Подключено: \(self.connectedDeviceName ?? "Garmin")"
            case .notConnected:
                self.isConnected = false
                self.statusText = "Ожидание часов (\(self.connectedDeviceName ?? "Garmin"))"
            case .bluetoothNotReady:
                self.isConnected = false
                self.statusText = "Включите Bluetooth"
            case .invalidDevice:
                self.isConnected = false
                self.statusText = "Устройство недоступно"
            @unknown default:
                self.isConnected = false
                self.statusText = "Статус неизвестен"
            }
        }
    }

    // MARK: - IQDeviceEventDelegate

    func deviceStatusChanged(_ device: IQDevice, status: IQDeviceStatus) {
        updateDeviceStatus(device, status: status)
    }

    // MARK: - IQAppMessageDelegate

    func receivedMessage(_ message: Any, from app: IQApp) {
        guard let dict = message as? [String: Any] else { return }
        guard (dict["type"] as? String) == "voice_prompt" else { return }
        guard let text = dict["text"] as? String, !text.isEmpty else { return }

        let event = (dict["event"] as? String) ?? "prompt"
        let lang = (dict["lang"] as? String) ?? "ru-RU"
        let ts = (dict["ts"] as? Int) ?? 0
        let dedupKey = "\(event)_\(ts)_\(text)"
        if dedupKey == lastEventKey {
            return
        }
        lastEventKey = dedupKey

        speaker.speak(text, language: lang)

        DispatchQueue.main.async {
            let item = VoicePromptLogItem(timestamp: Date(), event: event, text: text)
            self.eventLog.insert(item, at: 0)
            if self.eventLog.count > 50 {
                self.eventLog.removeLast()
            }
        }
    }

    // MARK: - Persistence of paired Garmin devices

    private func saveDevices(_ list: [IQDevice]) {
        do {
            let data = try NSKeyedArchiver.archivedData(withRootObject: list, requiringSecureCoding: false)
            UserDefaults.standard.set(data, forKey: Self.savedDevicesKey)
        } catch {
            print("[GarminCompanion] Save devices failed: \(error.localizedDescription)")
        }
    }

    private func restoreSavedDevices() {
        guard let data = UserDefaults.standard.data(forKey: Self.savedDevicesKey) else { return }
        do {
            if let restored = try NSKeyedUnarchiver.unarchiveTopLevelObjectWithData(data) as? [IQDevice],
               !restored.isEmpty {
                registerDevices(restored)
            }
        } catch {
            print("[GarminCompanion] Restore devices failed: \(error.localizedDescription)")
        }
    }
}
