import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case auto = "auto"
    case en = "en"
    case de = "de"
    case es = "es"
    case fr = "fr"
    case pl = "pl"
    case ru = "ru"

    public var id: String { rawValue }

    public var resolvedCode: String {
        if self != .auto { return rawValue }
        let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
        if preferred.hasPrefix("de") { return "de" }
        if preferred.hasPrefix("es") { return "es" }
        if preferred.hasPrefix("fr") { return "fr" }
        if preferred.hasPrefix("ru") { return "ru" }
        if preferred.hasPrefix("pl") { return "pl" }
        return "en"
    }

    public var bcp47: String {
        switch resolvedCode {
        case "de": return "de-DE"
        case "es": return "es-ES"
        case "fr": return "fr-FR"
        case "ru": return "ru-RU"
        case "pl": return "pl-PL"
        default: return "en-US"
        }
    }
}

public enum WeightUnitPref: String, Codable, CaseIterable, Identifiable {
    case auto = "auto"
    case kg = "kg"
    case lb = "lb"

    public var id: String { rawValue }

    public static let kgToLb: Double = 2.20462

    public var isImperial: Bool {
        switch self {
        case .kg: return false
        case .lb: return true
        case .auto:
            return Locale.current.measurementSystem == .us || Locale.current.measurementSystem == .uk
        }
    }

    public var unitLabel: String {
        isImperial ? "lb" : "kg"
    }

    public func kgToDisplay(_ kg: Double) -> Double {
        guard kg > 0 else { return 0 }
        if isImperial {
            return (kg * Self.kgToLb * 2.0).rounded() / 2.0
        }
        return (kg * 10.0).rounded() / 10.0
    }

    public func displayToKg(_ value: Double) -> Double {
        guard value > 0 else { return 0 }
        if isImperial {
            return value / Self.kgToLb
        }
        return value
    }

    public func formatWeight(_ kg: Double, isBodyweight: Bool, lang: String = "en") -> String {
        if isBodyweight {
            switch lang {
            case "de": return "EG"
            case "es": return "PC"
            case "fr": return "PDC"
            case "ru": return "Собств."
            case "pl": return "Własny"
            default: return "BW"
            }
        }
        if kg <= 0 {
            return "-- \(unitLabel)"
        }
        let disp = kgToDisplay(kg)
        if abs(disp.rounded() - disp) < 0.05 {
            return "\(Int(disp.rounded())) \(unitLabel)"
        }
        return String(format: "%.1f %@", disp, unitLabel)
    }

    public func formatVolume(_ totalKg: Double) -> String {
        let disp = isImperial ? totalKg * Self.kgToLb : totalKg
        return "\(Int(disp.rounded())) \(unitLabel)"
    }
}

public enum MuscleGroup: String, Codable, CaseIterable, Identifiable {
    case chest = "Chest"
    case back = "Back"
    case shoulders = "Shoulders"
    case arms = "Arms"
    case legs = "Legs"
    case core = "Core"
    case fullBody = "Full Body"

    public var id: String { rawValue }

    public func localizedName(lang: String) -> String {
        switch lang {
        case "de":
            switch self {
            case .chest: return "Brust"
            case .back: return "Rücken"
            case .shoulders: return "Schultern"
            case .arms: return "Arme"
            case .legs: return "Beine"
            case .core: return "Rumpf"
            case .fullBody: return "Ganzkörper"
            }
        case "es":
            switch self {
            case .chest: return "Pecho"
            case .back: return "Espalda"
            case .shoulders: return "Hombros"
            case .arms: return "Brazos"
            case .legs: return "Piernas"
            case .core: return "Core"
            case .fullBody: return "Cuerpo entero"
            }
        case "fr":
            switch self {
            case .chest: return "Pectoraux"
            case .back: return "Dos"
            case .shoulders: return "Épaules"
            case .arms: return "Bras"
            case .legs: return "Jambes"
            case .core: return "Abdos"
            case .fullBody: return "Corps entier"
            }
        case "ru":
            switch self {
            case .chest: return "Грудь"
            case .back: return "Спина"
            case .shoulders: return "Плечи"
            case .arms: return "Руки"
            case .legs: return "Ноги"
            case .core: return "Кор"
            case .fullBody: return "Функц."
            }
        case "pl":
            switch self {
            case .chest: return "Klatka"
            case .back: return "Plecy"
            case .shoulders: return "Barki"
            case .arms: return "Ramiona"
            case .legs: return "Nogi"
            case .core: return "Brzuch"
            case .fullBody: return "Całe ciało"
            }
        default:
            return rawValue
        }
    }
}

public struct CatalogExercise: Codable, Identifiable, Equatable, Hashable {
    public var id: String
    public var name: String
    public var nameRu: String?
    public var namePl: String?
    public var group: MuscleGroup
    public var defaultWeightKg: Double
    public var unilateral: Bool
    public var bodyweight: Bool
    public var timed: Bool
    public var targetSec: Int
    public var isCustom: Bool

    public init(
        id: String,
        name: String,
        nameRu: String? = nil,
        namePl: String? = nil,
        group: MuscleGroup,
        defaultWeightKg: Double = 0,
        unilateral: Bool = false,
        bodyweight: Bool = false,
        timed: Bool = false,
        targetSec: Int = 0,
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.nameRu = nameRu
        self.namePl = namePl
        self.group = group
        self.defaultWeightKg = defaultWeightKg
        self.unilateral = unilateral
        self.bodyweight = bodyweight
        self.timed = timed
        self.targetSec = targetSec
        self.isCustom = isCustom
    }

    public func localizedName(lang: String) -> String {
        switch lang {
        case "ru": return (nameRu?.isEmpty == false) ? nameRu! : name
        case "pl": return (namePl?.isEmpty == false) ? namePl! : name
        default: return name
        }
    }

    public func toWatchDict(lang: String = "en") -> [String: Any] {
        [
            "id": id,
            "name": localizedName(lang: lang),
            "group": group.localizedName(lang: lang),
            "weight": defaultWeightKg,
            "uni": unilateral,
            "bw": bodyweight,
            "timed": timed,
            "targetSec": targetSec
        ]
    }
}

public struct PlannedExercise: Codable, Identifiable, Equatable {
    public var uuid: UUID
    public var exerciseId: String
    public var name: String
    public var group: String
    public var sets: Int
    public var warmupSets: Int
    public var reps: Int
    public var weightKg: Double
    public var restSec: Int
    public var unilateral: Bool
    public var bodyweight: Bool
    public var timed: Bool
    public var targetSec: Int
    public var supersetId: String

    public var id: UUID { uuid }

    public init(
        uuid: UUID = UUID(),
        exerciseId: String,
        name: String,
        group: String = "Gym",
        sets: Int = 3,
        warmupSets: Int = 0,
        reps: Int = 12,
        weightKg: Double = 0,
        restSec: Int = 90,
        unilateral: Bool = false,
        bodyweight: Bool = false,
        timed: Bool = false,
        targetSec: Int = 0,
        supersetId: String = ""
    ) {
        self.uuid = uuid
        self.exerciseId = exerciseId
        self.name = name
        self.group = group
        self.sets = max(1, min(20, sets))
        self.warmupSets = max(0, min(5, warmupSets))
        self.reps = max(1, min(100, reps))
        self.weightKg = max(0, weightKg)
        self.restSec = max(0, min(600, restSec))
        self.unilateral = unilateral
        self.bodyweight = bodyweight
        self.timed = timed
        self.targetSec = timed ? max(10, targetSec > 0 ? targetSec : 45) : max(0, targetSec)
        self.supersetId = supersetId
    }

    public func toWatchDict() -> [String: Any] {
        [
            "id": exerciseId,
            "name": name,
            "group": group,
            "sets": sets,
            "warmupSets": warmupSets,
            "reps": reps,
            "weight": (weightKg * 10.0).rounded() / 10.0,
            "restSec": restSec,
            "uni": unilateral,
            "bw": bodyweight,
            "timed": timed,
            "targetSec": targetSec,
            "ss": supersetId
        ]
    }
}

public struct WorkoutPlan: Codable, Identifiable, Equatable {
    public var id: String
    public var title: String
    public var warmupSec: Int
    public var cooldownSec: Int
    public var transitionRestSec: Int
    public var exercises: [PlannedExercise]

    public init(
        id: String = "w_\(Int(Date().timeIntervalSince1970))_\(Int.random(in: 100...999))",
        title: String,
        warmupSec: Int = 0,
        cooldownSec: Int = 0,
        transitionRestSec: Int = 90,
        exercises: [PlannedExercise] = []
    ) {
        self.id = id
        self.title = title
        self.warmupSec = max(0, warmupSec)
        self.cooldownSec = max(0, cooldownSec)
        self.transitionRestSec = max(0, transitionRestSec)
        self.exercises = exercises
    }

    public var estimatedMinutes: Int {
        var totalSec = warmupSec + cooldownSec
        if exercises.count > 1 {
            totalSec += (exercises.count - 1) * transitionRestSec
        }
        for ex in exercises {
            let totalSets = ex.warmupSets + ex.sets
            let setSec = ex.timed ? ex.targetSec : 40
            totalSec += totalSets * setSec + max(0, totalSets - 1) * ex.restSec
        }
        return max(1, totalSec / 60)
    }

    public func toWatchDict() -> [String: Any] {
        [
            "id": id,
            "title": title,
            "warmupSec": warmupSec,
            "cooldownSec": cooldownSec,
            "transitionRestSec": transitionRestSec,
            "exercises": exercises.map { $0.toWatchDict() }
        ]
    }
}

public struct CompletedSetLog: Codable, Identifiable, Equatable {
    public var id: UUID
    public var exerciseId: String
    public var exerciseName: String
    public var setNumber: Int
    public var reps: Int
    public var weightKg: Double
    public var durationSec: Int
    public var restBeforeSec: Int
    public var bodyweight: Bool
    public var isWarmup: Bool
    public var timed: Bool

    public init(
        id: UUID = UUID(),
        exerciseId: String,
        exerciseName: String,
        setNumber: Int,
        reps: Int,
        weightKg: Double,
        durationSec: Int,
        restBeforeSec: Int,
        bodyweight: Bool = false,
        isWarmup: Bool = false,
        timed: Bool = false
    ) {
        self.id = id
        self.exerciseId = exerciseId
        self.exerciseName = exerciseName
        self.setNumber = setNumber
        self.reps = reps
        self.weightKg = weightKg
        self.durationSec = durationSec
        self.restBeforeSec = restBeforeSec
        self.bodyweight = bodyweight
        self.isWarmup = isWarmup
        self.timed = timed
    }

    public var volumeKg: Double {
        if isWarmup || bodyweight || timed || weightKg <= 0 { return 0 }
        return weightKg * Double(reps)
    }

    /// Epley estimated 1RM for working weighted sets
    public var estimated1RMKg: Double {
        if isWarmup || bodyweight || timed || weightKg <= 0 || reps <= 0 { return 0 }
        if reps == 1 { return weightKg }
        return weightKg * (1.0 + Double(reps) / 30.0)
    }
}

public struct WorkoutLog: Codable, Identifiable, Equatable {
    public var id: String // logId from watch
    public var planId: String
    public var title: String
    public var startedAt: Date
    public var durationSec: Int
    public var totalSets: Int
    public var totalReps: Int
    public var totalVolumeKg: Double
    public var unit: String
    public var sets: [CompletedSetLog]

    public init(
        id: String,
        planId: String,
        title: String,
        startedAt: Date,
        durationSec: Int,
        totalSets: Int,
        totalReps: Int,
        totalVolumeKg: Double,
        unit: String = "kg",
        sets: [CompletedSetLog]
    ) {
        self.id = id
        self.planId = planId
        self.title = title
        self.startedAt = startedAt
        self.durationSec = durationSec
        self.totalSets = totalSets
        self.totalReps = totalReps
        self.totalVolumeKg = totalVolumeKg
        self.unit = unit
        self.sets = sets
    }
}

public struct VoiceEventFilter: Codable, Equatable {
    public var workoutStart: Bool = true
    public var transition: Bool = true
    public var setStart: Bool = true
    public var switchArm: Bool = true
    public var supersetNext: Bool = true
    public var restStart: Bool = true
    public var warn10s: Bool = true
    public var timerDone: Bool = true
    public var restMinute: Bool = true
    public var pauseResume: Bool = true
    public var workoutDone: Bool = true

    public init() {}

    public func allows(event: String) -> Bool {
        switch event {
        case "workout_start": return workoutStart
        case "transition": return transition
        case "set_start": return setStart
        case "switch_arm": return switchArm
        case "superset_next": return supersetNext
        case "rest_start": return restStart
        case "warn_10s": return warn10s
        case "set_timer_done", "rest_done", "transition_done", "warmup_done", "cooldown_done":
            return timerDone
        case "rest_minute": return restMinute
        case "pause", "resume": return pauseResume
        case "workout_done": return workoutDone
        default: return true
        }
    }
}

public struct VoiceEventPayload: Equatable {
    public var event: String
    public var exName: String
    public var nextEx: String
    public var setNum: Int
    public var totalSets: Int
    public var reps: Int
    public var weightKg: Double
    public var bodyweight: Bool
    public var unit: String
    public var restSec: Int
    public var targetSec: Int
    public var isWarmup: Bool
    public var isTimed: Bool
    public var toCooldown: Bool
    public var totalVolumeKg: Double
    public var timestamp: Int
    public var legacyText: String?
    public var legacyLang: String?

    public init(
        event: String,
        exName: String = "",
        nextEx: String = "",
        setNum: Int = 0,
        totalSets: Int = 0,
        reps: Int = 0,
        weightKg: Double = 0,
        bodyweight: Bool = false,
        unit: String = "kg",
        restSec: Int = 0,
        targetSec: Int = 0,
        isWarmup: Bool = false,
        isTimed: Bool = false,
        toCooldown: Bool = false,
        totalVolumeKg: Double = 0,
        timestamp: Int = 0,
        legacyText: String? = nil,
        legacyLang: String? = nil
    ) {
        self.event = event
        self.exName = exName
        self.nextEx = nextEx
        self.setNum = setNum
        self.totalSets = totalSets
        self.reps = reps
        self.weightKg = weightKg
        self.bodyweight = bodyweight
        self.unit = unit
        self.restSec = restSec
        self.targetSec = targetSec
        self.isWarmup = isWarmup
        self.isTimed = isTimed
        self.toCooldown = toCooldown
        self.totalVolumeKg = totalVolumeKg
        self.timestamp = timestamp
        self.legacyText = legacyText
        self.legacyLang = legacyLang
    }
}
