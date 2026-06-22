import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;
import Toybox.Application;
import Toybox.Communications;

class TempestDetailView extends WatchUi.View {

    private var _data as Dictionary? = null;
    private var _stationName as String = "Tempest";
    private var _error as String? = null;
    private var _units as Dictionary? = null;

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        // If we already have data from the glance/background, use it
        if ($.weatherData != null) {
            _data = $.weatherData;
            _stationName = $.stationName;
            _units = $.stationUnits;
        }
        // Always fetch fresh data in the background
        fetchWeatherData();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var width = dc.getWidth();
        var height = dc.getHeight();
        var centerX = width / 2;

        if (_error != null) {
            dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(centerX, height / 2, Graphics.FONT_SMALL, _error as String, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        if (_data == null) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(centerX, height / 2, Graphics.FONT_SMALL, "Waiting for data...", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var obs = _data as Dictionary;
        var lineHeight = dc.getFontHeight(Graphics.FONT_XTINY) + 2;
        var startY = lineHeight; // Start near top with some padding

        // Station name header
        dc.setColor(Graphics.COLOR_BLUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(centerX, startY, Graphics.FONT_TINY, _stationName, Graphics.TEXT_JUSTIFY_CENTER);
        startY += dc.getFontHeight(Graphics.FONT_TINY) + 4;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        // Temperature & Feels Like
        var tempStr = formatTemp(obs.get("air_temperature"));
        var feelsStr = formatTemp(obs.get("feels_like"));
        dc.drawText(centerX, startY, Graphics.FONT_SMALL, tempStr, Graphics.TEXT_JUSTIFY_CENTER);
        startY += dc.getFontHeight(Graphics.FONT_SMALL) + 2;

        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(centerX, startY, Graphics.FONT_XTINY, "Feels " + feelsStr, Graphics.TEXT_JUSTIFY_CENTER);
        startY += lineHeight + 2;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        // Humidity & Dew Point
        var humidity = obs.get("relative_humidity");
        var dewPoint = obs.get("dew_point");
        var humLine = "RH: ";
        if (humidity != null) {
            humLine += (humidity as Number).toString() + "%";
        } else {
            humLine += "--";
        }
        humLine += "  Dew: " + formatTemp(dewPoint);
        dc.drawText(centerX, startY, Graphics.FONT_XTINY, humLine, Graphics.TEXT_JUSTIFY_CENTER);
        startY += lineHeight;

        // Wind (no gust) - only if enabled
        var showWind = Application.Properties.getValue("ShowWind") as Boolean?;
        if (showWind == null) { showWind = true; }
        if (showWind) {
            var windAvg = obs.get("wind_avg") as Float?;
            var windDir = obs.get("wind_direction") as Number?;
            var windLine = "Wind: " + formatWind(windAvg) + " " + getWindUnit();
            if (windDir != null) {
                windLine += " " + degreesToCardinal(windDir);
            }
            dc.drawText(centerX, startY, Graphics.FONT_XTINY, windLine, Graphics.TEXT_JUSTIFY_CENTER);
            startY += lineHeight;
        }

        // Pressure
        var pressure = obs.get("sea_level_pressure") as Float?;
        if (pressure == null) {
            pressure = obs.get("barometric_pressure") as Float?;
        }
        if (pressure != null) {
            var pressUnit = "mb";
            var pressVal = pressure;
            if (_units != null) {
                var up = _units.get("units_pressure");
                if (up != null && up.equals("inhg")) {
                    pressVal = pressure * 0.02953;
                    pressUnit = "inHg";
                    dc.drawText(centerX, startY, Graphics.FONT_XTINY, "Pres: " + pressVal.format("%.2f") + pressUnit, Graphics.TEXT_JUSTIFY_CENTER);
                } else {
                    dc.drawText(centerX, startY, Graphics.FONT_XTINY, "Pres: " + pressVal.format("%.1f") + pressUnit, Graphics.TEXT_JUSTIFY_CENTER);
                }
            } else {
                dc.drawText(centerX, startY, Graphics.FONT_XTINY, "Pres: " + pressVal.format("%.1f") + pressUnit, Graphics.TEXT_JUSTIFY_CENTER);
            }
            startY += lineHeight;
        }

        // Rain - always show today's accumulation
        var precip = obs.get("precip") as Float?;
        var precipDay = obs.get("precip_accum_local_day") as Float?;
        var rainLine = "Rain today: ";
        if (precipDay != null && precipDay > 0.0) {
            rainLine += formatPrecip(precipDay);
        } else {
            rainLine += formatPrecip(0.0);
        }
        if (precip != null && precip > 0.0) {
            rainLine += " (" + formatPrecip(precip) + "/h now)";
        }
        dc.drawText(centerX, startY, Graphics.FONT_XTINY, rainLine, Graphics.TEXT_JUSTIFY_CENTER);
        startY += lineHeight;

        // UV
        var uv = obs.get("uv") as Float?;
        if (uv != null && uv >= 1.0) {
            dc.drawText(centerX, startY, Graphics.FONT_XTINY, "UV: " + uv.format("%.1f"), Graphics.TEXT_JUSTIFY_CENTER);
            startY += lineHeight;
        }

        // Lightning - show time since last strike (only within 24h)
        var strikeEpoch = obs.get("lightning_strike_last_epoch") as Number?;
        var strikeDistance = obs.get("lightning_strike_last_distance") as Float?;
        var strikes = obs.get("lightning_strike_count") as Number?;
        if (strikeEpoch != null && strikeEpoch > 0) {
            var now = Time.now().value();
            var ago = now - strikeEpoch;
            if (ago < 86400) { // within 24 hours
                var ltLine = "Lightning: " + formatTimeAgo(ago) + " ago";
                if (strikeDistance != null) {
                    var distUnit = "km";
                    var distVal = strikeDistance;
                    if (_units != null) {
                        var ud = _units.get("units_distance");
                        if (ud != null && ud.equals("mi")) {
                            distVal = strikeDistance * 0.6214;
                            distUnit = "mi";
                        }
                    }
                    ltLine += " " + distVal.format("%.0f") + distUnit;
                }
                if (strikes != null && strikes > 0) {
                    ltLine += " (" + strikes.toString() + "x)";
                }
                dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
                dc.drawText(centerX, startY, Graphics.FONT_XTINY, ltLine, Graphics.TEXT_JUSTIFY_CENTER);
                startY += lineHeight;
            }
        }
    }

    private function formatTemp(val) as String {
        if (val == null) { return "--"; }
        var temp = val as Float;
        if (_units != null) {
            var ut = _units.get("units_temp");
            if (ut != null && ut.equals("f")) {
                temp = temp * 9.0 / 5.0 + 32.0;
                return temp.format("%.0f") + "°F";
            }
        }
        return temp.format("%.0f") + "°C";
    }

    private function formatWind(val) as String {
        if (val == null) { return "--"; }
        var wind = val as Float;
        if (_units != null) {
            var uw = _units.get("units_wind");
            if (uw != null) {
                if (uw.equals("mph")) {
                    return (wind * 2.237).format("%.0f");
                } else if (uw.equals("kph")) {
                    return (wind * 3.6).format("%.0f");
                } else if (uw.equals("kts")) {
                    return (wind * 1.944).format("%.0f");
                }
            }
        }
        return wind.format("%.1f");
    }

    private function getWindUnit() as String {
        if (_units != null) {
            var uw = _units.get("units_wind");
            if (uw != null) {
                if (uw.equals("mph")) { return "mph"; }
                else if (uw.equals("kph")) { return "kph"; }
                else if (uw.equals("kts")) { return "kts"; }
            }
        }
        return "m/s";
    }

    private function formatPrecip(val as Float) as String {
        if (_units != null) {
            var up = _units.get("units_precip");
            if (up != null && up.equals("in")) {
                return (val * 0.03937).format("%.2f") + "in";
            }
        }
        return val.format("%.1f") + "mm";
    }

    private function degreesToCardinal(degrees as Number) as String {
        var dirs = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
                    "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"] as Array<String>;
        var index = ((degrees + 11) / 22) % 16;
        return dirs[index];
    }

    private function formatTimeAgo(seconds as Number) as String {
        if (seconds < 60) {
            return seconds.toString() + "s";
        } else if (seconds < 3600) {
            return (seconds / 60).toString() + "m";
        } else if (seconds < 86400) {
            return (seconds / 3600).toString() + "h";
        } else {
            return (seconds / 86400).toString() + "d";
        }
    }

    function fetchWeatherData() as Void {
        var apiKey = Application.Properties.getValue("ApiKey") as String?;
        var stationId = Application.Properties.getValue("StationId") as Number?;

        System.println("[Tempest Detail] ApiKey: '" + (apiKey != null ? apiKey : "null") + "'");
        System.println("[Tempest Detail] StationId: " + (stationId != null ? stationId.toString() : "null"));

        if (apiKey == null || apiKey.equals("") || stationId == null || stationId == 0) {
            _error = "Configure API token\nand Station ID\nin Garmin Connect";
            WatchUi.requestUpdate();
            return;
        }

        var url = "https://swd.weatherflow.com/swd/rest/observations/station/" + stationId.toString() + "?api_key=" + apiKey;
        System.println("[Tempest Detail] Request URL: " + url);

        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => { "Accept" => "application/json" },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };

        Communications.makeWebRequest(url, null, options, method(:onReceive));
    }

    function onReceive(responseCode as Number, data as Dictionary or String or Null) as Void {

        System.println("[Tempest Detail] Response code: " + responseCode.toString());

        if (responseCode != 200 || data == null) {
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

        var name = dataDict.get("station_name");
        if (name != null) {
            _stationName = name as String;
        }

        _units = dataDict.get("station_units") as Dictionary?;

        var obs = dataDict.get("obs") as Array?;
        if (obs == null || obs.size() == 0) {
            _error = "No observation data";
            WatchUi.requestUpdate();
            return;
        }

        _data = obs[0] as Dictionary;
        WatchUi.requestUpdate();
    }
}
