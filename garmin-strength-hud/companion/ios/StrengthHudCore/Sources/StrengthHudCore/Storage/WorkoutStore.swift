import Foundation

public struct ExerciseProgressPoint: Identifiable, Equatable {
    public let id: String
    public let date: Date
    public let maxWeightKg: Double
    public let totalVolumeKg: Double
    public let best1RMKg: Double
}

public struct ExercisePR: Equatable {
    public let exerciseId: String
    public let exerciseName: String
    public let maxWeightKg: Double
    public let best1RMKg: Double
    public let achievedAt: Date
}

private struct PersistedAppState: Codable {
    var plans: [WorkoutPlan]
    var customExercises: [CatalogExercise]
    var logs: [WorkoutLog]
    var unitPref: WeightUnitPref
    var appLanguage: AppLanguage
    var voiceFilter: VoiceEventFilter
    var smartProgressionEnabled: Bool
}

public final class WorkoutStore: ObservableObject {

    @Published public var plans: [WorkoutPlan] = []
    @Published public var customExercises: [CatalogExercise] = []
    @Published public var logs: [WorkoutLog] = []
    @Published public var unitPref: WeightUnitPref = .auto { didSet { save() } }
    @Published public var appLanguage: AppLanguage = .auto { didSet { save() } }
    @Published public var voiceFilter: VoiceEventFilter = VoiceEventFilter() { didSet { save() } }
    @Published public var smartProgressionEnabled: Bool = true { didSet { save() } }

    private let storageURL: URL
    private var isBootstrapping = false

    public var allCatalogExercises: [CatalogExercise] {
        customExercises + BuiltInCatalog.exercises
    }

    public init(storageURL: URL? = nil) {
        if let url = storageURL {
            self.storageURL = url
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            let dir = base.appendingPathComponent("StrengthHUD", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            self.storageURL = dir.appendingPathComponent("store_v2.json")
        }
        load()
    }

    // MARK: - Persistence

    private func load() {
        isBootstrapping = true
        defer { isBootstrapping = false }

        if let data = try? Data(contentsOf: storageURL),
           let state = try? JSONDecoder().decode(PersistedAppState.self, from: data) {
            self.plans = state.plans
            self.customExercises = state.customExercises
            self.logs = state.logs.sorted { $0.startedAt > $1.startedAt }
            self.unitPref = state.unitPref
            self.appLanguage = state.appLanguage
            self.voiceFilter = state.voiceFilter
            self.smartProgressionEnabled = state.smartProgressionEnabled
            return
        }

        // First launch: seed 4 universal starter templates
        self.plans = BuiltInCatalog.starterPlans(lang: AppLanguage.auto.resolvedCode)
        saveInternal()
    }

    public func save() {
        guard !isBootstrapping else { return }
        saveInternal()
    }

    private func saveInternal() {
        let state = PersistedAppState(
            plans: plans,
            customExercises: customExercises,
            logs: logs,
            unitPref: unitPref,
            appLanguage: appLanguage,
            voiceFilter: voiceFilter,
            smartProgressionEnabled: smartProgressionEnabled
        )
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: storageURL, options: [.atomic])
        }
    }

    // MARK: - Plan CRUD

    public func addPlan(_ plan: WorkoutPlan) {
        plans.append(plan)
        save()
    }

    public func updatePlan(_ plan: WorkoutPlan) {
        if let idx = plans.firstIndex(where: { $0.id == plan.id }) {
            plans[idx] = plan
        } else {
            plans.append(plan)
        }
        save()
    }

    public func duplicatePlan(_ plan: WorkoutPlan) {
        var copy = plan
        copy.id = "w_\(Int(Date().timeIntervalSince1970))_\(Int.random(in: 100...999))"
        copy.title = "\(plan.title) Copy"
        copy.exercises = plan.exercises.map { ex in
            var c = ex
            c.uuid = UUID()
            return c
        }
        plans.append(copy)
        save()
    }

    public func deletePlans(at offsets: IndexSet) {
        for idx in offsets.sorted(by: >) {
            if plans.indices.contains(idx) {
                plans.remove(at: idx)
            }
        }
        save()
    }

    public func movePlans(from source: IndexSet, to destination: Int) {
        let moving = source.sorted().map { plans[$0] }
        for idx in source.sorted(by: >) {
            plans.remove(at: idx)
        }
        let target = min(destination, plans.count)
        plans.insert(contentsOf: moving, at: target)
        save()
    }

    public func addCustomExercise(_ exercise: CatalogExercise) {
        var custom = exercise
        custom.isCustom = true
        customExercises.insert(custom, at: 0)
        save()
    }

    // MARK: - Workout Logs & Smart Progression

    /// Stores incoming workout log (idempotent by `log.id`) and optionally applies
    /// progressive overload (+2.5 kg or +5 lb) to exercises where all working sets hit target reps.
    @discardableResult
    public func ingestWorkoutLog(_ log: WorkoutLog) -> [String] {
        guard !logs.contains(where: { $0.id == log.id }) else { return [] }
        logs.insert(log, at: 0)
        logs.sort { $0.startedAt > $1.startedAt }

        var progressedExercises: [String] = []
        if smartProgressionEnabled {
            progressedExercises = applySmartProgression(from: log)
        }
        save()
        return progressedExercises
    }

    public static func recommendedStepKg(group: String, currentWeightKg: Double, isImperial: Bool) -> Double {
        let g = group.lowercased()
        let isSmall = currentWeightKg < 16.0
            || g.contains("arm") || g.contains("рук") || g.contains("ramion")
            || g.contains("shoulder") || g.contains("плеч") || g.contains("bark")
        if isSmall {
            return isImperial ? (2.0 / WeightUnitPref.kgToLb) : 1.0
        }
        let isLegs = (g.contains("leg") || g.contains("ног") || g.contains("nog")) && currentWeightKg >= 40.0
        if isLegs {
            return isImperial ? (10.0 / WeightUnitPref.kgToLb) : 5.0
        }
        return isImperial ? (5.0 / WeightUnitPref.kgToLb) : 2.5
    }

    private func applySmartProgression(from log: WorkoutLog) -> [String] {
        guard let planIdx = plans.firstIndex(where: { $0.id == log.planId }) else { return [] }
        var progressed: [String] = []

        for exIdx in plans[planIdx].exercises.indices {
            let planned = plans[planIdx].exercises[exIdx]
            guard !planned.bodyweight, !planned.timed, planned.weightKg > 0 else { continue }

            let workingSets = log.sets.filter { $0.exerciseId == planned.exerciseId && !$0.isWarmup }
            guard workingSets.count >= planned.sets else { continue }

            let allHitTarget = workingSets.allSatisfy {
                $0.reps >= planned.reps && $0.weightKg >= (planned.weightKg - 0.1)
            }
            if allHitTarget {
                let stepKg = Self.recommendedStepKg(
                    group: planned.group,
                    currentWeightKg: planned.weightKg,
                    isImperial: unitPref.isImperial
                )
                let newKg = ((planned.weightKg + stepKg) * 10.0).rounded() / 10.0
                plans[planIdx].exercises[exIdx].weightKg = newKg
                progressed.append(planned.name)
            }
        }
        return progressed
    }

    public func deleteLog(id: String) {
        logs.removeAll { $0.id == id }
        save()
    }

    // MARK: - Analytics (1RM, Progress Series, PRs, CSV Export)

    public func loggedExercises() -> [(id: String, name: String)] {
        var seen: [String: String] = [:]
        for log in logs {
            for s in log.sets where !s.exerciseId.isEmpty {
                if seen[s.exerciseId] == nil {
                    seen[s.exerciseId] = s.exerciseName
                }
            }
        }
        return seen.map { (id: $0.key, name: $0.value) }.sorted { $0.name < $1.name }
    }

    public func progressSeries(for exerciseId: String) -> [ExerciseProgressPoint] {
        var points: [ExerciseProgressPoint] = []
        for log in logs.reversed() {
            let matching = log.sets.filter { $0.exerciseId == exerciseId && !$0.isWarmup }
            guard !matching.isEmpty else { continue }
            let maxW = matching.map(\.weightKg).max() ?? 0
            let vol = matching.reduce(0.0) { $0 + $1.volumeKg }
            let best1RM = matching.map(\.estimated1RMKg).max() ?? 0
            points.append(ExerciseProgressPoint(
                id: "\(log.id)_\(exerciseId)",
                date: log.startedAt,
                maxWeightKg: maxW,
                totalVolumeKg: vol,
                best1RMKg: best1RM
            ))
        }
        return points
    }

    public func personalRecord(for exerciseId: String) -> ExercisePR? {
        var bestWeight = 0.0
        var best1RM = 0.0
        var bestDate = Date.distantPast
        var name = exerciseId

        for log in logs {
            for s in log.sets where s.exerciseId == exerciseId && !s.isWarmup {
                name = s.exerciseName
                if s.weightKg > bestWeight { bestWeight = s.weightKg }
                if s.estimated1RMKg > best1RM {
                    best1RM = s.estimated1RMKg
                    bestDate = log.startedAt
                }
            }
        }
        guard bestWeight > 0 || best1RM > 0 else { return nil }
        return ExercisePR(
            exerciseId: exerciseId,
            exerciseName: name,
            maxWeightKg: bestWeight,
            best1RMKg: best1RM,
            achievedAt: bestDate
        )
    }

    public func exportHistoryCSV() -> String {
        let iso = ISO8601DateFormatter()
        var rows = ["date,workout,exercise_id,exercise_name,set,is_warmup,reps,weight_kg,duration_sec,rest_sec,volume_kg,est_1rm_kg"]
        for log in logs {
            let dateStr = iso.string(from: log.startedAt)
            let wTitle = escapeCsv(log.title)
            for s in log.sets {
                let row = [
                    dateStr,
                    wTitle,
                    escapeCsv(s.exerciseId),
                    escapeCsv(s.exerciseName),
                    "\(s.setNumber)",
                    s.isWarmup ? "1" : "0",
                    "\(s.reps)",
                    String(format: "%.1f", s.weightKg),
                    "\(s.durationSec)",
                    "\(s.restBeforeSec)",
                    String(format: "%.1f", s.volumeKg),
                    String(format: "%.1f", s.estimated1RMKg)
                ].joined(separator: ",")
                rows.append(row)
            }
        }
        return rows.joined(separator: "\n")
    }

    private func escapeCsv(_ str: String) -> String {
        if str.contains(",") || str.contains("\"") || str.contains("\n") {
            return "\"\(str.replacingOccurrences(of: "\"", with: "\"\""))\""
        }
        return str
    }
}
