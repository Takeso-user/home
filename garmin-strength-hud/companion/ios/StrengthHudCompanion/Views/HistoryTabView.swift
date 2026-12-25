import Charts
import StrengthHudCore
import SwiftUI

struct HistoryTabView: View {

    @ObservedObject var store: WorkoutStore
    @State private var segment = 0
    @State private var selectedExerciseId: String = ""

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("", selection: $segment) {
                    Text(LocalizedStringKey("history.sessions")).tag(0)
                    Text(LocalizedStringKey("history.progress")).tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if store.logs.isEmpty {
                    Spacer()
                    VStack(spacing: 12) {
                        Image(systemName: "figure.strengthtraining.traditional")
                            .font(.system(size: 48))
                            .foregroundColor(.cyan.opacity(0.6))
                        Text(LocalizedStringKey("history.empty"))
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                    Spacer()
                } else if segment == 0 {
                    sessionsList
                } else {
                    progressView
                }
            }
            .navigationTitle(LocalizedStringKey("history.title"))
            .toolbar {
                if !store.logs.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        ShareLink(item: store.exportHistoryCSV(), subject: Text("Strength HUD History CSV")) {
                            Label(LocalizedStringKey("history.export_csv"), systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
        }
    }

    private var sessionsList: some View {
        List {
            ForEach(store.logs) { log in
                NavigationLink {
                    WorkoutLogDetailView(log: log, unitPref: store.unitPref, lang: store.appLanguage.resolvedCode)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(log.title).font(.headline)
                            Spacer()
                            Text("\(max(1, log.durationSec / 60))m")
                                .font(.caption.bold())
                                .foregroundColor(.cyan)
                        }
                        Text(Self.dateFormatter.string(from: log.startedAt))
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(String(
                            format: NSLocalizedString("history.sets_volume", comment: ""),
                            log.totalSets,
                            store.unitPref.formatVolume(log.totalVolumeKg)
                        ))
                        .font(.caption)
                        .foregroundColor(.green)
                    }
                    .padding(.vertical, 4)
                }
            }
            .onDelete { offsets in
                for idx in offsets {
                    if store.logs.indices.contains(idx) {
                        store.deleteLog(id: store.logs[idx].id)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var progressView: some View {
        let exercises = store.loggedExercises()
        let activeId = selectedExerciseId.isEmpty ? (exercises.first?.id ?? "") : selectedExerciseId
        let points = store.progressSeries(for: activeId)
        let pr = store.personalRecord(for: activeId)

        return ScrollView {
            VStack(spacing: 16) {
                if !exercises.isEmpty {
                    Picker("Exercise", selection: Binding(
                        get: { activeId },
                        set: { selectedExerciseId = $0 }
                    )) {
                        ForEach(exercises, id: \.id) { item in
                            Text(item.name).tag(item.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .padding(.horizontal)
                }

                if let pr {
                    HStack(spacing: 12) {
                        PRCard(
                            title: NSLocalizedString("history.pr_weight", comment: ""),
                            value: store.unitPref.formatWeight(pr.maxWeightKg, isBodyweight: false),
                            color: .cyan
                        )
                        PRCard(
                            title: NSLocalizedString("history.pr_1rm", comment: ""),
                            value: store.unitPref.formatWeight(pr.best1RMKg, isBodyweight: false),
                            color: .green
                        )
                    }
                    .padding(.horizontal)
                }

                if points.isEmpty {
                    Text(LocalizedStringKey("history.no_chart_data"))
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .padding()
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Est. 1RM (\(store.unitPref.unitLabel))")
                            .font(.caption.bold())
                            .foregroundColor(.secondary)

                        Chart(points) { pt in
                            let val = store.unitPref.kgToDisplay(pt.best1RMKg)
                            AreaMark(
                                x: .value("Date", pt.date),
                                y: .value("1RM", val)
                            )
                            .foregroundStyle(Color.green.opacity(0.2))

                            LineMark(
                                x: .value("Date", pt.date),
                                y: .value("1RM", val)
                            )
                            .foregroundStyle(.green)
                            .symbol(Circle())
                        }
                        .frame(height: 200)
                    }
                    .padding()
                    .background(Color(.secondarySystemBackground))
                    .cornerRadius(14)
                    .padding(.horizontal)
                }
            }
            .padding(.vertical)
        }
    }
}

private struct PRCard: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
            Text(value)
                .font(.title2.bold())
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemBackground))
        .cornerRadius(14)
    }
}

private struct WorkoutLogDetailView: View {
    let log: WorkoutLog
    let unitPref: WeightUnitPref
    let lang: String

    var body: some View {
        List {
            Section {
                HStack {
                    Text("Sets").foregroundColor(.secondary)
                    Spacer()
                    Text("\(log.totalSets)").bold()
                }
                HStack {
                    Text("Reps").foregroundColor(.secondary)
                    Spacer()
                    Text("\(log.totalReps)").bold()
                }
                HStack {
                    Text("Volume").foregroundColor(.secondary)
                    Spacer()
                    Text(unitPref.formatVolume(log.totalVolumeKg)).bold().foregroundColor(.green)
                }
            }

            Section("Sets") {
                ForEach(log.sets) { s in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(s.exerciseName).font(.subheadline.bold())
                                if s.isWarmup { TagBadge(text: "WU", color: .blue) }
                            }
                            Text("Set \(s.setNumber) · \(s.durationSec)s")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        if s.timed {
                            Text("\(s.durationSec)s").foregroundColor(.orange).bold()
                        } else {
                            Text("\(s.reps) × \(unitPref.formatWeight(s.weightKg, isBodyweight: s.bodyweight, lang: lang))")
                                .font(.subheadline)
                                .foregroundColor(.cyan)
                        }
                    }
                }
            }
        }
        .navigationTitle(log.title)
    }
}
