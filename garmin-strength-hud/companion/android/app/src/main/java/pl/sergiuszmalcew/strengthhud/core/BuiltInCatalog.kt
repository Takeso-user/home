package pl.sergiuszmalcew.strengthhud.core

/**
 * 102 curated gym & bodyweight exercises across 7 muscle groups with EN / RU / PL localization
 * (1-to-1 parity with iOS BuiltInCatalog.swift).
 */
object BuiltInCatalog {

    val exercises: List<CatalogExercise> = listOf(
        // CHEST (15)
        CatalogExercise("bench_press", "Barbell Bench Press", "Жим штанги лёжа", "Wyciskanie sztangi leżąc", MuscleGroup.CHEST, 60.0),
        CatalogExercise("incline_bench", "Incline Barbell Press", "Жим штанги накл.", "Wyciskanie sztangi skos", MuscleGroup.CHEST, 50.0),
        CatalogExercise("decline_bench", "Decline Bench Press", "Жим вниз головой", "Wyciskanie głową w dół", MuscleGroup.CHEST, 55.0),
        CatalogExercise("db_bench_press", "Dumbbell Bench Press", "Жим гантелей лёжа", "Wyciskanie hantli leżąc", MuscleGroup.CHEST, 22.0),
        CatalogExercise("incline_db_press", "Incline DB Press", "Жим гант. накл.", "Wyciskanie hantli skos", MuscleGroup.CHEST, 20.0),
        CatalogExercise("chest_press", "Chest Press Mach.", "Жим в тренажёре", "Wyciskanie na maszynie", MuscleGroup.CHEST, 45.0),
        CatalogExercise("incline_chest_mach", "Incline Chest Mach.", "Накл. жим тренажёр", "Maszyna skos góra", MuscleGroup.CHEST, 40.0),
        CatalogExercise("pec_deck", "Pec Deck Fly", "Бабочка (грудь)", "Rozpiętki na maszynie", MuscleGroup.CHEST, 35.0),
        CatalogExercise("cable_crossover", "Cable Crossover", "Сведения в кроссовере", "Rozpiętki w bramie", MuscleGroup.CHEST, 15.0),
        CatalogExercise("low_cable_fly", "Low-to-High Cable Fly", "Сведения снизу вверх", "Rozpiętki z dołu", MuscleGroup.CHEST, 10.0),
        CatalogExercise("db_fly", "Dumbbell Fly", "Разводка гантелей", "Rozpiętki z hantlami", MuscleGroup.CHEST, 12.0),
        CatalogExercise("pushups", "Push-Ups", "Отжимания", "Pompki", MuscleGroup.CHEST, bodyweight = true),
        CatalogExercise("chest_dips", "Chest Dips", "Брусья (грудь)", "Pompki na poręczach", MuscleGroup.CHEST, bodyweight = true),
        CatalogExercise("smith_bench", "Smith Bench Press", "Жим в Смите", "Wyciskanie na Smithie", MuscleGroup.CHEST, 50.0),
        CatalogExercise("db_pullover", "Dumbbell Pullover", "Пуловер с гантелью", "Przenoszenie hantla", MuscleGroup.CHEST, 18.0),

        // BACK (17)
        CatalogExercise("lat_pulldown", "Lat Pulldown", "Тяга верх. блока", "Ściąganie drążka", MuscleGroup.BACK, 50.0),
        CatalogExercise("close_grip_pulldown", "Close-Grip Pulldown", "Тяга блока узко", "Ściąganie wąsko", MuscleGroup.BACK, 45.0),
        CatalogExercise("seated_row", "Seated Cable Row", "Тяга нижн. блока", "Wiosłowanie wyciągiem", MuscleGroup.BACK, 45.0),
        CatalogExercise("db_one_arm_row", "1-Arm DB Row", "Тяга гант. 1 р.", "Wiosłowanie 1 ręką", MuscleGroup.BACK, 20.0, unilateral = true),
        CatalogExercise("incline_db_row", "Chest-Supported DB Row", "Тяга гант. накл.", "Wiosłowanie na ławce", MuscleGroup.BACK, 18.0),
        CatalogExercise("barbell_row", "Barbell Row", "Тяга штанги в накл.", "Wiosłowanie sztangą", MuscleGroup.BACK, 50.0),
        CatalogExercise("t_bar_row", "T-Bar Row", "Тяга Т-грифа", "Wiosłowanie półsztangą", MuscleGroup.BACK, 40.0),
        CatalogExercise("machine_row", "Hammer Row Mach.", "Тяга в Хаммере", "Wiosłowanie maszyną", MuscleGroup.BACK, 45.0),
        CatalogExercise("pullups", "Pull-Ups", "Подтягивания", "Podciąganie nachwytem", MuscleGroup.BACK, bodyweight = true),
        CatalogExercise("chinups", "Chin-Ups", "Подтягивания обрат.", "Podciąganie podchwytem", MuscleGroup.BACK, bodyweight = true),
        CatalogExercise("assisted_pullup", "Assisted Pull-Up", "Гравитрон (спина)", "Podciąganie z asystą", MuscleGroup.BACK, 25.0),
        CatalogExercise("straight_arm_pulldown", "Straight-Arm Pulldown", "Пуловер в блоке", "Ściąganie prostymi rękoma", MuscleGroup.BACK, 25.0),
        CatalogExercise("face_pull", "Face Pull", "Тяга к лицу", "Face Pull", MuscleGroup.BACK, 20.0),
        CatalogExercise("deadlift", "Conventional Deadlift", "Становая тяга", "Martwy ciąg", MuscleGroup.BACK, 80.0),
        CatalogExercise("rack_pull", "Rack Pull", "Тяга с плинтов", "Rack Pull", MuscleGroup.BACK, 90.0),
        CatalogExercise("shrugs_db", "Dumbbell Shrugs", "Шраги с гантелями", "Szrugsy z hantlami", MuscleGroup.BACK, 24.0),
        CatalogExercise("dead_hang", "Dead Hang", "Вис на турнике", "Zwis na drążku", MuscleGroup.BACK, bodyweight = true, timed = true, targetSec = 45),

        // SHOULDERS (14)
        CatalogExercise("ohp_barbell", "Overhead Barbell Press", "Армейский жим", "Wyciskanie żołnierskie", MuscleGroup.SHOULDERS, 40.0),
        CatalogExercise("ohp_db", "DB Shoulder Press", "Жим гант. сидя", "Wyciskanie hantli siedząc", MuscleGroup.SHOULDERS, 16.0),
        CatalogExercise("shoulder_press_mach", "Shoulder Press Mach.", "Жим на плечи трен.", "Wyciskanie na barki", MuscleGroup.SHOULDERS, 35.0),
        CatalogExercise("arnold_press", "Arnold Press", "Жим Арнольда", "Wyciskanie Arnolda", MuscleGroup.SHOULDERS, 14.0),
        CatalogExercise("lateral_raise", "DB Lateral Raise", "Махи в стороны", "Wznosy bokiem", MuscleGroup.SHOULDERS, 8.0),
        CatalogExercise("cable_lateral_raise", "Cable Lateral Raise", "Махи в блоке 1 р.", "Wznosy wyciągiem", MuscleGroup.SHOULDERS, 7.5, unilateral = true),
        CatalogExercise("machine_lateral_raise", "Lateral Raise Mach.", "Махи в тренажёре", "Wznosy na maszynie", MuscleGroup.SHOULDERS, 25.0),
        CatalogExercise("front_raise", "Front Raise", "Подъём перед собой", "Wznosy przodem", MuscleGroup.SHOULDERS, 8.0),
        CatalogExercise("rear_delt_fly", "Rear Delt Machine", "Обратная бабочка", "Odwrotny butterfly", MuscleGroup.SHOULDERS, 25.0),
        CatalogExercise("bent_over_rear_delt", "Bent-Over Rear Delt", "Махи в наклоне", "Wznosy w opadzie", MuscleGroup.SHOULDERS, 8.0),
        CatalogExercise("upright_row", "Upright Row", "Тяга к подбородку", "Podciąganie sztangi", MuscleGroup.SHOULDERS, 30.0),
        CatalogExercise("landmine_press", "Landmine Press", "Жим Лэндмайн 1 р.", "Wyciskanie Landmine", MuscleGroup.SHOULDERS, 20.0, unilateral = true),
        CatalogExercise("lu_raise", "Lu Raise", "Махи Лю", "Wznosy Lu", MuscleGroup.SHOULDERS, 6.0),
        CatalogExercise("barbell_shrug", "Barbell Shrugs", "Шраги со штангой", "Szrugsy ze sztangą", MuscleGroup.SHOULDERS, 60.0),

        // ARMS (17)
        CatalogExercise("barbell_curl", "Barbell Curl", "Штанга на бицепс", "Uginanie ze sztangą", MuscleGroup.ARMS, 25.0),
        CatalogExercise("ez_bar_curl", "EZ-Bar Curl", "EZ-гриф на бицепс", "Uginanie łamaną", MuscleGroup.ARMS, 25.0),
        CatalogExercise("db_curl", "Dumbbell Curl", "Гантели на бицепс", "Uginanie z hantlami", MuscleGroup.ARMS, 12.0),
        CatalogExercise("incline_db_curl", "Incline DB Curl", "Бицепс на накл. скамье", "Uginanie na skosie", MuscleGroup.ARMS, 10.0),
        CatalogExercise("hammer_curl", "Hammer Curl", "Молотки", "Uginanie młotkowe", MuscleGroup.ARMS, 12.0),
        CatalogExercise("preacher_curl", "Preacher Curl", "Скамья Скотта", "Modlitewnik", MuscleGroup.ARMS, 25.0),
        CatalogExercise("cable_curl", "Cable Biceps Curl", "Бицепс в блоке", "Uginanie na wyciągu", MuscleGroup.ARMS, 20.0),
        CatalogExercise("concentration_curl", "Concentration Curl", "Концентрир. бицепс", "Uginanie w podporze", MuscleGroup.ARMS, 10.0, unilateral = true),
        CatalogExercise("triceps_pushdown", "Triceps Pushdown", "Трицепс в блоке", "Prostowanie na wyciągu", MuscleGroup.ARMS, 25.0),
        CatalogExercise("rope_pushdown", "Rope Triceps Pushdown", "Трицепс с канатом", "Prostowanie ze sznurem", MuscleGroup.ARMS, 20.0),
        CatalogExercise("overhead_triceps", "OH Rope Extension", "Трицепс из-за головы", "Wyprost zza głowy", MuscleGroup.ARMS, 20.0),
        CatalogExercise("skullcrusher", "Skullcrusher", "Французский жим", "Wyciskanie francuskie", MuscleGroup.ARMS, 25.0),
        CatalogExercise("close_grip_bench", "Close-Grip Bench", "Жим узким хватом", "Wyciskanie wąsko", MuscleGroup.ARMS, 50.0),
        CatalogExercise("dips", "Triceps Dips", "Брусья (трицепс)", "Dipy na triceps", MuscleGroup.ARMS, bodyweight = true),
        CatalogExercise("dip_machine", "Seated Dip Machine", "Тренажёр брусья", "Maszyna na triceps", MuscleGroup.ARMS, 45.0),
        CatalogExercise("db_kickback", "Triceps Kickback", "Разгиб. в наклоне", "Wyrzut hantla w tył", MuscleGroup.ARMS, 8.0, unilateral = true),
        CatalogExercise("wrist_curl", "Forearm Wrist Curl", "Сгибание запястий", "Uginanie nadgarstków", MuscleGroup.ARMS, 15.0),

        // LEGS (18)
        CatalogExercise("barbell_squat", "Barbell Back Squat", "Приседания со штангой", "Przysiad ze sztangą", MuscleGroup.LEGS, 70.0),
        CatalogExercise("front_squat", "Front Squat", "Фронтальный присед", "Przysiad przedni", MuscleGroup.LEGS, 50.0),
        CatalogExercise("goblet_squat", "Goblet Squat", "Гоблет присед", "Przysiad Goblet", MuscleGroup.LEGS, 20.0),
        CatalogExercise("hack_squat", "Hack Squat", "Гакк-присед", "Hack przysiad", MuscleGroup.LEGS, 60.0),
        CatalogExercise("leg_press", "Leg Press", "Жим ногами", "Suwnica (wypychanie)", MuscleGroup.LEGS, 100.0),
        CatalogExercise("rdl", "Romanian Deadlift", "Румынская тяга", "Rumuński martwy ciąg", MuscleGroup.LEGS, 60.0),
        CatalogExercise("db_rdl", "Dumbbell RDL", "Румынская с гант.", "RDL z hantlami", MuscleGroup.LEGS, 20.0),
        CatalogExercise("leg_extension", "Leg Extension", "Разгибание ног", "Wyprost nóg maszyną", MuscleGroup.LEGS, 40.0),
        CatalogExercise("leg_curl", "Seated Leg Curl", "Сгибание ног сидя", "Uginanie nóg siedząc", MuscleGroup.LEGS, 35.0),
        CatalogExercise("lying_leg_curl", "Lying Leg Curl", "Сгибание ног лёжа", "Uginanie nóg leżąc", MuscleGroup.LEGS, 30.0),
        CatalogExercise("bulgarian_squat", "Bulgarian Split Squat", "Болгарские выпады", "Przysiad bułgarski", MuscleGroup.LEGS, 14.0, unilateral = true),
        CatalogExercise("walking_lunge", "Walking Lunges", "Выпады в ходьбе", "Wykroki chodzone", MuscleGroup.LEGS, 14.0),
        CatalogExercise("hip_thrust", "Barbell Hip Thrust", "Ягодичный мост", "Hip Thrust sztangą", MuscleGroup.LEGS, 70.0),
        CatalogExercise("hip_abduction", "Hip Abduction Mach.", "Разведение ног", "Odwodzenie nóg", MuscleGroup.LEGS, 40.0),
        CatalogExercise("hip_adduction", "Hip Adduction Mach.", "Сведение ног", "Przywodzenie nóg", MuscleGroup.LEGS, 40.0),
        CatalogExercise("calf_raise", "Standing Calf Raise", "Икры стоя", "Wspięcia na palce", MuscleGroup.LEGS, 40.0),
        CatalogExercise("seated_calf_raise", "Seated Calf Raise", "Икры сидя", "Wspięcia siedząc", MuscleGroup.LEGS, 30.0),
        CatalogExercise("wall_sit", "Wall Sit", "Стульчик у стены", "Krzesełko przy ścianie", MuscleGroup.LEGS, bodyweight = true, timed = true, targetSec = 60),

        // CORE (12)
        CatalogExercise("plank", "Plank Hold", "Планка", "Deska (Plank)", MuscleGroup.CORE, bodyweight = true, timed = true, targetSec = 60),
        CatalogExercise("side_plank", "Side Plank", "Боковая планка", "Deska boczna", MuscleGroup.CORE, unilateral = true, bodyweight = true, timed = true, targetSec = 45),
        CatalogExercise("ab_crunch", "Ab Crunch Machine", "Пресс тренажёр", "Maszyna na brzuch", MuscleGroup.CORE, 35.0),
        CatalogExercise("cable_crunch", "Cable Rope Crunch", "Скручивания в блоке", "Allahy na wyciągu", MuscleGroup.CORE, 30.0),
        CatalogExercise("hanging_leg_raise", "Hanging Leg Raise", "Подъём ног в висе", "Unoszenie nóg w zwisie", MuscleGroup.CORE, bodyweight = true),
        CatalogExercise("captains_chair", "Captain's Chair Knee", "Подъём коленей", "Unoszenie kolan", MuscleGroup.CORE, bodyweight = true),
        CatalogExercise("ab_wheel", "Ab Wheel Rollout", "Ролик для пресса", "Kółko na brzuch", MuscleGroup.CORE, bodyweight = true),
        CatalogExercise("russian_twist", "Russian Twist", "Русские скручивания", "Russian Twist", MuscleGroup.CORE, 8.0),
        CatalogExercise("pallof_press", "Pallof Press", "Жим Паллофа", "Pallof Press", MuscleGroup.CORE, 15.0, unilateral = true),
        CatalogExercise("back_extension", "Back Extension", "Гиперэкстензия", "Wyprost tułowia", MuscleGroup.CORE, 10.0),
        CatalogExercise("hollow_hold", "Hollow Body Hold", "Лодочка (статика)", "Hollow Body", MuscleGroup.CORE, bodyweight = true, timed = true, targetSec = 45),
        CatalogExercise("dead_bug", "Dead Bug", "Мёртвый жук", "Martwy robak", MuscleGroup.CORE, bodyweight = true),

        // FULL BODY / FUNCTIONAL (9)
        CatalogExercise("burpee", "Burpees", "Бёрпи", "Burpees", MuscleGroup.FULL_BODY, bodyweight = true),
        CatalogExercise("kb_swing", "Kettlebell Swing", "Махи гирей", "Swing kettlebell", MuscleGroup.FULL_BODY, 16.0),
        CatalogExercise("db_thruster", "Dumbbell Thrusters", "Трастеры с гант.", "Thrusters z hantlami", MuscleGroup.FULL_BODY, 16.0),
        CatalogExercise("medball_slam", "Med Ball Slam", "Броски медбола", "Rzuty piłką lekarską", MuscleGroup.FULL_BODY, 10.0),
        CatalogExercise("farmers_walk", "Farmer's Walk", "Прогулка фермера", "Spacer farmera", MuscleGroup.FULL_BODY, 24.0, timed = true, targetSec = 45),
        CatalogExercise("battle_ropes", "Battle Ropes", "Канаты", "Liny treningowe", MuscleGroup.FULL_BODY, bodyweight = true, timed = true, targetSec = 30),
        CatalogExercise("sled_push", "Sled Push", "Толкание саней", "Pchanie sanek", MuscleGroup.FULL_BODY, 60.0, timed = true, targetSec = 30),
        CatalogExercise("box_jump", "Box Jumps", "Запрыгивания на тумбу", "Skoki na skrzynię", MuscleGroup.FULL_BODY, bodyweight = true),
        CatalogExercise("clean_and_press", "Clean & Press", "Взятие и жим", "Zarzut i wyciskanie", MuscleGroup.FULL_BODY, 40.0)
    )

    fun exerciseById(id: String): CatalogExercise? = exercises.firstOrNull { it.id == id }

    private fun makeEx(
        id: String,
        lang: String,
        sets: Int,
        wu: Int = 0,
        reps: Int = 12,
        weight: Double? = null,
        rest: Int = 90,
        ss: String = ""
    ): PlannedExercise {
        val cat = exerciseById(id)
        return PlannedExercise(
            exerciseId = id,
            name = cat?.localizedName(lang) ?: id,
            group = cat?.group?.localizedName(lang) ?: "Gym",
            sets = sets,
            warmupSets = wu,
            reps = reps,
            weightKg = weight ?: cat?.defaultWeightKg ?: 0.0,
            restSec = rest,
            unilateral = cat?.unilateral ?: false,
            bodyweight = cat?.bodyweight ?: false,
            timed = cat?.timed ?: false,
            targetSec = cat?.targetSec ?: 0,
            supersetId = ss
        )
    }

    fun starterPlans(lang: String = "en"): List<WorkoutPlan> = listOf(
        WorkoutPlan(
            id = "full_body",
            title = when (lang) { "ru" -> "Фулбоди A"; "pl" -> "FBW A"; else -> "Full Body A" },
            warmupSec = 300,
            cooldownSec = 0,
            transitionRestSec = 90,
            exercises = listOf(
                makeEx("leg_press", lang, sets = 3, wu = 1, reps = 12, weight = 100.0),
                makeEx("bench_press", lang, sets = 3, wu = 1, reps = 10, weight = 60.0),
                makeEx("lat_pulldown", lang, sets = 3, reps = 12, weight = 50.0),
                makeEx("ohp_db", lang, sets = 3, reps = 12, weight = 16.0),
                makeEx("plank", lang, sets = 3, reps = 1, weight = 0.0, rest = 60)
            )
        ),
        WorkoutPlan(
            id = "push_day",
            title = when (lang) { "ru" -> "Жим: Грудь/Плечи"; "pl" -> "Push: Klatka/Barki"; else -> "Push: Chest/Shldr" },
            warmupSec = 0,
            cooldownSec = 0,
            transitionRestSec = 90,
            exercises = listOf(
                makeEx("bench_press", lang, sets = 4, wu = 1, reps = 8, weight = 60.0, rest = 120),
                makeEx("incline_db_press", lang, sets = 3, reps = 12, weight = 20.0),
                makeEx("ohp_db", lang, sets = 3, reps = 12, weight = 16.0),
                makeEx("lateral_raise", lang, sets = 3, reps = 15, weight = 8.0, rest = 60, ss = "A"),
                makeEx("triceps_pushdown", lang, sets = 3, reps = 15, weight = 25.0, rest = 75, ss = "A")
            )
        ),
        WorkoutPlan(
            id = "pull_day",
            title = when (lang) { "ru" -> "Тяга: Спина/Биц."; "pl" -> "Pull: Plecy/Biceps"; else -> "Pull: Back/Biceps" },
            warmupSec = 0,
            cooldownSec = 0,
            transitionRestSec = 90,
            exercises = listOf(
                makeEx("lat_pulldown", lang, sets = 4, wu = 1, reps = 12, weight = 50.0),
                makeEx("seated_row", lang, sets = 3, reps = 12, weight = 45.0),
                makeEx("db_one_arm_row", lang, sets = 3, reps = 12, weight = 20.0),
                makeEx("face_pull", lang, sets = 3, reps = 15, weight = 20.0, rest = 60),
                makeEx("barbell_curl", lang, sets = 3, reps = 12, weight = 25.0, rest = 75)
            )
        ),
        WorkoutPlan(
            id = "legs_core",
            title = when (lang) { "ru" -> "Ноги и Кор"; "pl" -> "Nogi i Brzuch"; else -> "Legs & Core" },
            warmupSec = 300,
            cooldownSec = 0,
            transitionRestSec = 90,
            exercises = listOf(
                makeEx("barbell_squat", lang, sets = 4, wu = 1, reps = 8, weight = 70.0, rest = 120),
                makeEx("rdl", lang, sets = 3, reps = 10, weight = 60.0),
                makeEx("leg_extension", lang, sets = 3, reps = 15, weight = 40.0, rest = 60, ss = "A"),
                makeEx("leg_curl", lang, sets = 3, reps = 15, weight = 35.0, rest = 75, ss = "A"),
                makeEx("plank", lang, sets = 3, reps = 1, weight = 0.0, rest = 60)
            )
        )
    )

    fun extraGalleryTemplates(lang: String = "en"): List<WorkoutPlan> = listOf(
        WorkoutPlan(
            id = "stronglifts_5x5_a",
            title = "5x5 Strength A",
            warmupSec = 0,
            cooldownSec = 0,
            transitionRestSec = 120,
            exercises = listOf(
                makeEx("barbell_squat", lang, sets = 5, wu = 2, reps = 5, weight = 60.0, rest = 150),
                makeEx("bench_press", lang, sets = 5, wu = 2, reps = 5, weight = 50.0, rest = 150),
                makeEx("barbell_row", lang, sets = 5, wu = 1, reps = 5, weight = 45.0, rest = 120)
            )
        ),
        WorkoutPlan(
            id = "upper_body",
            title = when (lang) { "ru" -> "Верх тела"; "pl" -> "Góra ciała"; else -> "Upper Body" },
            warmupSec = 0,
            cooldownSec = 0,
            transitionRestSec = 90,
            exercises = listOf(
                makeEx("incline_db_press", lang, sets = 4, wu = 1, reps = 10, weight = 20.0),
                makeEx("lat_pulldown", lang, sets = 4, reps = 10, weight = 50.0),
                makeEx("ohp_db", lang, sets = 3, reps = 12, weight = 16.0),
                makeEx("seated_row", lang, sets = 3, reps = 12, weight = 45.0),
                makeEx("barbell_curl", lang, sets = 3, reps = 12, weight = 25.0, rest = 60),
                makeEx("rope_pushdown", lang, sets = 3, reps = 15, weight = 20.0, rest = 60)
            )
        )
    )
}
