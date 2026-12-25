import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class SummaryView extends WatchUi.View {

    private var _workoutView as MainWorkoutView;
    private var _discardPending as Boolean = false;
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

    public function onShow() as Void {
        if (_discardPending) {
            _discardPending = false;
            _workoutView.finalizeDiscard();
            _workoutView.returnToLaunchScreen();
        }
    }

    public function requestDiscard() as Void {
        _discardPending = true;
    }

    public function getHeight() as Number {
        return _h;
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
        dc.drawText(_cx, (_h * 12) / 100, Graphics.FONT_XTINY, "ИТОГИ", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 21) / 100, Graphics.FONT_SMALL, plan.title, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - 95, (_h * 28) / 100, _cx + 95, (_h * 28) / 100);

        // Total duration hero
        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 38) / 100, Graphics.FONT_NUMBER_MILD, totalTime, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Stats breakdown
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            _cx,
            (_h * 50) / 100,
            Graphics.FONT_SMALL,
            "Упр: " + doneEx.format("%d") + "/" + totalEx.format("%d") + " · Сеты: " + sets.format("%d"),
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(
            _cx,
            (_h * 60) / 100,
            Graphics.FONT_SMALL,
            "Повт: " + reps.format("%d") + " · " + volume.format("%.0f") + " kg",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER
        );

        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - 90, (_h * 68) / 100, _cx + 90, (_h * 68) / 100);

        // Save / Discard prompts sized strictly inside the 280x280 circular chord
        dc.setColor(0x00EE00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 76) / 100, Graphics.FONT_TINY, "START: Сохранить", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(0xFF5555, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 86) / 100, Graphics.FONT_XTINY, "DN: Discard", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class SummaryDelegate extends WatchUi.BehaviorDelegate {

    private var _workoutView as MainWorkoutView;
    private var _summaryView as SummaryView;

    public function initialize(workoutView as MainWorkoutView, summaryView as SummaryView) {
        BehaviorDelegate.initialize();
        _workoutView = workoutView;
        _summaryView = summaryView;
    }

    // START: Save FIT session and switch directly back to LaunchMenuView
    public function onSelect() as Boolean {
        _workoutView.finalizeSave();
        _workoutView.returnToLaunchScreen();
        return true;
    }

    // DOWN: Prompt before discarding workout
    public function onNextPage() as Boolean {
        promptDiscard();
        return true;
    }

    // BACK: Return to the live workout in case user wasn't ready to finish
    public function onBack() as Boolean {
        _workoutView.resumeFromSummary();
        WatchUi.switchToView(
            _workoutView,
            new MainWorkoutDelegate(_workoutView, _workoutView.getSyncService()),
            WatchUi.SLIDE_RIGHT
        );
        return true;
    }

    // Touchscreen support: tap green Save area (68%..82%) or red Discard area (>82%)
    public function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var coords = clickEvent.getCoordinates();
        var y = coords[1];
        var h = _summaryView.getHeight();
        if (y >= (h * 82) / 100) {
            promptDiscard();
            return true;
        } else if (y >= (h * 68) / 100) {
            return onSelect();
        }
        return false;
    }

    private function promptDiscard() as Void {
        var confirmMenu = new WatchUi.Menu2({ :title => "Удалить? (Discard)" });
        confirmMenu.addItem(new WatchUi.MenuItem("Нет — вернуться", "Назад к итогам", :cancel_discard, null));
        confirmMenu.addItem(new WatchUi.MenuItem("ДА — Discard", "Удалить без сохр.", :confirm_discard, null));
        WatchUi.pushView(confirmMenu, new SummaryDiscardDelegate(_summaryView), WatchUi.SLIDE_UP);
    }
}

class SummaryDiscardDelegate extends WatchUi.Menu2InputDelegate {

    private var _summaryView as SummaryView;

    public function initialize(summaryView as SummaryView) {
        Menu2InputDelegate.initialize();
        _summaryView = summaryView;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        if (item.getId() == :confirm_discard) {
            _summaryView.requestDiscard();
        }
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
