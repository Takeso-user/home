import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class SummaryView extends WatchUi.View {

    private var _workoutView as MainWorkoutView;
    private var _cx as Number = 140;
    private var _h as Number = 280;
    private var _r as Number = 140;

    public function initialize(workoutView as MainWorkoutView) {
        View.initialize();
        _workoutView = workoutView;
    }

    public function onLayout(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        _h = dc.getHeight();
        _cx = w / 2;
        _r = (w < _h ? w : _h) / 2;
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Outer green summary ring
        dc.setPenWidth(4);
        dc.setColor(0x00CC55, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_cx, _h / 2, _r - 4);
        dc.setPenWidth(1);

        var plan = _workoutView.getPlan();
        var totalTime = WorkoutModels.formatDuration(_workoutView.getTotalWorkoutSec());
        var doneEx = _workoutView.getCompletedExerciseCount();
        var totalEx = plan.exercises.size();
        var sets = _workoutView.getTotalSets();
        var reps = _workoutView.getTotalReps();
        var volume = _workoutView.getTotalVolumeKg();

        dc.setColor(0x00DD66, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 11) / 100, Graphics.FONT_XTINY, "ИТОГИ ТРЕНИРОВКИ", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 20) / 100, Graphics.FONT_SMALL, plan.title, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - 95, (_h * 27) / 100, _cx + 95, (_h * 27) / 100);

        // Total duration hero
        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 37) / 100, Graphics.FONT_NUMBER_MILD, totalTime, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Stats breakdown
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            _cx,
            (_h * 50) / 100,
            Graphics.FONT_SMALL,
            "Упр: " + doneEx.format("%d") + "/" + totalEx.format("%d") + "  ·  Сеты: " + sets.format("%d"),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            _cx,
            (_h * 60) / 100,
            Graphics.FONT_SMALL,
            "Повт: " + reps.format("%d") + "  ·  " + volume.format("%.0f") + " kg",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - 95, (_h * 69) / 100, _cx + 95, (_h * 69) / 100);

        // Save / Discard prompts
        dc.setColor(0x00EE00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 77) / 100, Graphics.FONT_SMALL, "START: Сохранить FIT", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0xFF5555, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 87) / 100, Graphics.FONT_XTINY, "DOWN: Discard · BACK: Назад", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class SummaryDelegate extends WatchUi.BehaviorDelegate {

    private var _workoutView as MainWorkoutView;

    public function initialize(workoutView as MainWorkoutView) {
        BehaviorDelegate.initialize();
        _workoutView = workoutView;
    }

    // START: Save FIT session and return to Launch screen
    public function onSelect() as Boolean {
        _workoutView.finalizeSave();
        // Pop SummaryView and MainWorkoutView back to LaunchMenuView
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    // DOWN: Prompt before discarding workout
    public function onNextPage() as Boolean {
        var dialog = new WatchUi.Confirmation("Удалить тренировку?");
        WatchUi.pushView(dialog, new DiscardConfirmDelegate(_workoutView), WatchUi.SLIDE_UP);
        return true;
    }

    // BACK: Return to workout in case user wasn't ready to finish
    public function onBack() as Boolean {
        _workoutView.resumeFromSummary();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }
}

class DiscardConfirmDelegate extends WatchUi.ConfirmationDelegate {

    private var _workoutView as MainWorkoutView;

    public function initialize(workoutView as MainWorkoutView) {
        ConfirmationDelegate.initialize();
        _workoutView = workoutView;
    }

    public function onResponse(response as WatchUi.Confirm) as Boolean {
        if (response == WatchUi.CONFIRM_YES) {
            _workoutView.finalizeDiscard();
            // Pop SummaryView and MainWorkoutView (Confirmation pops itself automatically)
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
        }
        return true;
    }
}
