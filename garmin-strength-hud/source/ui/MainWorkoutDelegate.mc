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

    public function onSelect() as Boolean {
        if (_view.isTimelineOpen()) {
            _view.closeTimeline();
            return true;
        }
        _view.onPrimaryAction();
        return true;
    }

    public function onBack() as Boolean {
        if (_view.isTimelineOpen()) {
            _view.closeTimeline();
            return true;
        }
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

    public function onPreviousPage() as Boolean {
        _view.openOrScrollTimeline(-1);
        return true;
    }

    public function onNextPage() as Boolean {
        _view.openOrScrollTimeline(1);
        return true;
    }

    public function onMenu() as Boolean {
        if (_view.isTimelineOpen()) {
            _view.closeTimeline();
        }
        openActionMenu();
        return true;
    }

    // Touchscreen support:
    // - When timeline is open: top 30% scrolls up, bottom 30% scrolls down, center closes.
    // - Otherwise: ONLY tapping bottom hint bar (y >= 76%) opens Action Menu.
    public function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var coords = clickEvent.getCoordinates();
        var y = coords[1];
        var h = _view.getHeight();
        if (_view.isTimelineOpen()) {
            if (y < (h * 30) / 100) {
                _view.openOrScrollTimeline(-1);
            } else if (y > (h * 70) / 100) {
                _view.openOrScrollTimeline(1);
            } else {
                _view.closeTimeline();
            }
            return true;
        }
        if (y >= (h * 76) / 100) {
            openActionMenu();
            return true;
        }
        return false;
    }

    private function openActionMenu() as Void {
        var title = _view.isPaused() ? I18n.str(Rez.Strings.MenuPauseTitle) : I18n.str(Rez.Strings.MenuControl);
        var menu = new WatchUi.Menu2({ :title => title });
        var st = _view.getState();
        var ex = _view.getCurrentExercise();
        var setsCount = _view.getTotalSets();

        if (_view.isPaused()) {
            menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuResume), I18n.str(Rez.Strings.MenuResumeSub), :resume_workout, null));
            menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuFinish), I18n.str(Rez.Strings.MenuFinishSub), :finish_workout, null));
            menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuDiscard), I18n.str(Rez.Strings.MenuDiscardSub), :discard_workout, null));
            WatchUi.pushView(menu, new ActionMenuDelegate(_view, _syncService), WatchUi.SLIDE_UP);
            return;
        }

        if (st == WorkoutModels.STATE_ACTIVE_SET) {
            menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuRestartSet), I18n.str(Rez.Strings.MenuRestartSetSub), :restart_active_set, null));
            if (_view.canRollbackToRest()) {
                menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuCancelToRest), I18n.str(Rez.Strings.MenuBackToRestSub), :cancel_to_rest, null));
            }
        } else if (st == WorkoutModels.STATE_REST || st == WorkoutModels.STATE_TRANSITION) {
            if (setsCount > 0) {
                menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuRedoSet), I18n.str(Rez.Strings.MenuRedoSetSub), :redo_last_set, null));
            }
        } else if (st == WorkoutModels.STATE_READY) {
            if (_view.canRollbackToRest()) {
                menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuBackToRest), I18n.str(Rez.Strings.MenuBackToRestSub), :cancel_to_rest, null));
            }
            if (setsCount > 0) {
                menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuRedoSet), I18n.str(Rez.Strings.MenuRedoSetSub), :redo_last_set, null));
            }
        }

        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuPause), I18n.str(Rez.Strings.MenuPauseSub), :pause_workout, null));

        var editSub = "";
        if (ex != null) {
            var goalPart = ex.timed
                ? (ex.targetSets.format("%d") + "x" + ex.targetSec.format("%d") + I18n.str(Rez.Strings.UnitSecShort))
                : (ex.targetSets.format("%d") + "x" + ex.targetReps.format("%d"));
            editSub = goalPart + " · " + WorkoutModels.formatWeight(ex.weightKg, ex.bodyweight);
        }
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuEditEx), editSub, :edit_exercise, null));

        var exSub = (ex != null) ? ex.name : "";
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuSwitchAdd), exSub, :switch_machine, null));

        if (setsCount > 0) {
            menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuHistory), setsCount.format("%d"), :edit_history, null));
            menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuDeleteLast), I18n.str(Rez.Strings.MenuDeleteLastSub), :delete_last_set, null));
        }

        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuSkipPhase), I18n.str(Rez.Strings.MenuSkipPhaseSub), :skip_phase, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuSaveTemplate), I18n.str(Rez.Strings.MenuSaveTemplateSub), :save_template, null));

        var restSub = (_view.getRestMode() == WorkoutModels.REST_MODE_COUNTDOWN)
            ? I18n.str(Rez.Strings.MenuRestCountdown)
            : I18n.str(Rez.Strings.MenuRestFree);
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchRestTimer), restSub, :toggle_rest_mode, null));

        var autoSub = _view.getAutoRepEnabled()
            ? I18n.str(Rez.Strings.MenuAutoOn)
            : I18n.str(Rez.Strings.MenuAutoOff);
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchAutoRep), autoSub, :toggle_autorep, null));

        var autoStartSub = _view.getAutoStartMotionEnabled()
            ? I18n.str(Rez.Strings.MenuAutoOn)
            : I18n.str(Rez.Strings.MenuAutoOff);
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchAutoStartMotion), autoStartSub, :toggle_autostart, null));

        var voiceSub = _view.getVoicePromptsEnabled()
            ? I18n.str(Rez.Strings.MenuVoiceOn)
            : I18n.str(Rez.Strings.MenuVoiceOff);
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchVoiceBle), voiceSub, :toggle_voice, null));

        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.LaunchSyncPlan), _syncService.getLastSyncLabel(), :sync_schedule, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuFinish), I18n.str(Rez.Strings.MenuFinishSub), :finish_workout, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuDiscard), I18n.str(Rez.Strings.MenuDiscardSub), :discard_workout, null));
        menu.addItem(new WatchUi.MenuItem(I18n.str(Rez.Strings.MenuVersion), "v" + _syncService.APP_VERSION, :about_version, null));

        WatchUi.pushView(menu, new ActionMenuDelegate(_view, _syncService), WatchUi.SLIDE_UP);
    }
}