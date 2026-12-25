import Toybox.Lang;
import Toybox.WatchUi;

class LaunchMenuDelegate extends WatchUi.BehaviorDelegate {

    private var _view as LaunchMenuView;
    private var _syncService as SyncService;

    public function initialize(view as LaunchMenuView, syncService as SyncService) {
        BehaviorDelegate.initialize();
        _view = view;
        _syncService = syncService;
    }

    // START: Launch the currently displayed workout day in 1 click
    public function onSelect() as Boolean {
        startWorkoutForDay(_view.getSelectedDayKey());
        return true;
    }

    // UP: Cycle to previous day (Day 1..6 + Free) right on the Launch screen!
    public function onPreviousPage() as Boolean {
        _view.selectPrevDay();
        return true;
    }

    // DOWN: Cycle to next day (Day 1..6 + Free) right on the Launch screen!
    public function onNextPage() as Boolean {
        _view.selectNextDay();
        return true;
    }

    // MENU (long-press UP): Open Settings, Full Day List, and JSON Sync
    public function onMenu() as Boolean {
        openLaunchOptionsMenu();
        return true;
    }

    // Touchscreen support (including mouse clicks in the Garmin simulator):
    // Top 28% = Prev day, Bottom 22% = Next day, 74%..88% = Menu/Sync, Center = Start workout
    public function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var coords = clickEvent.getCoordinates();
        var y = coords[1];
        var h = _view.getHeight();
        if (y < (h * 26) / 100) {
            _view.selectPrevDay();
        } else if (y > (h * 86) / 100) {
            _view.selectNextDay();
        } else if (y > (h * 76) / 100) {
            openLaunchOptionsMenu();
        } else {
            startWorkoutForDay(_view.getSelectedDayKey());
        }
        return true;
    }

    public function startWorkoutForDay(dayKey as String) as Void {
        var plan = _syncService.createSessionPlan(dayKey);
        var workoutView = new MainWorkoutView(plan, _syncService);
        var workoutDelegate = new MainWorkoutDelegate(workoutView, _syncService);
        WatchUi.switchToView(workoutView, workoutDelegate, WatchUi.SLIDE_LEFT);
    }

    public function triggerSync() as Void {
        _view.setStatusMessage("Синхронизация...", false);
        _syncService.syncFromWeb(method(:onSyncComplete));
    }

    public function onSyncComplete(success as Boolean, message as String) as Void {
        if (success) {
            _view.refreshFromBundle();
        }
        _view.setStatusMessage(message, !success);
    }

    private function openLaunchOptionsMenu() as Void {
        var menu = new WatchUi.Menu2({ :title => "Strength HUD" });
        var bundle = _syncService.getBundle();
        var selKey = _view.getSelectedDayKey();
        var selPlan = bundle.days.get(selKey);
        var selLabel = (selPlan != null) ? selPlan.title : "Свободная трен.";

        menu.addItem(new WatchUi.MenuItem("Старт выбранного", selLabel, :start_selected, null));
        menu.addItem(new WatchUi.MenuItem("Список дней (1-6)", "Выбрать из списка", :pick_day, null));
        menu.addItem(new WatchUi.MenuItem("Синхр. план", _syncService.getLastSyncLabel(), :sync_now, null));

        var restLabel = (_syncService.getConfiguredRestMode() == WorkoutModels.REST_MODE_COUNTDOWN)
            ? "Обратный (+переб.)"
            : "Секундомер (вверх)";
        menu.addItem(new WatchUi.MenuItem("Таймер отдыха", restLabel, :toggle_rest, null));

        var autoRepLabel = _syncService.getAutoRepEnabled() ? "ВКЛ (акселером.)" : "ВЫКЛ (вручную)";
        menu.addItem(new WatchUi.MenuItem("Авто-счет повт.", autoRepLabel, :toggle_autorep, null));

        var voiceLabel = _syncService.getVoicePromptsEnabled() ? "ВКЛ (наушн. BLE)" : "ВЫКЛ (тихо)";
        menu.addItem(new WatchUi.MenuItem("Голос (BLE)", voiceLabel, :toggle_voice, null));

        WatchUi.pushView(menu, new LaunchOptionsMenuDelegate(self, _syncService), WatchUi.SLIDE_UP);
    }
}

class LaunchOptionsMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _parent as LaunchMenuDelegate;
    private var _syncService as SyncService;

    public function initialize(parent as LaunchMenuDelegate, syncService as SyncService) {
        Menu2InputDelegate.initialize();
        _parent = parent;
        _syncService = syncService;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :start_selected) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            _parent.onSelect();
        } else if (id == :pick_day) {
            openDayPickerMenu();
        } else if (id == :sync_now) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _parent.triggerSync();
        } else if (id == :toggle_rest) {
            var cur = _syncService.getConfiguredRestMode();
            var next = (cur == WorkoutModels.REST_MODE_COUNTDOWN)
                ? WorkoutModels.REST_MODE_FREE
                : WorkoutModels.REST_MODE_COUNTDOWN;
            _syncService.setConfiguredRestMode(next);
            item.setSubLabel((next == WorkoutModels.REST_MODE_COUNTDOWN)
                ? "Обратный (+переб.)"
                : "Секундомер (вверх)");
        } else if (id == :toggle_autorep) {
            var curAuto = _syncService.getAutoRepEnabled();
            _syncService.setAutoRepEnabled(!curAuto);
            item.setSubLabel(!curAuto ? "ВКЛ (акселером.)" : "ВЫКЛ (вручную)");
        } else if (id == :toggle_voice) {
            var curVoice = _syncService.getVoicePromptsEnabled();
            _syncService.setVoicePromptsEnabled(!curVoice);
            item.setSubLabel(!curVoice ? "ВКЛ (наушн. BLE)" : "ВЫКЛ (тихо)");
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }

    private function openDayPickerMenu() as Void {
        var menu = new WatchUi.Menu2({ :title => "Выбор тренировки" });
        var bundle = _syncService.getBundle();
        var count = bundle.dayOrder.size();

        for (var i = 0; i < count; i++) {
            var key = bundle.dayOrder[i];
            var plan = bundle.days.get(key);
            if (plan != null) {
                var sub = plan.exercises.size().format("%d") + " упр · " + (plan.warmupSec / 60).format("%d") + "м+" + (plan.cooldownSec / 60).format("%d") + "м";
                menu.addItem(new WatchUi.MenuItem(plan.title, sub, key, null));
            }
        }
        menu.addItem(new WatchUi.MenuItem("Свободная трен.", "Любые тренажеры", "free", null));

        WatchUi.switchToView(menu, new DayPickerMenuDelegate(_parent), WatchUi.SLIDE_LEFT);
    }
}

class DayPickerMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _parent as LaunchMenuDelegate;

    public function initialize(parent as LaunchMenuDelegate) {
        Menu2InputDelegate.initialize();
        _parent = parent;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        var dayKey = (id instanceof String) ? id : "free";
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        _parent.startWorkoutForDay(dayKey);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
