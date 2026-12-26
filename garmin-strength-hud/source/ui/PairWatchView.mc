import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

/**
 * Displays the watch-generated scannable QR Code + 6-char Pairing Code & License status.
 * Scanning the QR code with iPhone/Android camera or inside the companion app binds the watch instantly.
 * Press UP/DOWN (or tap) to toggle between QR+Code view and Large Code-only view.
 */
class PairWatchView extends WatchUi.View {

    private var _syncService as SyncService;
    private var _code as String = "";
    private var _qrBytes as ByteArray?;
    private var _showQr as Boolean = true;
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
        _qrBytes = null;
        _status = I18n.str(Rez.Strings.PairRequesting);
        WatchUi.requestUpdate();
        _syncService.startWatchPairing(method(:onPairCodeReceived));
    }

    public function toggleDisplayMode() as Void {
        if (_qrBytes != null) {
            _showQr = !_showQr;
            WatchUi.requestUpdate();
        }
    }

    public function onPairCodeReceived(success as Boolean, codeOrErr as String, paired as Boolean) as Void {
        if (success) {
            _code = codeOrErr;
            _isError = false;
            _status = paired ? I18n.str(Rez.Strings.PairPairedOk) : I18n.str(Rez.Strings.PairEnterHint);
            try {
                var pairUrl = _syncService.getApiBaseUrl() + "/p/" + _code;
                _qrBytes = QrCode.encodeVersion3LBytes(pairUrl);
                if (_qrBytes == null) {
                    // Fallback if user configured a very long custom apiBaseUrl (> 44 chars)
                    _qrBytes = QrCode.encodeVersion3LBytes("strengthhud-ciq://pair?code=" + _code);
                }
            } catch (ex) {
                _qrBytes = null;
            }
        } else {
            _code = "";
            _qrBytes = null;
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

    private function formatCode(raw as String) as String {
        if (raw.length() == 6) {
            var p1 = raw.substring(0, 3);
            var p2 = raw.substring(3, 6);
            if (p1 != null && p2 != null) {
                return p1 + "-" + p2;
            }
        }
        return raw;
    }

    public function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var qr = _qrBytes;
        if (_code.length() > 0 && _showQr && qr != null) {
            // Crisp QR code centered inside circular bezel with high-contrast white quiet zone
            var availPx = (_w * 54) / 100;
            var modPx = availPx / QrCode.SIZE;
            if (modPx < 3) {
                modPx = 3;
            }
            var qrPx = modPx * QrCode.SIZE;
            var pad = modPx * 2;
            var boxSize = qrPx + pad * 2;
            var boxX = _cx - (boxSize / 2);
            var boxY = ((_h * 45) / 100) - (boxSize / 2);

            // White quiet zone background
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_WHITE);
            dc.fillRectangle(boxX, boxY, boxSize, boxSize);

            // Black QR modules (run-length batched per row for ultra-fast rendering on MIP MCUs)
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
            var startX = boxX + pad;
            var startY = boxY + pad;
            for (var r = 0; r < QrCode.SIZE; r++) {
                var rowOff = r * QrCode.SIZE;
                var py = startY + r * modPx;
                var c = 0;
                while (c < QrCode.SIZE) {
                    if ((qr[rowOff + c] & 1) == 1) {
                        var runStart = c;
                        while (c < QrCode.SIZE && (qr[rowOff + c] & 1) == 1) {
                            c += 1;
                        }
                        dc.fillRectangle(startX + runStart * modPx, py, (c - runStart) * modPx, modPx);
                    } else {
                        c += 1;
                    }
                }
            }

            // Human-readable 6-char code right below QR
            dc.setColor(0x00EE66, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, (_h * 84) / 100, Graphics.FONT_SMALL, formatCode(_code), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // Text-only / loading / error / big code fallback layout
        dc.setPenWidth((_w >= 380) ? 6 : 4);
        dc.setColor(_trialEndedPrompt ? 0xFFAA00 : 0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(_cx, _cy, _r - 5);
        dc.setPenWidth(1);

        var title = _trialEndedPrompt ? I18n.str(Rez.Strings.LicenseTrialEnded) : I18n.str(Rez.Strings.PairTitle);
        dc.setColor(_trialEndedPrompt ? 0xFFCC00 : 0x00BBFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 18) / 100, Graphics.FONT_XTINY, title, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        if (_code.length() > 0) {
            dc.setColor(0x00EE66, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, (_h * 44) / 100, Graphics.FONT_LARGE, formatCode(_code), Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            dc.setColor(_isError ? 0xFF5555 : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, (_h * 44) / 100, Graphics.FONT_SMALL, _status, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        var subLine = _trialEndedPrompt ? I18n.str(Rez.Strings.LicenseUnlockHint) : _status;
        dc.setColor(0xCCCCCC, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, (_h * 64) / 100, Graphics.FONT_XTINY, subLine, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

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

    public function onNextPage() as Boolean {
        _view.toggleDisplayMode();
        return true;
    }

    public function onPreviousPage() as Boolean {
        _view.toggleDisplayMode();
        return true;
    }

    public function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        _view.toggleDisplayMode();
        return true;
    }

    public function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }
}
