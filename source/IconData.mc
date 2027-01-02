import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

// The value under each icon. Like Metrics, it returns text ready to draw, and "--" for
// anything this watch can't measure or has no reading for. Reading and formatting are kept
// apart so tests can check the formatting with any value.
//
// Values have no units. The icon says what the number is, and the units are the ones the
// wearer chose in the watch's own settings, so "mi" would only take space from the number.
module IconData {

    const MILE = 1609.344;
    const WINDS = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"] as Array<String>;

    // The drawing for a kind. Two of them change with their value.
    function picture(kind as Number) as Number {
        if (kind == Icons.BATTERY) {
            return Battery.picture(Metrics.watchBattery());
        }
        if (kind == Icons.PHONE && !System.getDeviceSettings().phoneConnected) {
            return Icons.PHONE_AWAY;
        }
        return kind;
    }

    // These change while you look at them. The rest are read once a minute to save battery.
    function isLive(kind as Number) as Boolean {
        return kind == Icons.HEART || kind == Icons.STEPS;
    }

    // A setting can hold anything, for example a number from a newer version of the face.
    function kindOr(setting as Object?, fallback as Number) as Number {
        if (setting instanceof Number && Icons.label(setting) != null) {
            return setting;
        }
        return fallback;
    }

    // The icons of a group that this watch could ever show. Older watches share no
    // complications, so offering those would only lead to "--".
    function offered(group as Number) as Array<Number> {
        var kinds = Icons.inGroup(group);
        var result = [] as Array<Number>;
        for (var i = 0; i < kinds.size(); i++) {
            if (WatchValues.AVAILABLE || complicationType(kinds[i]) == null) {
                result.add(kinds[i]);
            }
        }
        return result;
    }

    function text(kind as Number) as String {
        var type = complicationType(kind);
        if (type != null) {
            return formatComplication(kind, WatchValues.read(type), !isStatute());
        }
        switch (kind) {
            case Icons.HEART: return Metrics.heartRateText();
            case Icons.BOLT:
            case Icons.STRESS:
            case Icons.PULSE_OX:
            case Icons.WATCH_TEMP: return historyText(kind);

            case Icons.DATE:
            case Icons.WEEKDAY:
            case Icons.SUNRISE:
            case Icons.SUNSET: return calendarText(kind);

            case Icons.ALTITUDE:
            case Icons.PRESSURE: return barometerText(kind);
        }
        if (kind >= Icons.TEMPERATURE && kind <= Icons.VISIBILITY) {
            return weatherText(kind);
        }
        if (kind >= Icons.BATTERY) {
            return watchText(kind);
        }
        return activityText(kind);
    }

    function activityText(kind as Number) as String {
        var info = ActivityMonitor.getInfo();
        var metric = !isStatute();
        switch (kind) {
            case Icons.STEPS: return Metrics.formatSteps(info.steps);
            case Icons.CALORIES: return Metrics.formatSteps(info.calories);
            case Icons.DISTANCE: return formatDistance(metres(info.distance), metric);
            case Icons.MOVE_BAR: return formatMoveBar(info.moveBarLevel);
            case Icons.INTENSITY:
                var minutes = info.activeMinutesWeek;
                return Metrics.formatSteps(minutes == null ? null : minutes.total);
            case Icons.FLOORS_UP:
                return Metrics.formatSteps(info has :floorsClimbed ? info.floorsClimbed : null);
            case Icons.FLOORS_DOWN:
                return Metrics.formatSteps(info has :floorsDescended ? info.floorsDescended : null);
            case Icons.RESPIRATION:
                return Metrics.formatSteps(info has :respirationRate ? info.respirationRate : null);
            case Icons.RECOVERY:
                var hours = info has :timeToRecovery ? info.timeToRecovery : null;
                return hours == null ? Metrics.NO_DATA : hours + "h";
            case Icons.PUSHES:
                return Metrics.formatSteps(info has :pushes ? info.pushes : null);
            case Icons.PUSH_DISTANCE:
                return formatDistance(metres(info has :pushDistance ? info.pushDistance : null), metric);
        }
        return Metrics.NO_DATA;
    }

    // The newest stored reading. The latest few can be empty, for example off the wrist.
    function historyText(kind as Number) as String {
        var options = { :period => 3, :order => SensorHistory.ORDER_NEWEST_FIRST };
        var samples = null;
        if (kind == Icons.BOLT) {
            samples = SensorHistory.getBodyBatteryHistory(options);
        } else if (kind == Icons.STRESS) {
            if (SensorHistory has :getStressHistory) {
                samples = SensorHistory.getStressHistory(options);
            }
        } else if (kind == Icons.PULSE_OX) {
            if (SensorHistory has :getOxygenSaturationHistory) {
                samples = SensorHistory.getOxygenSaturationHistory(options);
            }
        } else if (SensorHistory has :getTemperatureHistory) {
            samples = SensorHistory.getTemperatureHistory(options);
        }
        if (samples == null) {
            return Metrics.NO_DATA;
        }
        for (var s = samples.next(); s != null; s = samples.next()) {
            var value = s.data;
            if (value != null) {
                if (kind == Icons.WATCH_TEMP) {
                    return formatDegrees(value);
                }
                return kind == Icons.PULSE_OX ? formatPercent(value) : value.toNumber().toString();
            }
        }
        return Metrics.NO_DATA;
    }

    function calendarText(kind as Number) as String {
        if (kind == Icons.DATE || kind == Icons.WEEKDAY) {
            var today = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
            return kind == Icons.DATE
                ? today.day.toString()  // the month is already at the top of the face
                : Metrics.DAYS[(today.day_of_week as Number) - 1];
        }
        var now = Weather.getCurrentConditions();
        var place = now == null ? null : now.observationLocationPosition;
        if (place == null) {
            return Metrics.NO_DATA;
        }
        var moment = kind == Icons.SUNRISE
            ? Weather.getSunrise(place, Time.now()) : Weather.getSunset(place, Time.now());
        if (moment == null) {
            return Metrics.NO_DATA;
        }
        var time = Gregorian.info(moment, Time.FORMAT_SHORT);
        return Metrics.formatTime(time.hour, time.min, System.getDeviceSettings().is24Hour);
    }

    function barometerText(kind as Number) as String {
        var info = Activity.getActivityInfo();
        if (kind == Icons.ALTITUDE) {
            var altitude = null as Float?;
            if (info != null) {
                altitude = info.altitude;
            }
            return formatAltitude(altitude, System.getDeviceSettings().elevationUnits == System.UNIT_STATUTE);
        }
        var pressure = info != null && info has :meanSeaLevelPressure ? info.meanSeaLevelPressure : null;
        if (pressure == null) {
            // Watches without a barometer can still show the weather report's.
            var now = Weather.getCurrentConditions();
            pressure = now != null && now has :pressure ? now.pressure : null;
        }
        return formatPressure(pressure, isFahrenheit());
    }

    function weatherText(kind as Number) as String {
        if (kind >= Icons.DAY_1 && kind <= Icons.DAY_3) {
            return forecastText(kind - Icons.DAY_1 + 1);
        }
        var now = Weather.getCurrentConditions();
        if (now == null) {
            return Metrics.NO_DATA;
        }
        switch (kind) {
            case Icons.TEMPERATURE: return formatDegrees(now.temperature);
            case Icons.FEELS_LIKE: return formatDegrees(now.feelsLikeTemperature);
            case Icons.HIGH_LOW: return formatHighLow(now.highTemperature, now.lowTemperature, isFahrenheit());
            case Icons.RAIN_CHANCE: return formatPercent(now.precipitationChance);
            case Icons.HUMIDITY: return formatPercent(now.relativeHumidity);
            case Icons.WIND: return formatWind(now.windSpeed, !isStatute());
            case Icons.WIND_FROM: return formatBearing(now.windBearing);
            case Icons.DEW_POINT: return formatDegrees(now has :dewPoint ? now.dewPoint : null);
            case Icons.CLOUD_COVER: return formatPercent(now has :cloudCover ? now.cloudCover : null);
            case Icons.UV:
                var uv = now has :uvIndex ? now.uvIndex : null;
                return uv == null ? Metrics.NO_DATA : Math.round(uv).toNumber().toString();
            case Icons.VISIBILITY:
                return formatDistance(now has :visibility ? now.visibility : null, !isStatute());
        }
        return Metrics.NO_DATA;
    }

    // Found by date and not by position, because Garmin doesn't say whether the list starts
    // with today or tomorrow.
    function forecastText(days as Number) as String {
        var forecast = Weather.getDailyForecast();
        if (forecast != null) {
            var today = Time.today().value();
            for (var i = 0; i < forecast.size(); i++) {
                var time = forecast[i].forecastTime;
                if (time != null && daysAhead(today, time.value()) == days) {
                    return formatDegrees(forecast[i].highTemperature);
                }
            }
        }
        return Metrics.NO_DATA;
    }

    // Whole days from the start of today. Two spare hours cover a clock change in between.
    function daysAhead(today as Number, time as Number) as Number {
        return Math.floor((time - today + 7200) / 86400.0).toNumber();
    }

    function watchText(kind as Number) as String {
        var settings = System.getDeviceSettings();
        switch (kind) {
            case Icons.BATTERY: return Metrics.watchBattery() + "%";
            case Icons.SOLAR:
                var stats = System.getSystemStats();
                return formatPercent(stats has :solarIntensity ? stats.solarIntensity : null);
            case Icons.NOTIFICATIONS: return settings.notificationCount.toString();
            case Icons.ALARMS: return settings.alarmCount.toString();
            case Icons.PHONE: return formatSwitch(settings.phoneConnected);
            case Icons.DND: return formatSwitch(settings has :doNotDisturb ? settings.doNotDisturb : null);
            case Icons.WIFI: return formatSwitch(isConnected(settings, :wifi));
            case Icons.LTE: return formatSwitch(isConnected(settings, :lte));
            case Icons.TONES: return formatSwitch(settings.tonesOn);
            case Icons.VIBRATION: return formatSwitch(settings.vibrateOn);
            case Icons.NIGHT_MODE:
                return formatSwitch(settings has :isNightModeEnabled ? settings.isNightModeEnabled : null);
        }
        return Metrics.NO_DATA;
    }

    // Null when the watch has no such radio.
    function isConnected(settings as System.DeviceSettings, radio as Symbol) as Boolean? {
        var info = settings.connectionInfo.get(radio) as System.ConnectionInfo?;
        return info == null ? null : info.state == System.CONNECTION_STATE_CONNECTED;
    }

    // --- Complications: values the watch itself calculates, such as VO2 max --------------
    // WatchValues reads them. Watches too old to share them get null, which shows "--".

    // Garmin's numbers for these. Written out because older watches don't have the names.
    function complicationType(kind as Number) as Number? {
        switch (kind) {
            case Icons.SLEEP_SCORE: return 42;
            case Icons.NEXT_EVENT: return 12;
            case Icons.VO2_RUN: return 24;
            case Icons.VO2_BIKE: return 25;
            case Icons.TRAINING: return 26;
            case Icons.WEEK_RUN: return 19;
            case Icons.WEEK_BIKE: return 20;
            case Icons.GOLF: return 41;
            case Icons.TIME_5K: return 27;
            case Icons.TIME_10K: return 28;
            case Icons.TIME_HALF: return 29;
            case Icons.TIME_FULL: return 30;
            case Icons.PACE_5K: return 31;
            case Icons.PACE_10K: return 32;
            case Icons.PACE_HALF: return 33;
            case Icons.PACE_FULL: return 34;
        }
        return null;
    }

    // The complication types behind these icons, for the watch to report changes to.
    function complicationTypes(kinds as Array<Number>) as Array<Number> {
        var types = [] as Array<Number>;
        for (var i = 0; i < kinds.size(); i++) {
            var type = complicationType(kinds[i]);
            if (type != null) {
                types.add(type);
            }
        }
        return types;
    }

    // Garmin's numbers for the weather and battery icons that are always on the face.
    const WEATHER_APP = 8;
    const BATTERY_APP = 1;

    // The complication type whose app opens when the icon is held. Kept apart from
    // complicationType() because the face reads most of these values itself. Null means
    // Garmin offers no app for it.
    function appType(kind as Number) as Number? {
        var type = complicationType(kind);
        if (type != null) {
            return type;
        }
        switch (kind) {
            case Icons.HEART: return 18;
            case Icons.BOLT: return 23;
            case Icons.STRESS: return 22;
            case Icons.PULSE_OX: return 35;
            case Icons.RESPIRATION: return 36;
            case Icons.RECOVERY: return 21;
            case Icons.STEPS: return 2;
            case Icons.CALORIES: return 3;
            case Icons.FLOORS_UP: return 4;
            case Icons.INTENSITY: return 5;
            case Icons.PUSHES: return 40;
            case Icons.TEMPERATURE: return 38;
            case Icons.HIGH_LOW: return 39;
            case Icons.DAY_1: return 9;
            case Icons.DAY_2: return 10;
            case Icons.DAY_3: return 11;
            case Icons.SUNRISE: return 13;
            case Icons.SUNSET: return 14;
            case Icons.ALTITUDE: return 15;
            case Icons.PRESSURE: return 16;
            case Icons.BATTERY: return BATTERY_APP;
            case Icons.SOLAR: return 37;
            case Icons.NOTIFICATIONS: return 17;
            case Icons.DATE: return 6;
            case Icons.WEEKDAY: return 7;

            // These have no type of their own, so they open the nearest related app.
            case Icons.DISTANCE: return 2;
            case Icons.FLOORS_DOWN: return 4;
            case Icons.PUSH_DISTANCE: return 40;
            case Icons.FEELS_LIKE:
            case Icons.RAIN_CHANCE:
            case Icons.HUMIDITY:
            case Icons.DEW_POINT:
            case Icons.WIND:
            case Icons.WIND_FROM:
            case Icons.CLOUD_COVER:
            case Icons.UV:
            case Icons.VISIBILITY: return WEATHER_APP;
        }
        return null;
    }

    function formatComplication(kind as Number, value as Object?, metric as Boolean) as String {
        if (value instanceof String) {
            return value.length() == 0 ? Metrics.NO_DATA : value;
        }
        if (!(value instanceof Number || value instanceof Float || value instanceof Long || value instanceof Double)) {
            return Metrics.NO_DATA;
        }
        var number = value as Numeric;
        if (kind == Icons.WEEK_RUN || kind == Icons.WEEK_BIKE) {
            return formatDistance(number, metric);
        }
        if (kind >= Icons.TIME_5K && kind <= Icons.TIME_FULL) {
            return formatDuration(number);
        }
        if (kind >= Icons.PACE_5K && kind <= Icons.PACE_FULL) {
            return formatPace(number, metric);
        }
        return number.toNumber().toString();
    }

    // --- Formatting ----------------------------------------------------------------------

    function isStatute() as Boolean {
        return System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE;
    }

    function isFahrenheit() as Boolean {
        return System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE;
    }

    // Garmin counts daily distance in centimeters.
    function metres(centimetres as Number?) as Float? {
        return centimetres == null ? null : centimetres / 100.0;
    }

    function formatDistance(metres as Numeric?, metric as Boolean) as String {
        if (metres == null) {
            return Metrics.NO_DATA;
        }
        var distance = metres / (metric ? 1000.0 : MILE);
        return distance.format(distance < 99.95 ? "%.1f" : "%.0f");
    }

    function formatPercent(value as Numeric?) as String {
        return value == null ? Metrics.NO_DATA : value.toNumber() + "%";
    }

    function formatSwitch(on as Boolean?) as String {
        if (on == null) {
            return Metrics.NO_DATA;
        }
        return on ? "On" : "Off";
    }

    function formatMoveBar(level as Number?) as String {
        return level == null ? Metrics.NO_DATA : level + "/" + ActivityMonitor.MOVE_BAR_LEVEL_MAX;
    }

    function formatDegrees(celsius as Numeric?) as String {
        return celsius == null ? Metrics.NO_DATA : Metrics.formatTemperature(celsius, isFahrenheit());
    }

    // No degree signs: two of them would make this too wide for its spot.
    function formatHighLow(high as Numeric?, low as Numeric?, fahrenheit as Boolean) as String {
        if (high == null || low == null) {
            return Metrics.NO_DATA;
        }
        return wholeDegrees(high, fahrenheit) + "/" + wholeDegrees(low, fahrenheit);
    }

    function wholeDegrees(celsius as Numeric, fahrenheit as Boolean) as String {
        var text = Metrics.formatTemperature(celsius, fahrenheit);
        return text.substring(0, text.length() - 1) as String;
    }

    // From meters per second.
    function formatWind(speed as Numeric?, metric as Boolean) as String {
        if (speed == null) {
            return Metrics.NO_DATA;
        }
        return Math.round(speed * 3600 / (metric ? 1000.0 : MILE)).toNumber().toString();
    }

    // Each of the eight names covers 45 degrees, centered on its own direction.
    function formatBearing(degrees as Number?) as String {
        if (degrees == null) {
            return Metrics.NO_DATA;
        }
        return WINDS[(((degrees % 360 + 360) * 2 + 45) / 90) % 8];
    }

    function formatAltitude(metres as Numeric?, feet as Boolean) as String {
        if (metres == null) {
            return Metrics.NO_DATA;
        }
        return Metrics.formatSteps(Math.round(feet ? metres * 3.28084 : metres).toNumber());
    }

    // Garmin has no pressure unit setting. Inches of mercury are used where Fahrenheit is.
    function formatPressure(pascals as Numeric?, inches as Boolean) as String {
        if (pascals == null) {
            return Metrics.NO_DATA;
        }
        return inches ? (pascals / 3386.389).format("%.2f") : Math.round(pascals / 100.0).toNumber().toString();
    }

    // Minutes and seconds, or hours and minutes from one hour up. All three would not fit.
    function formatDuration(seconds as Numeric) as String {
        var total = Math.round(seconds.toFloat()).toNumber();
        if (total <= 0) {
            return Metrics.NO_DATA;
        }
        if (total >= 3600) {
            total = total / 60;
        }
        return (total / 60) + ":" + (total % 60).format("%02d");
    }

    // From meters per second to time per kilometer or mile.
    function formatPace(speed as Numeric, metric as Boolean) as String {
        return speed <= 0 ? Metrics.NO_DATA : formatDuration((metric ? 1000 : MILE) / speed.toFloat());
    }
}
