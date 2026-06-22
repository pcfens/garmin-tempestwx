import Toybox.Application;
import Toybox.Application.Storage;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Shared weather data storage so glance and detail views can access it
var weatherData as Dictionary? = null;
var stationName as String = "";
var stationUnits as Dictionary? = null;

(:background)
class TempestApp extends Application.AppBase {

    private const BG_INTERVAL_SECONDS = 1800; // 30 minutes

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
        // Restore cached data from persistent storage
        loadCachedData();
        // Register for background temporal events every 30 minutes
        registerBackgroundEvents();
    }

    function onStop(state as Dictionary?) as Void {
    }

    private function loadCachedData() as Void {
        var cached = Storage.getValue("weatherData");
        if (cached != null && cached instanceof Dictionary) {
            $.weatherData = cached as Dictionary;
        }
        var name = Storage.getValue("stationName");
        if (name != null && name instanceof String) {
            $.stationName = name as String;
        }
        var units = Storage.getValue("stationUnits");
        if (units != null && units instanceof Dictionary) {
            $.stationUnits = units as Dictionary;
        }
    }

    private function saveCachedData() as Void {
        Storage.setValue("weatherData", $.weatherData);
        Storage.setValue("stationName", $.stationName);
        Storage.setValue("stationUnits", $.stationUnits);
    }

    private function registerBackgroundEvents() as Void {
        var lastTime = Background.getLastTemporalEventTime();
        var nextTime;

        if (lastTime == null) {
            // First run: schedule immediately (5 seconds from now as minimum)
            nextTime = new Time.Moment(Time.now().value() + 5);
        } else {
            nextTime = new Time.Moment(lastTime.value() + BG_INTERVAL_SECONDS);
            // If the next scheduled time is in the past, schedule soon
            if (nextTime.value() < Time.now().value()) {
                nextTime = new Time.Moment(Time.now().value() + 5);
            }
        }

        try {
            Background.registerForTemporalEvent(nextTime);
            System.println("[Tempest] Background event registered");
        } catch (e) {
            System.println("[Tempest] Failed to register background event");
        }
    }

    // Called when background service completes and returns data
    function onBackgroundData(data) as Void {
        System.println("[Tempest] Background data received");

        if (data != null && data instanceof Dictionary) {
            var dataDict = data as Dictionary;

            var name = dataDict.get("station_name");
            if (name != null) {
                $.stationName = name as String;
            }

            $.stationUnits = dataDict.get("station_units") as Dictionary?;

            var obs = dataDict.get("obs") as Array?;
            if (obs != null && obs.size() > 0) {
                $.weatherData = obs[0] as Dictionary;
                System.println("[Tempest] Background data cached successfully");
            }

            // Persist to storage so data survives restarts
            saveCachedData();
        }

        // Re-register for the next background event
        registerBackgroundEvents();

        WatchUi.requestUpdate();
    }

    // Return the background service delegate
    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new TempestServiceDelegate()];
    }

    // The glance view shown in the widget glance list
    (:glance)
    function getGlanceView() as [GlanceView] or [GlanceView, GlanceViewDelegate] or Null {
        return [new TempestGlanceView()];
    }

    // The full view shown when the user taps the glance
    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new TempestDetailView(), new TempestDetailDelegate()];
    }

}

function getApp() as TempestApp {
    return Application.getApp() as TempestApp;
}
