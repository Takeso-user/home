import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

class VoiceTransmitListener extends Communications.ConnectionListener {

    private var _service as VoicePromptService;

    public function initialize(service as VoicePromptService) {
        ConnectionListener.initialize();
        _service = service;
    }

    public function onComplete() as Void {
        _service.onTransmitDone(true);
    }

    public function onError() as Void {
        _service.onTransmitDone(false);
    }
}

// Sends structured Russian TTS voice prompt events to a companion phone app
// over Bluetooth using Communications.transmit(). Watch itself stays vibrate-only.
class VoicePromptService {

    private var _enabled as Boolean = true;
    private var _inFlight as Boolean = false;
    private var _listener as VoiceTransmitListener?;

    public function initialize(enabled as Boolean) {
        _enabled = enabled;
        _listener = new VoiceTransmitListener(self);
    }

    public function isEnabled() as Boolean {
        return _enabled;
    }

    public function setEnabled(enabled as Boolean) as Void {
        _enabled = enabled;
    }

    public function onTransmitDone(success as Boolean) as Void {
        _inFlight = false;
    }

    public function speak(eventName as String, text as String) as Void {
        if (!_enabled || text.length() == 0) {
            return;
        }
        // Visible in Garmin simulator console for live verification
        System.println("[VOICE:" + eventName + "] " + text);

        if (!(Communications has :transmit)) {
            return;
        }
        if (!System.getDeviceSettings().phoneConnected) {
            return;
        }
        if (_inFlight) {
            return;
        }

        var listener = _listener;
        if (listener == null) {
            return;
        }

        var payload = {
            "v" => 1,
            "type" => "voice_prompt",
            "event" => eventName,
            "lang" => "ru-RU",
            "text" => text,
            "ts" => Time.now().value()
        };

        _inFlight = true;
        try {
            Communications.transmit(payload, null, listener);
        } catch (ex) {
            _inFlight = false;
        }
    }

    // --- High-level Russian gym voice prompt builders ---

    public function sayWorkoutStart(plan as WorkoutModels.DayPlan) as Void {
        if (plan.warmupSec > 0) {
            speak("workout_start", "Начинаем тренировку. " + plan.title + ". Разминка " + (plan.warmupSec / 60).format("%d") + " минут.");
        } else if (plan.exercises.size() > 0) {
            var ex = plan.exercises[0];
            speak("workout_start", "Начинаем тренировку. " + plan.title + ". Первое упражнение: " + ex.name + ".");
        } else {
            speak("workout_start", "Начинаем свободную тренировку.");
        }
    }

    public function sayTransition(nextEx as WorkoutModels.PlannedExercise?, toCooldown as Boolean, sec as Number) as Void {
        var mins = sec / 60;
        if (toCooldown) {
            speak("transition", "Все упражнения выполнены. Переход " + mins.format("%d") + " минуты к заминке.");
            return;
        }
        if (nextEx != null) {
            var wPart = nextEx.bodyweight
                ? "собственный вес"
                : ((nextEx.weightKg > 0.0f) ? (formatWeightSpoken(nextEx.weightKg) + " килограммов") : "");
            var msg = "Переход " + mins.format("%d") + " минуты. Следующее: " + nextEx.name
                + ", " + nextEx.targetSets.format("%d") + " по " + nextEx.targetReps.format("%d");
            if (wPart.length() > 0) {
                msg = msg + ", " + wPart;
            }
            speak("transition", msg + ".");
        }
    }

    public function saySetStart(ex as WorkoutModels.PlannedExercise, setNum as Number) as Void {
        var msg = "Подход " + setNum.format("%d") + " из " + ex.targetSets.format("%d") + ". " + ex.name + ".";
        speak("set_start", msg);
    }

    public function saySwitchArm() as Void {
        speak("switch_arm", "Смена руки. Вторая рука без паузы.");
    }

    public function sayRestStart(restSec as Number, completedSet as Number, targetSets as Number) as Void {
        var nextSet = completedSet + 1;
        speak("rest_start", "Подход " + completedSet.format("%d") + " завершен. Отдых " + formatSecSpoken(restSec) + ". Далее подход " + nextSet.format("%d") + " из " + targetSets.format("%d") + ".");
    }

    public function sayWarn10(state as WorkoutModels.WorkoutState, ex as WorkoutModels.PlannedExercise?) as Void {
        if (state == WorkoutModels.STATE_REST && ex != null) {
            var nextSet = ex.completedSets + 1;
            speak("warn_10s", "Осталось 10 секунд. Готовься к подходу " + nextSet.format("%d") + " из " + ex.targetSets.format("%d") + ".");
        } else if (state == WorkoutModels.STATE_TRANSITION && ex != null) {
            speak("warn_10s", "Осталось 10 секунд. Следующее упражнение: " + ex.name + ".");
        } else {
            speak("warn_10s", "Осталось 10 секунд.");
        }
    }

    public function sayTimerDone(state as WorkoutModels.WorkoutState, ex as WorkoutModels.PlannedExercise?) as Void {
        if (state == WorkoutModels.STATE_REST && ex != null) {
            var nextSet = ex.completedSets + 1;
            speak("rest_done", "Отдых окончен. Подход " + nextSet.format("%d") + " из " + ex.targetSets.format("%d") + ".");
        } else if (state == WorkoutModels.STATE_TRANSITION && ex != null) {
            speak("transition_done", "Переход окончен. Начинаем " + ex.name + ".");
        } else if (state == WorkoutModels.STATE_WARMUP) {
            speak("warmup_done", "Разминка окончена.");
        } else if (state == WorkoutModels.STATE_COOLDOWN) {
            speak("cooldown_done", "Заминка окончена.");
        }
    }

    public function sayFreeRestMinute(elapsedSec as Number) as Void {
        var mins = elapsedSec / 60;
        speak("rest_minute", "Отдых " + mins.format("%d") + " минут.");
    }

    public function sayPause(paused as Boolean) as Void {
        speak(paused ? "pause" : "resume", paused ? "Пауза." : "Продолжаем тренировку.");
    }

    public function sayWorkoutDone(totalSets as Number, totalVolumeKg as Float) as Void {
        speak("workout_done", "Тренировка завершена. Выполнено подходов: " + totalSets.format("%d") + ". Тоннаж " + totalVolumeKg.format("%.0f") + " килограммов.");
    }

    private function formatSecSpoken(sec as Number) as String {
        var mins = sec / 60;
        var rem = sec % 60;
        if (mins > 0 && rem > 0) {
            return mins.format("%d") + " мин " + rem.format("%d") + " сек";
        } else if (mins > 0) {
            return mins.format("%d") + " мин";
        }
        return rem.format("%d") + " сек";
    }

    private function formatWeightSpoken(w as Float) as String {
        var tenths = ((w * 10.0f) + 0.5f).toNumber();
        if ((tenths % 10) == 0) {
            return (tenths / 10).format("%d");
        }
        return w.format("%.1f");
    }
}
