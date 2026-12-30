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
        } else if (id == :save_template) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.saveCurrentPlanAsTemplate();
        } else if (id == :toggle_rest_mode) {
            _view.toggleRestMode();
            item.setSubLabel((_view.getRestMode() == WorkoutModels.REST_MODE_COUNTDOWN)
                ? I18n.str(Rez.Strings.MenuRestCountdown)
                : I18n.str(Rez.Strings.MenuRestFree));
        } else if (id == :toggle_autorep) {
            _view.toggleAutoRep();
            item.setSubLabel(_view.getAutoRepEnabled()
                ? I18n.str(Rez.Strings.MenuAutoOn)
                : I18n.str(Rez.Strings.MenuAutoOff));
        } else if (id == :toggle_autostart) {
            _view.toggleAutoStartMotion();
            item.setSubLabel(_view.getAutoStartMotionEnabled()
                ? I18n.str(Rez.Strings.MenuAutoOn)
                : I18n.str(Rez.Strings.MenuAutoOff));
        } else if (id == :toggle_voice) {
            _view.toggleVoicePrompts();
            item.setSubLabel(_view.getVoicePromptsEnabled()
                ? I18n.str(Rez.Strings.MenuVoiceOn)
                : I18n.str(Rez.Strings.MenuVoiceOff));
        } else if (id == :sync_schedule) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _view.showToast(I18n.str(Rez.Strings.SyncInProgress));
            _syncService.syncFromWeb(method(:onSyncResult));
        } else if (id == :finish_workout) {
            _view.requestOpenSummary();
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        } else if (id == :discard_workout) {
            var confirmMenu = new WatchUi.Menu2({ :title => I18n.str(Rez.Strings.MenuDiscardTitle) });
            confirmMenu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuDiscardNo), I18n.str(Rez.Strings.MenuResumeSub), :cancel_discard, null));
            confirmMenu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuDiscardYes), I18n.str(Rez.Strings.MenuDiscardSub), :confirm_discard, null));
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
        var cur = I18n.str(Rez.Strings.LabelCurrent);
        var onOff = I18n.str(Rez.Strings.StateOn);
        var offStr = I18n.str(Rez.Strings.StateOff);
        var goalVal = ex.timed ? WorkoutModels.formatDuration(ex.targetSec) : ex.targetReps.format("%d");

        var menu = new WatchUi.Menu2({ :title => ex.name });
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditWeight), WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight), :open_weight, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditSetsPlus), cur + ex.targetSets.format("%d"), :sets_plus, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditSetsMinus), cur + ex.targetSets.format("%d"), :sets_minus, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditRepsPlus), cur + goalVal, :reps_plus, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditRepsMinus), cur + goalVal, :reps_minus, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditRestPlus), cur + WorkoutModels.formatDuration(ex.restSec), :rest_plus, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditRestMinus), cur + WorkoutModels.formatDuration(ex.restSec), :rest_minus, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditUnilateral), ex.unilateral ? onOff : offStr, :toggle_uni, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditTimed), ex.timed ? onOff : offStr, :toggle_timed, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditRemoveEx), I18n.str(Rez.Strings.EditRemoveExSub), :remove_ex, null));

        WatchUi.pushView(menu, new ExerciseEditDelegate(_view, menu), WatchUi.SLIDE_LEFT);
    }

    private function openSwitchMachineMenu() as Void {
        var menu = new WatchUi.Menu2({ :title => I18n.str(Rez.Strings.EditPlanCatalog) });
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
            var sub = e.completedSets.format("%d") + "/" + e.targetSets.format("%d") + " · " + WorkoutModels.formatWeight(e.weightKg, e.bodyweight);
            menu.addItem(new WatchUi.MenuItem(prefix + e.name, sub, i, null));
        }

        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditAddCatalog), I18n.str(Rez.Strings.EditCatalogTitle), :open_catalog, null));
        WatchUi.pushView(menu, new MachineSwitchDelegate(_view, _syncService), WatchUi.SLIDE_LEFT);
    }

    private function openSetHistoryMenu() as Void {
        var sets = _view.getCompletedSets();
        var menu = new WatchUi.Menu2({ :title => I18n.str(Rez.Strings.MenuHistory) });
        for (var i = sets.size() - 1; i >= 0; i--) {
            var s = sets[i];
            var prefix = s.isWarmup ? "WU " : ("#" + (i + 1).format("%d") + " ");
            var lbl = prefix + s.exerciseName;
            var sub = s.timed
                ? (WorkoutModels.formatDuration(s.durationSec) + " · " + WorkoutModels.formatWeight(s.weightKg, s.bodyweight))
                : (s.reps.format("%d") + "x" + WorkoutModels.formatWeight(s.weightKg, s.bodyweight) + " · " + WorkoutModels.formatDuration(s.durationSec));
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
            var unit = I18n.getUnitLabel();
            var imp = I18n.isImperial();
            var wMenu = new WatchUi.Menu2({ :title => WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight) });
            if (imp) {
                wMenu.addItem(new WatchUi.MenuItem("+20 " + unit, null, :add_big, null));
                wMenu.addItem(new WatchUi.MenuItem("+10 " + unit, null, :add_med, null));
                wMenu.addItem(new WatchUi.MenuItem("+5 " + unit, null, :add_sm, null));
                wMenu.addItem(new WatchUi.MenuItem("+2.5 " + unit, null, :add_xs, null));
                wMenu.addItem(new WatchUi.MenuItem("-2.5 " + unit, null, :sub_xs, null));
                wMenu.addItem(new WatchUi.MenuItem("-5 " + unit, null, :sub_sm, null));
                wMenu.addItem(new WatchUi.MenuItem("-10 " + unit, null, :sub_med, null));
            } else {
                wMenu.addItem(new WatchUi.MenuItem("+10 " + unit, null, :add_big, null));
                wMenu.addItem(new WatchUi.MenuItem("+5 " + unit, null, :add_med, null));
                wMenu.addItem(new WatchUi.MenuItem("+2.5 " + unit, null, :add_sm, null));
                wMenu.addItem(new WatchUi.MenuItem("+1 " + unit, null, :add_xs, null));
                wMenu.addItem(new WatchUi.MenuItem("-1 " + unit, null, :sub_xs, null));
                wMenu.addItem(new WatchUi.MenuItem("-2.5 " + unit, null, :sub_sm, null));
                wMenu.addItem(new WatchUi.MenuItem("-5 " + unit, null, :sub_med, null));
            }
            wMenu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditToggleBw), null, :toggle_bw, null));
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
        } else if (id == :toggle_timed) {
            _view.toggleCurrentTimed();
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
        var cur = I18n.str(Rez.Strings.LabelCurrent);
        var setsTxt = cur + ex.targetSets.format("%d");
        var goalTxt = cur + (ex.timed ? WorkoutModels.formatDuration(ex.targetSec) : ex.targetReps.format("%d"));
        var restTxt = cur + WorkoutModels.formatDuration(ex.restSec);
        var onStr = I18n.str(Rez.Strings.StateOn);
        var offStr = I18n.str(Rez.Strings.StateOff);

        var i1 = _menu.getItem(1); if (i1 != null) { i1.setSubLabel(setsTxt); }
        var i2 = _menu.getItem(2); if (i2 != null) { i2.setSubLabel(setsTxt); }
        var i3 = _menu.getItem(3); if (i3 != null) { i3.setSubLabel(goalTxt); }
        var i4 = _menu.getItem(4); if (i4 != null) { i4.setSubLabel(goalTxt); }
        var i5 = _menu.getItem(5); if (i5 != null) { i5.setSubLabel(restTxt); }
        var i6 = _menu.getItem(6); if (i6 != null) { i6.setSubLabel(restTxt); }
        var i7 = _menu.getItem(7); if (i7 != null) { i7.setSubLabel(ex.unilateral ? onStr : offStr); }
        var i8 = _menu.getItem(8); if (i8 != null) { i8.setSubLabel(ex.timed ? onStr : offStr); }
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
        var imp = I18n.isImperial();
        if (id == :add_big) { _view.adjustCurrentWeightDisplay(imp ? 20.0f : 10.0f); }
        else if (id == :add_med) { _view.adjustCurrentWeightDisplay(imp ? 10.0f : 5.0f); }
        else if (id == :add_sm) { _view.adjustCurrentWeightDisplay(imp ? 5.0f : 2.5f); }
        else if (id == :add_xs) { _view.adjustCurrentWeightDisplay(imp ? 2.5f : 1.0f); }
        else if (id == :sub_xs) { _view.adjustCurrentWeightDisplay(imp ? -2.5f : -1.0f); }
        else if (id == :sub_sm) { _view.adjustCurrentWeightDisplay(imp ? -5.0f : -2.5f); }
        else if (id == :sub_med) { _view.adjustCurrentWeightDisplay(imp ? -10.0f : -5.0f); }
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
            var cur = I18n.str(Rez.Strings.LabelCurrent);
            var unit = I18n.getUnitLabel();
            var imp = I18n.isImperial();
            var wStepBig = imp ? "5 " : "2.5 ";
            var wStepSm = imp ? "2.5 " : "1 ";
            var wSub = cur + WorkoutModels.formatWeight(s.weightKg, s.bodyweight);

            var editMenu = new WatchUi.Menu2({ :title => "#" + (id + 1).format("%d") + " " + s.exerciseName });
            editMenu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditRepsPlus1), cur + s.reps.format("%d"), :r_plus, null));
            editMenu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditRepsMinus1), cur + s.reps.format("%d"), :r_minus, null));
            editMenu.addItem(new WatchUi.MenuItem("+" + wStepBig + unit, wSub, :w_plus_big, null));
            editMenu.addItem(new WatchUi.MenuItem("-" + wStepBig + unit, wSub, :w_minus_big, null));
            editMenu.addItem(new WatchUi.MenuItem("+" + wStepSm + unit, wSub, :w_plus_sm, null));
            editMenu.addItem(new WatchUi.MenuItem("-" + wStepSm + unit, wSub, :w_minus_sm, null));
            editMenu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.EditDeleteSet), null, :del_set, null));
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
        var imp = I18n.isImperial();
        if (id == :r_plus) { _view.editCompletedSetReps(_setIdx, 1); }
        else if (id == :r_minus) { _view.editCompletedSetReps(_setIdx, -1); }
        else if (id == :w_plus_big) { _view.editCompletedSetWeightDisplay(_setIdx, imp ? 5.0f : 2.5f); }
        else if (id == :w_minus_big) { _view.editCompletedSetWeightDisplay(_setIdx, imp ? -5.0f : -2.5f); }
        else if (id == :w_plus_sm) { _view.editCompletedSetWeightDisplay(_setIdx, imp ? 2.5f : 1.0f); }
        else if (id == :w_minus_sm) { _view.editCompletedSetWeightDisplay(_setIdx, imp ? -2.5f : -1.0f); }
        else if (id == :del_set) {
            _view.deleteCompletedSetAt(_setIdx);
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return;
        }

        var sets = _view.getCompletedSets();
        if (_setIdx >= 0 && _setIdx < sets.size()) {
            var s = sets[_setIdx];
            var cur = I18n.str(Rez.Strings.LabelCurrent);
            var repSub = cur + s.reps.format("%d");
            var wSub = cur + WorkoutModels.formatWeight(s.weightKg, s.bodyweight);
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
        var menu = new WatchUi.Menu2({ :title => I18n.str(Rez.Strings.EditCatalogTitle) });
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