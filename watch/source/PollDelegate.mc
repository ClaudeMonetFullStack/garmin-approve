import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class PollDelegate extends WatchUi.BehaviorDelegate {

    var _view as PollView;
    var _timer as Timer.Timer;
    var _serverUrl as Lang.String;
    var _apiKey as Lang.String;
    var _pendingRequestId as Lang.String = "";
    var _polling as Lang.Boolean = false;

    function initialize(view as PollView) {
        BehaviorDelegate.initialize();
        _view = view;

        _serverUrl = WatchUi.loadResource(Rez.Strings.ServerUrl) as Lang.String;
        _apiKey = WatchUi.loadResource(Rez.Strings.ApiKey) as Lang.String;

        _timer = new Timer.Timer();
        _timer.start(method(:onTimer), 3000, true);
    }

    function onTimer() as Void {
        if (_polling) {
            return;
        }
        _polling = true;
        pollPending();
    }

    function pollPending() as Void {
        var url = _serverUrl + "/pending";
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => {
                "X-API-Key" => _apiKey
            },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, null, options, method(:onPollResponse));
    }

    function onPollResponse(responseCode as Lang.Number, data as Lang.Dictionary or Null) as Void {
        _polling = false;

        if (responseCode != 200 || data == null) {
            _view.setStatus("Watching...");
            _view.setRequest("(" + responseCode.toString() + ")");
            return;
        }

        if (!data.hasKey("request_id")) {
            _view.setStatus("Watching...");
            _view.setRequest("");
            return;
        }

        var requestId = data["request_id"] as Lang.String;
        var summary = data["summary"] as Lang.String;
        _pendingRequestId = requestId;

        _timer.stop();

        var dialog = new WatchUi.Confirmation(summary);
        WatchUi.pushView(dialog, new ConfirmDelegate(_pendingRequestId, _serverUrl, _apiKey, self), WatchUi.SLIDE_UP);
    }

    function resumePolling() as Void {
        _pendingRequestId = "";
        _view.setStatus("Watching...");
        _view.setRequest("");
        _timer.start(method(:onTimer), 3000, true);
    }

    function onBack() as Lang.Boolean {
        _timer.stop();
        return false;
    }
}
