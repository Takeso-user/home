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

    // START: If an unfinished checkpoint exists, offer quick Resume/Discard; else start selected workout
    public function onSelect() as Boolean {
        if (_syncService.hasCheckpoint()) {
            openResumePrompt();
            return true;
        }
        startWorkoutForDay(_view.getSelectedDayKey());
        return true;
    }

    // UP: Cycle to previous workout right on the Launch screen
    public function onPreviousPage() as Boolean {
        _view.selectPrevDay();
        return true;
    }

    // DOWN: Cycle to next workout right on the Launch screen
    public function onNextPage() as Boolean {
        _view.selectNextDay();
        return true;
    }

    // MENU (long-press UP): Open Settings, Full Workout List, and Sync
    public function onMenu() as Boolean {
        openLaunchOptionsMenu();
        return true;
    }

    // Touchscreen support (including Venu 3 3-button watches & simulator):
    // Top 26% = Prev, Bottom 14% = Next, 76%..86% = Options Menu, Center = Start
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
            onSelect();
        }
        return true;
    }

    public function startWorkoutForDay(dayKey as String) as Void {
        if (!LicenseService.canStartPlan(dayKey)) {
            openPairWatchView(true);
            return;
        }
        LicenseService.recordPlanStarted(dayKey);
        _syncService.clearCheckpoint();
        var plan = _syncService.createSessionPlan(dayKey);
        var workoutView = new MainWorkoutView(plan, _syncService, null);
        var workoutDelegate = new MainWorkoutDelegate(workoutView, _syncService);
        WatchUi.switchToView(workoutView, workoutDelegate, WatchUi.SLIDE_LEFT);
    }

    public function openPairWatchView(trialEndedPrompt as Boolean) as Void {
        var pairView = new PairWatchView(_syncService, trialEndedPrompt);
        WatchUi.pushView(pairView, new PairWatchDelegate(pairView), WatchUi.SLIDE_UP);
    }

    public function resumeFromCheckpoint() as Void {
        var cp = _syncService.loadCheckpoint();
        if (cp == null) {
            startWorkoutForDay(_view.getSelectedDayKey());
            return;
        }
        var planRaw = cp.get("plan");
        if (!(planRaw instanceof Dictionary)) {
            _syncService.clearCheckpoint();
            startWorkoutForDay(_view.getSelectedDayKey());
            return;
        }
        var plan = _syncService.parseCheckpointPlan(planRaw as Dictionary);
        if (plan == null) {
            _syncService.clearCheckpoint();
            startWorkoutForDay(_view.getSelectedDayKey());
            return;
        }
        var workoutView = new MainWorkoutView(plan, _syncService, cp);
        var workoutDelegate = new MainWorkoutDelegate(workoutView, _syncService);
        WatchUi.switchToView(workoutView, workoutDelegate, WatchUi.SLIDE_LEFT);
    }

    public function discardCheckpoint() as Void {
        _syncService.clearCheckpoint();
        _view.refreshFromBundle();
        WatchUi.requestUpdate();
    }

    public function triggerSync() as Void {
        _view.setStatusMessage(I18n.str(Rez.Strings.SyncInProgress), false);
        _syncService.syncFromWeb(method(:onSyncComplete));
    }

    public function onSyncComplete(success as Boolean, message as String) as Void {
        if (success) {
            _view.refreshFromBundle();
        }
        _view.setStatusMessage(message, !success);
    }

    private function openResumePrompt() as Void {
        var cp = _syncService.loadCheckpoint();
        var cpTitle = I18n.str(Rez.Strings.LaunchResumeTitle);
        if (cp != null) {
            var pRaw = cp.get("plan");
            if (pRaw instanceof Dictionary) {
                cpTitle = WorkoutModels.parseStr(pRaw as Dictionary, "title", cpTitle);
            }
        }
        var menu = new WatchUi.Menu2({ :title => I18n.str(Rez.Strings.LaunchResumeTitle) });
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchResumeItem), cpTitle, :resume_cp, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchStartSelected), _view.getSelectedDayKey(), :start_fresh, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchResumeDiscard), I18n.str(Rez.Strings.MenuDiscardSub), :discard_cp, null));
        WatchUi.pushView(menu, new CheckpointPromptDelegate(self), WatchUi.SLIDE_UP);
    }

    private function openLaunchOptionsMenu() as Void {
        var menu = new WatchUi.Menu2({ :title => I18n.str(Rez.Strings.AppName) });
        var bundle = _syncService.getBundle();
        var selKey = _view.getSelectedDayKey();
        var selPlan = bundle.days.get(selKey);
        var selLabel = (selPlan != null) ? selPlan.title : I18n.str(Rez.Strings.LaunchFreeTitle);

        if (_syncService.hasCheckpoint()) {
            menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchResumeItem), I18n.str(Rez.Strings.LaunchResumeTitle), :resume_cp, null));
        }

        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchStartSelected), selLabel, :start_selected, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchPickWorkout), I18n.str(Rez.Strings.LaunchPickSub), :pick_day, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchSyncPlan), _syncService.getLastSyncLabel(), :sync_now, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchPairWatch), LicenseService.getStatusSummary(), :pair_watch, null));

        var restLabel = (_syncService.getConfiguredRestMode() == WorkoutModels.REST_MODE_COUNTDOWN)
            ? I18n.str(Rez.Strings.MenuRestCountdown)
            : I18n.str(Rez.Strings.MenuRestFree);
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchRestTimer), restLabel, :toggle_rest, null));

        var autoRepLabel = _syncService.getAutoRepEnabled()
            ? I18n.str(Rez.Strings.MenuAutoOn)
            : I18n.str(Rez.Strings.MenuAutoOff);
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchAutoRep), autoRepLabel, :toggle_autorep, null));

        var autoStartLabel = _syncService.getAutoStartMotionEnabled()
            ? I18n.str(Rez.Strings.MenuAutoOn)
            : I18n.str(Rez.Strings.MenuAutoOff);
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchAutoStartMotion), autoStartLabel, :toggle_autostart, null));

        var voiceLabel = _syncService.getVoicePromptsEnabled()
            ? I18n.str(Rez.Strings.MenuVoiceOn)
            : I18n.str(Rez.Strings.MenuVoiceOff);
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchVoiceBle), voiceLabel, :toggle_voice, null));

        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchWeightUnits), formatUnitPrefLabel(), :cycle_units, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuVersion), "v" + _syncService.APP_VERSION, :about_version, null));

        WatchUi.pushView(menu, new LaunchOptionsMenuDelegate(self, _syncService), WatchUi.SLIDE_UP);
    }

    public function formatUnitPrefLabel() as String {
        var pref = I18n.getWeightUnitPref();
        if (pref == 1) {
            return I18n.str(Rez.Strings.SettingUnitsKg);
        } else if (pref == 2) {
            return I18n.str(Rez.Strings.SettingUnitsLb);
        }
        return I18n.str(Rez.Strings.SettingUnitsAuto) + " (" + I18n.getUnitCode() + ")";
    }
}

class CheckpointPromptDelegate extends WatchUi.Menu2InputDelegate {

    private var _parent as LaunchMenuDelegate;

    public function initialize(parent as LaunchMenuDelegate) {
        Menu2InputDelegate.initialize();
        _parent = parent;
    }

    public function onSelect(item as WatchUi.MenuItem) as Void {
        var id = item.getId();
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        if (id == :resume_cp) {
            _parent.resumeFromCheckpoint();
        } else if (id == :start_fresh) {
            _parent.discardCheckpoint();
            _parent.onSelect();
        } else if (id == :discard_cp) {
            _parent.discardCheckpoint();
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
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
        if (id == :resume_cp) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            _parent.resumeFromCheckpoint();
        } else if (id == :start_selected) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            _parent.onSelect();
        } else if (id == :pick_day) {
            openDayPickerMenu();
        } else if (id == :sync_now) {
            WatchUi.popView(WatchUi.SLIDE_DOWN);
            _parent.triggerSync();
        } else if (id == :pair_watch) {
            WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
            _parent.openPairWatchView(false);
        } else if (id == :toggle_rest) {
            var cur = _syncService.getConfiguredRestMode();
            var next = (cur == WorkoutModels.REST_MODE_COUNTDOWN)
                ? WorkoutModels.REST_MODE_FREE
                : WorkoutModels.REST_MODE_COUNTDOWN;
            _syncService.setConfiguredRestMode(next);
            item.setSubLabel((next == WorkoutModels.REST_MODE_COUNTDOWN)
                ? I18n.str(Rez.Strings.MenuRestCountdown)
                : I18n.str(Rez.Strings.MenuRestFree));
        } else if (id == :toggle_autorep) {
            var curAuto = _syncService.getAutoRepEnabled();
            _syncService.setAutoRepEnabled(!curAuto);
            item.setSubLabel(!curAuto ? I18n.str(Rez.Strings.MenuAutoOn) : I18n.str(Rez.Strings.MenuAutoOff));
        } else if (id == :toggle_autostart) {
            var curStart = _syncService.getAutoStartMotionEnabled();
            _syncService.setAutoStartMotionEnabled(!curStart);
            item.setSubLabel(!curStart ? I18n.str(Rez.Strings.MenuAutoOn) : I18n.str(Rez.Strings.MenuAutoOff));
        } else if (id == :toggle_voice) {
            var curVoice = _syncService.getVoicePromptsEnabled();
            _syncService.setVoicePromptsEnabled(!curVoice);
            item.setSubLabel(!curVoice ? I18n.str(Rez.Strings.MenuVoiceOn) : I18n.str(Rez.Strings.MenuVoiceOff));
        } else if (id == :cycle_units) {
            var nextPref = (I18n.getWeightUnitPref() + 1) % 3;
            I18n.setWeightUnitPref(nextPref);
            item.setSubLabel(_parent.formatUnitPrefLabel());
        }
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }

    private function openDayPickerMenu() as Void {
        var menu = new WatchUi.Menu2({ :title => I18n.str(Rez.Strings.LaunchPickWorkout) });
        var bundle = _syncService.getBundle();
        var count = bundle.dayOrder.size();
        var exShort = I18n.str(Rez.Strings.LaunchExShort);
        var minShort = I18n.str(Rez.Strings.UnitMinShort);

        for (var i = 0; i < count; i++) {
            var key = bundle.dayOrder[i];
            var plan = bundle.days.get(key);
            if (plan != null) {
                var sub = plan.exercises.size().format("%d") + " " + exShort;
                if (plan.warmupSec > 0 || plan.cooldownSec > 0) {
                    sub = sub + " · " + (plan.warmupSec / 60).format("%d") + minShort + "+" + (plan.cooldownSec / 60).format("%d") + minShort;
                }
                menu.addItem(new WatchUi.MenuItem(plan.title, sub, key, null));
            }
        }
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchFreeTitle), I18n.str(Rez.Strings.LaunchFreePreview), "free", null));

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
        var dayKey = (id instanceof String) ? (id as String) : "free";
        WatchUi.popView(WatchUi.SLIDE_IMMEDIATE);
        _parent.startWorkoutForDay(dayKey);
    }

    public function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}