import StrengthHudCore
import SwiftUI
import UIKit

struct WatchVoiceTabView: View {

    @ObservedObject var store: WorkoutStore
    @ObservedObject var garmin: GarminCompanionManager
    @ObservedObject var speaker: VoiceSpeaker

    @AppStorage("cloud_sync_api_base") private var apiBaseUrl: String = CloudSyncClient.defaultApiBaseUrl
    @AppStorage("cloud_sync_code") private var cloudCode: String = ""
    @AppStorage("cloud_sync_edit_token") private var cloudEditToken: String = ""
    @AppStorage("cloud_workspace_id") private var workspaceId: String = ""
    @AppStorage("cloud_workspace_token") private var workspaceToken: String = ""
    @AppStorage("cloud_paired_watch_id") private var pairedWatchId: String = ""
    @State private var pairCodeInput: String = ""
    @State private var showQrScanner = false
    @State private var isUploadingCloud = false
    @State private var cloudStatus: String = ""

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var body: some View {
        NavigationStack {
            List {
                // 1. Garmin Watch Connection & Sync
                Section {
                    HStack {
                        Circle()
                            .fill(garmin.isConnected ? Color.green : Color.orange)
                            .frame(width: 12, height: 12)
                        Text(garmin.statusText)
                            .font(.headline)
                        Spacer()
                    }

                    if let pong = garmin.lastPong {
                        Text("Watch v\(pong.appVer) · \(pong.planCount) plans · \(pong.pendingLogs) pending logs")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Button {
                        garmin.syncPlansToWatch()
                    } label: {
                        Label(LocalizedStringKey("workouts.sync_now"), systemImage: "arrow.triangle.2.circlepath.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .disabled(store.plans.isEmpty)

                    if case .syncing(let cur, let total) = garmin.syncStatus {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(String(format: NSLocalizedString("watch.sync_progress", comment: ""), cur, total))
                                .font(.caption)
                                .foregroundColor(.cyan)
                            ProgressView(value: Double(cur), total: Double(max(1, total)))
                                .tint(.cyan)
                        }
                    } else if case .completed(let count) = garmin.syncStatus {
                        Text(String(format: NSLocalizedString("watch.sync_done", comment: ""), count))
                            .font(.caption)
                            .foregroundColor(.green)
                    } else if case .failed(let err) = garmin.syncStatus {
                        Text(err)
                            .font(.caption)
                            .foregroundColor(.orange)
                    }

                    HStack(spacing: 10) {
                        Button {
                            garmin.openGarminDevicePicker()
                        } label: {
                            Label(LocalizedStringKey("watch.pick_watch"), systemImage: "applewatch")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.cyan)

                        Button {
                            garmin.pingWatch()
                        } label: {
                            Label(LocalizedStringKey("watch.ping"), systemImage: "wave.3.right")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            garmin.requestOfflineLogs()
                        } label: {
                            Label(LocalizedStringKey("watch.pull_logs"), systemImage: "tray.and.arrow.down")
                        }
                        .buttonStyle(.bordered)
                    }
                }

                // 1b. Cloud Sync Code Fallback (for Web / Connect IQ Settings when BLE unavailable)
                Section(LocalizedStringKey("watch.cloud_section")) {
                    Text(LocalizedStringKey("watch.cloud_desc"))
                        .font(.caption)
                        .foregroundColor(.secondary)

                    TextField("https://api.strengthhud.app", text: $apiBaseUrl)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .font(.footnote.monospaced())

                    HStack {
                        TextField("K7M-2P9", text: $pairCodeInput)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .font(.subheadline.monospaced())
                        Button {
                            showQrScanner = true
                        } label: {
                            Image(systemName: "qrcode.viewfinder")
                        }
                        .buttonStyle(.bordered)
                        .tint(.cyan)
                        .disabled(isUploadingCloud)
                        Button {
                            claimWatchPairing(useBleWatchId: false)
                        } label: {
                            Text(LocalizedStringKey("watch.pair_btn"))
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.cyan)
                        .disabled(isUploadingCloud || CloudSyncClient.extractPairCode(from: pairCodeInput) == nil)
                    }

                    if let bleWid = garmin.lastPong?.watchId, !bleWid.isEmpty, pairedWatchId != bleWid {
                        Button {
                            claimWatchPairing(useBleWatchId: true)
                        } label: {
                            Label(LocalizedStringKey("watch.pair_ble_auto"), systemImage: "link.badge.plus")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .tint(.green)
                        .disabled(isUploadingCloud)
                    }

                    if !pairedWatchId.isEmpty {
                        Label(
                            String(format: NSLocalizedString("watch.pair_linked", comment: ""), String(pairedWatchId.prefix(8))),
                            systemImage: "checkmark.shield.fill"
                        )
                        .font(.caption.bold())
                        .foregroundColor(.green)
                    }

                    Button {
                        uploadCloudFallback()
                    } label: {
                        HStack {
                            if isUploadingCloud {
                                ProgressView()
                            } else {
                                Image(systemName: "icloud.and.arrow.up")
                            }
                            Text(LocalizedStringKey("watch.cloud_generate"))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(.cyan)
                    .disabled(isUploadingCloud || store.plans.isEmpty)

                    if !cloudCode.isEmpty {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(LocalizedStringKey("watch.cloud_code_label"))
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                Text(cloudCode)
                                    .font(.title3.bold().monospaced())
                                    .foregroundColor(.green)
                            }
                            Spacer()
                            Button {
                                UIPasteboard.general.string = cloudCode
                                cloudStatus = NSLocalizedString("watch.cloud_copied", comment: "")
                            } label: {
                                Label(LocalizedStringKey("watch.cloud_copy"), systemImage: "doc.on.doc")
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    if !cloudStatus.isEmpty {
                        Text(cloudStatus)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }

                // 2. Voice Coach 2.0 Settings
                Section(LocalizedStringKey("watch.voice_section")) {
                    Toggle(isOn: Binding(
                        get: { !speaker.isMuted },
                        set: { speaker.isMuted = !$0 }
                    )) {
                        Label(LocalizedStringKey("watch.voice_enable"), systemImage: "speaker.wave.2.fill")
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(LocalizedStringKey("watch.voice_rate"))
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Slider(value: $speaker.speechRate, in: 0.42...0.62, step: 0.02)
                            .tint(.green)
                    }

                    Button {
                        speaker.speakSample(language: store.appLanguage, unit: store.unitPref)
                    } label: {
                        Label(LocalizedStringKey("watch.voice_test"), systemImage: "headphones")
                    }

                    DisclosureGroup(LocalizedStringKey("watch.voice_filters")) {
                        Toggle("Workout Start", isOn: $store.voiceFilter.workoutStart)
                        Toggle("Exercise Transition", isOn: $store.voiceFilter.transition)
                        Toggle("Set Start", isOn: $store.voiceFilter.setStart)
                        Toggle("Switch Arm / Superset", isOn: $store.voiceFilter.supersetNext)
                        Toggle("Rest Start", isOn: $store.voiceFilter.restStart)
                        Toggle("10s Warning", isOn: $store.voiceFilter.warn10s)
                        Toggle("Timer Done (00:00)", isOn: $store.voiceFilter.timerDone)
                        Toggle("Pause / Resume", isOn: $store.voiceFilter.pauseResume)
                        Toggle("Workout Summary", isOn: $store.voiceFilter.workoutDone)
                    }
                }

                // 3. Preferences
                Section(LocalizedStringKey("watch.prefs_section")) {
                    Picker(LocalizedStringKey("watch.units"), selection: $store.unitPref) {
                        Text("Auto").tag(WeightUnitPref.auto)
                        Text("kg").tag(WeightUnitPref.kg)
                        Text("lb").tag(WeightUnitPref.lb)
                    }

                    Picker(LocalizedStringKey("watch.language"), selection: $store.appLanguage) {
                        Text("Auto").tag(AppLanguage.auto)
                        Text("English").tag(AppLanguage.en)
                        Text("Русский").tag(AppLanguage.ru)
                        Text("Polski").tag(AppLanguage.pl)
                    }

                    Toggle(LocalizedStringKey("watch.smart_progression"), isOn: $store.smartProgressionEnabled)
                }

                // 4. Live Watch Event Log
                Section(LocalizedStringKey("watch.live_log")) {
                    if let notice = garmin.lastProgressionNotice {
                        Label(notice, systemImage: "arrow.up.circle.fill")
                            .font(.caption.bold())
                            .foregroundColor(.green)
                    }
                    if garmin.eventLog.isEmpty {
                        Text(LocalizedStringKey("watch.live_empty"))
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(garmin.eventLog.prefix(20)) { item in
                            VStack(alignment: .leading, spacing: 2) {
                                HStack {
                                    Text(item.event.uppercased())
                                        .font(.caption2.bold())
                                        .foregroundColor(.cyan)
                                    Spacer()
                                    Text(Self.timeFormatter.string(from: item.timestamp))
                                        .font(.caption2)
                                        .foregroundColor(.gray)
                                }
                                Text(item.text)
                                    .font(.subheadline)
                            }
                        }
                    }
                }
            }
            .navigationTitle(LocalizedStringKey("watch.title"))
            .sheet(isPresented: $showQrScanner) {
                QRCodeScannerSheet { scannedCode in
                    pairCodeInput = scannedCode
                    claimWatchPairing(useBleWatchId: false)
                }
            }
            .onChange(of: garmin.pendingPairCode) { newCode in
                if let code = newCode, !code.isEmpty {
                    pairCodeInput = code
                    garmin.pendingPairCode = nil
                    claimWatchPairing(useBleWatchId: false)
                }
            }
        }
    }

    private func claimWatchPairing(useBleWatchId: Bool) {
        isUploadingCloud = true
        cloudStatus = ""
        let base = apiBaseUrl
        let bleWid = useBleWatchId ? garmin.lastPong?.watchId : nil
        let codeArg = useBleWatchId ? nil : pairCodeInput
        let existingWs = workspaceId.isEmpty ? nil : workspaceId
        let existingTok = workspaceToken.isEmpty ? nil : workspaceToken
        let plans = store.plans
        let catalog = store.allCatalogExercises
        let lang = store.appLanguage.resolvedCode

        Task {
            do {
                let res = try await CloudSyncClient.claimWatchPairing(
                    apiBaseUrl: base,
                    pairCode: codeArg,
                    watchId: bleWid,
                    workspaceId: existingWs,
                    editToken: existingTok
                )
                var count = plans.count
                if !plans.isEmpty {
                    count = try await CloudSyncClient.pushWorkspacePlans(
                        apiBaseUrl: base,
                        workspaceId: res.workspaceId,
                        editToken: res.editToken,
                        plans: plans,
                        catalog: catalog,
                        lang: lang
                    )
                }
                await MainActor.run {
                    workspaceId = res.workspaceId
                    workspaceToken = res.editToken
                    pairedWatchId = res.watchId
                    pairCodeInput = ""
                    cloudStatus = "Paired · \(count) plans synced"
                    isUploadingCloud = false
                }
            } catch {
                await MainActor.run {
                    cloudStatus = error.localizedDescription
                    isUploadingCloud = false
                }
            }
        }
    }

    private func uploadCloudFallback() {
        isUploadingCloud = true
        cloudStatus = ""
        let base = apiBaseUrl
        let plans = store.plans
        let catalog = store.allCatalogExercises
        let lang = store.appLanguage.resolvedCode
        let existing = cloudCode.isEmpty ? nil : cloudCode
        let token = cloudEditToken.isEmpty ? nil : cloudEditToken
        let wsId = workspaceId
        let wsTok = workspaceToken

        Task {
            do {
                if !wsId.isEmpty && !wsTok.isEmpty {
                    _ = try? await CloudSyncClient.pushWorkspacePlans(
                        apiBaseUrl: base,
                        workspaceId: wsId,
                        editToken: wsTok,
                        plans: plans,
                        catalog: catalog,
                        lang: lang
                    )
                }
                let res = try await CloudSyncClient.uploadBundle(
                    apiBaseUrl: base,
                    plans: plans,
                    catalog: catalog,
                    lang: lang,
                    existingCode: existing,
                    editToken: token
                )
                await MainActor.run {
                    cloudCode = res.code
                    cloudEditToken = res.editToken
                    cloudStatus = "\(res.workoutCount) plans · \(res.byteSize) B"
                    isUploadingCloud = false
                }
            } catch {
                await MainActor.run {
                    cloudStatus = error.localizedDescription
                    isUploadingCloud = false
                }
            }
        }
    }
}
