import Toybox.Lang;
import Toybox.WatchUi;

class MainWorkoutDelegate extends WatchUi.BehaviorDelegate {

    private var _view as MainWorkoutView;
    private var _syncService as SyncService;

    public function initialize(view as MainWorkoutView, syncService as SyncService) {
        BehaviorDelegate.initialize();
        _view = view;
        _syncService = syncService;
    }

    // Physical START/STOP button (top right)
    public function onSelect() as Boolean {
        _view.onPrimaryAction();
        return true;
    }

    // Physical LAP/BACK button (bottom right):
    // - During Active Set: finishes the set (classic Garmin LAP action).
    // - In ALL other phases (Warmup, Transition, Ready, Rest, Cooldown):
    //   1-click opens the Edit / Undo / Control menu so editing & rollback are always 1 button away!
    public function onBack() as Boolean {
        if (_view.isPaused()) {
            openActionMenu();
            return true;
        }
        var st = _view.getState();
        if (st == WorkoutModels.STATE_ACTIVE_SET) {
            _view.onPrimaryAction();
        } else {
            openActionMenu();
        }
        return true;
    }

    // Physical UP button (middle left): +weight in Ready, +1 rep in Rest/Active
    public function onPreviousPage() as Boolean {
        _view.onAdjustUp();
        return true;
    }

    // Physical DOWN button (bottom left): -weight in Ready, -1 rep in Rest/Active
    public function onNextPage() as Boolean {
        _view.onAdjustDown();
        return true;
    }

    // Long-press UP / MENU button: opens context-aware fast native Menu2
    public function onMenu() as Boolean {
        openActionMenu();
        return true;
    }

    // Touchscreen support: ONLY tapping the bottom menu/hint bar (y >= 76%) opens the Control/Edit menu.
    // Center taps are intentionally ignored so sweat/sleeves or accidental clicks never skip sets!
    public function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var coords = clickEvent.getCoordinates();
        var y = coords[1];
        if (y >= (_view.getHeight() * 76) / 100) {
            openActionMenu();
            return true;
        }
        return false;
    }

    private function openActionMenu() as Void {
        var menu = new WatchUi.Menu2({ :title => _view.isPaused() ? "Пауза" : "Управление" });
        var st = _view.getState();
        var ex = _view.getCurrentExercise();
        var setsCount = _view.getTotalSets();

        // Pause / Resume always easy to reach at top
        if (_view.isPaused()) {
            menu.addItem(new WatchUi.MenuItem("Продолжить", "Снять с паузы", :resume_workout, null));
            menu.addItem(new WatchUi.MenuItem("Завершить", "Итоги и сохранить", :finish_workout, null));
            menu.addItem(new WatchUi.MenuItem("Discard", "Удалить без сохр.", :discard_workout, null));
            WatchUi.pushView(menu, new ActionMenuDelegate(_view, _syncService), WatchUi.SLIDE_UP);
            return;
        }

        // Context-aware TOP actions for accidental presses & Pause!
        if (st == WorkoutModels.STATE_ACTIVE_SET) {
            menu.addItem(new WatchUi.MenuItem("Подход заново", "Сброс 00:00 и повт.", :restart_active_set, null));
            if (_view.canRollbackToRest()) {
                menu.addItem(new WatchUi.MenuItem("Отмена -> Отдых", "Вернуть таймер отдыха", :cancel_to_rest, null));
            }
        } else if (st == WorkoutModels.STATE_REST || st == WorkoutModels.STATE_TRANSITION) {
            if (setsCount > 0) {
                menu.addItem(new WatchUi.MenuItem("Переделать сет", "Откат и начать заново", :redo_last_set, null));
            }
        } else if (st == WorkoutModels.STATE_READY) {
            if (_view.canRollbackToRest()) {
                menu.addItem(new WatchUi.MenuItem("Назад к отдыху", "Вернуть таймер отдыха", :cancel_to_rest, null));
            }
            if (setsCount > 0) {
                menu.addItem(new WatchUi.MenuItem("Переделать сет", "Откат прошлого подхода", :redo_last_set, null));
            }
        }

        menu.addItem(new WatchUi.MenuItem("Пауза", "Остановить таймеры и FIT", :pause_workout, null));

        // Live on-the-fly workout editing!
        var editSub = (ex != null)
            ? (ex.targetSets.format("%d") + "x" + ex.targetReps.format("%d") + " · " + WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight))
            : "Параметры";
        menu.addItem(new WatchUi.MenuItem("Редакт. упр.", editSub, :edit_exercise, null));

        var exSub = (ex != null) ? ex.name : "Выбрать";
        menu.addItem(new WatchUi.MenuItem("Сменить / Доб.", exSub, :switch_machine, null));

        if (setsCount > 0) {
            menu.addItem(new WatchUi.MenuItem("История сетов", "Править (" + setsCount.format("%d") + " сетов)", :edit_history, null));
            menu.addItem(new WatchUi.MenuItem("Удал. посл. сет", "Откатить 1 подход", :delete_last_set, null));
        }

        menu.addItem(new WatchUi.MenuItem("Пропустить этап", "К следующему", :skip_phase, null));

        var restSub = (_view.getRestMode() == WorkoutModels.REST_MODE_COUNTDOWN)
            ? "Обратный (+переб.)"
            : "Секундомер (вверх)";
        menu.addItem(new WatchUi.MenuItem("Режим отдыха", restSub, :toggle_rest_mode, null));

        var autoSub = _view.getAutoRepEnabled() ? "ВКЛ (акселером.)" : "ВЫКЛ (вручную)";
        menu.addItem(new WatchUi.MenuItem("Авто-счет повт.", autoSub, :toggle_autorep, null));

        var voiceSub = _view.getVoicePromptsEnabled() ? "ВКЛ (наушн. BLE)" : "ВЫКЛ (тихо)";
        menu.addItem(new WatchUi.MenuItem("Голос (BLE)", voiceSub, :toggle_voice, null));

        menu.addItem(new WatchUi.MenuItem("Синхр. план", _syncService.getLastSyncLabel(), :sync_schedule, null));
        menu.addItem(new WatchUi.MenuItem("Завершить", "Итоги и сохранить", :finish_workout, null));
        menu.addItem(new WatchUi.MenuItem("Discard", "Удалить без сохр.", :discard_workout, null));

        WatchUi.pushView(menu, new ActionMenuDelegate(_view, _syncService), WatchUi.SLIDE_UP);
    }
}
