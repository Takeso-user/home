package pl.sergiuszmalcew.strengthhud.core

enum class AnatomicalMuscle(val id: String) {
    CHEST("chest"),
    LATS("lats"),
    TRAPS_UPPER("traps_upper"),
    TRAPS_MID("traps_mid"),
    LOWER_BACK("lower_back"),
    DELTS_FRONT("delts_front"),
    DELTS_SIDE("delts_side"),
    DELTS_REAR("delts_rear"),
    BICEPS("biceps"),
    TRICEPS("triceps"),
    FOREARMS("forearms"),
    ABS("abs"),
    OBLIQUES("obliques"),
    QUADS("quads"),
    HAMSTRINGS("hamstrings"),
    GLUTES("glutes"),
    ADDUCTORS("adductors"),
    ABDUCTORS("abductors"),
    CALVES("calves");

    fun localizedName(lang: String): String = when (lang) {
        "ru" -> when (this) {
            CHEST -> "Грудь"
            LATS -> "Широчайшие"
            TRAPS_UPPER -> "Верх трапеции"
            TRAPS_MID -> "Середина спины"
            LOWER_BACK -> "Поясница"
            DELTS_FRONT -> "Передние дельты"
            DELTS_SIDE -> "Средние дельты"
            DELTS_REAR -> "Задние дельты"
            BICEPS -> "Бицепс"
            TRICEPS -> "Трицепс"
            FOREARMS -> "Предплечья"
            ABS -> "Пресс"
            OBLIQUES -> "Косые пресса"
            QUADS -> "Квадрицепс"
            HAMSTRINGS -> "Бицепс бедра"
            GLUTES -> "Ягодицы"
            ADDUCTORS -> "Приводящие"
            ABDUCTORS -> "Отводящие"
            CALVES -> "Икры"
        }
        "pl" -> when (this) {
            CHEST -> "Klatka"
            LATS -> "Najszersze"
            TRAPS_UPPER -> "Kaptury (góra)"
            TRAPS_MID -> "Środek pleców"
            LOWER_BACK -> "Prostowniki"
            DELTS_FRONT -> "Barki (przód)"
            DELTS_SIDE -> "Barki (bok)"
            DELTS_REAR -> "Barki (tył)"
            BICEPS -> "Biceps"
            TRICEPS -> "Triceps"
            FOREARMS -> "Przedramiona"
            ABS -> "Brzuch"
            OBLIQUES -> "Skośne brzucha"
            QUADS -> "Czworogłowe"
            HAMSTRINGS -> "Dwugłowe uda"
            GLUTES -> "Pośladki"
            ADDUCTORS -> "Przywodziciele"
            ABDUCTORS -> "Odwodziciele"
            CALVES -> "Łydki"
        }
        "de" -> when (this) {
            CHEST -> "Brust"
            LATS -> "Latissimus"
            TRAPS_UPPER -> "Oberer Trapez"
            TRAPS_MID -> "Mittl. Rücken"
            LOWER_BACK -> "Unterer Rücken"
            DELTS_FRONT -> "Vord. Schulter"
            DELTS_SIDE -> "Seitl. Schulter"
            DELTS_REAR -> "Hint. Schulter"
            BICEPS -> "Bizeps"
            TRICEPS -> "Trizeps"
            FOREARMS -> "Unterarme"
            ABS -> "Bauch"
            OBLIQUES -> "Schräge Bauchm."
            QUADS -> "Quadrizeps"
            HAMSTRINGS -> "Beinbeuger"
            GLUTES -> "Gesäß"
            ADDUCTORS -> "Adduktoren"
            ABDUCTORS -> "Abduktoren"
            CALVES -> "Waden"
        }
        "es" -> when (this) {
            CHEST -> "Pecho"
            LATS -> "Dorsales"
            TRAPS_UPPER -> "Trapecio sup."
            TRAPS_MID -> "Espalda media"
            LOWER_BACK -> "Lumbar"
            DELTS_FRONT -> "Deltoides ant."
            DELTS_SIDE -> "Deltoides lat."
            DELTS_REAR -> "Deltoides post."
            BICEPS -> "Bíceps"
            TRICEPS -> "Tríceps"
            FOREARMS -> "Antebrazos"
            ABS -> "Abdominales"
            OBLIQUES -> "Oblicuos"
            QUADS -> "Cuádriceps"
            HAMSTRINGS -> "Isquiotibiales"
            GLUTES -> "Glúteos"
            ADDUCTORS -> "Aductores"
            ABDUCTORS -> "Abductores"
            CALVES -> "Gemelos"
        }
        "fr" -> when (this) {
            CHEST -> "Pectoraux"
            LATS -> "Dorsaux"
            TRAPS_UPPER -> "Trapèzes sup."
            TRAPS_MID -> "Milieu du dos"
            LOWER_BACK -> "Lombaires"
            DELTS_FRONT -> "Deltoïdes ant."
            DELTS_SIDE -> "Deltoïdes lat."
            DELTS_REAR -> "Deltoïdes post."
            BICEPS -> "Biceps"
            TRICEPS -> "Triceps"
            FOREARMS -> "Avant-bras"
            ABS -> "Abdominaux"
            OBLIQUES -> "Obliques"
            QUADS -> "Quadriceps"
            HAMSTRINGS -> "Ischio-jambiers"
            GLUTES -> "Fessiers"
            ADDUCTORS -> "Adducteurs"
            ABDUCTORS -> "Abducteurs"
            CALVES -> "Mollets"
        }
        else -> when (this) {
            CHEST -> "Chest"
            LATS -> "Lats"
            TRAPS_UPPER -> "Upper Traps"
            TRAPS_MID -> "Mid Back"
            LOWER_BACK -> "Lower Back"
            DELTS_FRONT -> "Front Delts"
            DELTS_SIDE -> "Side Delts"
            DELTS_REAR -> "Rear Delts"
            BICEPS -> "Biceps"
            TRICEPS -> "Triceps"
            FOREARMS -> "Forearms"
            ABS -> "Abs"
            OBLIQUES -> "Obliques"
            QUADS -> "Quads"
            HAMSTRINGS -> "Hamstrings"
            GLUTES -> "Glutes"
            ADDUCTORS -> "Adductors"
            ABDUCTORS -> "Abductors"
            CALVES -> "Calves"
        }
    }
}

data class ExerciseMuscleProfile(
    val primary: List<AnatomicalMuscle>,
    val secondary: List<AnatomicalMuscle> = emptyList()
)

object ExerciseMuscleDatabase {
    private val M = AnatomicalMuscle::class
    val byExerciseId: Map<String, ExerciseMuscleProfile> = mapOf(
        // CHEST (15)
        "bench_press" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.TRICEPS)),
        "incline_bench" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST, AnatomicalMuscle.DELTS_FRONT), listOf(AnatomicalMuscle.TRICEPS)),
        "decline_bench" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.DELTS_FRONT)),
        "db_bench_press" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.TRICEPS)),
        "incline_db_press" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST, AnatomicalMuscle.DELTS_FRONT), listOf(AnatomicalMuscle.TRICEPS)),
        "chest_press" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.DELTS_FRONT)),
        "incline_chest_mach" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST, AnatomicalMuscle.DELTS_FRONT), listOf(AnatomicalMuscle.TRICEPS)),
        "pec_deck" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.DELTS_FRONT)),
        "cable_crossover" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.ABS)),
        "low_cable_fly" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST, AnatomicalMuscle.DELTS_FRONT), listOf(AnatomicalMuscle.BICEPS)),
        "db_fly" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.DELTS_FRONT)),
        "pushups" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.ABS)),
        "chest_dips" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST, AnatomicalMuscle.TRICEPS), listOf(AnatomicalMuscle.DELTS_FRONT)),
        "smith_bench" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.TRICEPS)),
        "db_pullover" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST, AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.ABS)),

        // BACK (17)
        "lat_pulldown" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.BICEPS, AnatomicalMuscle.TRAPS_MID, AnatomicalMuscle.FOREARMS)),
        "close_grip_pulldown" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.BICEPS, AnatomicalMuscle.TRAPS_MID, AnatomicalMuscle.FOREARMS)),
        "seated_row" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS, AnatomicalMuscle.TRAPS_MID), listOf(AnatomicalMuscle.BICEPS, AnatomicalMuscle.DELTS_REAR, AnatomicalMuscle.FOREARMS, AnatomicalMuscle.LOWER_BACK)),
        "db_one_arm_row" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS, AnatomicalMuscle.TRAPS_MID), listOf(AnatomicalMuscle.BICEPS, AnatomicalMuscle.DELTS_REAR, AnatomicalMuscle.FOREARMS)),
        "incline_db_row" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRAPS_MID, AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.DELTS_REAR, AnatomicalMuscle.BICEPS)),
        "barbell_row" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS, AnatomicalMuscle.TRAPS_MID), listOf(AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.BICEPS, AnatomicalMuscle.DELTS_REAR, AnatomicalMuscle.FOREARMS)),
        "t_bar_row" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRAPS_MID, AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.BICEPS, AnatomicalMuscle.DELTS_REAR)),
        "machine_row" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS, AnatomicalMuscle.TRAPS_MID), listOf(AnatomicalMuscle.BICEPS, AnatomicalMuscle.DELTS_REAR)),
        "pullups" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.BICEPS, AnatomicalMuscle.TRAPS_MID, AnatomicalMuscle.FOREARMS, AnatomicalMuscle.ABS)),
        "chinups" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS, AnatomicalMuscle.BICEPS), listOf(AnatomicalMuscle.TRAPS_MID, AnatomicalMuscle.FOREARMS, AnatomicalMuscle.ABS)),
        "assisted_pullup" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.BICEPS, AnatomicalMuscle.TRAPS_MID)),
        "straight_arm_pulldown" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.ABS, AnatomicalMuscle.DELTS_REAR)),
        "face_pull" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_REAR, AnatomicalMuscle.TRAPS_MID), listOf(AnatomicalMuscle.TRAPS_UPPER, AnatomicalMuscle.BICEPS)),
        "deadlift" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.GLUTES, AnatomicalMuscle.HAMSTRINGS), listOf(AnatomicalMuscle.LATS, AnatomicalMuscle.TRAPS_UPPER, AnatomicalMuscle.QUADS, AnatomicalMuscle.FOREARMS)),
        "rack_pull" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.TRAPS_UPPER), listOf(AnatomicalMuscle.GLUTES, AnatomicalMuscle.HAMSTRINGS, AnatomicalMuscle.LATS, AnatomicalMuscle.FOREARMS)),
        "shrugs_db" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRAPS_UPPER), listOf(AnatomicalMuscle.FOREARMS)),
        "dead_hang" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.FOREARMS, AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.TRAPS_UPPER, AnatomicalMuscle.ABS)),

        // SHOULDERS (14)
        "ohp_barbell" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.DELTS_SIDE), listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.TRAPS_UPPER, AnatomicalMuscle.ABS)),
        "ohp_db" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.DELTS_SIDE), listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.TRAPS_UPPER)),
        "shoulder_press_mach" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.DELTS_SIDE), listOf(AnatomicalMuscle.TRICEPS)),
        "arnold_press" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.DELTS_SIDE), listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.TRAPS_UPPER)),
        "lateral_raise" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_SIDE), listOf(AnatomicalMuscle.TRAPS_UPPER, AnatomicalMuscle.DELTS_FRONT)),
        "cable_lateral_raise" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_SIDE), listOf(AnatomicalMuscle.TRAPS_UPPER)),
        "machine_lateral_raise" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_SIDE), listOf(AnatomicalMuscle.TRAPS_UPPER)),
        "front_raise" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_FRONT), listOf(AnatomicalMuscle.DELTS_SIDE, AnatomicalMuscle.CHEST)),
        "rear_delt_fly" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_REAR), listOf(AnatomicalMuscle.TRAPS_MID)),
        "bent_over_rear_delt" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_REAR), listOf(AnatomicalMuscle.TRAPS_MID, AnatomicalMuscle.LOWER_BACK)),
        "upright_row" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_SIDE, AnatomicalMuscle.TRAPS_UPPER), listOf(AnatomicalMuscle.BICEPS, AnatomicalMuscle.DELTS_FRONT)),
        "landmine_press" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.ABS, AnatomicalMuscle.OBLIQUES)),
        "lu_raise" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_SIDE, AnatomicalMuscle.TRAPS_UPPER), listOf(AnatomicalMuscle.DELTS_FRONT)),
        "barbell_shrug" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRAPS_UPPER), listOf(AnatomicalMuscle.FOREARMS)),

        // ARMS (17)
        "barbell_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.BICEPS), listOf(AnatomicalMuscle.FOREARMS)),
        "ez_bar_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.BICEPS), listOf(AnatomicalMuscle.FOREARMS)),
        "db_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.BICEPS), listOf(AnatomicalMuscle.FOREARMS)),
        "incline_db_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.BICEPS), listOf(AnatomicalMuscle.FOREARMS)),
        "hammer_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.BICEPS, AnatomicalMuscle.FOREARMS)),
        "preacher_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.BICEPS), listOf(AnatomicalMuscle.FOREARMS)),
        "cable_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.BICEPS), listOf(AnatomicalMuscle.FOREARMS)),
        "concentration_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.BICEPS), listOf(AnatomicalMuscle.FOREARMS)),
        "triceps_pushdown" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRICEPS), listOf(AnatomicalMuscle.FOREARMS)),
        "rope_pushdown" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRICEPS), listOf(AnatomicalMuscle.FOREARMS)),
        "overhead_triceps" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRICEPS), listOf(AnatomicalMuscle.ABS)),
        "skullcrusher" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRICEPS), listOf(AnatomicalMuscle.FOREARMS)),
        "close_grip_bench" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.DELTS_FRONT)),
        "dips" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRICEPS), listOf(AnatomicalMuscle.CHEST, AnatomicalMuscle.DELTS_FRONT)),
        "dip_machine" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRICEPS), listOf(AnatomicalMuscle.CHEST, AnatomicalMuscle.DELTS_FRONT)),
        "db_kickback" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.TRICEPS), listOf(AnatomicalMuscle.DELTS_REAR)),
        "wrist_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.FOREARMS)),

        // LEGS (18)
        "barbell_squat" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.GLUTES), listOf(AnatomicalMuscle.HAMSTRINGS, AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.ABS, AnatomicalMuscle.ADDUCTORS)),
        "front_squat" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS), listOf(AnatomicalMuscle.GLUTES, AnatomicalMuscle.ABS, AnatomicalMuscle.TRAPS_UPPER)),
        "goblet_squat" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.GLUTES), listOf(AnatomicalMuscle.ABS, AnatomicalMuscle.ADDUCTORS)),
        "hack_squat" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS), listOf(AnatomicalMuscle.GLUTES, AnatomicalMuscle.CALVES)),
        "leg_press" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.GLUTES), listOf(AnatomicalMuscle.HAMSTRINGS, AnatomicalMuscle.CALVES)),
        "rdl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.HAMSTRINGS, AnatomicalMuscle.GLUTES), listOf(AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.FOREARMS, AnatomicalMuscle.LATS)),
        "db_rdl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.HAMSTRINGS, AnatomicalMuscle.GLUTES), listOf(AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.FOREARMS)),
        "leg_extension" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS)),
        "leg_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.HAMSTRINGS), listOf(AnatomicalMuscle.CALVES)),
        "lying_leg_curl" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.HAMSTRINGS), listOf(AnatomicalMuscle.CALVES, AnatomicalMuscle.GLUTES)),
        "bulgarian_squat" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.GLUTES), listOf(AnatomicalMuscle.HAMSTRINGS, AnatomicalMuscle.ADDUCTORS, AnatomicalMuscle.ABS)),
        "walking_lunge" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.GLUTES), listOf(AnatomicalMuscle.HAMSTRINGS, AnatomicalMuscle.CALVES, AnatomicalMuscle.ABS)),
        "hip_thrust" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.GLUTES), listOf(AnatomicalMuscle.HAMSTRINGS, AnatomicalMuscle.QUADS, AnatomicalMuscle.ABS)),
        "hip_abduction" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABDUCTORS, AnatomicalMuscle.GLUTES)),
        "hip_adduction" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ADDUCTORS)),
        "calf_raise" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CALVES)),
        "seated_calf_raise" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.CALVES)),
        "wall_sit" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS), listOf(AnatomicalMuscle.GLUTES, AnatomicalMuscle.CALVES)),

        // CORE (12)
        "plank" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABS), listOf(AnatomicalMuscle.OBLIQUES, AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.DELTS_FRONT)),
        "side_plank" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.OBLIQUES), listOf(AnatomicalMuscle.ABS, AnatomicalMuscle.DELTS_SIDE, AnatomicalMuscle.ABDUCTORS)),
        "ab_crunch" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABS), listOf(AnatomicalMuscle.OBLIQUES)),
        "cable_crunch" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABS), listOf(AnatomicalMuscle.OBLIQUES)),
        "hanging_leg_raise" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABS), listOf(AnatomicalMuscle.OBLIQUES, AnatomicalMuscle.FOREARMS, AnatomicalMuscle.QUADS)),
        "captains_chair" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABS), listOf(AnatomicalMuscle.OBLIQUES, AnatomicalMuscle.QUADS)),
        "ab_wheel" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABS), listOf(AnatomicalMuscle.LATS, AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.LOWER_BACK)),
        "russian_twist" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.OBLIQUES, AnatomicalMuscle.ABS)),
        "pallof_press" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.OBLIQUES, AnatomicalMuscle.ABS), listOf(AnatomicalMuscle.DELTS_FRONT)),
        "back_extension" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.GLUTES), listOf(AnatomicalMuscle.HAMSTRINGS)),
        "hollow_hold" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABS), listOf(AnatomicalMuscle.OBLIQUES, AnatomicalMuscle.QUADS)),
        "dead_bug" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABS), listOf(AnatomicalMuscle.OBLIQUES)),

        // FULL BODY (9)
        "burpee" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.CHEST, AnatomicalMuscle.ABS), listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.TRICEPS, AnatomicalMuscle.GLUTES, AnatomicalMuscle.CALVES)),
        "kb_swing" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.GLUTES, AnatomicalMuscle.HAMSTRINGS), listOf(AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.ABS, AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.FOREARMS)),
        "db_thruster" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.DELTS_FRONT), listOf(AnatomicalMuscle.GLUTES, AnatomicalMuscle.TRICEPS, AnatomicalMuscle.ABS)),
        "medball_slam" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABS, AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.TRICEPS, AnatomicalMuscle.QUADS)),
        "farmers_walk" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.FOREARMS, AnatomicalMuscle.TRAPS_UPPER), listOf(AnatomicalMuscle.ABS, AnatomicalMuscle.OBLIQUES, AnatomicalMuscle.QUADS, AnatomicalMuscle.CALVES)),
        "battle_ropes" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.DELTS_SIDE), listOf(AnatomicalMuscle.ABS, AnatomicalMuscle.FOREARMS, AnatomicalMuscle.LATS, AnatomicalMuscle.QUADS)),
        "sled_push" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.GLUTES, AnatomicalMuscle.CALVES), listOf(AnatomicalMuscle.ABS, AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.TRICEPS)),
        "box_jump" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.GLUTES, AnatomicalMuscle.CALVES), listOf(AnatomicalMuscle.HAMSTRINGS, AnatomicalMuscle.ABS)),
        "clean_and_press" to ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.GLUTES, AnatomicalMuscle.DELTS_FRONT), listOf(AnatomicalMuscle.TRAPS_UPPER, AnatomicalMuscle.TRICEPS, AnatomicalMuscle.LOWER_BACK, AnatomicalMuscle.HAMSTRINGS))
    )

    fun profile(exerciseId: String, fallbackGroup: String = ""): ExerciseMuscleProfile {
        byExerciseId[exerciseId]?.let { return it }
        val g = fallbackGroup.lowercase()
        return when {
            g.contains("chest") || g.contains("груд") || g.contains("klat") || g.contains("brust") ->
                ExerciseMuscleProfile(listOf(AnatomicalMuscle.CHEST), listOf(AnatomicalMuscle.TRICEPS, AnatomicalMuscle.DELTS_FRONT))
            g.contains("back") || g.contains("спин") || g.contains("plec") || g.contains("rück") ->
                ExerciseMuscleProfile(listOf(AnatomicalMuscle.LATS, AnatomicalMuscle.TRAPS_MID), listOf(AnatomicalMuscle.BICEPS))
            g.contains("shldr") || g.contains("shoulder") || g.contains("плеч") || g.contains("bark") ->
                ExerciseMuscleProfile(listOf(AnatomicalMuscle.DELTS_FRONT, AnatomicalMuscle.DELTS_SIDE), listOf(AnatomicalMuscle.TRICEPS))
            g.contains("arm") || g.contains("рук") || g.contains("ram") ->
                ExerciseMuscleProfile(listOf(AnatomicalMuscle.BICEPS, AnatomicalMuscle.TRICEPS), listOf(AnatomicalMuscle.FOREARMS))
            g.contains("leg") || g.contains("ног") || g.contains("bein") ->
                ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.GLUTES), listOf(AnatomicalMuscle.HAMSTRINGS))
            g.contains("core") || g.contains("кор") || g.contains("пресс") || g.contains("brz") ->
                ExerciseMuscleProfile(listOf(AnatomicalMuscle.ABS, AnatomicalMuscle.OBLIQUES), listOf(AnatomicalMuscle.LOWER_BACK))
            else ->
                ExerciseMuscleProfile(listOf(AnatomicalMuscle.QUADS, AnatomicalMuscle.CHEST, AnatomicalMuscle.LATS), listOf(AnatomicalMuscle.ABS, AnatomicalMuscle.DELTS_FRONT))
        }
    }
}
