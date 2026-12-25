import Toybox.Lang;

// Built-in offline presets (4 universal strength templates + 30-exercise catalog).
// Used immediately out of the box before pairing with the iOS/Android Companion App
// or syncing a custom program via BLE / Cloud Sync Code.
module DefaultSchedule {

    function getRawSchedule() as Dictionary {
        return {
            "version" => 2,
            "defaultRestSec" => 90,
            "transitionRestSec" => 120,
            "warmupSec" => 0,
            "cooldownSec" => 0,
            "catalog" => [
                { "id" => "bench_press", "name" => "Bench Press", "group" => "Chest", "weight" => 60.0f },
                { "id" => "incline_db_press", "name" => "Incline DB Press", "group" => "Chest", "weight" => 20.0f },
                { "id" => "chest_press", "name" => "Chest Press Mach.", "group" => "Chest", "weight" => 45.0f },
                { "id" => "pec_deck", "name" => "Pec Deck Fly", "group" => "Chest", "weight" => 35.0f },
                { "id" => "pushups", "name" => "Push-Ups", "group" => "Chest", "weight" => 0.0f, "bw" => true },

                { "id" => "lat_pulldown", "name" => "Lat Pulldown", "group" => "Back", "weight" => 50.0f },
                { "id" => "seated_row", "name" => "Seated Cable Row", "group" => "Back", "weight" => 45.0f },
                { "id" => "db_one_arm_row", "name" => "1-Arm DB Row", "group" => "Back", "weight" => 20.0f, "uni" => true },
                { "id" => "pullups", "name" => "Pull-Ups", "group" => "Back", "weight" => 0.0f, "bw" => true },
                { "id" => "face_pull", "name" => "Face Pull", "group" => "Back", "weight" => 20.0f },
                { "id" => "barbell_row", "name" => "Barbell Row", "group" => "Back", "weight" => 50.0f },

                { "id" => "ohp_db", "name" => "DB Shoulder Press", "group" => "Shoulders", "weight" => 16.0f },
                { "id" => "lateral_raise", "name" => "Lateral Raise", "group" => "Shoulders", "weight" => 8.0f },
                { "id" => "rear_delt_fly", "name" => "Rear Delt Fly", "group" => "Shoulders", "weight" => 25.0f },

                { "id" => "barbell_curl", "name" => "Barbell Curl", "group" => "Arms", "weight" => 25.0f },
                { "id" => "hammer_curl", "name" => "Hammer Curl", "group" => "Arms", "weight" => 12.0f },
                { "id" => "triceps_pushdown", "name" => "Triceps Pushdown", "group" => "Arms", "weight" => 25.0f },
                { "id" => "overhead_triceps", "name" => "OH Rope Extension", "group" => "Arms", "weight" => 20.0f },
                { "id" => "dips", "name" => "Dips", "group" => "Arms", "weight" => 0.0f, "bw" => true },

                { "id" => "barbell_squat", "name" => "Barbell Squat", "group" => "Legs", "weight" => 70.0f },
                { "id" => "leg_press", "name" => "Leg Press", "group" => "Legs", "weight" => 100.0f },
                { "id" => "rdl", "name" => "Romanian Deadlift", "group" => "Legs", "weight" => 60.0f },
                { "id" => "leg_extension", "name" => "Leg Extension", "group" => "Legs", "weight" => 40.0f },
                { "id" => "leg_curl", "name" => "Seated Leg Curl", "group" => "Legs", "weight" => 35.0f },
                { "id" => "bulgarian_squat", "name" => "Bulgarian Split", "group" => "Legs", "weight" => 14.0f, "uni" => true },
                { "id" => "calf_raise", "name" => "Standing Calf", "group" => "Legs", "weight" => 40.0f },

                { "id" => "plank", "name" => "Plank Hold", "group" => "Core", "weight" => 0.0f, "bw" => true, "timed" => true, "targetSec" => 60 },
                { "id" => "ab_crunch", "name" => "Ab Crunch Mach.", "group" => "Core", "weight" => 35.0f },
                { "id" => "hanging_leg_raise", "name" => "Hanging Leg Raise", "group" => "Core", "weight" => 0.0f, "bw" => true },
                { "id" => "back_extension", "name" => "Back Extension", "group" => "Core", "weight" => 10.0f }
            ],
            "workouts" => [
                {
                    "id" => "full_body",
                    "title" => "Full Body A",
                    "warmupSec" => 300,
                    "cooldownSec" => 0,
                    "transitionRestSec" => 90,
                    "exercises" => [
                        { "id" => "leg_press", "sets" => 3, "warmupSets" => 1, "reps" => 12, "weight" => 100.0f, "restSec" => 90 },
                        { "id" => "bench_press", "sets" => 3, "warmupSets" => 1, "reps" => 10, "weight" => 60.0f, "restSec" => 90 },
                        { "id" => "lat_pulldown", "sets" => 3, "reps" => 12, "weight" => 50.0f, "restSec" => 90 },
                        { "id" => "ohp_db", "sets" => 3, "reps" => 12, "weight" => 16.0f, "restSec" => 90 },
                        { "id" => "plank", "sets" => 3, "reps" => 1, "weight" => 0.0f, "restSec" => 60, "bw" => true, "timed" => true, "targetSec" => 60 }
                    ]
                },
                {
                    "id" => "push_day",
                    "title" => "Push: Chest/Shldr",
                    "warmupSec" => 0,
                    "cooldownSec" => 0,
                    "transitionRestSec" => 90,
                    "exercises" => [
                        { "id" => "bench_press", "sets" => 4, "warmupSets" => 1, "reps" => 8, "weight" => 60.0f, "restSec" => 120 },
                        { "id" => "incline_db_press", "sets" => 3, "reps" => 12, "weight" => 20.0f, "restSec" => 90 },
                        { "id" => "ohp_db", "sets" => 3, "reps" => 12, "weight" => 16.0f, "restSec" => 90 },
                        { "id" => "lateral_raise", "sets" => 3, "reps" => 15, "weight" => 8.0f, "restSec" => 60, "ss" => "A" },
                        { "id" => "triceps_pushdown", "sets" => 3, "reps" => 15, "weight" => 25.0f, "restSec" => 75, "ss" => "A" }
                    ]
                },
                {
                    "id" => "pull_day",
                    "title" => "Pull: Back/Biceps",
                    "warmupSec" => 0,
                    "cooldownSec" => 0,
                    "transitionRestSec" => 90,
                    "exercises" => [
                        { "id" => "lat_pulldown", "sets" => 4, "warmupSets" => 1, "reps" => 12, "weight" => 50.0f, "restSec" => 90 },
                        { "id" => "seated_row", "sets" => 3, "reps" => 12, "weight" => 45.0f, "restSec" => 90 },
                        { "id" => "db_one_arm_row", "sets" => 3, "reps" => 12, "weight" => 20.0f, "restSec" => 90, "uni" => true },
                        { "id" => "face_pull", "sets" => 3, "reps" => 15, "weight" => 20.0f, "restSec" => 60 },
                        { "id" => "barbell_curl", "sets" => 3, "reps" => 12, "weight" => 25.0f, "restSec" => 75 }
                    ]
                },
                {
                    "id" => "legs_core",
                    "title" => "Legs & Core",
                    "warmupSec" => 300,
                    "cooldownSec" => 0,
                    "transitionRestSec" => 90,
                    "exercises" => [
                        { "id" => "barbell_squat", "sets" => 4, "warmupSets" => 1, "reps" => 8, "weight" => 70.0f, "restSec" => 120 },
                        { "id" => "rdl", "sets" => 3, "reps" => 10, "weight" => 60.0f, "restSec" => 90 },
                        { "id" => "leg_extension", "sets" => 3, "reps" => 15, "weight" => 40.0f, "restSec" => 60, "ss" => "A" },
                        { "id" => "leg_curl", "sets" => 3, "reps" => 15, "weight" => 35.0f, "restSec" => 75, "ss" => "A" },
                        { "id" => "plank", "sets" => 3, "reps" => 1, "weight" => 0.0f, "restSec" => 60, "bw" => true, "timed" => true, "targetSec" => 60 }
                    ]
                }
            ]
        };
    }
}