import Foundation

public enum AnatomicalMuscle: String, CaseIterable, Codable, Hashable, Identifiable {
    case chest
    case lats
    case trapsUpper = "traps_upper"
    case trapsMid = "traps_mid"
    case lowerBack = "lower_back"
    case deltsFront = "delts_front"
    case deltsSide = "delts_side"
    case deltsRear = "delts_rear"
    case biceps
    case triceps
    case forearms
    case abs
    case obliques
    case quads
    case hamstrings
    case glutes
    case adductors
    case abductors
    case calves

    public var id: String { rawValue }

    public func localizedName(lang: String) -> String {
        switch lang {
        case "ru":
            switch self {
            case .chest: return "Грудь"
            case .lats: return "Широчайшие"
            case .trapsUpper: return "Верх трапеции"
            case .trapsMid: return "Середина спины"
            case .lowerBack: return "Поясница"
            case .deltsFront: return "Передние дельты"
            case .deltsSide: return "Средние дельты"
            case .deltsRear: return "Задние дельты"
            case .biceps: return "Бицепс"
            case .triceps: return "Трицепс"
            case .forearms: return "Предплечья"
            case .abs: return "Пресс"
            case .obliques: return "Косые пресса"
            case .quads: return "Квадрицепс"
            case .hamstrings: return "Бицепс бедра"
            case .glutes: return "Ягодицы"
            case .adductors: return "Приводящие"
            case .abductors: return "Отводящие"
            case .calves: return "Икры"
            }
        case "pl":
            switch self {
            case .chest: return "Klatka"
            case .lats: return "Najszersze"
            case .trapsUpper: return "Kaptury (góra)"
            case .trapsMid: return "Środek pleców"
            case .lowerBack: return "Prostowniki"
            case .deltsFront: return "Barki (przód)"
            case .deltsSide: return "Barki (bok)"
            case .deltsRear: return "Barki (tył)"
            case .biceps: return "Biceps"
            case .triceps: return "Triceps"
            case .forearms: return "Przedramiona"
            case .abs: return "Brzuch"
            case .obliques: return "Skośne brzucha"
            case .quads: return "Czworogłowe"
            case .hamstrings: return "Dwugłowe uda"
            case .glutes: return "Pośladki"
            case .adductors: return "Przywodziciele"
            case .abductors: return "Odwodziciele"
            case .calves: return "Łydki"
            }
        case "de":
            switch self {
            case .chest: return "Brust"
            case .lats: return "Latissimus"
            case .trapsUpper: return "Oberer Trapez"
            case .trapsMid: return "Mittl. Rücken"
            case .lowerBack: return "Unterer Rücken"
            case .deltsFront: return "Vord. Schulter"
            case .deltsSide: return "Seitl. Schulter"
            case .deltsRear: return "Hint. Schulter"
            case .biceps: return "Bizeps"
            case .triceps: return "Trizeps"
            case .forearms: return "Unterarme"
            case .abs: return "Bauch"
            case .obliques: return "Schräge Bauchm."
            case .quads: return "Quadrizeps"
            case .hamstrings: return "Beinbeuger"
            case .glutes: return "Gesäß"
            case .adductors: return "Adduktoren"
            case .abductors: return "Abduktoren"
            case .calves: return "Waden"
            }
        case "es":
            switch self {
            case .chest: return "Pecho"
            case .lats: return "Dorsales"
            case .trapsUpper: return "Trapecio sup."
            case .trapsMid: return "Espalda media"
            case .lowerBack: return "Lumbar"
            case .deltsFront: return "Deltoides ant."
            case .deltsSide: return "Deltoides lat."
            case .deltsRear: return "Deltoides post."
            case .biceps: return "Bíceps"
            case .triceps: return "Tríceps"
            case .forearms: return "Antebrazos"
            case .abs: return "Abdominales"
            case .obliques: return "Oblicuos"
            case .quads: return "Cuádriceps"
            case .hamstrings: return "Isquiotibiales"
            case .glutes: return "Glúteos"
            case .adductors: return "Aductores"
            case .abductors: return "Abductores"
            case .calves: return "Gemelos"
            }
        case "fr":
            switch self {
            case .chest: return "Pectoraux"
            case .lats: return "Dorsaux"
            case .trapsUpper: return "Trapèzes sup."
            case .trapsMid: return "Milieu du dos"
            case .lowerBack: return "Lombaires"
            case .deltsFront: return "Deltoïdes ant."
            case .deltsSide: return "Deltoïdes lat."
            case .deltsRear: return "Deltoïdes post."
            case .biceps: return "Biceps"
            case .triceps: return "Triceps"
            case .forearms: return "Avant-bras"
            case .abs: return "Abdominaux"
            case .obliques: return "Obliques"
            case .quads: return "Quadriceps"
            case .hamstrings: return "Ischio-jambiers"
            case .glutes: return "Fessiers"
            case .adductors: return "Adducteurs"
            case .abductors: return "Abducteurs"
            case .calves: return "Mollets"
            }
        default:
            switch self {
            case .chest: return "Chest"
            case .lats: return "Lats"
            case .trapsUpper: return "Upper Traps"
            case .trapsMid: return "Mid Back"
            case .lowerBack: return "Lower Back"
            case .deltsFront: return "Front Delts"
            case .deltsSide: return "Side Delts"
            case .deltsRear: return "Rear Delts"
            case .biceps: return "Biceps"
            case .triceps: return "Triceps"
            case .forearms: return "Forearms"
            case .abs: return "Abs"
            case .obliques: return "Obliques"
            case .quads: return "Quads"
            case .hamstrings: return "Hamstrings"
            case .glutes: return "Glutes"
            case .adductors: return "Adductors"
            case .abductors: return "Abductors"
            case .calves: return "Calves"
            }
        }
    }
}

public struct ExerciseMuscleProfile: Equatable {
    public let primary: [AnatomicalMuscle]
    public let secondary: [AnatomicalMuscle]

    public init(primary: [AnatomicalMuscle], secondary: [AnatomicalMuscle] = []) {
        self.primary = primary
        self.secondary = secondary
    }
}

public enum ExerciseMuscleDatabase {
    public static let byExerciseId: [String: ExerciseMuscleProfile] = [
        // CHEST (15)
        "bench_press": ExerciseMuscleProfile(primary: [.chest], secondary: [.deltsFront, .triceps]),
        "incline_bench": ExerciseMuscleProfile(primary: [.chest, .deltsFront], secondary: [.triceps]),
        "decline_bench": ExerciseMuscleProfile(primary: [.chest], secondary: [.triceps, .deltsFront]),
        "db_bench_press": ExerciseMuscleProfile(primary: [.chest], secondary: [.deltsFront, .triceps]),
        "incline_db_press": ExerciseMuscleProfile(primary: [.chest, .deltsFront], secondary: [.triceps]),
        "chest_press": ExerciseMuscleProfile(primary: [.chest], secondary: [.triceps, .deltsFront]),
        "incline_chest_mach": ExerciseMuscleProfile(primary: [.chest, .deltsFront], secondary: [.triceps]),
        "pec_deck": ExerciseMuscleProfile(primary: [.chest], secondary: [.deltsFront]),
        "cable_crossover": ExerciseMuscleProfile(primary: [.chest], secondary: [.deltsFront, .abs]),
        "low_cable_fly": ExerciseMuscleProfile(primary: [.chest, .deltsFront], secondary: [.biceps]),
        "db_fly": ExerciseMuscleProfile(primary: [.chest], secondary: [.deltsFront]),
        "pushups": ExerciseMuscleProfile(primary: [.chest], secondary: [.triceps, .deltsFront, .abs]),
        "chest_dips": ExerciseMuscleProfile(primary: [.chest, .triceps], secondary: [.deltsFront]),
        "smith_bench": ExerciseMuscleProfile(primary: [.chest], secondary: [.deltsFront, .triceps]),
        "db_pullover": ExerciseMuscleProfile(primary: [.chest, .lats], secondary: [.triceps, .abs]),

        // BACK (17)
        "lat_pulldown": ExerciseMuscleProfile(primary: [.lats], secondary: [.biceps, .trapsMid, .forearms]),
        "close_grip_pulldown": ExerciseMuscleProfile(primary: [.lats], secondary: [.biceps, .trapsMid, .forearms]),
        "seated_row": ExerciseMuscleProfile(primary: [.lats, .trapsMid], secondary: [.biceps, .deltsRear, .forearms, .lowerBack]),
        "db_one_arm_row": ExerciseMuscleProfile(primary: [.lats, .trapsMid], secondary: [.biceps, .deltsRear, .forearms]),
        "incline_db_row": ExerciseMuscleProfile(primary: [.trapsMid, .lats], secondary: [.deltsRear, .biceps]),
        "barbell_row": ExerciseMuscleProfile(primary: [.lats, .trapsMid], secondary: [.lowerBack, .biceps, .deltsRear, .forearms]),
        "t_bar_row": ExerciseMuscleProfile(primary: [.trapsMid, .lats], secondary: [.lowerBack, .biceps, .deltsRear]),
        "machine_row": ExerciseMuscleProfile(primary: [.lats, .trapsMid], secondary: [.biceps, .deltsRear]),
        "pullups": ExerciseMuscleProfile(primary: [.lats], secondary: [.biceps, .trapsMid, .forearms, .abs]),
        "chinups": ExerciseMuscleProfile(primary: [.lats, .biceps], secondary: [.trapsMid, .forearms, .abs]),
        "assisted_pullup": ExerciseMuscleProfile(primary: [.lats], secondary: [.biceps, .trapsMid]),
        "straight_arm_pulldown": ExerciseMuscleProfile(primary: [.lats], secondary: [.triceps, .abs, .deltsRear]),
        "face_pull": ExerciseMuscleProfile(primary: [.deltsRear, .trapsMid], secondary: [.trapsUpper, .biceps]),
        "deadlift": ExerciseMuscleProfile(primary: [.lowerBack, .glutes, .hamstrings], secondary: [.lats, .trapsUpper, .quads, .forearms]),
        "rack_pull": ExerciseMuscleProfile(primary: [.lowerBack, .trapsUpper], secondary: [.glutes, .hamstrings, .lats, .forearms]),
        "shrugs_db": ExerciseMuscleProfile(primary: [.trapsUpper], secondary: [.forearms]),
        "dead_hang": ExerciseMuscleProfile(primary: [.forearms, .lats], secondary: [.trapsUpper, .abs]),

        // SHOULDERS (14)
        "ohp_barbell": ExerciseMuscleProfile(primary: [.deltsFront, .deltsSide], secondary: [.triceps, .trapsUpper, .abs]),
        "ohp_db": ExerciseMuscleProfile(primary: [.deltsFront, .deltsSide], secondary: [.triceps, .trapsUpper]),
        "shoulder_press_mach": ExerciseMuscleProfile(primary: [.deltsFront, .deltsSide], secondary: [.triceps]),
        "arnold_press": ExerciseMuscleProfile(primary: [.deltsFront, .deltsSide], secondary: [.triceps, .trapsUpper]),
        "lateral_raise": ExerciseMuscleProfile(primary: [.deltsSide], secondary: [.trapsUpper, .deltsFront]),
        "cable_lateral_raise": ExerciseMuscleProfile(primary: [.deltsSide], secondary: [.trapsUpper]),
        "machine_lateral_raise": ExerciseMuscleProfile(primary: [.deltsSide], secondary: [.trapsUpper]),
        "front_raise": ExerciseMuscleProfile(primary: [.deltsFront], secondary: [.deltsSide, .chest]),
        "rear_delt_fly": ExerciseMuscleProfile(primary: [.deltsRear], secondary: [.trapsMid]),
        "bent_over_rear_delt": ExerciseMuscleProfile(primary: [.deltsRear], secondary: [.trapsMid, .lowerBack]),
        "upright_row": ExerciseMuscleProfile(primary: [.deltsSide, .trapsUpper], secondary: [.biceps, .deltsFront]),
        "landmine_press": ExerciseMuscleProfile(primary: [.deltsFront, .chest], secondary: [.triceps, .abs, .obliques]),
        "lu_raise": ExerciseMuscleProfile(primary: [.deltsSide, .trapsUpper], secondary: [.deltsFront]),
        "barbell_shrug": ExerciseMuscleProfile(primary: [.trapsUpper], secondary: [.forearms]),

        // ARMS (17)
        "barbell_curl": ExerciseMuscleProfile(primary: [.biceps], secondary: [.forearms]),
        "ez_bar_curl": ExerciseMuscleProfile(primary: [.biceps], secondary: [.forearms]),
        "db_curl": ExerciseMuscleProfile(primary: [.biceps], secondary: [.forearms]),
        "incline_db_curl": ExerciseMuscleProfile(primary: [.biceps], secondary: [.forearms]),
        "hammer_curl": ExerciseMuscleProfile(primary: [.biceps, .forearms]),
        "preacher_curl": ExerciseMuscleProfile(primary: [.biceps], secondary: [.forearms]),
        "cable_curl": ExerciseMuscleProfile(primary: [.biceps], secondary: [.forearms]),
        "concentration_curl": ExerciseMuscleProfile(primary: [.biceps], secondary: [.forearms]),
        "triceps_pushdown": ExerciseMuscleProfile(primary: [.triceps], secondary: [.forearms]),
        "rope_pushdown": ExerciseMuscleProfile(primary: [.triceps], secondary: [.forearms]),
        "overhead_triceps": ExerciseMuscleProfile(primary: [.triceps], secondary: [.abs]),
        "skullcrusher": ExerciseMuscleProfile(primary: [.triceps], secondary: [.forearms]),
        "close_grip_bench": ExerciseMuscleProfile(primary: [.triceps, .chest], secondary: [.deltsFront]),
        "dips": ExerciseMuscleProfile(primary: [.triceps], secondary: [.chest, .deltsFront]),
        "dip_machine": ExerciseMuscleProfile(primary: [.triceps], secondary: [.chest, .deltsFront]),
        "db_kickback": ExerciseMuscleProfile(primary: [.triceps], secondary: [.deltsRear]),
        "wrist_curl": ExerciseMuscleProfile(primary: [.forearms]),

        // LEGS (18)
        "barbell_squat": ExerciseMuscleProfile(primary: [.quads, .glutes], secondary: [.hamstrings, .lowerBack, .abs, .adductors]),
        "front_squat": ExerciseMuscleProfile(primary: [.quads], secondary: [.glutes, .abs, .trapsUpper]),
        "goblet_squat": ExerciseMuscleProfile(primary: [.quads, .glutes], secondary: [.abs, .adductors]),
        "hack_squat": ExerciseMuscleProfile(primary: [.quads], secondary: [.glutes, .calves]),
        "leg_press": ExerciseMuscleProfile(primary: [.quads, .glutes], secondary: [.hamstrings, .calves]),
        "rdl": ExerciseMuscleProfile(primary: [.hamstrings, .glutes], secondary: [.lowerBack, .forearms, .lats]),
        "db_rdl": ExerciseMuscleProfile(primary: [.hamstrings, .glutes], secondary: [.lowerBack, .forearms]),
        "leg_extension": ExerciseMuscleProfile(primary: [.quads]),
        "leg_curl": ExerciseMuscleProfile(primary: [.hamstrings], secondary: [.calves]),
        "lying_leg_curl": ExerciseMuscleProfile(primary: [.hamstrings], secondary: [.calves, .glutes]),
        "bulgarian_squat": ExerciseMuscleProfile(primary: [.quads, .glutes], secondary: [.hamstrings, .adductors, .abs]),
        "walking_lunge": ExerciseMuscleProfile(primary: [.quads, .glutes], secondary: [.hamstrings, .calves, .abs]),
        "hip_thrust": ExerciseMuscleProfile(primary: [.glutes], secondary: [.hamstrings, .quads, .abs]),
        "hip_abduction": ExerciseMuscleProfile(primary: [.abductors, .glutes]),
        "hip_adduction": ExerciseMuscleProfile(primary: [.adductors]),
        "calf_raise": ExerciseMuscleProfile(primary: [.calves]),
        "seated_calf_raise": ExerciseMuscleProfile(primary: [.calves]),
        "wall_sit": ExerciseMuscleProfile(primary: [.quads], secondary: [.glutes, .calves]),

        // CORE (12)
        "plank": ExerciseMuscleProfile(primary: [.abs], secondary: [.obliques, .lowerBack, .deltsFront]),
        "side_plank": ExerciseMuscleProfile(primary: [.obliques], secondary: [.abs, .deltsSide, .abductors]),
        "ab_crunch": ExerciseMuscleProfile(primary: [.abs], secondary: [.obliques]),
        "cable_crunch": ExerciseMuscleProfile(primary: [.abs], secondary: [.obliques]),
        "hanging_leg_raise": ExerciseMuscleProfile(primary: [.abs], secondary: [.obliques, .forearms, .quads]),
        "captains_chair": ExerciseMuscleProfile(primary: [.abs], secondary: [.obliques, .quads]),
        "ab_wheel": ExerciseMuscleProfile(primary: [.abs], secondary: [.lats, .deltsFront, .lowerBack]),
        "russian_twist": ExerciseMuscleProfile(primary: [.obliques, .abs]),
        "pallof_press": ExerciseMuscleProfile(primary: [.obliques, .abs], secondary: [.deltsFront]),
        "back_extension": ExerciseMuscleProfile(primary: [.lowerBack, .glutes], secondary: [.hamstrings]),
        "hollow_hold": ExerciseMuscleProfile(primary: [.abs], secondary: [.obliques, .quads]),
        "dead_bug": ExerciseMuscleProfile(primary: [.abs], secondary: [.obliques]),

        // FULL BODY (9)
        "burpee": ExerciseMuscleProfile(primary: [.quads, .chest, .abs], secondary: [.deltsFront, .triceps, .glutes, .calves]),
        "kb_swing": ExerciseMuscleProfile(primary: [.glutes, .hamstrings], secondary: [.lowerBack, .abs, .deltsFront, .forearms]),
        "db_thruster": ExerciseMuscleProfile(primary: [.quads, .deltsFront], secondary: [.glutes, .triceps, .abs]),
        "medball_slam": ExerciseMuscleProfile(primary: [.abs, .lats], secondary: [.deltsFront, .triceps, .quads]),
        "farmers_walk": ExerciseMuscleProfile(primary: [.forearms, .trapsUpper], secondary: [.abs, .obliques, .quads, .calves]),
        "battle_ropes": ExerciseMuscleProfile(primary: [.deltsFront, .deltsSide], secondary: [.abs, .forearms, .lats, .quads]),
        "sled_push": ExerciseMuscleProfile(primary: [.quads, .glutes, .calves], secondary: [.abs, .deltsFront, .triceps]),
        "box_jump": ExerciseMuscleProfile(primary: [.quads, .glutes, .calves], secondary: [.hamstrings, .abs]),
        "clean_and_press": ExerciseMuscleProfile(primary: [.quads, .glutes, .deltsFront], secondary: [.trapsUpper, .triceps, .lowerBack, .hamstrings])
    ]

    public static func profile(for exerciseId: String, fallbackGroup: String = "") -> ExerciseMuscleProfile {
        if let exact = byExerciseId[exerciseId] {
            return exact
        }
        let g = fallbackGroup.lowercased()
        if g.contains("chest") || g.contains("груд") || g.contains("klat") || g.contains("brust") {
            return ExerciseMuscleProfile(primary: [.chest], secondary: [.triceps, .deltsFront])
        }
        if g.contains("back") || g.contains("спин") || g.contains("plec") || g.contains("rück") {
            return ExerciseMuscleProfile(primary: [.lats, .trapsMid], secondary: [.biceps])
        }
        if g.contains("shldr") || g.contains("shoulder") || g.contains("плеч") || g.contains("bark") {
            return ExerciseMuscleProfile(primary: [.deltsFront, .deltsSide], secondary: [.triceps])
        }
        if g.contains("arm") || g.contains("рук") || g.contains("ram") {
            return ExerciseMuscleProfile(primary: [.biceps, .triceps], secondary: [.forearms])
        }
        if g.contains("leg") || g.contains("ног") || g.contains("bein") {
            return ExerciseMuscleProfile(primary: [.quads, .glutes], secondary: [.hamstrings])
        }
        if g.contains("core") || g.contains("кор") || g.contains("пресс") || g.contains("brz") {
            return ExerciseMuscleProfile(primary: [.abs, .obliques], secondary: [.lowerBack])
        }
        return ExerciseMuscleProfile(primary: [.quads, .chest, .lats], secondary: [.abs, .deltsFront])
    }
}
