import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

// The value under each emblem. Like Metrics, it returns text ready to draw, and "--" for
// anything this watch can't measure or has no reading for. Reading and formatting are kept
// apart so tests can check the formatting with any value.
//
// Values have no units. The emblem says what the number is, and the units are the ones the
// wearer chose in the watch's own settings, so "mi" would only take space from the number.
module EmblemData {

    const MILE = 1609.344;
    const WINDS = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"] as Array<String>;

    // Two emblems change with their value. The rest are fixed pictures.
    function picture(kind as Number) as ResourceId {
        if (kind == Emblems.BATTERY) {
            return Battery.picture(Metrics.watchBattery());
        }
        if (kind == Emblems.PHONE && !System.getDeviceSettings().phoneConnected) {
            return Rez.Drawables.PhoneAway;
        }
        var picture = Emblems.picture(kind);
        return picture != null ? picture : Rez.Drawables.WxUnknown;
    }

    // These change while you look at them. The rest are read once a minute to save battery.
    function isLive(kind as Number) as Boolean {
        return kind == Emblems.HEART || kind == Emblems.STEPS;
    }

    // A setting can hold anything, for example a number from a newer version of the face.
    function kindOr(setting as Object?, fallback as Number) as Number {
        if (setting instanceof Number && Emblems.picture(setting) != null) {
            return setting;
        }
        return fallback;
    }

    // The emblems of a group that this watch could ever show. Older watches share no
    // complications, so offering those would only lead to "--".
    function offered(group as Number) as Array<Number> {
        var kinds = Emblems.inGroup(group);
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
            case Emblems.HEART: return Metrics.heartRateText();
            case Emblems.BOLT: return Metrics.bodyBatteryText();
            case Emblems.STRESS:
            case Emblems.PULSE_OX:
            case Emblems.WATCH_TEMP: return historyText(kind);

            case Emblems.DATE:
            case Emblems.WEEKDAY:
            case Emblems.SUNRISE:
            case Emblems.SUNSET: return calendarText(kind);

            case Emblems.ALTITUDE:
            case Emblems.PRESSURE: return barometerText(kind);
        }
        if (kind >= Emblems.TEMPERATURE && kind <= Emblems.VISIBILITY) {
            return weatherText(kind);
        }
        if (kind >= Emblems.BATTERY) {
            return watchText(kind);
        }
        return activityText(kind);
    }

    function activityText(kind as Number) as String {
        var info = ActivityMonitor.getInfo();
        var metric = !isStatute();
        switch (kind) {
            case Emblems.STEPS: return Metrics.formatSteps(info.steps);
            case Emblems.CALORIES: return Metrics.formatSteps(info.calories);
            case Emblems.DISTANCE: return formatDistance(metres(info.distance), metric);
            case Emblems.MOVE_BAR: return formatMoveBar(info.moveBarLevel);
            case Emblems.INTENSITY:
                var minutes = info.activeMinutesWeek;
                return Metrics.formatSteps(minutes == null ? null : minutes.total);
            case Emblems.FLOORS_UP:
                return Metrics.formatSteps(info has :floorsClimbed ? info.floorsClimbed : null);
            case Emblems.FLOORS_DOWN:
                return Metrics.formatSteps(info has :floorsDescended ? info.floorsDescended : null);
            case Emblems.RESPIRATION:
                return Metrics.formatSteps(info has :respirationRate ? info.respirationRate : null);
            case Emblems.RECOVERY:
                var hours = info has :timeToRecovery ? info.timeToRecovery : null;
                return hours == null ? Metrics.NO_DATA : hours + "h";
            case Emblems.PUSHES:
                return Metrics.formatSteps(info has :pushes ? info.pushes : null);
            case Emblems.PUSH_DISTANCE:
                return formatDistance(metres(info has :pushDistance ? info.pushDistance : null), metric);
        }
        return Metrics.NO_DATA;
    }

    // The newest stored reading. The latest few can be empty, for example off the wrist.
    function historyText(kind as Number) as String {
        var options = { :period => 3, :order => SensorHistory.ORDER_NEWEST_FIRST };
        var samples = null;
        if (kind == Emblems.STRESS) {
            if (SensorHistory has :getStressHistory) {
                samples = SensorHistory.getStressHistory(options);
            }
        } else if (kind == Emblems.PULSE_OX) {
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
                if (kind == Emblems.WATCH_TEMP) {
                    return formatDegrees(value);
                }
                return kind == Emblems.PULSE_OX ? formatPercent(value) : value.toNumber().toString();
            }
        }
        return Metrics.NO_DATA;
    }

    function calendarText(kind as Number) as String {
        if (kind == Emblems.DATE || kind == Emblems.WEEKDAY) {
            var today = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
            return kind == Emblems.DATE
                ? today.day.toString()  // the month is already at the top of the face
                : Metrics.DAYS[(today.day_of_week as Number) - 1];
        }
        var now = Weather.getCurrentConditions();
        var place = now == null ? null : now.observationLocationPosition;
        if (place == null) {
            return Metrics.NO_DATA;
        }
        var moment = kind == Emblems.SUNRISE
            ? Weather.getSunrise(place, Time.now()) : Weather.getSunset(place, Time.now());
        if (moment == null) {
            return Metrics.NO_DATA;
        }
        var time = Gregorian.info(moment, Time.FORMAT_SHORT);
        return Metrics.formatTime(time.hour, time.min, System.getDeviceSettings().is24Hour);
    }

    function barometerText(kind as Number) as String {
        var info = Activity.getActivityInfo();
        if (kind == Emblems.ALTITUDE) {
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
        if (kind >= Emblems.DAY_1 && kind <= Emblems.DAY_3) {
            return forecastText(kind - Emblems.DAY_1 + 1);
        }
        var now = Weather.getCurrentConditions();
        if (now == null) {
            return Metrics.NO_DATA;
        }
        switch (kind) {
            case Emblems.TEMPERATURE: return formatDegrees(now.temperature);
            case Emblems.FEELS_LIKE: return formatDegrees(now.feelsLikeTemperature);
            case Emblems.HIGH_LOW: return formatHighLow(now.highTemperature, now.lowTemperature, isFahrenheit());
            case Emblems.RAIN_CHANCE: return formatPercent(now.precipitationChance);
            case Emblems.HUMIDITY: return formatPercent(now.relativeHumidity);
            case Emblems.WIND: return formatWind(now.windSpeed, !isStatute());
            case Emblems.WIND_FROM: return formatBearing(now.windBearing);
            case Emblems.DEW_POINT: return formatDegrees(now has :dewPoint ? now.dewPoint : null);
            case Emblems.CLOUD_COVER: return formatPercent(now has :cloudCover ? now.cloudCover : null);
            case Emblems.UV:
                var uv = now has :uvIndex ? now.uvIndex : null;
                return uv == null ? Metrics.NO_DATA : Math.round(uv).toNumber().toString();
            case Emblems.VISIBILITY:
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
            case Emblems.BATTERY: return Metrics.watchBattery() + "%";
            case Emblems.SOLAR:
                var stats = System.getSystemStats();
                return formatPercent(stats has :solarIntensity ? stats.solarIntensity : null);
            case Emblems.NOTIFICATIONS: return settings.notificationCount.toString();
            case Emblems.ALARMS: return settings.alarmCount.toString();
            case Emblems.PHONE: return formatSwitch(settings.phoneConnected);
            case Emblems.DND: return formatSwitch(settings has :doNotDisturb ? settings.doNotDisturb : null);
            case Emblems.WIFI: return formatSwitch(isConnected(settings, :wifi));
            case Emblems.LTE: return formatSwitch(isConnected(settings, :lte));
            case Emblems.TONES: return formatSwitch(settings.tonesOn);
            case Emblems.VIBRATION: return formatSwitch(settings.vibrateOn);
            case Emblems.NIGHT_MODE:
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
            case Emblems.SLEEP_SCORE: return 42;
            case Emblems.NEXT_EVENT: return 12;
            case Emblems.VO2_RUN: return 24;
            case Emblems.VO2_BIKE: return 25;
            case Emblems.TRAINING: return 26;
            case Emblems.WEEK_RUN: return 19;
            case Emblems.WEEK_BIKE: return 20;
            case Emblems.GOLF: return 41;
            case Emblems.TIME_5K: return 27;
            case Emblems.TIME_10K: return 28;
            case Emblems.TIME_HALF: return 29;
            case Emblems.TIME_FULL: return 30;
            case Emblems.PACE_5K: return 31;
            case Emblems.PACE_10K: return 32;
            case Emblems.PACE_HALF: return 33;
            case Emblems.PACE_FULL: return 34;
        }
        return null;
    }

    // The complication types behind these emblems, for the watch to report changes to.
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

    // The complication type whose app opens when the emblem is held. Kept apart from
    // complicationType() because the face reads most of these values itself. Null means
    // Garmin offers no app for it.
    function appType(kind as Number) as Number? {
        var type = complicationType(kind);
        if (type != null) {
            return type;
        }
        switch (kind) {
            case Emblems.HEART: return 18;
            case Emblems.BOLT: return 23;
            case Emblems.STRESS: return 22;
            case Emblems.PULSE_OX: return 35;
            case Emblems.RESPIRATION: return 36;
            case Emblems.RECOVERY: return 21;
            case Emblems.STEPS: return 2;
            case Emblems.CALORIES: return 3;
            case Emblems.FLOORS_UP: return 4;
            case Emblems.INTENSITY: return 5;
            case Emblems.PUSHES: return 40;
            case Emblems.TEMPERATURE: return 38;
            case Emblems.HIGH_LOW: return 39;
            case Emblems.DAY_1: return 9;
            case Emblems.DAY_2: return 10;
            case Emblems.DAY_3: return 11;
            case Emblems.SUNRISE: return 13;
            case Emblems.SUNSET: return 14;
            case Emblems.ALTITUDE: return 15;
            case Emblems.PRESSURE: return 16;
            case Emblems.BATTERY: return BATTERY_APP;
            case Emblems.SOLAR: return 37;
            case Emblems.NOTIFICATIONS: return 17;
            case Emblems.DATE: return 6;
            case Emblems.WEEKDAY: return 7;

            // These have no type of their own, so they open the nearest related app.
            case Emblems.DISTANCE: return 2;
            case Emblems.FLOORS_DOWN: return 4;
            case Emblems.PUSH_DISTANCE: return 40;
            case Emblems.FEELS_LIKE:
            case Emblems.RAIN_CHANCE:
            case Emblems.HUMIDITY:
            case Emblems.DEW_POINT:
            case Emblems.WIND:
            case Emblems.WIND_FROM:
            case Emblems.CLOUD_COVER:
            case Emblems.UV:
            case Emblems.VISIBILITY: return WEATHER_APP;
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
        if (kind == Emblems.WEEK_RUN || kind == Emblems.WEEK_BIKE) {
            return formatDistance(number, metric);
        }
        if (kind >= Emblems.TIME_5K && kind <= Emblems.TIME_FULL) {
            return formatDuration(number);
        }
        if (kind >= Emblems.PACE_5K && kind <= Emblems.PACE_FULL) {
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
