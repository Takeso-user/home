import Toybox.Lang;
import Toybox.WatchUi;

class ActionMenuDelegate extends WatchUi.Menu2InputDelegate {

    private var _view as MainWorkoutView;
    private var _syncService as SyncService;

    public function initialize(view as MainWorkoutView, syncService as SyncService) {
        Menu2InputDelegate.initialize();
        _view = view;
        _syncService = syncService;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();

        if (id == :pause_workout) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.pauseWorkout();
        } else if (id == :resume_workout) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.resumeWorkout();
        } else if (id == :restart_active_set) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.restartActiveSet();
        } else if (id == :cancel_to_rest) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.cancelToPreviousRest();
        } else if (id == :redo_last_set) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.redoLastSet(false);
        } else if (id == :edit_exercise) {
            openExerciseEditor();
        } else if (id == :switch_machine) {
            openSwitchMachineMenu();
        } else if (id == :edit_history) {
            openSetHistoryMenu();
        } else if (id == :delete_last_set) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.deleteLastSet();
        } else if (id == :skip_phase) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.skipCurrentPhase();
        } else if (id == :toggle_rest_mode) {
            _view.toggleRestMode();
            item.setSubLabel((_view.getRestMode() == WorkoutModels.REST_MODE_COUNTDOWN)
                ? "Обратный (+переб.)"
                : "Секундомер (вверх)");
        } else if (id == :toggle_autorep) {
            _view.toggleAutoRep();
            item.setSubLabel(_view.getAutoRepEnabled() ? "ВКЛ (акселером.)" : "ВЫКЛ (вручную)");
        } else if (id == :toggle_voice) {
            _view.toggleVoicePrompts();
            item.setSubLabel(_view.getVoicePromptsEnabled() ? "ВКЛ (наушн. BLE)" : "ВЫКЛ (тихо)");
        } else if (id == :sync_schedule) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.showToast("Синхронизация...");
            _syncService.syncFromWeb(method(:onSyncResult));
        } else if (id == :finish_workout) {
            _view.requestOpenSummary();
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (id == :discard_workout) {
            var confirmMenu = new WatchUi.Menu2({ :title => "Удалить? (Discard)" });
            confirmMenu.addItem(new WatchUi.MenuItem("Нет — вернуться", "Продолжить трен.", :cancel_discard, null));
            confirmMenu.addItem(new WatchUi.MenuItem("ДА — Discard", "Удалить без сохр.", :confirm_discard, null));
            WatchUi.switchToView(confirmMenu, new MenuDiscardConfirmDelegate(_view), WatchUi.SLIDE_UP);
        }
    }

    public function onSyncResult(success as Boolean, message as String) as Void {
        _view.showToast(message);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }

    private function openExerciseEditor() as Void {
        var ex = _view.getCurrentExercise();
        if (ex == null) {
            return;
        }
        var menu = new WatchUi.Menu2({ :title => ex.name });
        menu.addItem(new WatchUi.MenuItem("Вес", WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight), :open_weight, null));
        menu.addItem(new WatchUi.MenuItem("Подходы +1", "Сейчас: " + ex.targetSets.format("%d"), :sets_plus, null));
        menu.addItem(new WatchUi.MenuItem("Подходы -1", "Сейчас: " + ex.targetSets.format("%d"), :sets_minus, null));
        menu.addItem(new WatchUi.MenuItem("Цель повт +1", "Сейчас: " + ex.targetReps.format("%d"), :reps_plus, null));
        menu.addItem(new WatchUi.MenuItem("Цель повт -1", "Сейчас: " + ex.targetReps.format("%d"), :reps_minus, null));
        menu.addItem(new WatchUi.MenuItem("Отдых +15 сек", "Сейчас: " + WorkoutModels.formatDuration(ex.restSec), :rest_plus, null));
        menu.addItem(new WatchUi.MenuItem("Отдых -15 сек", "Сейчас: " + WorkoutModels.formatDuration(ex.restSec), :rest_minus, null));
        menu.addItem(new WatchUi.MenuItem("2 руки подряд", ex.unilateral ? "ВКЛ" : "ВЫКЛ", :toggle_uni, null));
        menu.addItem(new WatchUi.MenuItem("Убрать упр.", "Пропустить в плане", :remove_ex, null));

        WatchUi.pushView(menu, new ExerciseEditDelegate(_view, menu), WatchUi.SLIDE_LEFT);
    }

    private function openSwitchMachineMenu() as Void {
        var menu = new WatchUi.Menu2({ :title => "План / Каталог" });
        var plan = _view.getPlan();
        var curIdx = _view.getCurrentExerciseIndex();

        for (var i = 0; i < plan.exercises.size(); i++) {
            var e = plan.exercises[i];
            var prefix = "";
            if (i == curIdx) {
                prefix = "> ";
            } else if (e.isDone) {
                prefix = "[OK] ";
            }
            var sub = e.completedSets.format("%d") + "/" + e.targetSets.format("%d") + " подх · " + WorkoutModels.formatWeight(e.weightKg, e.bodyweight);
            menu.addItem(new WatchUi.MenuItem(prefix + e.name, sub, i, null));
        }

        menu.addItem(new WatchUi.MenuItem("+ Добавить упр.", "Из каталога зала", :open_catalog, null));
        WatchUi.pushView(menu, new MachineSwitchDelegate(_view, _syncService), WatchUi.SLIDE_LEFT);
    }

    private function openSetHistoryMenu() as Void {
        var sets = _view.getCompletedSets();
        var menu = new WatchUi.Menu2({ :title => "История сетов" });
        // Show most recent sets first for quick access
        for (var i = sets.size() - 1; i >= 0; i--) {
            var s = sets[i];
            var lbl = "#" + (i + 1).format("%d") + " " + s.exerciseName;
            var sub = s.reps.format("%d") + "x" + WorkoutModels.formatWeight(s.weightKg, s.bodyweight) + " · " + WorkoutModels.formatDuration(s.durationSec);
            menu.addItem(new WatchUi.MenuItem(lbl, sub, i, null));
        }
        WatchUi.pushView(menu, new SetHistoryDelegate(_view), WatchUi.SLIDE_LEFT);
    }
}

class ExerciseEditDelegate extends WatchUi.Menu2InputDelegate {

    private var _view as MainWorkoutView;
    private var _menu as WatchUi.Menu2;

    public function initialize(view as MainWorkoutView, menu as WatchUi.Menu2) {
        Menu2InputDelegate.initialize();
        _view = view;
        _menu = menu;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        var ex = _view.getCurrentExercise();
        if (ex == null) {
            return;
        }

        if (id == :open_weight) {
            var wMenu = new WatchUi.Menu2({ :title => WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight) });
            wMenu.addItem(new WatchUi.MenuItem("+10 kg", null, :add_10, null));
            wMenu.addItem(new WatchUi.MenuItem("+5 kg", null, :add_5, null));
            wMenu.addItem(new WatchUi.MenuItem("+2.5 kg", null, :add_2_5, null));
            wMenu.addItem(new WatchUi.MenuItem("+1 kg", null, :add_1, null));
            wMenu.addItem(new WatchUi.MenuItem("-1 kg", null, :sub_1, null));
            wMenu.addItem(new WatchUi.MenuItem("-2.5 kg", null, :sub_2_5, null));
            wMenu.addItem(new WatchUi.MenuItem("-5 kg", null, :sub_5, null));
            wMenu.addItem(new WatchUi.MenuItem("Собств. вес", "Переключить BW", :toggle_bw, null));
            WatchUi.pushView(wMenu, new WeightEditDelegate(_view, wMenu, item), WatchUi.SLIDE_LEFT);
            return;
        } else if (id == :sets_plus) {
            _view.adjustCurrentTargetSets(1);
        } else if (id == :sets_minus) {
            _view.adjustCurrentTargetSets(-1);
        } else if (id == :reps_plus) {
            _view.adjustCurrentTargetReps(1);
        } else if (id == :reps_minus) {
            _view.adjustCurrentTargetReps(-1);
        } else if (id == :rest_plus) {
            _view.adjustCurrentRestSec(15);
        } else if (id == :rest_minus) {
            _view.adjustCurrentRestSec(-15);
        } else if (id == :toggle_uni) {
            _view.toggleCurrentUnilateral();
        } else if (id == :remove_ex) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            _view.removeCurrentExerciseFromPlan();
            return;
        }

        refreshSubLabels();
    }

    private function refreshSubLabels() as Void {
        var ex = _view.getCurrentExercise();
        if (ex == null) {
            return;
        }
        var setsTxt = "Сейчас: " + ex.targetSets.format("%d");
        var repsTxt = "Сейчас: " + ex.targetReps.format("%d");
        var restTxt = "Сейчас: " + WorkoutModels.formatDuration(ex.restSec);

        var i1 = _menu.getItem(1);
        if (i1 != null) { i1.setSubLabel(setsTxt); }
        var i2 = _menu.getItem(2);
        if (i2 != null) { i2.setSubLabel(setsTxt); }
        var i3 = _menu.getItem(3);
        if (i3 != null) { i3.setSubLabel(repsTxt); }
        var i4 = _menu.getItem(4);
        if (i4 != null) { i4.setSubLabel(repsTxt); }
        var i5 = _menu.getItem(5);
        if (i5 != null) { i5.setSubLabel(restTxt); }
        var i6 = _menu.getItem(6);
        if (i6 != null) { i6.setSubLabel(restTxt); }
        var i7 = _menu.getItem(7);
        if (i7 != null) { i7.setSubLabel(ex.unilateral ? "ВКЛ" : "ВЫКЛ"); }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class WeightEditDelegate extends WatchUi.Menu2InputDelegate {

    private var _view as MainWorkoutView;
    private var _menu as WatchUi.Menu2;
    private var _parentItem as WatchUi.MenuItem?;

    public function initialize(view as MainWorkoutView, menu as WatchUi.Menu2, parentItem as WatchUi.MenuItem?) {
        Menu2InputDelegate.initialize();
        _view = view;
        _menu = menu;
        _parentItem = parentItem;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :add_10) { _view.adjustCurrentWeight(10.0f); }
        else if (id == :add_5) { _view.adjustCurrentWeight(5.0f); }
        else if (id == :add_2_5) { _view.adjustCurrentWeight(2.5f); }
        else if (id == :add_1) { _view.adjustCurrentWeight(1.0f); }
        else if (id == :sub_1) { _view.adjustCurrentWeight(-1.0f); }
        else if (id == :sub_2_5) { _view.adjustCurrentWeight(-2.5f); }
        else if (id == :sub_5) { _view.adjustCurrentWeight(-5.0f); }
        else if (id == :toggle_bw) { _view.toggleCurrentBodyweight(); }

        var ex = _view.getCurrentExercise();
        if (ex != null) {
            var label = WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight);
            _menu.setTitle(label);
            if (_parentItem != null) {
                _parentItem.setSubLabel(label);
            }
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class SetHistoryDelegate extends WatchUi.Menu2InputDelegate {

    private var _view as MainWorkoutView;

    public function initialize(view as MainWorkoutView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        var sets = _view.getCompletedSets();
        if (id instanceof Number && id >= 0 && id < sets.size()) {
            var s = sets[id];
            var editMenu = new WatchUi.Menu2({ :title => "#" + (id + 1).format("%d") + " " + s.exerciseName });
            editMenu.addItem(new WatchUi.MenuItem("Повторы +1", "Сейчас: " + s.reps.format("%d"), :r_plus, null));
            editMenu.addItem(new WatchUi.MenuItem("Повторы -1", "Сейчас: " + s.reps.format("%d"), :r_minus, null));
            editMenu.addItem(new WatchUi.MenuItem("Вес +2.5 kg", "Сейчас: " + WorkoutModels.formatWeight(s.weightKg, s.bodyweight), :w_plus25, null));
            editMenu.addItem(new WatchUi.MenuItem("Вес -2.5 kg", "Сейчас: " + WorkoutModels.formatWeight(s.weightKg, s.bodyweight), :w_minus25, null));
            editMenu.addItem(new WatchUi.MenuItem("Вес +1 kg", "Сейчас: " + WorkoutModels.formatWeight(s.weightKg, s.bodyweight), :w_plus1, null));
            editMenu.addItem(new WatchUi.MenuItem("Вес -1 kg", "Сейчас: " + WorkoutModels.formatWeight(s.weightKg, s.bodyweight), :w_minus1, null));
            editMenu.addItem(new WatchUi.MenuItem("Удалить сет", "Убрать из тренировки", :del_set, null));
            WatchUi.pushView(editMenu, new SingleSetEditDelegate(_view, id, editMenu, item), WatchUi.SLIDE_LEFT);
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class SingleSetEditDelegate extends WatchUi.Menu2InputDelegate {

    private var _view as MainWorkoutView;
    private var _setIdx as Number;
    private var _menu as WatchUi.Menu2;
    private var _historyItem as WatchUi.MenuItem;

    public function initialize(view as MainWorkoutView, setIdx as Number, menu as WatchUi.Menu2, historyItem as WatchUi.MenuItem) {
        Menu2InputDelegate.initialize();
        _view = view;
        _setIdx = setIdx;
        _menu = menu;
        _historyItem = historyItem;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :r_plus) { _view.editCompletedSetReps(_setIdx, 1); }
        else if (id == :r_minus) { _view.editCompletedSetReps(_setIdx, -1); }
        else if (id == :w_plus25) { _view.editCompletedSetWeight(_setIdx, 2.5f); }
        else if (id == :w_minus25) { _view.editCompletedSetWeight(_setIdx, -2.5f); }
        else if (id == :w_plus1) { _view.editCompletedSetWeight(_setIdx, 1.0f); }
        else if (id == :w_minus1) { _view.editCompletedSetWeight(_setIdx, -1.0f); }
        else if (id == :del_set) {
            _view.deleteCompletedSetAt(_setIdx);
            // Pop back to ActionMenu so history list stays fresh
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return;
        }

        var sets = _view.getCompletedSets();
        if (_setIdx >= 0 && _setIdx < sets.size()) {
            var s = sets[_setIdx];
            var repSub = "Сейчас: " + s.reps.format("%d");
            var wSub = "Сейчас: " + WorkoutModels.formatWeight(s.weightKg, s.bodyweight);
            var m0 = _menu.getItem(0); if (m0 != null) { m0.setSubLabel(repSub); }
            var m1 = _menu.getItem(1); if (m1 != null) { m1.setSubLabel(repSub); }
            var m2 = _menu.getItem(2); if (m2 != null) { m2.setSubLabel(wSub); }
            var m3 = _menu.getItem(3); if (m3 != null) { m3.setSubLabel(wSub); }
            var m4 = _menu.getItem(4); if (m4 != null) { m4.setSubLabel(wSub); }
            var m5 = _menu.getItem(5); if (m5 != null) { m5.setSubLabel(wSub); }
            _historyItem.setSubLabel(s.reps.format("%d") + "x" + WorkoutModels.formatWeight(s.weightKg, s.bodyweight) + " · " + WorkoutModels.formatDuration(s.durationSec));
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class MachineSwitchDelegate extends WatchUi.Menu2InputDelegate {

    private var _view as MainWorkoutView;
    private var _syncService as SyncService;

    public function initialize(view as MainWorkoutView, syncService as SyncService) {
        Menu2InputDelegate.initialize();
        _view = view;
        _syncService = syncService;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :open_catalog) {
            openCatalogMenu();
            return;
        }
        if (id instanceof Number) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            _view.switchToExercise(id);
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    private function openCatalogMenu() as Void {
        var menu = new WatchUi.Menu2({ :title => "Каталог зала" });
        var catalog = _syncService.getBundle().catalog;
        for (var i = 0; i < catalog.size(); i++) {
            var m = catalog[i];
            var sub = m.group + " · " + WorkoutModels.formatWeight(m.defaultWeight, m.bodyweight);
            menu.addItem(new WatchUi.MenuItem(m.name, sub, i, null));
        }
        WatchUi.pushView(menu, new CatalogPickerDelegate(_view, _syncService), WatchUi.SLIDE_LEFT);
    }
}

class CatalogPickerDelegate extends WatchUi.Menu2InputDelegate {

    private var _view as MainWorkoutView;
    private var _syncService as SyncService;

    public function initialize(view as MainWorkoutView, syncService as SyncService) {
        Menu2InputDelegate.initialize();
        _view = view;
        _syncService = syncService;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        var catalog = _syncService.getBundle().catalog;
        if (id instanceof Number && id >= 0 && id < catalog.size()) {
            // Pop Catalog, SwitchMenu, and ActionMenu back to MainWorkoutView
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            _view.addAndSwitchMachine(catalog[id]);
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}

class MenuDiscardConfirmDelegate extends WatchUi.Menu2InputDelegate {

    private var _view as MainWorkoutView;

    public function initialize(view as MainWorkoutView) {
        Menu2InputDelegate.initialize();
        _view = view;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        if (id == :confirm_discard) {
            _view.requestDiscardAndExit();
        }
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
