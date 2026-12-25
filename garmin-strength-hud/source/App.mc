import Toybox.Application;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.WatchUi;

class GymHudApp extends Application.AppBase {

    private var _syncService as SyncService?;
    private var _launchView as LaunchMenuView?;

    public function initialize() {
        AppBase.initialize();
    }

    public function onStart(state as Dictionary?) as Void {
        // Enable optical heart rate sensor for live HR on the HUD
        Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE]);
        var sync = getSyncService();
        sync.registerBleListener();
        sync.setBundleChangedCallback(method(:onBleBundleUpdated));
        // Opportunistically flush any queued offline workout logs to companion
        sync.flushNextPendingLog();
    }

    public function onStop(state as Dictionary?) as Void {
        Sensor.unregisterSensorDataListener();
    }

    public function onSettingsChanged() as Void {
        if (_syncService != null) {
            _syncService.loadScheduleBundle();
        }
        if (_launchView != null) {
            _launchView.refreshFromBundle();
        }
        WatchUi.requestUpdate();
    }

    public function onBleBundleUpdated(message as String) as Void {
        var lv = _launchView;
        if (lv != null) {
            lv.refreshFromBundle();
            lv.setStatusMessage(message, false);
        }
    }

    public function getSyncService() as SyncService {
        if (_syncService == null) {
            _syncService = new SyncService();
        }
        return _syncService as SyncService;
    }

    public function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var sync = getSyncService();
        var view = new LaunchMenuView(sync);
        var delegate = new LaunchMenuDelegate(view, sync);
        _launchView = view;
        return [view, delegate];
    }
}

function getApp() as GymHudApp {
    return Application.getApp() as GymHudApp;
}