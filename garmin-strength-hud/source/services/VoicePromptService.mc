import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// Protocol v2 Voice Coach emitter: sends compact structured `voice_event` payloads
// to the iOS / Android Companion App over BLE. Companion generates localized TTS
// phrases (EN / RU / PL) with Audio Ducking. Watch stays strictly vibrate-only.
class VoicePromptService {

    private var _enabled as Boolean = false;
    private var _syncService as SyncService;

    public function initialize(enabled as Boolean, syncService as SyncService) {
        _enabled = enabled;
        _syncService = syncService;
    }

    public function isEnabled() as Boolean {
        return _enabled;
    }

    public function setEnabled(enabled as Boolean) as Void {
        _enabled = enabled;
    }

    private function emit(eventName as String, extra as Dictionary) as Void {
        if (!_enabled) {
            return;
        }
        // Respect half-duplex discipline during active Phone->Watch plan transfer
        if (_syncService.isBleSyncInProgress()) {
            return;
        }

        var payload = {
            "v" => 2,
            "type" => "voice_event",
            "event" => eventName,
            "unit" => I18n.getUnitCode(),
            "ts" => Time.now().value()
        } as Dictionary;

        var keys = extra.keys();
        for (var i = 0; i < keys.size(); i++) {
            var k = keys[i];
            payload.put(k, extra.get(k));
        }

        System.println("[VOICE_V2:" + eventName + "] " + payload.toString());
        _syncService.enqueueBleSend(payload);
    }

    // --- High-level Protocol v2 structured event builders ---

    public function sayWorkoutStart(plan as WorkoutModels.DayPlan) as Void {
        var firstEx = (plan.exercises.size() > 0) ? plan.exercises[0].name : "";
        emit("workout_start", {
            "exName" => plan.title,
            "nextEx" => firstEx,
            "targetSec" => plan.warmupSec
        });
    }

    public function sayTransition(nextEx as WorkoutModels.PlannedExercise?, toCooldown as Boolean, sec as Number) as Void {
        if (toCooldown) {
            emit("transition", {
                "toCooldown" => true,
                "restSec" => sec
            });
            return;
        }
        if (nextEx != null) {
            emit("transition", {
                "toCooldown" => false,
                "restSec" => sec,
                "exName" => nextEx.name,
                "sets" => nextEx.targetSets,
                "reps" => nextEx.targetReps,
                "weightKg" => nextEx.weightKg,
                "bw" => nextEx.bodyweight,
                "isTimed" => nextEx.timed,
                "targetSec" => nextEx.targetSec
            });
        }
    }

    public function saySetStart(ex as WorkoutModels.PlannedExercise, setNum as Number, totalSets as Number, isWarmup as Boolean) as Void {
        emit("set_start", {
            "exName" => ex.name,
            "set" => setNum,
            "sets" => totalSets,
            "isWarmup" => isWarmup,
            "isTimed" => ex.timed,
            "targetSec" => ex.targetSec
        });
    }

    public function saySwitchArm() as Void {
        emit("switch_arm", {});
    }

    public function saySupersetNext(nextEx as WorkoutModels.PlannedExercise) as Void {
        var nextSet = nextEx.isInWarmupSet() ? (nextEx.completedWarmupSets + 1) : (nextEx.completedSets + 1);
        var total = nextEx.isInWarmupSet() ? nextEx.warmupSets : nextEx.targetSets;
        emit("superset_next", {
            "exName" => nextEx.name,
            "set" => nextSet,
            "sets" => total,
            "isWarmup" => nextEx.isInWarmupSet()
        });
    }

    public function sayRestStart(restSec as Number, completedSet as Number, targetSets as Number, isWarmup as Boolean) as Void {
        emit("rest_start", {
            "restSec" => restSec,
            "set" => completedSet,
            "sets" => targetSets,
            "isWarmup" => isWarmup
        });
    }

    public function sayWarn10(state as WorkoutModels.WorkoutState, ex as WorkoutModels.PlannedExercise?) as Void {
        var extra = {} as Dictionary;
        if (ex != null) {
            var nextSet = ex.isInWarmupSet() ? (ex.completedWarmupSets + 1) : (ex.completedSets + 1);
            var total = ex.isInWarmupSet() ? ex.warmupSets : ex.targetSets;
            extra.put("exName", ex.name);
            extra.put("set", nextSet);
            extra.put("sets", total);
            extra.put("isTimed", (state == WorkoutModels.STATE_ACTIVE_SET && ex.timed));
        }
        emit("warn_10s", extra);
    }

    public function sayTimerDone(state as WorkoutModels.WorkoutState, ex as WorkoutModels.PlannedExercise?) as Void {
        if (state == WorkoutModels.STATE_ACTIVE_SET && ex != null) {
            emit("set_timer_done", { "exName" => ex.name });
        } else if (state == WorkoutModels.STATE_REST && ex != null) {
            var nextSet = ex.isInWarmupSet() ? (ex.completedWarmupSets + 1) : (ex.completedSets + 1);
            var total = ex.isInWarmupSet() ? ex.warmupSets : ex.targetSets;
            emit("rest_done", {
                "exName" => ex.name,
                "set" => nextSet,
                "sets" => total,
                "isWarmup" => ex.isInWarmupSet()
            });
        } else if (state == WorkoutModels.STATE_TRANSITION && ex != null) {
            emit("transition_done", { "exName" => ex.name });
        } else if (state == WorkoutModels.STATE_WARMUP) {
            emit("warmup_done", {});
        } else if (state == WorkoutModels.STATE_COOLDOWN) {
            emit("cooldown_done", {});
        }
    }

    public function sayFreeRestMinute(elapsedSec as Number) as Void {
        emit("rest_minute", { "restSec" => elapsedSec });
    }

    public function sayPause(paused as Boolean) as Void {
        emit(paused ? "pause" : "resume", {});
    }

    public function sayWorkoutDone(totalSets as Number, totalVolumeKg as Float) as Void {
        emit("workout_done", {
            "totalSets" => totalSets,
            "totalVolKg" => totalVolumeKg
        });
    }
}