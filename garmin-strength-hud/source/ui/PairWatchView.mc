import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

/**
 * Displays the watch-generated 6-char Pairing Code & License status (Trial / Pro)
 * so the user can bind this watch once in Web Companion / iOS / Android with zero manual settings.
 */
class PairWatchView extends WatchUi.View {

    private var _syncService as SyncService;
    private var _code as String = "";
    private var _status as String = "";
    private var _isError as Boolean = false;
    private var _trialEndedPrompt as Boolean = false;

    private var _w as Number = 280;
    private var _h as Number = 280;
    private var _cx as Number = 140;
    private var _cy as Number = 140;
    private var _r as Number = 140;

    public function initialize(syncService as SyncService, trialEndedPrompt as Boolean) {
        View.initialize();
        _syncService = syncService;
        _trialEndedPrompt = trialEndedPrompt;
        _status = I18n.str(Rez.Strings.PairRequesting);
    }

    public function onShow() as Void {
        requestCode();
    }

    public function requestCode() as Void {
        _isError = false;
        _code = "";
        _status = I18n.str(Rez.Strings.PairRequesting);
        WatchUi.requestUpdate();
        _syncService.startWatchPairing(method(:onPairCodeReceived));
    }

    public function onPairCodeReceived(success as Boolean, codeOrErr as String, paired as Boolean) as Void {
        if (success) {
            _code = codeOrErr;
            _isError = false;
            _status = paired ? I18n.str(Rez.Strings.PairPairedOk) : I18n.str(Rez.Strings.PairEnterHint);
        } else {
            _code = "";
            _isError = true;
            _status = codeOrErr;
        }
        WatchUi.requestUpdate();
    }

    public function onLayout(dc as Graphics.Dc) as Void {
        _w = dc.getWidth();
        _h = dc.getHeight();
        _cx = _w / 2;
        _cy = _h / 2;
        _r = (_w < _h ? _w : _h) / 2;
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        dc.setPenWidth((_w >= 380) ? 6 : 4);
        dc.setColor(_trialEndedPrompt ? 0xFFAA00 : 0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_cx, _cy, _r - 5);
        dc.setPenWidth(1);

        var title = _trialEndedPrompt ? I18n.str(Rez.Strings.LicenseTrialEnded) : I18n.str(Rez.Strings.PairTitle);
        dc.setColor(_trialEndedPrompt ? 0xFFCC00 : 0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 18) / 100, Graphics.FONT_XTINY, title, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // Big 6-char pairing code (or loading/error)
        if (_code.length() > 0) {
            var formatted = _code;
            if (_code.length() == 6) {
                var p1 = _code.substring(0, 3);
                var p2 = _code.substring(3, 6);
                if (p1 != null && p2 != null) {
                    formatted = p1 + "-" + p2;
                }
            }
            dc.setColor(0x00EE66, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, (_h * 44) / 100, Graphics.FONT_LARGE, formatted, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            dc.setColor(_isError ? 0xFF5555 : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, (_h * 44) / 100, Graphics.FONT_SMALL, _status, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // Hint line
        var subLine = _trialEndedPrompt ? I18n.str(Rez.Strings.LicenseUnlockHint) : _status;
        dc.setColor(0xCCCCCC, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 64) / 100, Graphics.FONT_XTINY, subLine, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        // License summary badge
        dc.setColor(LicenseService.isPro() ? 0x00EE66 : 0x888888, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 78) / 100, Graphics.FONT_XTINY, LicenseService.getStatusSummary(), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}

class PairWatchDelegate extends WatchUi.BehaviorDelegate {

    private var _view as PairWatchView;

    public function initialize(view as PairWatchView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    public function onSelect() as Boolean {
        _view.requestCode();
        return true;
    }

    public function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
