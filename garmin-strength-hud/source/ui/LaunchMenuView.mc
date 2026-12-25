import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class LaunchMenuView extends WatchUi.View {

    private var _syncService as SyncService;
    private var _dayKeys as Array<String>;
    private var _selectedIdx as Number = 0;

    private var _selectedTitle as String = "";
    private var _selectedMeta as String = "";
    private var _selectedPreview as String = "";
    private var _dayBadge as String = "";

    private var _syncStatus as String = "";
    private var _statusIsError as Boolean = false;

    // Cached layout coordinates
    private var _w as Number = 280;
    private var _h as Number = 280;
    private var _cx as Number = 140;
    private var _cy as Number = 140;
    private var _r as Number = 140;

    public function initialize(syncService as SyncService) {
        View.initialize();
        _syncService = syncService;
        _dayKeys = [] as Array<String>;
        refreshFromBundle();
    }

    public function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2;
        _cy = _h / 2;
        _r = (_w < _h ? _w : _h) / 2;
    }

    public function refreshFromBundle() as Void {
        var bundle = _syncService.getBundle();
        var keys = [] as Array<String>;
        for (var i = 0; i < bundle.dayOrder.size(); i++) {
            keys.add(bundle.dayOrder[i]);
        }
        keys.add("free");
        _dayKeys = keys;

        if (_selectedIdx >= _dayKeys.size()) {
            _selectedIdx = 0;
        }

        if (_syncStatus.length() == 0) {
            _syncStatus = _syncService.getLastSyncLabel();
            _statusIsError = false;
        }

        updateSelectionLabels();
    }

    public function selectNextDay() as Void {
        if (_dayKeys.size() == 0) {
            return;
        }
        _selectedIdx = (_selectedIdx + 1) % _dayKeys.size();
        updateSelectionLabels();
        WatchUi.requestUpdate();
    }

    public function selectPrevDay() as Void {
        var n = _dayKeys.size();
        if (n == 0) {
            return;
        }
        _selectedIdx = (_selectedIdx - 1 + n) % n;
        updateSelectionLabels();
        WatchUi.requestUpdate();
    }

    public function selectDayByKey(dayKey as String) as Void {
        for (var i = 0; i < _dayKeys.size(); i++) {
            if (_dayKeys[i].equals(dayKey)) {
                _selectedIdx = i;
                updateSelectionLabels();
                WatchUi.requestUpdate();
                return;
            }
        }
    }

    public function getSelectedDayKey() as String {
        if (_selectedIdx >= 0 && _selectedIdx < _dayKeys.size()) {
            return _dayKeys[_selectedIdx];
        }
        return "free";
    }

    public function getHeight() as Number {
        return _h;
    }

    public function setStatusMessage(msg as String, isError as Boolean) as Void {
        _syncStatus = msg;
        _statusIsError = isError;
        WatchUi.requestUpdate();
    }

    private function updateSelectionLabels() as Void {
        var bundle = _syncService.getBundle();
        var key = getSelectedDayKey();

        _dayBadge = "ТРЕНИРОВКА " + (_selectedIdx + 1).format("%d") + " / " + _dayKeys.size().format("%d");

        var plan = bundle.days.get(key);
        if (plan != null) {
            _selectedTitle = plan.title;
            _selectedMeta = plan.exercises.size().format("%d") + " упр · Разм " + (plan.warmupSec / 60).format("%d") + "м · Зам " + (plan.cooldownSec / 60).format("%d") + "м";
            if (plan.exercises.size() >= 2) {
                _selectedPreview = plan.exercises[0].name + ", " + plan.exercises[1].name;
            } else if (plan.exercises.size() == 1) {
                _selectedPreview = plan.exercises[0].name;
            } else {
                _selectedPreview = "";
            }
        } else {
            _selectedTitle = "Свободная трен.";
            _selectedMeta = "Без таймера разминки";
            _selectedPreview = "Любые тренажеры из каталога";
        }
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Outer cyan HUD ring
        dc.setPenWidth(4);
        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_cx, _cy, _r - 4);
        dc.setPenWidth(1);

        // Top UP arrow indicator (fits cleanly inside top chord)
        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 10) / 100, Graphics.FONT_XTINY, "^ UP: Пред.", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Manual workout counter badge
        dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 20) / 100, Graphics.FONT_XTINY, _dayBadge, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Divider 1
        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - 95, (_h * 26) / 100, _cx + 95, (_h * 26) / 100);

        // Selected Workout Title
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 36) / 100, Graphics.FONT_MEDIUM, _selectedTitle, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Exercise count & cardio summary
        dc.setColor(0x00DD66, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 47) / 100, Graphics.FONT_XTINY, _selectedMeta, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // First exercises preview (truncated safely)
        var prev = _selectedPreview;
        var maxW = (_w * 84) / 100;
        while (prev.length() > 6 && dc.getTextWidthInPixels(prev + "..", Graphics.FONT_XTINY) > maxW) {
            var sub = prev.substring(0, prev.length() - 1);
            if (sub == null) { break; }
            prev = sub;
        }
        if (!prev.equals(_selectedPreview)) {
            prev = prev + "..";
        }
        dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 56) / 100, Graphics.FONT_XTINY, prev, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Divider 2
        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - 105, (_h * 64) / 100, _cx + 105, (_h * 64) / 100);

        // Start CTA
        dc.setColor(0x00EE00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 72) / 100, Graphics.FONT_TINY, "START: Начать", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Menu / Sync hint (sized safely inside lower chord)
        dc.setColor(_statusIsError ? 0xFF4444 : 0x888888, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 81) / 100, Graphics.FONT_XTINY, "MENU: Опции", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Bottom DOWN arrow indicator (fits cleanly inside bottom chord)
        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 90) / 100, Graphics.FONT_XTINY, "v DN: След.", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
