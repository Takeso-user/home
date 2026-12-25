import Toybox.Lang;

// Built-in offline fallback containing all 6 custom workouts extracted from Garmin Connect.
// Used immediately on first launch before any HTTPS schedule sync.
module DefaultSchedule {

    function getRawSchedule() as Dictionary {
        return {
            "version" => 1,
            "defaultRestSec" => 90,
            "transitionRestSec" => 240,
            "warmupSec" => 600,
            "cooldownSec" => 900,
            "catalog" => [
                { "id" => "lat_pulldown", "name" => "Тяга верх. блока", "group" => "Спина", "weight" => 50.0f },
                { "id" => "seated_row", "name" => "Тяга нижн. блока", "group" => "Спина", "weight" => 45.0f },
                { "id" => "db_one_arm_row", "name" => "Тяга гант. 1 р.", "group" => "Спина", "weight" => 18.0f, "unilateral" => true },
                { "id" => "barbell_curl", "name" => "Штанга на бицепс", "group" => "Руки", "weight" => 20.0f },
                { "id" => "triceps_pushdown", "name" => "Трицепс в блоке", "group" => "Руки", "weight" => 20.0f },
                { "id" => "db_shoulder_press", "name" => "Жим гант. сидя", "group" => "Плечи", "weight" => 14.0f },
                { "id" => "lateral_raise", "name" => "Махи в стороны", "group" => "Плечи", "weight" => 6.0f },
                { "id" => "rope_pushdown", "name" => "Трицепс с канатом", "group" => "Руки", "weight" => 20.0f },
                { "id" => "incline_db_row", "name" => "Тяга гант. накл.", "group" => "Спина", "weight" => 18.0f },
                { "id" => "incline_bench", "name" => "Жим штанги накл.", "group" => "Грудь", "weight" => 50.0f },
                { "id" => "chest_press", "name" => "Жим в тренажере", "group" => "Грудь", "weight" => 40.0f },
                { "id" => "burpee", "name" => "Бёрпи", "group" => "Функц.", "weight" => 0.0f, "bodyweight" => true },
                { "id" => "medball_slam", "name" => "Броски медбола", "group" => "Функц.", "weight" => 12.0f },
                { "id" => "db_thruster", "name" => "Трастеры гант.", "group" => "Ноги", "weight" => 18.0f },
                { "id" => "leg_press", "name" => "Жим ногами", "group" => "Ноги", "weight" => 0.0f },
                { "id" => "ab_crunch", "name" => "Пресс тренажер", "group" => "Кор", "weight" => 40.0f },
                { "id" => "ghd_back_ext", "name" => "Гиперэкстензия", "group" => "Кор", "weight" => 15.0f },
                { "id" => "pec_deck", "name" => "Бабочка (грудь)", "group" => "Грудь", "weight" => 0.0f }
            ],
            "days" => {
                "1" => {
                    "title" => "D1: Спина и Руки",
                    "warmupSec" => 600,
                    "cooldownSec" => 900,
                    "transitionRestSec" => 240,
                    "exercises" => [
                        { "id" => "lat_pulldown", "sets" => 4, "targetReps" => 15, "weight" => 50.0f, "restSec" => 90 },
                        { "id" => "seated_row", "sets" => 3, "targetReps" => 15, "weight" => 45.0f, "restSec" => 90 },
                        { "id" => "db_one_arm_row", "sets" => 4, "targetReps" => 12, "weight" => 18.0f, "restSec" => 90, "unilateral" => true },
                        { "id" => "barbell_curl", "sets" => 4, "targetReps" => 15, "weight" => 20.0f, "restSec" => 90 },
                        { "id" => "triceps_pushdown", "sets" => 4, "targetReps" => 20, "weight" => 20.0f, "restSec" => 90 }
                    ]
                },
                "2" => {
                    "title" => "D2: Плечи и Верх",
                    "warmupSec" => 600,
                    "cooldownSec" => 900,
                    "transitionRestSec" => 240,
                    "exercises" => [
                        { "id" => "db_shoulder_press", "sets" => 4, "targetReps" => 15, "weight" => 14.0f, "restSec" => 90 },
                        { "id" => "lateral_raise", "sets" => 4, "targetReps" => 15, "weight" => 6.0f, "restSec" => 90 },
                        { "id" => "rope_pushdown", "sets" => 4, "targetReps" => 20, "weight" => 20.0f, "restSec" => 90 },
                        { "id" => "incline_db_row", "sets" => 4, "targetReps" => 15, "weight" => 18.0f, "restSec" => 90 }
                    ]
                },
                "3" => {
                    "title" => "D3: Грудь и Плечи",
                    "warmupSec" => 600,
                    "cooldownSec" => 900,
                    "transitionRestSec" => 240,
                    "exercises" => [
                        { "id" => "incline_bench", "sets" => 4, "targetReps" => 10, "weight" => 50.0f, "restSec" => 90 },
                        { "id" => "chest_press", "sets" => 4, "targetReps" => 10, "weight" => 40.0f, "restSec" => 90 },
                        { "id" => "db_shoulder_press", "sets" => 4, "targetReps" => 15, "weight" => 14.0f, "restSec" => 90 },
                        { "id" => "lateral_raise", "sets" => 4, "targetReps" => 15, "weight" => 6.0f, "restSec" => 90 }
                    ]
                },
                "4" => {
                    "title" => "D4: Ноги и Функц.",
                    "warmupSec" => 600,
                    "cooldownSec" => 900,
                    "transitionRestSec" => 240,
                    "exercises" => [
                        { "id" => "burpee", "sets" => 4, "targetReps" => 10, "weight" => 0.0f, "restSec" => 90, "bodyweight" => true },
                        { "id" => "medball_slam", "sets" => 4, "targetReps" => 10, "weight" => 12.0f, "restSec" => 90 },
                        { "id" => "db_thruster", "sets" => 4, "targetReps" => 10, "weight" => 18.0f, "restSec" => 90 },
                        { "id" => "leg_press", "sets" => 4, "targetReps" => 15, "weight" => 0.0f, "restSec" => 90 }
                    ]
                },
                "5" => {
                    "title" => "D5: Ноги и Кор",
                    "warmupSec" => 600,
                    "cooldownSec" => 900,
                    "transitionRestSec" => 240,
                    "exercises" => [
                        { "id" => "ab_crunch", "sets" => 4, "targetReps" => 15, "weight" => 40.0f, "restSec" => 90 },
                        { "id" => "leg_press", "sets" => 4, "targetReps" => 15, "weight" => 0.0f, "restSec" => 90 },
                        { "id" => "ghd_back_ext", "sets" => 4, "targetReps" => 15, "weight" => 15.0f, "restSec" => 90 }
                    ]
                },
                "6" => {
                    "title" => "D6: Грудь и Спина",
                    "warmupSec" => 600,
                    "cooldownSec" => 900,
                    "transitionRestSec" => 240,
                    "exercises" => [
                        { "id" => "incline_bench", "sets" => 4, "targetReps" => 10, "weight" => 50.0f, "restSec" => 90 },
                        { "id" => "incline_db_row", "sets" => 4, "targetReps" => 15, "weight" => 18.0f, "restSec" => 90 },
                        { "id" => "pec_deck", "sets" => 4, "targetReps" => 15, "weight" => 0.0f, "restSec" => 90 }
                    ]
                }
            }
        };
    }
}
