import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class PollView extends WatchUi.View {

    var _statusText as Lang.String = "Watching...";
    var _requestText as Lang.String = "";

    function initialize() {
        View.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;

        dc.drawText(cx, cy - 20, Graphics.FONT_SMALL, _statusText,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        if (!_requestText.equals("")) {
            dc.drawText(cx, cy + 20, Graphics.FONT_TINY, _requestText,
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    function setStatus(text as Lang.String) as Void {
        _statusText = text;
        WatchUi.requestUpdate();
    }

    function setRequest(text as Lang.String) as Void {
        _requestText = text;
        WatchUi.requestUpdate();
    }
}
