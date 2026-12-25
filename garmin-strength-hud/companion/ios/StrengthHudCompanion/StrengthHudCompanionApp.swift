import SwiftUI

@main
struct StrengthHudCompanionApp: App {

    @StateObject private var speaker: VoiceSpeaker
    @StateObject private var garmin: GarminCompanionManager

    init() {
        let voiceSpeaker = VoiceSpeaker()
        _speaker = StateObject(wrappedValue: voiceSpeaker)
        _garmin = StateObject(wrappedValue: GarminCompanionManager(speaker: voiceSpeaker))
    }

    var body: some Scene {
        WindowGroup {
            ContentView(garmin: garmin, speaker: speaker)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    _ = garmin.handleIncomingURL(url)
                }
        }
    }
}
