import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;
import Toybox.Application;
import Toybox.Application.Storage;
import Toybox.Communications;

(:glance)
class TempestGlanceView extends WatchUi.GlanceView {

    private var _temperature as String = "--";
    private var _stationName as String = "Tempest";
    private var _conditionLine as String = "";
    private var _error as String? = null;
    private var _refreshTimer as Timer.Timer? = null;
    private var _hasLightning as Boolean = false;
    private var _dewPointC as Float = 10.0; // raw dew point in Celsius for comfort bar

    private const REFRESH_INTERVAL_MS = 300000; // 5 minutes

    function initialize() {
        GlanceView.initialize();
    }

    function onShow() as Void {
        // Load cached background data for instant display
        if ($.weatherData != null) {
            if (!$.stationName.equals("")) {
                _stationName = $.stationName;
            }
            applyObservation($.weatherData as Dictionary, $.stationUnits);
        }
        // Always fetch fresh data on top
        fetchWeatherData();
        startRefreshTimer();
    }

    function onHide() as Void {
        stopRefreshTimer();
    }

    private function startRefreshTimer() as Void {
        if (_refreshTimer == null) {
            _refreshTimer = new Timer.Timer();
        }
        _refreshTimer.start(method(:onRefreshTimer), REFRESH_INTERVAL_MS, true);
    }

    private function stopRefreshTimer() as Void {
        if (_refreshTimer != null) {
            _refreshTimer.stop();
        }
    }

    function onRefreshTimer() as Void {
        System.println("[Tempest] Refresh timer fired, fetching new data");
        fetchWeatherData();
    }

    function onUpdate(dc as Dc) as Void {
        var height = dc.getHeight();

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        if (_error != null) {
            dc.drawText(0, height / 2, Graphics.FONT_GLANCE, _error as String, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // Line 1: Station name + temperature
        var tempStr = _stationName + " - " + _temperature;
        dc.drawText(0, height * 0.3, Graphics.FONT_GLANCE, tempStr, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        // Dew point comfort bar between lines
        var barWidth = dc.getWidth();
        drawComfortBar(dc, 0, (height * 0.5 - 2).toNumber(), barWidth, 5);

        // Line 2: Conditional info (wind, rain, humidity)
        if (!_conditionLine.equals("")) {
            var textX = 0;
            if (_hasLightning) {
                // Draw lightning bolt icon
                drawLightningBolt(dc, 2, (height * 0.7 - 6).toNumber(), 10);
                textX = 14;
            }
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(textX, height * 0.7, Graphics.FONT_XTINY, _conditionLine, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    function fetchWeatherData() as Void {
        var apiKey = Application.Properties.getValue("ApiKey") as String?;
        var stationId = Application.Properties.getValue("StationId") as Number?;

        System.println("[Tempest] ApiKey value: '" + (apiKey != null ? apiKey : "null") + "'");
        System.println("[Tempest] StationId value: " + (stationId != null ? stationId.toString() : "null"));

        if (apiKey == null || apiKey.equals("") || stationId == null || stationId == 0) {
            _error = "Setup needed";
            WatchUi.requestUpdate();
            return;
        }

        var url = "https://swd.weatherflow.com/swd/rest/observations/station/" + stationId.toString() + "?api_key=" + apiKey;
        System.println("[Tempest] Request URL: " + url);

        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => { "Accept" => "application/json" },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };

        Communications.makeWebRequest(url, null, options, method(:onReceive));
    }

    function onReceive(responseCode as Number, data as Dictionary or String or Null) as Void {

        System.println("[Tempest] Response code: " + responseCode.toString());
        if (data != null) {
            System.println("[Tempest] Response data received");
        } else {
            System.println("[Tempest] Response data is null");
        }

        if (responseCode != 200 || data == null) {
            // Provide user-friendly error messages
            if (responseCode == 401) {
                _error = "Invalid API token";
            } else if (responseCode == 404) {
                _error = "Station not found";
            } else if (responseCode == 403) {
                _error = "Access denied";
            } else if (responseCode == -104) {
                _error = "No phone connection";
            } else if (responseCode == -2) {
                _error = "No internet";
            } else if (responseCode == -300) {
                _error = "Network timeout";
            } else if (responseCode == -400) {
                _error = "Invalid response";
            } else {
                _error = "Error: " + responseCode.toString();
            }
            WatchUi.requestUpdate();
            return;
        }

        var dataDict = data as Dictionary;

        // Store station name
        var name = dataDict.get("station_name");
        if (name != null) {
            _stationName = name as String;
            $.stationName = _stationName;
        }

        // Get the station_units to know what units are configured
        var units = dataDict.get("station_units") as Dictionary?;
        $.stationUnits = units;

        // Get the observation data - it's in the "obs" array, first element
        var obs = dataDict.get("obs") as Array?;
        if (obs == null || obs.size() == 0) {
            _error = "No data";
            WatchUi.requestUpdate();
            return;
        }

        var observation = obs[0] as Dictionary;

        // Store full weather data for the detail view
        $.weatherData = observation;

        // Persist to storage so next glance load is instant
        Application.Storage.setValue("weatherData", $.weatherData);
        Application.Storage.setValue("stationName", $.stationName);
        Application.Storage.setValue("stationUnits", $.stationUnits);

        applyObservation(observation, units);
        WatchUi.requestUpdate();
    }

    private function applyObservation(observation as Dictionary, units as Dictionary?) as Void {
        var tempUnit = "°";
        if (units != null) {
            var ut = units.get("units_temp");
            if (ut != null && ut.equals("f")) {
                tempUnit = "°F";
            } else {
                tempUnit = "°C";
            }
        }

        // Extract temperature
        var airTemp = observation.get("air_temperature");
        if (airTemp != null) {
            var tempVal = (airTemp as Float);
            if (units != null) {
                var ut = units.get("units_temp");
                if (ut != null && ut.equals("f")) {
                    tempVal = tempVal * 9.0 / 5.0 + 32.0;
                }
            }
            _temperature = tempVal.format("%.0f") + tempUnit;
        }

        // Build condition line based on current conditions
        _conditionLine = buildConditionLine(observation, units);

        // Store raw dew point for comfort bar (always in Celsius from API)
        var dp = observation.get("dew_point") as Float?;
        if (dp != null) {
            _dewPointC = dp;
        }
    }

    // Build a context-aware second line for the glance
    private function buildConditionLine(obs as Dictionary, units as Dictionary?) as String {
        var parts = [] as Array<String>;
        _hasLightning = false;
        var showWind = Application.Properties.getValue("ShowWind") as Boolean?;
        if (showWind == null) { showWind = true; }

        // Show lightning if recent (within last 3 hours)
        var strikeEpoch = obs.get("lightning_strike_last_epoch") as Number?;
        var strikeDistance = obs.get("lightning_strike_last_distance") as Float?;
        if (strikeEpoch != null && strikeEpoch > 0) {
            var now = Time.now().value();
            var ago = now - strikeEpoch;
            if (ago < 10800) { // within 3 hours
                var distStr = "";
                if (strikeDistance != null) {
                    var distUnit = "km";
                    var distVal = strikeDistance;
                    if (units != null) {
                        var ud = units.get("units_distance");
                        if (ud != null && ud.equals("mi")) {
                            distVal = strikeDistance * 0.6214;
                            distUnit = "mi";
                        }
                    }
                    distStr = " " + distVal.format("%.0f") + distUnit;
                }
                parts.add(formatTimeAgo(ago) + distStr);
                _hasLightning = true;
            }
        }

        // Show rain if it's currently raining
        var precip = obs.get("precip") as Float?;
        if (precip != null && precip > 0.0) {
            var precipVal = precip;
            var precipUnit = "mm/h";
            if (units != null) {
                var up = units.get("units_precip");
                if (up != null && up.equals("in")) {
                    precipVal = precip * 0.03937;
                    precipUnit = "in/h";
                }
            }
            parts.add(precipVal.format("%.1f") + precipUnit);
        }

        // Show wind if significant (> 3 m/s raw) and enabled
        if (showWind) {
            var windAvg = obs.get("wind_avg") as Float?;
            if (windAvg != null && windAvg > 3.0) {
                var windUnit = "m/s";
                var windVal = windAvg;
                if (units != null) {
                    var uw = units.get("units_wind");
                    if (uw != null) {
                        if (uw.equals("mph")) {
                            windUnit = "mph";
                            windVal = windAvg * 2.237;
                        } else if (uw.equals("kph")) {
                            windUnit = "kph";
                            windVal = windAvg * 3.6;
                        } else if (uw.equals("kts")) {
                            windUnit = "kts";
                            windVal = windAvg * 1.944;
                        }
                    }
                }
                parts.add(windVal.format("%.0f") + windUnit);
            }
        }

        // Show dew point if nothing else notable
        if (parts.size() == 0) {
            var dewPoint = obs.get("dew_point") as Float?;
            if (dewPoint != null) {
                var dpVal = dewPoint;
                var dpUnit = "°C";
                if (units != null) {
                    var ut = units.get("units_temp");
                    if (ut != null && ut.equals("f")) {
                        dpVal = dewPoint * 9.0 / 5.0 + 32.0;
                        dpUnit = "°F";
                    }
                }
                parts.add("Dew " + dpVal.format("%.0f") + dpUnit);
            }
        }

        // Show UV if high (>= 3)
        var uv = obs.get("uv") as Float?;
        if (uv != null && uv >= 3.0) {
            parts.add("UV " + uv.format("%.0f"));
        }

        var result = "";
        for (var i = 0; i < parts.size(); i++) {
            if (i > 0) { result += " "; }
            result += parts[i];
        }
        return result;
    }

    // Draw a dew point comfort bar with color segments and position marker
    // Scale: 0°C to 28°C covers dry through miserable (Southeast US adjusted)
    private function drawComfortBar(dc as Dc, x as Number, y as Number, width as Number, barHeight as Number) as Void {
        // Dew point comfort zones in Celsius (Southeast US adjusted):
        // < 10°C (50°F): Dry/Pleasant
        // 10-16°C (50-60°F): Comfortable
        // 16-18°C (60-65°F): Starting to notice
        // 18-21°C (65-70°F): Humid/Sticky
        // 21-24°C (70-75°F): Oppressive
        // > 24°C (75°F+): Miserable/Tropical
        var minDp = 0.0;
        var maxDp = 28.0;
        var range = maxDp - minDp;

        var segments = [
            [10.0, 0x00AA00],  // Dry/Pleasant: green
            [16.0, 0x88CC00],  // Comfortable: yellow-green
            [18.0, 0xFFCC00],  // Noticeable: yellow
            [21.0, 0xFF8800],  // Humid/Sticky: orange
            [24.0, 0xFF2200],  // Oppressive: red
            [28.0, 0xAA0000]   // Miserable: dark red
        ] as Array< Array >;

        var prevX = x;
        for (var i = 0; i < segments.size(); i++) {
            var endDp = segments[i][0] as Float;
            var color = segments[i][1] as Number;
            var segEndX = x + ((endDp - minDp) / range * width).toNumber();
            if (segEndX > x + width) { segEndX = x + width; }
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(prevX, y, segEndX - prevX, barHeight);
            prevX = segEndX;
        }

        // Draw position marker - vertical white bar
        var dpClamped = _dewPointC;
        if (dpClamped < minDp) { dpClamped = minDp; }
        if (dpClamped > maxDp) { dpClamped = maxDp; }
        var markerX = x + ((dpClamped - minDp) / range * width).toNumber();

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(markerX - 1, y - 1, 2, barHeight + 2);
    }

    private function drawLightningBolt(dc as Dc, x as Number, y as Number, size as Number) as Void {
        // Draw a lightning bolt polygon
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        var x0 = x + (size * 0.5).toNumber();
        var x1 = x + (size * 0.2).toNumber();
        var x2 = x + (size * 0.55).toNumber();
        var x3 = x + (size * 0.35).toNumber();
        var x4 = x + (size * 0.8).toNumber();
        var x5 = x + (size * 0.45).toNumber();
        var x6 = x + (size * 0.7).toNumber();
        var y0 = y;
        var y1 = y + (size * 0.5).toNumber();
        var y3 = y + size;
        var y4 = y + (size * 0.4).toNumber();
        drawPoly(dc, [[x0, y0], [x1, y1], [x2, y1], [x3, y3], [x4, y4], [x5, y4], [x6, y0]]);
    }

    //! Wrapper to call fillPolygon without strict type errors
    private function drawPoly(dc as Dc, pts as Array) as Void {
        dc.fillPolygon(pts);
    }

    private function formatTimeAgo(seconds as Number) as String {
        if (seconds < 60) {
            return seconds.toString() + "s";
        } else if (seconds < 3600) {
            return (seconds / 60).toString() + "m";
        } else {
            return (seconds / 3600).toString() + "h";
        }
    }
}
