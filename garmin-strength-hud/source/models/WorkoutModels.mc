import Toybox.Lang;
import Toybox.Time;

module WorkoutModels {

    // Workout state machine phases
    enum WorkoutState {
        STATE_WARMUP = 0,
        STATE_TRANSITION = 1,
        STATE_READY = 2,
        STATE_ACTIVE_SET = 3,
        STATE_REST = 4,
        STATE_COOLDOWN = 5,
        STATE_SUMMARY = 6
    }

    // Rest timer modes
    enum RestMode {
        REST_MODE_COUNTDOWN = 0,
        REST_MODE_FREE = 1
    }

    // Safe JSON parsing helpers for strict type checking (-l 3)
    function parseStr(dict as Dictionary, key as String, fallback as String) as String {
        if (dict.hasKey(key)) {
            var val = dict.get(key);
            if (val instanceof String) {
                return val;
            }
        }
        return fallback;
    }

    function parseNum(dict as Dictionary, key as String, fallback as Number) as Number {
        if (dict.hasKey(key)) {
            var val = dict.get(key);
            if (val instanceof Number) {
                return val;
            } else if (val instanceof Float) {
                return val.toNumber();
            } else if (val instanceof Double) {
                return val.toNumber();
            } else if (val instanceof Long) {
                return val.toNumber();
            }
        }
        return fallback;
    }

    function parseFloat(dict as Dictionary, key as String, fallback as Float) as Float {
        if (dict.hasKey(key)) {
            var val = dict.get(key);
            if (val instanceof Float) {
                return val;
            } else if (val instanceof Number) {
                return val.toFloat();
            } else if (val instanceof Double) {
                return val.toFloat();
            } else if (val instanceof Long) {
                return val.toFloat();
            }
        }
        return fallback;
    }

    function parseBool(dict as Dictionary, key as String, fallback as Boolean) as Boolean {
        if (dict.hasKey(key)) {
            var val = dict.get(key);
            if (val instanceof Boolean) {
                return val;
            } else if (val instanceof Number) {
                return (val != 0);
            }
        }
        return fallback;
    }

    // Parse bool supporting both compact v2 key and verbose v1 alias
    function parseBoolAlias(dict as Dictionary, key1 as String, key2 as String, fallback as Boolean) as Boolean {
        if (dict.hasKey(key1)) {
            return parseBool(dict, key1, fallback);
        }
        return parseBool(dict, key2, fallback);
    }

    function parseNumAlias(dict as Dictionary, key1 as String, key2 as String, fallback as Number) as Number {
        if (dict.hasKey(key1)) {
            return parseNum(dict, key1, fallback);
        }
        return parseNum(dict, key2, fallback);
    }

    function parseStrAlias(dict as Dictionary, key1 as String, key2 as String, fallback as String) as String {
        if (dict.hasKey(key1)) {
            return parseStr(dict, key1, fallback);
        }
        return parseStr(dict, key2, fallback);
    }

    // Format seconds as MM:SS or H:MM:SS
    function formatDuration(totalSec as Number) as String {
        var neg = false;
        var s = totalSec;
        if (s < 0) {
            neg = true;
            s = -s;
        }
        var hours = s / 3600;
        var mins = (s % 3600) / 60;
        var secs = s % 60;
        var prefix = neg ? "-" : "";
        if (hours > 0) {
            return prefix + hours.format("%d") + ":" + mins.format("%02d") + ":" + secs.format("%02d");
        }
        return prefix + mins.format("%02d") + ":" + secs.format("%02d");
    }

    // Format weight respecting user's kg/lb preference and active language
    function formatWeight(weightKg as Float, isBodyweight as Boolean) as String {
        return I18n.formatWeight(weightKg, isBodyweight);
    }

    function formatVolume(totalVolumeKg as Float) as String {
        return I18n.formatVolume(totalVolumeKg);
    }

    // Deterministic positive 31-bit hash for FIT contributor exercise ID
    function hashExerciseId(id as String) as Number {
        return (id.hashCode() & 0x7FFFFFFF);
    }

    class MachineDef {
        public var id as String;
        public var name as String;
        public var group as String;
        public var defaultWeight as Float;
        public var unilateral as Boolean;
        public var bodyweight as Boolean;
        public var timed as Boolean;
        public var targetSec as Number;

        public function initialize(
            idVal as String,
            nameVal as String,
            groupVal as String,
            weightVal as Float,
            unilateralVal as Boolean,
            bodyweightVal as Boolean,
            timedVal as Boolean,
            targetSecVal as Number
        ) {
            id = idVal;
            name = nameVal;
            group = groupVal;
            defaultWeight = weightVal;
            unilateral = unilateralVal;
            bodyweight = bodyweightVal;
            timed = timedVal;
            targetSec = targetSecVal;
        }

        public function toDict() as Dictionary {
            return {
                "id" => id,
                "name" => name,
                "group" => group,
                "weight" => defaultWeight,
                "uni" => unilateral,
                "bw" => bodyweight,
                "timed" => timed,
                "targetSec" => targetSec
            };
        }
    }

    class PlannedExercise {
        public var id as String;
        public var name as String;
        public var group as String;
        public var targetSets as Number;       // Working sets count (1..20)
        public var warmupSets as Number;       // Warmup sets before working sets (0..5)
        public var targetReps as Number;
        public var weightKg as Float;          // Canonical weight in kg
        public var plannedWeightKg as Float;   // Stored working weight to restore after warmup sets
        public var restSec as Number;
        public var unilateral as Boolean;
        public var bodyweight as Boolean;
        public var timed as Boolean;           // Isometric / time-based set (e.g., Plank 60s)
        public var targetSec as Number;        // Countdown target in seconds when timed == true
        public var supersetId as String;       // Group label e.g. "A", "B", or "" if normal
        public var completedSets as Number;        // Completed working sets
        public var completedWarmupSets as Number;  // Completed warmup sets
        public var isDone as Boolean;

        public function initialize(
            idVal as String,
            nameVal as String,
            groupVal as String,
            setsVal as Number,
            warmupVal as Number,
            repsVal as Number,
            weightVal as Float,
            restVal as Number,
            unilateralVal as Boolean,
            bodyweightVal as Boolean,
            timedVal as Boolean,
            targetSecVal as Number,
            supersetVal as String
        ) {
            id = idVal;
            name = nameVal;
            group = groupVal;
            targetSets = (setsVal > 0) ? setsVal : 1;
            warmupSets = (warmupVal >= 0) ? warmupVal : 0;
            targetReps = (repsVal > 0) ? repsVal : 1;
            weightKg = weightVal;
            plannedWeightKg = weightVal;
            restSec = (restVal >= 0) ? restVal : 90;
            unilateral = unilateralVal;
            bodyweight = bodyweightVal;
            timed = timedVal;
            targetSec = (targetSecVal > 0) ? targetSecVal : (timedVal ? 45 : 0);
            supersetId = supersetVal;
            completedSets = 0;
            completedWarmupSets = 0;
            isDone = false;
        }

        public function isInWarmupSet() as Boolean {
            return (warmupSets > 0 && completedWarmupSets < warmupSets);
        }

        public function getTotalPlannedSets() as Number {
            return warmupSets + targetSets;
        }

        public function getTotalCompletedSets() as Number {
            return completedWarmupSets + completedSets;
        }

        public function hasSuperset() as Boolean {
            return (supersetId.length() > 0);
        }

        public function toPlanDict() as Dictionary {
            return {
                "id" => id,
                "name" => name,
                "group" => group,
                "sets" => targetSets,
                "warmupSets" => warmupSets,
                "reps" => targetReps,
                "weight" => weightKg,
                "restSec" => restSec,
                "uni" => unilateral,
                "bw" => bodyweight,
                "timed" => timed,
                "targetSec" => targetSec,
                "ss" => supersetId
            };
        }

        public function toCheckpointDict() as Dictionary {
            var d = toPlanDict();
            d.put("pw", plannedWeightKg);
            d.put("cs", completedSets);
            d.put("cw", completedWarmupSets);
            d.put("dn", isDone);
            return d;
        }
    }

    class DayPlan {
        public var dayKey as String;   // Unique workout plan ID (e.g. "push_a", "full_body")
        public var title as String;
        public var warmupSec as Number;
        public var cooldownSec as Number;
        public var transitionRestSec as Number;
        public var exercises as Array<PlannedExercise>;
        public var isDeloadSession as Boolean;

        public function initialize(
            keyVal as String,
            titleVal as String,
            warmupVal as Number,
            cooldownVal as Number,
            transitionVal as Number,
            exList as Array<PlannedExercise>
        ) {
            dayKey = keyVal;
            title = titleVal;
            warmupSec = warmupVal;
            cooldownSec = cooldownVal;
            transitionRestSec = transitionVal;
            exercises = exList;
            isDeloadSession = false;
        }

        public function toPlanDict() as Dictionary {
            var exArr = [] as Array<Dictionary>;
            for (var i = 0; i < exercises.size(); i++) {
                exArr.add(exercises[i].toPlanDict());
            }
            return {
                "id" => dayKey,
                "title" => title,
                "warmupSec" => warmupSec,
                "cooldownSec" => cooldownSec,
                "transitionRestSec" => transitionRestSec,
                "exercises" => exArr
            };
        }

        public function toCheckpointDict() as Dictionary {
            var exArr = [] as Array<Dictionary>;
            for (var i = 0; i < exercises.size(); i++) {
                exArr.add(exercises[i].toCheckpointDict());
            }
            return {
                "id" => dayKey,
                "title" => title,
                "warmupSec" => warmupSec,
                "cooldownSec" => cooldownSec,
                "transitionRestSec" => transitionRestSec,
                "exercises" => exArr
            };
        }
    }

    class CompletedSet {
        public var exerciseIndex as Number;
        public var exerciseId as String;
        public var exerciseName as String;
        public var setNumber as Number;
        public var reps as Number;
        public var weightKg as Float;
        public var durationSec as Number;
        public var restBeforeSec as Number;
        public var bodyweight as Boolean;
        public var isWarmup as Boolean;
        public var timed as Boolean;

        public function initialize(
            exIdx as Number,
            exId as String,
            exName as String,
            setNum as Number,
            repsVal as Number,
            weightVal as Float,
            durSec as Number,
            restSecVal as Number,
            isBw as Boolean,
            isWu as Boolean,
            isTimed as Boolean
        ) {
            exerciseIndex = exIdx;
            exerciseId = exId;
            exerciseName = exName;
            setNumber = setNum;
            reps = repsVal;
            weightKg = weightVal;
            durationSec = durSec;
            restBeforeSec = restSecVal;
            bodyweight = isBw;
            isWarmup = isWu;
            timed = isTimed;
        }

        public function getVolume() as Float {
            if (isWarmup || bodyweight || timed || weightKg <= 0.0f) {
                return 0.0f;
            }
            return weightKg * reps.toFloat();
        }

        public function toLogDict() as Dictionary {
            return {
                "exIdx" => exerciseIndex,
                "exId" => exerciseId,
                "exName" => exerciseName,
                "set" => setNumber,
                "reps" => reps,
                "w" => weightKg,
                "dur" => durationSec,
                "rest" => restBeforeSec,
                "bw" => bodyweight,
                "wu" => isWarmup,
                "tm" => timed
            };
        }
    }

    class ScheduleBundle {
        public var goal as String;
        public var defaultRestSec as Number;
        public var transitionRestSec as Number;
        public var warmupSec as Number;
        public var cooldownSec as Number;
        public var catalog as Array<MachineDef>;
        public var catalogById as Dictionary<String, MachineDef>;
        public var days as Dictionary<String, DayPlan>;
        public var dayOrder as Array<String>;

        public function initialize() {
            goal = "fat_loss";
            defaultRestSec = 90;
            transitionRestSec = 120;
            warmupSec = 0;
            cooldownSec = 0;
            catalog = [] as Array<MachineDef>;
            catalogById = {} as Dictionary<String, MachineDef>;
            days = {} as Dictionary<String, DayPlan>;
            dayOrder = [] as Array<String>;
        }
    }
}