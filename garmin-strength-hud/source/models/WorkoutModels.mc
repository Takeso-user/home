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
            }
        }
        return fallback;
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

    // Format weight compactly (e.g. "50 kg", "17.5 kg", or "Собств.")
    function formatWeight(weightKg as Float, isBodyweight as Boolean) as String {
        if (isBodyweight) {
            return "Собств.";
        }
        if (weightKg <= 0.0f) {
            return "-- kg";
        }
        var tenths = ((weightKg * 10.0f) + 0.5f).toNumber();
        if ((tenths % 10) == 0) {
            return (tenths / 10).format("%d") + " kg";
        }
        return weightKg.format("%.1f") + " kg";
    }

    // Deterministic positive 31-bit hash for FIT contributor exercise ID
    function hashExerciseId(id as String) as Number {
        return (id.hashCode() & 0x7FFFFFFF);
    }

    // Convert Garmin day_of_week (1=Sun, 2=Mon..7=Sat) to ISO day key ("1"=Mon.."7"=Sun)
    function getTodayIsoDayKey() as String {
        var info = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var dow = info.day_of_week;
        var iso = 1;
        if (dow instanceof Number) {
            iso = (dow == 1) ? 7 : (dow - 1);
        }
        return iso.format("%d");
    }

    class MachineDef {
        public var id as String;
        public var name as String;
        public var group as String;
        public var defaultWeight as Float;
        public var unilateral as Boolean;
        public var bodyweight as Boolean;

        public function initialize(
            idVal as String,
            nameVal as String,
            groupVal as String,
            weightVal as Float,
            unilateralVal as Boolean,
            bodyweightVal as Boolean
        ) {
            id = idVal;
            name = nameVal;
            group = groupVal;
            defaultWeight = weightVal;
            unilateral = unilateralVal;
            bodyweight = bodyweightVal;
        }
    }

    class PlannedExercise {
        public var id as String;
        public var name as String;
        public var group as String;
        public var targetSets as Number;
        public var targetReps as Number;
        public var weightKg as Float;
        public var restSec as Number;
        public var unilateral as Boolean;
        public var bodyweight as Boolean;
        public var completedSets as Number;
        public var isDone as Boolean;

        public function initialize(
            idVal as String,
            nameVal as String,
            groupVal as String,
            setsVal as Number,
            repsVal as Number,
            weightVal as Float,
            restVal as Number,
            unilateralVal as Boolean,
            bodyweightVal as Boolean
        ) {
            id = idVal;
            name = nameVal;
            group = groupVal;
            targetSets = setsVal;
            targetReps = repsVal;
            weightKg = weightVal;
            restSec = restVal;
            unilateral = unilateralVal;
            bodyweight = bodyweightVal;
            completedSets = 0;
            isDone = false;
        }
    }

    class DayPlan {
        public var dayKey as String;
        public var title as String;
        public var warmupSec as Number;
        public var cooldownSec as Number;
        public var transitionRestSec as Number;
        public var exercises as Array<PlannedExercise>;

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

        public function initialize(
            exIdx as Number,
            exId as String,
            exName as String,
            setNum as Number,
            repsVal as Number,
            weightVal as Float,
            durSec as Number,
            restSecVal as Number,
            isBw as Boolean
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
        }

        public function getVolume() as Float {
            if (bodyweight || weightKg <= 0.0f) {
                return 0.0f;
            }
            return weightKg * reps.toFloat();
        }
    }

    class ScheduleBundle {
        public var defaultRestSec as Number;
        public var transitionRestSec as Number;
        public var warmupSec as Number;
        public var cooldownSec as Number;
        public var catalog as Array<MachineDef>;
        public var catalogById as Dictionary<String, MachineDef>;
        public var days as Dictionary<String, DayPlan>;
        public var dayOrder as Array<String>;

        public function initialize() {
            defaultRestSec = 90;
            transitionRestSec = 240;
            warmupSec = 600;
            cooldownSec = 900;
            catalog = [] as Array<MachineDef>;
            catalogById = {} as Dictionary<String, MachineDef>;
            days = {} as Dictionary<String, DayPlan>;
            dayOrder = [] as Array<String>;
        }
    }
}
