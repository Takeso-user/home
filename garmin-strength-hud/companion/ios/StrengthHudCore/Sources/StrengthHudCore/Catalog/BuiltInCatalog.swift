import Foundation

public enum BuiltInCatalog {

    /// 102 curated gym & bodyweight exercises across 7 muscle groups with EN / RU / PL localization.
    public static let exercises: [CatalogExercise] = [
        // CHEST (15)
        CatalogExercise(id: "bench_press", name: "Barbell Bench Press", nameRu: "Жим штанги лёжа", namePl: "Wyciskanie sztangi leżąc", group: .chest, defaultWeightKg: 60),
        CatalogExercise(id: "incline_bench", name: "Incline Barbell Press", nameRu: "Жим штанги накл.", namePl: "Wyciskanie sztangi skos", group: .chest, defaultWeightKg: 50),
        CatalogExercise(id: "decline_bench", name: "Decline Bench Press", nameRu: "Жим вниз головой", namePl: "Wyciskanie głową w dół", group: .chest, defaultWeightKg: 55),
        CatalogExercise(id: "db_bench_press", name: "Dumbbell Bench Press", nameRu: "Жим гантелей лёжа", namePl: "Wyciskanie hantli leżąc", group: .chest, defaultWeightKg: 22),
        CatalogExercise(id: "incline_db_press", name: "Incline DB Press", nameRu: "Жим гант. накл.", namePl: "Wyciskanie hantli skos", group: .chest, defaultWeightKg: 20),
        CatalogExercise(id: "chest_press", name: "Chest Press Mach.", nameRu: "Жим в тренажёре", namePl: "Wyciskanie na maszynie", group: .chest, defaultWeightKg: 45),
        CatalogExercise(id: "incline_chest_mach", name: "Incline Chest Mach.", nameRu: "Накл. жим тренажёр", namePl: "Maszyna skos góra", group: .chest, defaultWeightKg: 40),
        CatalogExercise(id: "pec_deck", name: "Pec Deck Fly", nameRu: "Бабочка (грудь)", namePl: "Rozpiętki na maszynie", group: .chest, defaultWeightKg: 35),
        CatalogExercise(id: "cable_crossover", name: "Cable Crossover", nameRu: "Сведения в кроссовере", namePl: "Rozpiętki w bramie", group: .chest, defaultWeightKg: 15),
        CatalogExercise(id: "low_cable_fly", name: "Low-to-High Cable Fly", nameRu: "Сведения снизу вверх", namePl: "Rozpiętki z dołu", group: .chest, defaultWeightKg: 10),
        CatalogExercise(id: "db_fly", name: "Dumbbell Fly", nameRu: "Разводка гантелей", namePl: "Rozpiętki z hantlami", group: .chest, defaultWeightKg: 12),
        CatalogExercise(id: "pushups", name: "Push-Ups", nameRu: "Отжимания", namePl: "Pompki", group: .chest, bodyweight: true),
        CatalogExercise(id: "chest_dips", name: "Chest Dips", nameRu: "Брусья (грудь)", namePl: "Pompki na poręczach", group: .chest, bodyweight: true),
        CatalogExercise(id: "smith_bench", name: "Smith Bench Press", nameRu: "Жим в Смите", namePl: "Wyciskanie na Smithie", group: .chest, defaultWeightKg: 50),
        CatalogExercise(id: "db_pullover", name: "Dumbbell Pullover", nameRu: "Пуловер с гантелью", namePl: "Przenoszenie hantla", group: .chest, defaultWeightKg: 18),

        // BACK (17)
        CatalogExercise(id: "lat_pulldown", name: "Lat Pulldown", nameRu: "Тяга верх. блока", namePl: "Ściąganie drążka", group: .back, defaultWeightKg: 50),
        CatalogExercise(id: "close_grip_pulldown", name: "Close-Grip Pulldown", nameRu: "Тяга блока узко", namePl: "Ściąganie wąsko", group: .back, defaultWeightKg: 45),
        CatalogExercise(id: "seated_row", name: "Seated Cable Row", nameRu: "Тяга нижн. блока", namePl: "Wiosłowanie wyciągiem", group: .back, defaultWeightKg: 45),
        CatalogExercise(id: "db_one_arm_row", name: "1-Arm DB Row", nameRu: "Тяга гант. 1 р.", namePl: "Wiosłowanie 1 ręką", group: .back, defaultWeightKg: 20, unilateral: true),
        CatalogExercise(id: "incline_db_row", name: "Chest-Supported DB Row", nameRu: "Тяга гант. накл.", namePl: "Wiosłowanie na ławce", group: .back, defaultWeightKg: 18),
        CatalogExercise(id: "barbell_row", name: "Barbell Row", nameRu: "Тяга штанги в накл.", namePl: "Wiosłowanie sztangą", group: .back, defaultWeightKg: 50),
        CatalogExercise(id: "t_bar_row", name: "T-Bar Row", nameRu: "Тяга Т-грифа", namePl: "Wiosłowanie półsztangą", group: .back, defaultWeightKg: 40),
        CatalogExercise(id: "machine_row", name: "Hammer Row Mach.", nameRu: "Тяга в Хаммере", namePl: "Wiosłowanie maszyną", group: .back, defaultWeightKg: 45),
        CatalogExercise(id: "pullups", name: "Pull-Ups", nameRu: "Подтягивания", namePl: "Podciąganie nachwytem", group: .back, bodyweight: true),
        CatalogExercise(id: "chinups", name: "Chin-Ups", nameRu: "Подтягивания обрат.", namePl: "Podciąganie podchwytem", group: .back, bodyweight: true),
        CatalogExercise(id: "assisted_pullup", name: "Assisted Pull-Up", nameRu: "Гравитрон (спина)", namePl: "Podciąganie z asystą", group: .back, defaultWeightKg: 25),
        CatalogExercise(id: "straight_arm_pulldown", name: "Straight-Arm Pulldown", nameRu: "Пуловер в блоке", namePl: "Ściąganie prostymi rękoma", group: .back, defaultWeightKg: 25),
        CatalogExercise(id: "face_pull", name: "Face Pull", nameRu: "Тяга к лицу", namePl: "Face Pull", group: .back, defaultWeightKg: 20),
        CatalogExercise(id: "deadlift", name: "Conventional Deadlift", nameRu: "Становая тяга", namePl: "Martwy ciąg", group: .back, defaultWeightKg: 80),
        CatalogExercise(id: "rack_pull", name: "Rack Pull", nameRu: "Тяга с плинтов", namePl: "Rack Pull", group: .back, defaultWeightKg: 90),
        CatalogExercise(id: "shrugs_db", name: "Dumbbell Shrugs", nameRu: "Шраги с гантелями", namePl: "Szrugsy z hantlami", group: .back, defaultWeightKg: 24),
        CatalogExercise(id: "dead_hang", name: "Dead Hang", nameRu: "Вис на турнике", namePl: "Zwis na drążku", group: .back, bodyweight: true, timed: true, targetSec: 45),

        // SHOULDERS (14)
        CatalogExercise(id: "ohp_barbell", name: "Overhead Barbell Press", nameRu: "Армейский жим", namePl: "Wyciskanie żołnierskie", group: .shoulders, defaultWeightKg: 40),
        CatalogExercise(id: "ohp_db", name: "DB Shoulder Press", nameRu: "Жим гант. сидя", namePl: "Wyciskanie hantli siedząc", group: .shoulders, defaultWeightKg: 16),
        CatalogExercise(id: "shoulder_press_mach", name: "Shoulder Press Mach.", nameRu: "Жим на плечи трен.", namePl: "Wyciskanie na barki", group: .shoulders, defaultWeightKg: 35),
        CatalogExercise(id: "arnold_press", name: "Arnold Press", nameRu: "Жим Арнольда", namePl: "Wyciskanie Arnolda", group: .shoulders, defaultWeightKg: 14),
        CatalogExercise(id: "lateral_raise", name: "DB Lateral Raise", nameRu: "Махи в стороны", namePl: "Wznosy bokiem", group: .shoulders, defaultWeightKg: 8),
        CatalogExercise(id: "cable_lateral_raise", name: "Cable Lateral Raise", nameRu: "Махи в блоке 1 р.", namePl: "Wznosy wyciągiem", group: .shoulders, defaultWeightKg: 7.5, unilateral: true),
        CatalogExercise(id: "machine_lateral_raise", name: "Lateral Raise Mach.", nameRu: "Махи в тренажёре", namePl: "Wznosy na maszynie", group: .shoulders, defaultWeightKg: 25),
        CatalogExercise(id: "front_raise", name: "Front Raise", nameRu: "Подъём перед собой", namePl: "Wznosy przodem", group: .shoulders, defaultWeightKg: 8),
        CatalogExercise(id: "rear_delt_fly", name: "Rear Delt Machine", nameRu: "Обратная бабочка", namePl: "Odwrotny butterfly", group: .shoulders, defaultWeightKg: 25),
        CatalogExercise(id: "bent_over_rear_delt", name: "Bent-Over Rear Delt", nameRu: "Махи в наклоне", namePl: "Wznosy w opadzie", group: .shoulders, defaultWeightKg: 8),
        CatalogExercise(id: "upright_row", name: "Upright Row", nameRu: "Тяга к подбородку", namePl: "Podciąganie sztangi", group: .shoulders, defaultWeightKg: 30),
        CatalogExercise(id: "landmine_press", name: "Landmine Press", nameRu: "Жим Лэндмайн 1 р.", namePl: "Wyciskanie Landmine", group: .shoulders, defaultWeightKg: 20, unilateral: true),
        CatalogExercise(id: "lu_raise", name: "Lu Raise", nameRu: "Махи Лю", namePl: "Wznosy Lu", group: .shoulders, defaultWeightKg: 6),
        CatalogExercise(id: "barbell_shrug", name: "Barbell Shrugs", nameRu: "Шраги со штангой", namePl: "Szrugsy ze sztangą", group: .shoulders, defaultWeightKg: 60),

        // ARMS (17)
        CatalogExercise(id: "barbell_curl", name: "Barbell Curl", nameRu: "Штанга на бицепс", namePl: "Uginanie ze sztangą", group: .arms, defaultWeightKg: 25),
        CatalogExercise(id: "ez_bar_curl", name: "EZ-Bar Curl", nameRu: "EZ-гриф на бицепс", namePl: "Uginanie łamaną", group: .arms, defaultWeightKg: 25),
        CatalogExercise(id: "db_curl", name: "Dumbbell Curl", nameRu: "Гантели на бицепс", namePl: "Uginanie z hantlami", group: .arms, defaultWeightKg: 12),
        CatalogExercise(id: "incline_db_curl", name: "Incline DB Curl", nameRu: "Бицепс на накл. скамье", namePl: "Uginanie na skosie", group: .arms, defaultWeightKg: 10),
        CatalogExercise(id: "hammer_curl", name: "Hammer Curl", nameRu: "Молотки", namePl: "Uginanie młotkowe", group: .arms, defaultWeightKg: 12),
        CatalogExercise(id: "preacher_curl", name: "Preacher Curl", nameRu: "Скамья Скотта", namePl: "Modlitewnik", group: .arms, defaultWeightKg: 25),
        CatalogExercise(id: "cable_curl", name: "Cable Biceps Curl", nameRu: "Бицепс в блоке", namePl: "Uginanie na wyciągu", group: .arms, defaultWeightKg: 20),
        CatalogExercise(id: "concentration_curl", name: "Concentration Curl", nameRu: "Концентрир. бицепс", namePl: "Uginanie w podporze", group: .arms, defaultWeightKg: 10, unilateral: true),
        CatalogExercise(id: "triceps_pushdown", name: "Triceps Pushdown", nameRu: "Трицепс в блоке", namePl: "Prostowanie na wyciągu", group: .arms, defaultWeightKg: 25),
        CatalogExercise(id: "rope_pushdown", name: "Rope Triceps Pushdown", nameRu: "Трицепс с канатом", namePl: "Prostowanie ze sznurem", group: .arms, defaultWeightKg: 20),
        CatalogExercise(id: "overhead_triceps", name: "OH Rope Extension", nameRu: "Трицепс из-за головы", namePl: "Wyprost zza głowy", group: .arms, defaultWeightKg: 20),
        CatalogExercise(id: "skullcrusher", name: "Skullcrusher", nameRu: "Французский жим", namePl: "Wyciskanie francuskie", group: .arms, defaultWeightKg: 25),
        CatalogExercise(id: "close_grip_bench", name: "Close-Grip Bench", nameRu: "Жим узким хватом", namePl: "Wyciskanie wąsko", group: .arms, defaultWeightKg: 50),
        CatalogExercise(id: "dips", name: "Triceps Dips", nameRu: "Брусья (трицепс)", namePl: "Dipy na triceps", group: .arms, bodyweight: true),
        CatalogExercise(id: "dip_machine", name: "Seated Dip Machine", nameRu: "Тренажёр брусья", namePl: "Maszyna na triceps", group: .arms, defaultWeightKg: 45),
        CatalogExercise(id: "db_kickback", name: "Triceps Kickback", nameRu: "Разгиб. в наклоне", namePl: "Wyrzut hantla w tył", group: .arms, defaultWeightKg: 8, unilateral: true),
        CatalogExercise(id: "wrist_curl", name: "Forearm Wrist Curl", nameRu: "Сгибание запястий", namePl: "Uginanie nadgarstków", group: .arms, defaultWeightKg: 15),

        // LEGS (18)
        CatalogExercise(id: "barbell_squat", name: "Barbell Back Squat", nameRu: "Приседания со штангой", namePl: "Przysiad ze sztangą", group: .legs, defaultWeightKg: 70),
        CatalogExercise(id: "front_squat", name: "Front Squat", nameRu: "Фронтальный присед", namePl: "Przysiad przedni", group: .legs, defaultWeightKg: 50),
        CatalogExercise(id: "goblet_squat", name: "Goblet Squat", nameRu: "Гоблет присед", namePl: "Przysiad Goblet", group: .legs, defaultWeightKg: 20),
        CatalogExercise(id: "hack_squat", name: "Hack Squat", nameRu: "Гакк-присед", namePl: "Hack przysiad", group: .legs, defaultWeightKg: 60),
        CatalogExercise(id: "leg_press", name: "Leg Press", nameRu: "Жим ногами", namePl: "Suwnica (wypychanie)", group: .legs, defaultWeightKg: 100),
        CatalogExercise(id: "rdl", name: "Romanian Deadlift", nameRu: "Румынская тяга", namePl: "Rumuński martwy ciąg", group: .legs, defaultWeightKg: 60),
        CatalogExercise(id: "db_rdl", name: "Dumbbell RDL", nameRu: "Румынская с гант.", namePl: "RDL z hantlami", group: .legs, defaultWeightKg: 20),
        CatalogExercise(id: "leg_extension", name: "Leg Extension", nameRu: "Разгибание ног", namePl: "Wyprost nóg maszyną", group: .legs, defaultWeightKg: 40),
        CatalogExercise(id: "leg_curl", name: "Seated Leg Curl", nameRu: "Сгибание ног сидя", namePl: "Uginanie nóg siedząc", group: .legs, defaultWeightKg: 35),
        CatalogExercise(id: "lying_leg_curl", name: "Lying Leg Curl", nameRu: "Сгибание ног лёжа", namePl: "Uginanie nóg leżąc", group: .legs, defaultWeightKg: 30),
        CatalogExercise(id: "bulgarian_squat", name: "Bulgarian Split Squat", nameRu: "Болгарские выпады", namePl: "Przysiad bułgarski", group: .legs, defaultWeightKg: 14, unilateral: true),
        CatalogExercise(id: "walking_lunge", name: "Walking Lunges", nameRu: "Выпады в ходьбе", namePl: "Wykroki chodzone", group: .legs, defaultWeightKg: 14),
        CatalogExercise(id: "hip_thrust", name: "Barbell Hip Thrust", nameRu: "Ягодичный мост", namePl: "Hip Thrust sztangą", group: .legs, defaultWeightKg: 70),
        CatalogExercise(id: "hip_abduction", name: "Hip Abduction Mach.", nameRu: "Разведение ног", namePl: "Odwodzenie nóg", group: .legs, defaultWeightKg: 40),
        CatalogExercise(id: "hip_adduction", name: "Hip Adduction Mach.", nameRu: "Сведение ног", namePl: "Przywodzenie nóg", group: .legs, defaultWeightKg: 40),
        CatalogExercise(id: "calf_raise", name: "Standing Calf Raise", nameRu: "Икры стоя", namePl: "Wspięcia na palce", group: .legs, defaultWeightKg: 40),
        CatalogExercise(id: "seated_calf_raise", name: "Seated Calf Raise", nameRu: "Икры сидя", namePl: "Wspięcia siedząc", group: .legs, defaultWeightKg: 30),
        CatalogExercise(id: "wall_sit", name: "Wall Sit", nameRu: "Стульчик у стены", namePl: "Krzesełko przy ścianie", group: .legs, bodyweight: true, timed: true, targetSec: 60),

        // CORE (12)
        CatalogExercise(id: "plank", name: "Plank Hold", nameRu: "Планка", namePl: "Deska (Plank)", group: .core, bodyweight: true, timed: true, targetSec: 60),
        CatalogExercise(id: "side_plank", name: "Side Plank", nameRu: "Боковая планка", namePl: "Deska boczna", group: .core, unilateral: true, bodyweight: true, timed: true, targetSec: 45),
        CatalogExercise(id: "ab_crunch", name: "Ab Crunch Machine", nameRu: "Пресс тренажёр", namePl: "Maszyna na brzuch", group: .core, defaultWeightKg: 35),
        CatalogExercise(id: "cable_crunch", name: "Cable Rope Crunch", nameRu: "Скручивания в блоке", namePl: "Allahy na wyciągu", group: .core, defaultWeightKg: 30),
        CatalogExercise(id: "hanging_leg_raise", name: "Hanging Leg Raise", nameRu: "Подъём ног в висе", namePl: "Unoszenie nóg w zwisie", group: .core, bodyweight: true),
        CatalogExercise(id: "captains_chair", name: "Captain's Chair Knee", nameRu: "Подъём коленей", namePl: "Unoszenie kolan", group: .core, bodyweight: true),
        CatalogExercise(id: "ab_wheel", name: "Ab Wheel Rollout", nameRu: "Ролик для пресса", namePl: "Kółko na brzuch", group: .core, bodyweight: true),
        CatalogExercise(id: "russian_twist", name: "Russian Twist", nameRu: "Русские скручивания", namePl: "Russian Twist", group: .core, defaultWeightKg: 8),
        CatalogExercise(id: "pallof_press", name: "Pallof Press", nameRu: "Жим Паллофа", namePl: "Pallof Press", group: .core, defaultWeightKg: 15, unilateral: true),
        CatalogExercise(id: "back_extension", name: "Back Extension", nameRu: "Гиперэкстензия", namePl: "Wyprost tułowia", group: .core, defaultWeightKg: 10),
        CatalogExercise(id: "hollow_hold", name: "Hollow Body Hold", nameRu: "Лодочка (статика)", namePl: "Hollow Body", group: .core, bodyweight: true, timed: true, targetSec: 45),
        CatalogExercise(id: "dead_bug", name: "Dead Bug", nameRu: "Мёртвый жук", namePl: "Martwy robak", group: .core, bodyweight: true),

        // FULL BODY / FUNCTIONAL (9)
        CatalogExercise(id: "burpee", name: "Burpees", nameRu: "Бёрпи", namePl: "Burpees", group: .fullBody, bodyweight: true),
        CatalogExercise(id: "kb_swing", name: "Kettlebell Swing", nameRu: "Махи гирей", namePl: "Swing kettlebell", group: .fullBody, defaultWeightKg: 16),
        CatalogExercise(id: "db_thruster", name: "Dumbbell Thrusters", nameRu: "Трастеры с гант.", namePl: "Thrusters z hantlami", group: .fullBody, defaultWeightKg: 16),
        CatalogExercise(id: "medball_slam", name: "Med Ball Slam", nameRu: "Броски медбола", namePl: "Rzuty piłką lekarską", group: .fullBody, defaultWeightKg: 10),
        CatalogExercise(id: "farmers_walk", name: "Farmer's Walk", nameRu: "Прогулка фермера", namePl: "Spacer farmera", group: .fullBody, defaultWeightKg: 24, timed: true, targetSec: 45),
        CatalogExercise(id: "battle_ropes", name: "Battle Ropes", nameRu: "Канаты", namePl: "Liny treningowe", group: .fullBody, bodyweight: true, timed: true, targetSec: 30),
        CatalogExercise(id: "sled_push", name: "Sled Push", nameRu: "Толкание саней", namePl: "Pchanie sanek", group: .fullBody, defaultWeightKg: 60, timed: true, targetSec: 30),
        CatalogExercise(id: "box_jump", name: "Box Jumps", nameRu: "Запрыгивания на тумбу", namePl: "Skoki na skrzynię", group: .fullBody, bodyweight: true),
        CatalogExercise(id: "clean_and_press", name: "Clean & Press", nameRu: "Взятие и жим", namePl: "Zarzut i wyciskanie", group: .fullBody, defaultWeightKg: 40)
    ]

    public static func exerciseById(_ id: String) -> CatalogExercise? {
        exercises.first { $0.id == id }
    }

    public static func starterPlans(lang: String = "en") -> [WorkoutPlan] {
        func ex(
            _ id: String,
            sets: Int,
            wu: Int = 0,
            reps: Int = 12,
            weight: Double? = nil,
            rest: Int = 90,
            ss: String = ""
        ) -> PlannedExercise {
            let cat = exerciseById(id)
            return PlannedExercise(
                exerciseId: id,
                name: cat?.localizedName(lang: lang) ?? id,
                group: cat?.group.localizedName(lang: lang) ?? "Gym",
                sets: sets,
                warmupSets: wu,
                reps: reps,
                weightKg: weight ?? cat?.defaultWeightKg ?? 0,
                restSec: rest,
                unilateral: cat?.unilateral ?? false,
                bodyweight: cat?.bodyweight ?? false,
                timed: cat?.timed ?? false,
                targetSec: cat?.targetSec ?? 0,
                supersetId: ss
            )
        }

        return [
            WorkoutPlan(
                id: "full_body",
                title: lang == "ru" ? "Фулбоди A" : (lang == "pl" ? "FBW A" : "Full Body A"),
                warmupSec: 300,
                cooldownSec: 0,
                transitionRestSec: 90,
                exercises: [
                    ex("leg_press", sets: 3, wu: 1, reps: 12, weight: 100),
                    ex("bench_press", sets: 3, wu: 1, reps: 10, weight: 60),
                    ex("lat_pulldown", sets: 3, reps: 12, weight: 50),
                    ex("ohp_db", sets: 3, reps: 12, weight: 16),
                    ex("plank", sets: 3, reps: 1, weight: 0, rest: 60)
                ]
            ),
            WorkoutPlan(
                id: "push_day",
                title: lang == "ru" ? "Жим: Грудь/Плечи" : (lang == "pl" ? "Push: Klatka/Barki" : "Push: Chest/Shldr"),
                warmupSec: 0,
                cooldownSec: 0,
                transitionRestSec: 90,
                exercises: [
                    ex("bench_press", sets: 4, wu: 1, reps: 8, weight: 60, rest: 120),
                    ex("incline_db_press", sets: 3, reps: 12, weight: 20),
                    ex("ohp_db", sets: 3, reps: 12, weight: 16),
                    ex("lateral_raise", sets: 3, reps: 15, weight: 8, rest: 60, ss: "A"),
                    ex("triceps_pushdown", sets: 3, reps: 15, weight: 25, rest: 75, ss: "A")
                ]
            ),
            WorkoutPlan(
                id: "pull_day",
                title: lang == "ru" ? "Тяга: Спина/Биц." : (lang == "pl" ? "Pull: Plecy/Biceps" : "Pull: Back/Biceps"),
                warmupSec: 0,
                cooldownSec: 0,
                transitionRestSec: 90,
                exercises: [
                    ex("lat_pulldown", sets: 4, wu: 1, reps: 12, weight: 50),
                    ex("seated_row", sets: 3, reps: 12, weight: 45),
                    ex("db_one_arm_row", sets: 3, reps: 12, weight: 20),
                    ex("face_pull", sets: 3, reps: 15, weight: 20, rest: 60),
                    ex("barbell_curl", sets: 3, reps: 12, weight: 25, rest: 75)
                ]
            ),
            WorkoutPlan(
                id: "legs_core",
                title: lang == "ru" ? "Ноги и Кор" : (lang == "pl" ? "Nogi i Brzuch" : "Legs & Core"),
                warmupSec: 300,
                cooldownSec: 0,
                transitionRestSec: 90,
                exercises: [
                    ex("barbell_squat", sets: 4, wu: 1, reps: 8, weight: 70, rest: 120),
                    ex("rdl", sets: 3, reps: 10, weight: 60),
                    ex("leg_extension", sets: 3, reps: 15, weight: 40, rest: 60, ss: "A"),
                    ex("leg_curl", sets: 3, reps: 15, weight: 35, rest: 75, ss: "A"),
                    ex("plank", sets: 3, reps: 1, weight: 0, rest: 60)
                ]
            )
        ]
    }

    public static func extraGalleryTemplates(lang: String = "en") -> [WorkoutPlan] {
        func ex(_ id: String, sets: Int, wu: Int = 0, reps: Int = 5, weight: Double? = nil, rest: Int = 120) -> PlannedExercise {
            let cat = exerciseById(id)
            return PlannedExercise(
                exerciseId: id,
                name: cat?.localizedName(lang: lang) ?? id,
                group: cat?.group.localizedName(lang: lang) ?? "Gym",
                sets: sets,
                warmupSets: wu,
                reps: reps,
                weightKg: weight ?? cat?.defaultWeightKg ?? 0,
                restSec: rest,
                unilateral: cat?.unilateral ?? false,
                bodyweight: cat?.bodyweight ?? false,
                timed: cat?.timed ?? false,
                targetSec: cat?.targetSec ?? 0
            )
        }

        return [
            WorkoutPlan(
                id: "stronglifts_5x5_a",
                title: "5x5 Strength A",
                warmupSec: 0,
                cooldownSec: 0,
                transitionRestSec: 120,
                exercises: [
                    ex("barbell_squat", sets: 5, wu: 2, reps: 5, weight: 60, rest: 150),
                    ex("bench_press", sets: 5, wu: 2, reps: 5, weight: 50, rest: 150),
                    ex("barbell_row", sets: 5, wu: 1, reps: 5, weight: 45, rest: 120)
                ]
            ),
            WorkoutPlan(
                id: "upper_body",
                title: lang == "ru" ? "Верх тела" : (lang == "pl" ? "Góra ciała" : "Upper Body"),
                warmupSec: 0,
                cooldownSec: 0,
                transitionRestSec: 90,
                exercises: [
                    ex("incline_db_press", sets: 4, wu: 1, reps: 10, weight: 20, rest: 90),
                    ex("lat_pulldown", sets: 4, reps: 10, weight: 50, rest: 90),
                    ex("ohp_db", sets: 3, reps: 12, weight: 16, rest: 90),
                    ex("seated_row", sets: 3, reps: 12, weight: 45, rest: 90),
                    ex("barbell_curl", sets: 3, reps: 12, weight: 25, rest: 60),
                    ex("rope_pushdown", sets: 3, reps: 15, weight: 20, rest: 60)
                ]
            )
        ]
    }

    public enum TemplateCategory: String, CaseIterable, Identifiable, Hashable {
        case fullBody = "full_body"
        case pushPullLegs = "ppl"
        case upperLower = "upper_lower"
        case strength = "strength"
        case bodyweight = "bodyweight"
        case functionalCore = "functional_core"

        public var id: String { rawValue }

        public func localizedName(lang: String) -> String {
            switch (self, lang) {
            case (.fullBody, "ru"): return "Фулбоди"
            case (.fullBody, "pl"): return "FBW (Całe ciało)"
            case (.fullBody, "de"): return "Ganzkörper"
            case (.fullBody, "es"): return "Cuerpo completo"
            case (.fullBody, "fr"): return "Full Body"
            case (.fullBody, _): return "Full Body"

            case (.pushPullLegs, "ru"): return "Push / Pull / Ноги"
            case (.pushPullLegs, "pl"): return "Push / Pull / Nogi"
            case (.pushPullLegs, "de"): return "Push / Pull / Beine"
            case (.pushPullLegs, "es"): return "Empuje / Tirón / Pierna"
            case (.pushPullLegs, "fr"): return "Push / Pull / Jambes"
            case (.pushPullLegs, _): return "Push / Pull / Legs"

            case (.upperLower, "ru"): return "Верх / Низ"
            case (.upperLower, "pl"): return "Góra / Dół"
            case (.upperLower, "de"): return "Ober- / Unterkörper"
            case (.upperLower, "es"): return "Torso / Pierna"
            case (.upperLower, "fr"): return "Haut / Bas"
            case (.upperLower, _): return "Upper / Lower"

            case (.strength, "ru"): return "Сила и База"
            case (.strength, "pl"): return "Siła i Baza"
            case (.strength, "de"): return "Kraft & Basis"
            case (.strength, "es"): return "Fuerza"
            case (.strength, "fr"): return "Force"
            case (.strength, _): return "Strength"

            case (.bodyweight, "ru"): return "Свой вес / Дом"
            case (.bodyweight, "pl"): return "Własny ciężar"
            case (.bodyweight, "de"): return "Eigengewicht"
            case (.bodyweight, "es"): return "Peso corporal"
            case (.bodyweight, "fr"): return "Poids de corps"
            case (.bodyweight, _): return "Bodyweight"

            case (.functionalCore, "ru"): return "Функционал и Кор"
            case (.functionalCore, "pl"): return "Funkcjonalny i Core"
            case (.functionalCore, "de"): return "Functional & Core"
            case (.functionalCore, "es"): return "Funcional y Core"
            case (.functionalCore, "fr"): return "Fonctionnel & Core"
            case (.functionalCore, _): return "Functional & Core"
            }
        }
    }

    public struct GalleryTemplate: Identifiable, Equatable {
        public let id: String
        public let category: TemplateCategory
        public let plan: WorkoutPlan

        public init(category: TemplateCategory, plan: WorkoutPlan) {
            self.id = plan.id
            self.category = category
            self.plan = plan
        }
    }

    /// Categorized library of 12 ready-to-use workout programs across 6 training styles.
    public static func galleryTemplates(lang: String = "en") -> [GalleryTemplate] {
        func ex(
            _ id: String,
            sets: Int,
            wu: Int = 0,
            reps: Int = 12,
            weight: Double? = nil,
            rest: Int = 90,
            ss: String = ""
        ) -> PlannedExercise {
            let cat = exerciseById(id)
            return PlannedExercise(
                exerciseId: id,
                name: cat?.localizedName(lang: lang) ?? id,
                group: cat?.group.localizedName(lang: lang) ?? "Gym",
                sets: sets,
                warmupSets: wu,
                reps: reps,
                weightKg: weight ?? cat?.defaultWeightKg ?? 0,
                restSec: rest,
                unilateral: cat?.unilateral ?? false,
                bodyweight: cat?.bodyweight ?? false,
                timed: cat?.timed ?? false,
                targetSec: cat?.targetSec ?? 0,
                supersetId: ss
            )
        }

        let starters = starterPlans(lang: lang)
        let extras = extraGalleryTemplates(lang: lang)

        var result: [GalleryTemplate] = []
        if starters.count >= 4 {
            result.append(GalleryTemplate(category: .fullBody, plan: starters[0]))
            result.append(GalleryTemplate(category: .pushPullLegs, plan: starters[1]))
            result.append(GalleryTemplate(category: .pushPullLegs, plan: starters[2]))
            result.append(GalleryTemplate(category: .pushPullLegs, plan: starters[3]))
        }
        if extras.count >= 2 {
            result.append(GalleryTemplate(category: .strength, plan: extras[0]))
            result.append(GalleryTemplate(category: .upperLower, plan: extras[1]))
        }

        result.append(GalleryTemplate(
            category: .fullBody,
            plan: WorkoutPlan(
                id: "full_body_b",
                title: lang == "ru" ? "Фулбоди B (Гантели)" : (lang == "pl" ? "FBW B (Hantle)" : "Full Body B (Dumbbells)"),
                warmupSec: 300,
                cooldownSec: 0,
                transitionRestSec: 90,
                exercises: [
                    ex("goblet_squat", sets: 3, wu: 1, reps: 12, weight: 20),
                    ex("db_bench_press", sets: 3, reps: 12, weight: 22),
                    ex("db_one_arm_row", sets: 3, reps: 12, weight: 20),
                    ex("db_rdl", sets: 3, reps: 12, weight: 20),
                    ex("arnold_press", sets: 3, reps: 12, weight: 14),
                    ex("side_plank", sets: 3, reps: 1, weight: 0, rest: 60)
                ]
            )
        ))

        result.append(GalleryTemplate(
            category: .upperLower,
            plan: WorkoutPlan(
                id: "lower_body",
                title: lang == "ru" ? "Низ тела (Ноги/Ягодицы)" : (lang == "pl" ? "Dół ciała (Nogi)" : "Lower Body Power"),
                warmupSec: 300,
                cooldownSec: 0,
                transitionRestSec: 90,
                exercises: [
                    ex("hack_squat", sets: 4, wu: 1, reps: 10, weight: 60, rest: 120),
                    ex("hip_thrust", sets: 4, reps: 10, weight: 70, rest: 120),
                    ex("bulgarian_squat", sets: 3, reps: 10, weight: 14, rest: 90),
                    ex("lying_leg_curl", sets: 3, reps: 12, weight: 30, rest: 75, ss: "A"),
                    ex("calf_raise", sets: 4, reps: 15, weight: 40, rest: 60, ss: "A")
                ]
            )
        ))

        result.append(GalleryTemplate(
            category: .strength,
            plan: WorkoutPlan(
                id: "stronglifts_5x5_b",
                title: "5x5 Strength B",
                warmupSec: 0,
                cooldownSec: 0,
                transitionRestSec: 120,
                exercises: [
                    ex("barbell_squat", sets: 5, wu: 2, reps: 5, weight: 65, rest: 150),
                    ex("ohp_barbell", sets: 5, wu: 2, reps: 5, weight: 40, rest: 150),
                    ex("deadlift", sets: 3, wu: 2, reps: 5, weight: 80, rest: 180)
                ]
            )
        ))

        result.append(GalleryTemplate(
            category: .pushPullLegs,
            plan: WorkoutPlan(
                id: "arms_shoulders",
                title: lang == "ru" ? "Плечи и Руки (Суперсеты)" : (lang == "pl" ? "Barki i Ramiona" : "Shoulders & Arms"),
                warmupSec: 0,
                cooldownSec: 0,
                transitionRestSec: 90,
                exercises: [
                    ex("ohp_db", sets: 4, wu: 1, reps: 10, weight: 16, rest: 90),
                    ex("lateral_raise", sets: 4, reps: 15, weight: 8, rest: 60, ss: "A"),
                    ex("rear_delt_fly", sets: 4, reps: 15, weight: 25, rest: 60, ss: "A"),
                    ex("ez_bar_curl", sets: 3, reps: 12, weight: 25, rest: 60, ss: "B"),
                    ex("skullcrusher", sets: 3, reps: 12, weight: 25, rest: 75, ss: "B"),
                    ex("hammer_curl", sets: 3, reps: 12, weight: 12, rest: 60, ss: "C"),
                    ex("rope_pushdown", sets: 3, reps: 15, weight: 20, rest: 60, ss: "C")
                ]
            )
        ))

        result.append(GalleryTemplate(
            category: .bodyweight,
            plan: WorkoutPlan(
                id: "calisthenics_home",
                title: lang == "ru" ? "Турник и Свой вес" : (lang == "pl" ? "Kalistenika / Dom" : "Bodyweight & Pull-Up Bar"),
                warmupSec: 180,
                cooldownSec: 0,
                transitionRestSec: 60,
                exercises: [
                    ex("pullups", sets: 4, reps: 8, weight: 0, rest: 90),
                    ex("chest_dips", sets: 4, reps: 10, weight: 0, rest: 90),
                    ex("pushups", sets: 3, reps: 15, weight: 0, rest: 60, ss: "A"),
                    ex("hanging_leg_raise", sets: 3, reps: 12, weight: 0, rest: 60, ss: "A"),
                    ex("wall_sit", sets: 3, reps: 1, weight: 0, rest: 60),
                    ex("dead_hang", sets: 2, reps: 1, weight: 0, rest: 60)
                ]
            )
        ))

        result.append(GalleryTemplate(
            category: .functionalCore,
            plan: WorkoutPlan(
                id: "functional_hiit",
                title: lang == "ru" ? "Функционал и Кор" : (lang == "pl" ? "Funkcjonalny i Core" : "Functional & Core Conditioning"),
                warmupSec: 300,
                cooldownSec: 300,
                transitionRestSec: 90,
                exercises: [
                    ex("burpee", sets: 4, reps: 10, weight: 0, rest: 75),
                    ex("kb_swing", sets: 4, reps: 15, weight: 16, rest: 75),
                    ex("db_thruster", sets: 4, reps: 12, weight: 16, rest: 90),
                    ex("medball_slam", sets: 3, reps: 12, weight: 10, rest: 60),
                    ex("farmers_walk", sets: 3, reps: 1, weight: 24, rest: 75),
                    ex("hollow_hold", sets: 3, reps: 1, weight: 0, rest: 45)
                ]
            )
        ))

        return result
    }
}
