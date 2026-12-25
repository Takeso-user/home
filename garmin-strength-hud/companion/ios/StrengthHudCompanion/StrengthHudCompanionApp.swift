import StrengthHudCore
import SwiftUI

@main
struct StrengthHudCompanionApp: App {

    @StateObject private var store: WorkoutStore
    @StateObject private var speaker: VoiceSpeaker
    @StateObject private var garmin: GarminCompanionManager

    init() {
        let workoutStore = WorkoutStore()
        let voiceSpeaker = VoiceSpeaker()
        let manager = GarminCompanionManager(speaker: voiceSpeaker, store: workoutStore)
        _store = StateObject(wrappedValue: workoutStore)
        _speaker = StateObject(wrappedValue: voiceSpeaker)
        _garmin = StateObject(wrappedValue: manager)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(store: store, garmin: garmin, speaker: speaker)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    _ = garmin.handleIncomingURL(url)
                }
        }
    }
}
