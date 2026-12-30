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
    private var _readinessBadge as String = "";
    private var _readinessColor as Number = 0xAAAAAA;
    private var _hasCheckpoint as Boolean = false;

    private var _syncStatus as String = "";
    private var _statusIsError as Boolean = false;

    // Cached localized strings (zero loadResource inside onUpdate)
    private var _sUpPrev as String = "";
    private var _sDnNext as String = "";
    private var _sStartCta as String = "";
    private var _sMenuHint as String = "";
    private var _sResumeTitle as String = "";
    private var _sBadgePrefix as String = "";
    private var _sFreeTitle as String = "";
    private var _sFreeMeta as String = "";
    private var _sFreePreview as String = "";
    private var _sExShort as String = "";
    private var _sWarmShort as String = "";
    private var _sCoolShort as String = "";
    private var _sMinShort as String = "";

    // Cached layout coordinates (adaptive across 240px..454px)
    private var _w as Number = 280;
    private var _h as Number = 280;
    private var _cx as Number = 140;
    private var _cy as Number = 140;
    private var _r as Number = 140;
    private var _ringPen as Number = 4;
    private var _div1Half as Number = 95;
    private var _div2Half as Number = 105;
    private var _titleFont as Graphics.FontDefinition = Graphics.FONT_MEDIUM;

    public function initialize(syncService as SyncService) {
        View.initialize();
        _syncService = syncService;
        _dayKeys = [] as Array<String>;
        loadCachedStrings();
        refreshFromBundle();
    }

    private function loadCachedStrings() as Void {
        _sUpPrev = I18n.str(Rez.Strings.LaunchUpPrev);
        _sDnNext = I18n.str(Rez.Strings.LaunchDnNext);
        _sStartCta = I18n.str(Rez.Strings.LaunchStartCta);
        _sMenuHint = I18n.str(Rez.Strings.LaunchMenuHint);
        _sResumeTitle = I18n.str(Rez.Strings.LaunchResumeTitle);
        _sBadgePrefix = I18n.str(Rez.Strings.LaunchBadgeFmt);
        _sFreeTitle = I18n.str(Rez.Strings.LaunchFreeTitle);
        _sFreeMeta = I18n.str(Rez.Strings.LaunchFreeMeta);
        _sFreePreview = I18n.str(Rez.Strings.LaunchFreePreview);
        _sExShort = I18n.str(Rez.Strings.LaunchExShort);
        _sWarmShort = I18n.str(Rez.Strings.LaunchWarmShort);
        _sCoolShort = I18n.str(Rez.Strings.LaunchCoolShort);
        _sMinShort = I18n.str(Rez.Strings.UnitMinShort);
    }

    public function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2;
        _cy = _h / 2;
        _r = (_w < _h ? _w : _h) / 2;
        _ringPen = (_w >= 380) ? 6 : 4;
        _div1Half = (_w * 34) / 100;
        _div2Half = (_w * 38) / 100;
        _titleFont = (_w <= 245) ? Graphics.FONT_SMALL : Graphics.FONT_MEDIUM;
    }

    public function onShow() as Void {
        refreshReadinessBadge();
    }

    public function refreshReadinessBadge() as Void {
        var bundle = _syncService.getBundle();
        if (AdaptiveCoach.isEnabled(bundle.goal)) {
            var snap = AdaptiveCoach.getReadinessSnapshot();
            _readinessBadge = AdaptiveCoach.formatLaunchBadge(snap);
            if (snap.zone == AdaptiveCoach.ZONE_GREEN) {
                _readinessColor = 0x00EE66;
            } else if (snap.zone == AdaptiveCoach.ZONE_RED) {
                _readinessColor = 0xFF6644;
            } else {
                _readinessColor = 0xAAAAAA;
            }
        } else {
            _readinessBadge = "";
            _readinessColor = 0xAAAAAA;
        }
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

        _hasCheckpoint = _syncService.hasCheckpoint();

        if (_syncStatus.length() == 0) {
            _syncStatus = _syncService.getLastSyncLabel();
            _statusIsError = false;
        }

        updateSelectionLabels();
        refreshReadinessBadge();
    }

    public function hasCheckpoint() as Boolean {
        return _hasCheckpoint;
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

        _dayBadge = _sBadgePrefix + (_selectedIdx + 1).format("%d") + " / " + _dayKeys.size().format("%d");

        var plan = bundle.days.get(key);
        if (plan != null) {
            _selectedTitle = plan.title;
            var meta = plan.exercises.size().format("%d") + " " + _sExShort;
            if (plan.warmupSec > 0) {
                meta = meta + " · " + _sWarmShort + " " + (plan.warmupSec / 60).format("%d") + _sMinShort;
            }
            if (plan.cooldownSec > 0) {
                meta = meta + " · " + _sCoolShort + " " + (plan.cooldownSec / 60).format("%d") + _sMinShort;
            }
            _selectedMeta = meta;

            if (plan.exercises.size() >= 2) {
                _selectedPreview = plan.exercises[0].name + ", " + plan.exercises[1].name;
            } else if (plan.exercises.size() == 1) {
                _selectedPreview = plan.exercises[0].name;
            } else {
                _selectedPreview = "";
            }
        } else {
            _selectedTitle = _sFreeTitle;
            _selectedMeta = _sFreeMeta;
            _selectedPreview = _sFreePreview;
        }
    }

    private function fitText(dc as Graphics.Dc, raw as String, font as Graphics.FontDefinition, maxW as Number) as String {
        if (dc.getTextWidthInPixels(raw, font) <= maxW) {
            return raw;
        }
        var cut = raw;
        while (cut.length() > 4 && dc.getTextWidthInPixels(cut + "..", font) > maxW) {
            var sub = cut.substring(0, cut.length() - 1);
            if (sub == null) {
                break;
            }
            cut = sub;
        }
        return cut + "..";
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Outer cyan HUD ring (amber if unfinished session checkpoint exists)
        dc.setPenWidth(_ringPen);
        dc.setColor(_hasCheckpoint ? 0xFFAA00 : 0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_cx, _cy, _r - _ringPen);
        dc.setPenWidth(1);

        // Top UP arrow indicator
        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 10) / 100, Graphics.FONT_XTINY, _sUpPrev, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Manual workout counter badge + Adaptive Coach readiness pill OR unfinished workout badge
        if (_hasCheckpoint) {
            dc.setColor(0xFFCC00, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, (_h * 20) / 100, Graphics.FONT_XTINY, _sResumeTitle, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else if (_readinessBadge.length() > 0) {
            var topBadge = fitText(dc, _dayBadge + " · " + _readinessBadge, Graphics.FONT_XTINY, (_w * 72) / 100);
            dc.setColor(_readinessColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, (_h * 20) / 100, Graphics.FONT_XTINY, topBadge, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, (_h * 20) / 100, Graphics.FONT_XTINY, _dayBadge, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Divider 1
        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - _div1Half, (_h * 26) / 100, _cx + _div1Half, (_h * 26) / 100);

        // Selected Workout Title (truncated safely to circular chord)
        var titleStr = fitText(dc, _selectedTitle, _titleFont, (_w * 84) / 100);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 36) / 100, _titleFont, titleStr, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Exercise count & cardio summary
        dc.setColor(0x00DD66, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 47) / 100, Graphics.FONT_XTINY, _selectedMeta, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // First exercises preview
        var prev = fitText(dc, _selectedPreview, Graphics.FONT_XTINY, (_w * 84) / 100);
        dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 56) / 100, Graphics.FONT_XTINY, prev, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Divider 2
        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(_cx - _div2Half, (_h * 64) / 100, _cx + _div2Half, (_h * 64) / 100);

        // Start CTA
        dc.setColor(0x00EE00, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 72) / 100, Graphics.FONT_TINY, _sStartCta, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Menu / Sync status hint
        var hintTxt = _statusIsError ? _syncStatus : _sMenuHint;
        dc.setColor(_statusIsError ? 0xFF4444 : 0x888888, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 81) / 100, Graphics.FONT_XTINY, fitText(dc, hintTxt, Graphics.FONT_XTINY, (_w * 68) / 100), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Bottom DOWN arrow indicator
        dc.setColor(0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 90) / 100, Graphics.FONT_XTINY, _sDnNext, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}