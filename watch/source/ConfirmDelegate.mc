import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

class ConfirmDelegate extends WatchUi.ConfirmationDelegate {

    var _requestId as Lang.String;
    var _serverUrl as Lang.String;
    var _apiKey as Lang.String;
    var _pollDelegate as PollDelegate;

    function initialize(requestId as Lang.String, serverUrl as Lang.String, apiKey as Lang.String, pollDelegate as PollDelegate) {
        ConfirmationDelegate.initialize();
        _requestId = requestId;
        _serverUrl = serverUrl;
        _apiKey = apiKey;
        _pollDelegate = pollDelegate;
    }

    function onResponse(response as WatchUi.Confirm) as Lang.Boolean {
        var decision;
        if (response == WatchUi.CONFIRM_YES) {
            decision = "allow";
        } else {
            decision = "deny";
        }

        postDecision(decision);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
        return true;
    }

    function postDecision(decision as Lang.String) as Void {
        var url = _serverUrl + "/decision/" + _requestId;
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_POST,
            :headers => {
                "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON,
                "X-API-Key" => _apiKey
            },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        var body = {
            "decision" => decision
        };
        Communications.makeWebRequest(url, body, options, method(:onPostResponse));
    }

    function onPostResponse(responseCode as Lang.Number, data as Lang.Dictionary or Null) as Void {
        if (responseCode != 200) {
            System.println("Decision POST failed: " + responseCode.toString());
        }
        _pollDelegate.resumePolling();
    }
}
