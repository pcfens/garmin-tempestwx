import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;

(:background)
class TempestServiceDelegate extends System.ServiceDelegate {

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        var apiKey = Application.Properties.getValue("ApiKey") as String?;
        var stationId = Application.Properties.getValue("StationId") as Number?;

        System.println("[Tempest BG] Temporal event fired");

        if (apiKey == null || apiKey.equals("") || stationId == null || stationId == 0) {
            System.println("[Tempest BG] No credentials configured, skipping");
            Background.exit(null);
            return;
        }

        var url = "https://swd.weatherflow.com/swd/rest/observations/station/" + stationId.toString() + "?api_key=" + apiKey;
        System.println("[Tempest BG] Fetching: " + url);

        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => { "Accept" => "application/json" },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };

        Communications.makeWebRequest(url, null, options, method(:onReceive));
    }

    function onReceive(responseCode as Number, data as Dictionary or String or Null) as Void {
        System.println("[Tempest BG] Response code: " + responseCode.toString());

        if (responseCode == 200 && data != null) {
            // Pass the full response to the foreground app via Background.exit()
            Background.exit(data);
        } else {
            Background.exit(null);
        }
    }
}
