import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Lang;
import Toybox.SensorHistory;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.UserProfile;

/**
 * Watch-native Adaptive Coach: Biometric Readiness & Joint-Safe Double Progression.
 *
 * - Reads age, body weight, resting HR, recovery time, Body Battery, and stress directly
 *   from Garmin hardware APIs (zero manual entry required).
 * - Implements Double Progression (rep corridor -> muscle-specific weight step -> rep reset)
 *   with automatic joint protection for age 45+ and fat-loss/recomposition goals.
 * - Supports non-destructive Auto-Deload sessions when readiness is in ZONE_RED.
 */
module AdaptiveCoach {

    enum ReadinessZone {
        ZONE_GREEN = 0,
        ZONE_YELLOW = 1,
        ZONE_RED = 2
    }

    const STORAGE_KEY_ENABLED = "pref_adaptive_coach";
    const STORAGE_KEY_EX_PREFIX = "ac_ex_";

    // Optional test mock override
    var _mockActive as Boolean = false;
    var _mockAge as Number = 46;
    var _mockWeightKg as Float = 90.0f;
    var _mockBb as Number = 75;
    var _mockRecovH as Number = 4;
    var _mockStress as Number = 30;

    class BiometricSnapshot {
        public var age as Number;
        public var bodyWeightKg as Float;
        public var restingHr as Number;
        public var bodyBattery as Number;     // -1 if unavailable
        public var recoveryHours as Number;   // 0..96
        public var stress as Number;          // -1 if unavailable
        public var zone as ReadinessZone;

        public function initialize(
            ageVal as Number,
            wtVal as Float,
            rhrVal as Number,
            bbVal as Number,
            recVal as Number,
            stressVal as Number,
            zoneVal as ReadinessZone
        ) {
            age = ageVal;
            bodyWeightKg = wtVal;
            restingHr = rhrVal;
            bodyBattery = bbVal;
            recoveryHours = recVal;
            stress = stressVal;
            zone = zoneVal;
        }

        public function toLogDict() as Dictionary {
            var zStr = "yellow";
            if (zone == ZONE_GREEN) {
                zStr = "green";
            } else if (zone == ZONE_RED) {
                zStr = "red";
            }
            return {
                "age" => age,
                "wtKg" => bodyWeightKg,
                "bb" => bodyBattery,
                "recH" => recoveryHours,
                "stress" => stress,
                "zone" => zStr
            };
        }
    }

    class ExerciseSuggestion {
        public var exerciseIndex as Number;
        public var exerciseId as String;
        public var exerciseName as String;
        public var oldWeightKg as Float;
        public var newWeightKg as Float;
        public var oldReps as Number;
        public var newReps as Number;
        public var isMicroReset as Boolean;

        public function initialize(
            idx as Number,
            exId as String,
            exName as String,
            oldW as Float,
            newW as Float,
            oldR as Number,
            newR as Number,
            resetFlag as Boolean
        ) {
            exerciseIndex = idx;
            exerciseId = exId;
            exerciseName = exName;
            oldWeightKg = oldW;
            newWeightKg = newW;
            oldReps = oldR;
            newReps = newR;
            isMicroReset = resetFlag;
        }
    }

    public function setMockBiometrics(
        age as Number,
        weightKg as Float,
        bb as Number,
        recovH as Number,
        stress as Number
    ) as Void {
        _mockActive = true;
        _mockAge = age;
        _mockWeightKg = weightKg;
        _mockBb = bb;
        _mockRecovH = recovH;
        _mockStress = stress;
    }

    public function clearMockBiometrics() as Void {
        _mockActive = false;
    }

    public function isEnabled(bundleGoal as String) as Boolean {
        if (bundleGoal.equals("off")) {
            return false;
        }
        var stored = Application.Storage.getValue(STORAGE_KEY_ENABLED);
        if (stored instanceof Boolean) {
            return stored as Boolean;
        }
        try {
            var prop = Application.Properties.getValue("adaptiveCoach");
            if (prop instanceof Boolean) {
                return prop as Boolean;
            }
        } catch (ex) {
        }
        return true;
    }

    public function toggleEnabled() as Boolean {
        var next = !isEnabled("fat_loss");
        Application.Storage.setValue(STORAGE_KEY_ENABLED, next);
        try {
            Application.Properties.setValue("adaptiveCoach", next);
        } catch (ex) {
        }
        return next;
    }

    // Read live biometrics from Garmin hardware APIs (safe across all 44 supported models)
    public function getReadinessSnapshot() as BiometricSnapshot {
        if (_mockActive) {
            var mockZone = classifyZone(_mockBb, _mockRecovH, _mockStress);
            return new BiometricSnapshot(_mockAge, _mockWeightKg, 60, _mockBb, _mockRecovH, _mockStress, mockZone);
        }

        var age = 40;
        var bodyWeightKg = 80.0f;
        var restingHr = 60;
        var bb = -1;
        var recovH = 0;
        var stress = -1;

        try {
            if (Toybox has :UserProfile) {
                var prof = UserProfile.getProfile();
                if (prof != null) {
                    if ((prof has :birthYear) && prof.birthYear != null) {
                        var by = prof.birthYear as Number;
                        var curYear = Gregorian.info(Time.now(), Time.FORMAT_SHORT).year;
                        if (by > 1920 && curYear > by) {
                            age = curYear - by;
                        }
                    }
                    if ((prof has :weight) && prof.weight != null) {
                        var wGrams = prof.weight as Number;
                        if (wGrams > 25000) {
                            bodyWeightKg = wGrams.toFloat() / 1000.0f;
                        }
                    }
                    if ((prof has :restingHeartRate) && prof.restingHeartRate != null) {
                        var rhr = prof.restingHeartRate as Number;
                        if (rhr > 30 && rhr < 120) {
                            restingHr = rhr;
                        }
                    }
                }
            }
        } catch (ex1) {
        }

        try {
            if (Toybox has :ActivityMonitor) {
                var info = ActivityMonitor.getInfo();
                if (info != null && (info has :timeToRecovery) && info.timeToRecovery != null) {
                    var rh = info.timeToRecovery as Number;
                    if (rh >= 0) {
                        recovH = rh;
                    }
                }
            }
        } catch (ex2) {
        }

        try {
            if ((Toybox has :SensorHistory) && (SensorHistory has :getBodyBatteryHistory)) {
                var it = SensorHistory.getBodyBatteryHistory({ :period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST });
                if (it != null) {
                    var sample = it.next();
                    if (sample != null && sample.data != null) {
                        var val = (sample.data as Numeric).toNumber();
                        if (val >= 0 && val <= 100) {
                            bb = val;
                        }
                    }
                }
            }
        } catch (ex3) {
        }

        try {
            if ((Toybox has :SensorHistory) && (SensorHistory has :getStressHistory)) {
                var sit = SensorHistory.getStressHistory({ :period => 1, :order => SensorHistory.ORDER_NEWEST_FIRST });
                if (sit != null) {
                    var sSample = sit.next();
                    if (sSample != null && sSample.data != null) {
                        var sVal = (sSample.data as Numeric).toNumber();
                        if (sVal >= 0 && sVal <= 100) {
                            stress = sVal;
                        }
                    }
                }
            }
        } catch (ex4) {
        }

        var zone = classifyZone(bb, recovH, stress);
        return new BiometricSnapshot(age, bodyWeightKg, restingHr, bb, recovH, stress, zone);
    }

    public function classifyZone(bb as Number, recovH as Number, stress as Number) as ReadinessZone {
        if (recovH >= 28 || (bb >= 0 && bb < 35) || (stress >= 80)) {
            return ZONE_RED;
        }
        if (recovH <= 12 && (bb < 0 || bb >= 55) && (stress < 0 || stress <= 65)) {
            return ZONE_GREEN;
        }
        return ZONE_YELLOW;
    }

    // Tanaka HRmax (208 - 0.7 * age) * 78% threshold for rest auto-extension
    public function getHrRecoveryThresholdBpm(age as Number) as Number {
        var safeAge = (age >= 16 && age <= 95) ? age : 40;
        var hrMax = 208.0f - (0.7f * safeAge.toFloat());
        return ((hrMax * 0.78f) + 0.5f).toNumber();
    }

    // Lower bound of the Double Progression rep corridor for a given top targetReps
    public function getCorridorMinReps(topReps as Number) as Number {
        if (topReps >= 18) {
            return topReps - 4;
        } else if (topReps >= 12) {
            return topReps - 3;
        } else if (topReps >= 6) {
            return topReps - 2;
        }
        return (topReps > 1) ? (topReps - 1) : 1;
    }

    // Muscle-group and load-aware weight increment (canonical kg, rounded to 0.5 kg)
    public function isSmallMuscleGroup(group as String) as Boolean {
        return group.equals("Arms") || group.equals("Руки") || group.equals("Ramiona")
            || group.equals("Arme") || group.equals("Brazos") || group.equals("Bras")
            || group.equals("Shoulders") || group.equals("Плечи") || group.equals("Barki")
            || group.equals("Schultern") || group.equals("Hombros") || group.equals("Épaules");
    }

    public function isLegGroup(group as String) as Boolean {
        return group.equals("Legs") || group.equals("Ноги") || group.equals("Nogi")
            || group.equals("Beine") || group.equals("Piernas") || group.equals("Jambes");
    }

    public function getWeightStepKg(group as String, currentWeightKg as Float) as Float {
        if (currentWeightKg < 16.0f || isSmallMuscleGroup(group)) {
            return 1.0f;
        }
        if (isLegGroup(group) && currentWeightKg >= 40.0f) {
            return 5.0f;
        }
        return 2.5f;
    }

    function roundHalfKg(val as Float) as Float {
        var doubled = ((val * 2.0f) + 0.5f).toNumber();
        if (doubled < 1) {
            return 0.5f;
        }
        return doubled.toFloat() / 2.0f;
    }

    // Required clean sessions hitting topReps before increasing weight
    public function getRequiredStreak(age as Number, goal as String, group as String) as Number {
        if (age >= 45 || goal.equals("fat_loss") || isSmallMuscleGroup(group)) {
            return 2;
        }
        return 1;
    }

    /**
     * Records completed session results per exercise into compact persistent history (`ac_ex_<id>`).
     * Skips recording streaks on Auto-Deload sessions so light recovery days never penalize progress.
     */
    public function recordWorkoutOutcome(
        plan as WorkoutModels.DayPlan,
        completedSets as Array<WorkoutModels.CompletedSet>
    ) as Void {
        if (plan.isDeloadSession) {
            return;
        }

        var nowTs = Time.now().value();
        for (var i = 0; i < plan.exercises.size(); i++) {
            var ex = plan.exercises[i];
            if (ex.timed) {
                continue;
            }

            var workCount = 0;
            var allHitTop = true;
            var anyBelowMin = false;
            var maxUsedWeight = ex.weightKg;
            var minCorridor = getCorridorMinReps(ex.targetReps);

            for (var s = 0; s < completedSets.size(); s++) {
                var cs = completedSets[s];
                if (!cs.isWarmup && cs.exerciseId.equals(ex.id)) {
                    workCount += 1;
                    if (cs.weightKg > maxUsedWeight) {
                        maxUsedWeight = cs.weightKg;
                    }
                    if (cs.reps < ex.targetReps) {
                        allHitTop = false;
                    }
                    if (cs.reps < minCorridor) {
                        anyBelowMin = true;
                    }
                }
            }

            if (workCount < ex.targetSets) {
                continue;
            }

            var prev = loadExerciseState(ex.id);
            var cleanStreak = WorkoutModels.parseNum(prev, "s", 0);
            var failStreak = WorkoutModels.parseNum(prev, "f", 0);
            var prevWeight = WorkoutModels.parseFloat(prev, "w", maxUsedWeight);

            // Reset streak if user manually changed weight since last session
            if (!ex.bodyweight && ((maxUsedWeight - prevWeight > 0.4f) || (prevWeight - maxUsedWeight > 0.4f))) {
                cleanStreak = 0;
                failStreak = 0;
            }

            if (allHitTop) {
                cleanStreak += 1;
                failStreak = 0;
            } else if (anyBelowMin) {
                failStreak += 1;
                cleanStreak = 0;
            } else {
                // Solid mid-corridor session: keep progress alive without resetting to zero
                failStreak = 0;
            }

            var updated = {
                "w" => maxUsedWeight,
                "r" => ex.targetReps,
                "s" => cleanStreak,
                "f" => failStreak,
                "ts" => nowTs
            };
            try {
                Application.Storage.setValue(STORAGE_KEY_EX_PREFIX + ex.id, updated as Application.Storage.ValueType);
            } catch (exStore) {
            }
        }
    }

    public function loadExerciseState(exerciseId as String) as Dictionary {
        var raw = Application.Storage.getValue(STORAGE_KEY_EX_PREFIX + exerciseId);
        if (raw instanceof Dictionary) {
            return raw as Dictionary;
        }
        return {};
    }

    /**
     * Evaluates a session plan against current Readiness + Goal + History to produce
     * concrete progression or micro-reset suggestions (only offered in ZONE_GREEN).
     */
    public function computePlanSuggestions(
        plan as WorkoutModels.DayPlan,
        snap as BiometricSnapshot,
        goal as String
    ) as Array<ExerciseSuggestion> {
        var out = [] as Array<ExerciseSuggestion>;
        if (!isEnabled(goal) || goal.equals("maintenance")) {
            return out;
        }
        if (snap.zone != ZONE_GREEN) {
            return out;
        }

        for (var i = 0; i < plan.exercises.size(); i++) {
            var ex = plan.exercises[i];
            if (ex.timed) {
                continue;
            }
            var st = loadExerciseState(ex.id);
            var cleanStreak = WorkoutModels.parseNum(st, "s", 0);
            var failStreak = WorkoutModels.parseNum(st, "f", 0);
            var reqStreak = getRequiredStreak(snap.age, goal, ex.group);

            if (cleanStreak >= reqStreak) {
                if (ex.bodyweight) {
                    out.add(new ExerciseSuggestion(i, ex.id, ex.name, 0.0f, 0.0f, ex.targetReps, ex.targetReps + 2, false));
                } else if (ex.weightKg > 0.0f) {
                    var step = getWeightStepKg(ex.group, ex.weightKg);
                    var nextW = roundHalfKg(ex.weightKg + step);
                    var resetReps = getCorridorMinReps(ex.targetReps);
                    out.add(new ExerciseSuggestion(i, ex.id, ex.name, ex.weightKg, nextW, ex.targetReps, resetReps, false));
                }
            } else if (failStreak >= 2 && !ex.bodyweight && ex.weightKg >= 10.0f) {
                var reducedW = roundHalfKg(ex.weightKg * 0.95f);
                if (reducedW < ex.weightKg) {
                    out.add(new ExerciseSuggestion(i, ex.id, ex.name, ex.weightKg, reducedW, ex.targetReps, ex.targetReps, true));
                }
            }
        }
        return out;
    }

    /**
     * Applies user-confirmed progression suggestions to the active session plan
     * and resets the consumed streaks so the next cycle starts fresh at the new load.
     */
    public function applySuggestions(
        plan as WorkoutModels.DayPlan,
        suggestions as Array<ExerciseSuggestion>,
        syncService as SyncService
    ) as Void {
        var nowTs = Time.now().value();
        for (var i = 0; i < suggestions.size(); i++) {
            var sug = suggestions[i];
            if (sug.exerciseIndex >= 0 && sug.exerciseIndex < plan.exercises.size()) {
                var ex = plan.exercises[sug.exerciseIndex];
                if (!ex.bodyweight && sug.newWeightKg > 0.0f) {
                    ex.weightKg = sug.newWeightKg;
                    ex.plannedWeightKg = sug.newWeightKg;
                    syncService.saveWorkingWeight(ex.id, sug.newWeightKg);
                }
                ex.targetReps = sug.newReps;

                var resetDict = {
                    "w" => ex.weightKg,
                    "r" => ex.targetReps,
                    "s" => 0,
                    "f" => 0,
                    "ts" => nowTs
                };
                try {
                    Application.Storage.setValue(STORAGE_KEY_EX_PREFIX + ex.id, resetDict as Application.Storage.ValueType);
                } catch (exStore) {
                }
            }
        }
    }

    /**
     * Applies temporary Auto-Deload (-1 working set min 2, -10% weight) to today's session ONLY.
     * Does NOT overwrite saved working weights or progression streaks in Storage!
     */
    public function applyDeloadToSession(plan as WorkoutModels.DayPlan) as Void {
        plan.isDeloadSession = true;
        for (var i = 0; i < plan.exercises.size(); i++) {
            var ex = plan.exercises[i];
            if (ex.targetSets > 2) {
                ex.targetSets = ex.targetSets - 1;
            }
            if (!ex.bodyweight && !ex.timed && ex.weightKg >= 5.0f) {
                var lightW = roundHalfKg(ex.weightKg * 0.90f);
                ex.weightKg = lightW;
                ex.plannedWeightKg = lightW;
            }
        }
    }

    // Compact status line for LaunchMenuView (e.g. "BB 76 · 4h · READY+")
    public function formatLaunchBadge(snap as BiometricSnapshot) as String {
        var zLbl = I18n.str(Rez.Strings.CoachBadgeYellow);
        if (snap.zone == ZONE_GREEN) {
            zLbl = I18n.str(Rez.Strings.CoachBadgeGreen);
        } else if (snap.zone == ZONE_RED) {
            zLbl = I18n.str(Rez.Strings.CoachBadgeRed);
        }
        var parts = "";
        if (snap.bodyBattery >= 0) {
            parts = "BB " + snap.bodyBattery.format("%d") + " · ";
        }
        if (snap.recoveryHours > 0) {
            parts = parts + snap.recoveryHours.format("%d") + "h · ";
        }
        return parts + zLbl;
    }

    public function getGoalLabel(goal as String) as String {
        if (goal.equals("hypertrophy")) {
            return I18n.str(Rez.Strings.CoachGoalHyper);
        } else if (goal.equals("maintenance")) {
            return I18n.str(Rez.Strings.CoachGoalMaint);
        }
        return I18n.str(Rez.Strings.CoachGoalFatLoss);
    }
}
