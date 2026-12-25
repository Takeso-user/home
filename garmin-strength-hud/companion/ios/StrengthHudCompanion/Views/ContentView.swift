import StrengthHudCore
import SwiftUI

struct ContentView: View {

    @ObservedObject var store: WorkoutStore
    @ObservedObject var garmin: GarminCompanionManager
    @ObservedObject var speaker: VoiceSpeaker

    var body: some View {
        TabView {
            WorkoutsTabView(store: store, garmin: garmin)
                .tabItem {
                    Label(LocalizedStringKey("tab.workouts"), systemImage: "dumbbell.fill")
                }

            HistoryTabView(store: store)
                .tabItem {
                    Label(LocalizedStringKey("tab.history"), systemImage: "chart.line.uptrend.xyaxis")
                }

            WatchVoiceTabView(store: store, garmin: garmin, speaker: speaker)
                .tabItem {
                    Label(LocalizedStringKey("tab.watch"), systemImage: "applewatch.radiowaves.left.and.right")
                }
        }
        .tint(.cyan)
    }
}
