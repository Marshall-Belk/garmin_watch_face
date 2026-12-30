import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.Math;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

// Reads the watch's data and returns text ready to draw. Drawing code never
// touches a sensor API, so "what does null mean here?" is answered only in this file.
//
// xText() reads a value and formatX() turns it into text. A test can't change the clock or
// the step count, but it can call formatX() with any value.
module Metrics {

    const NO_DATA = "--";
    const DAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"] as Array<String>;
    const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun",
                    "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"] as Array<String>;

    function timeText() as String {
        var clock = System.getClockTime();
        return formatTime(clock.hour, clock.min, System.getDeviceSettings().is24Hour);
    }

    function formatTime(hour as Number, minute as Number, is24Hour as Boolean) as String {
        if (is24Hour) {
            return hour.format("%02d") + ":" + minute.format("%02d");
        }
        hour = hour % 12;
        return (hour == 0 ? 12 : hour).toString() + ":" + minute.format("%02d");
    }

    function dateText() as String {
        var now = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        return formatDate(now.day_of_week as Number, now.month as Number, now.day);
    }

    // Built from our own names because the bitmap font only has Latin letters. The
    // system's names follow the watch language and could contain ones it lacks.
    // Garmin counts days (from Sunday) and months from 1.
    function formatDate(dayOfWeek as Number, month as Number, day as Number) as String {
        return DAYS[dayOfWeek - 1] + ", " + MONTHS[month - 1] + " " + day;
    }

    // The live reading is null between measurements, so fall back to the last stored one.
    function heartRateText() as String {
        var info = Activity.getActivityInfo();
        if (info != null) {
            var live = info.currentHeartRate;
            if (live != null) {
                return live.toString();
            }
        }
        var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
        if (sample != null) {
            var rate = sample.heartRate;
            if (rate != null && rate != ActivityMonitor.INVALID_HR_SAMPLE) {
                return rate.toString();
            }
        }
        return NO_DATA;
    }

    function stepsText() as String {
        return formatSteps(ActivityMonitor.getInfo().steps);
    }

    function formatSteps(steps as Number?) as String {
        if (steps == null) {
            return NO_DATA;
        }
        if (steps < 1000) {
            return steps.toString();
        }
        return (steps / 1000).toString() + "," + (steps % 1000).format("%03d");
    }

    function bodyBatteryText() as String {
        var samples = SensorHistory.getBodyBatteryHistory({
            :period => 3,
            :order => SensorHistory.ORDER_NEWEST_FIRST
        });
        for (var s = samples.next(); s != null; s = samples.next()) {
            var level = s.data;
            if (level != null) {
                return level.toNumber().toString();
            }
        }
        return NO_DATA;
    }

    function watchBattery() as Number {
        return System.getSystemStats().battery.toNumber();
    }

    function temperatureText(now as Weather.CurrentConditions) as String? {
        var celsius = now.temperature;
        if (celsius == null) {
            return null;
        }
        return formatTemperature(celsius, System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE);
    }

    // Rounds to a whole number before making text, because -0.4 formatted directly is "-0".
    function formatTemperature(celsius as Numeric, fahrenheit as Boolean) as String {
        var degrees = celsius.toFloat();
        if (fahrenheit) {
            degrees = degrees * 1.8 + 32;
        }
        return Math.round(degrees).toNumber() + "°";
    }

    // Garmin has 54 weather conditions; 21 emblems cover them.
    function weatherIcon(now as Weather.CurrentConditions) as ResourceId {
        return conditionIcon(now.condition, isNight(now));
    }

    function conditionIcon(condition as Number?, night as Boolean) as ResourceId {
        if (condition == null) {
            return Rez.Drawables.WxUnknown;
        }
        switch (condition) {
            case Weather.CONDITION_CLEAR:
            case Weather.CONDITION_MOSTLY_CLEAR:
            case Weather.CONDITION_FAIR:
                return night ? Rez.Drawables.WxMoon : Rez.Drawables.WxSun;

            case Weather.CONDITION_PARTLY_CLEAR:
            case Weather.CONDITION_PARTLY_CLOUDY:
            case Weather.CONDITION_THIN_CLOUDS:
                return night ? Rez.Drawables.WxMoon : Rez.Drawables.WxPartly;

            case Weather.CONDITION_SCATTERED_SHOWERS:
            case Weather.CONDITION_LIGHT_SHOWERS:
            case Weather.CONDITION_SHOWERS:
            case Weather.CONDITION_HEAVY_SHOWERS:
            case Weather.CONDITION_CHANCE_OF_SHOWERS:
                return Rez.Drawables.WxShowers;

            case Weather.CONDITION_LIGHT_RAIN:
            case Weather.CONDITION_DRIZZLE:
            case Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN:
                return Rez.Drawables.WxLightRain;

            case Weather.CONDITION_RAIN:
            case Weather.CONDITION_UNKNOWN_PRECIPITATION:
            case Weather.CONDITION_FREEZING_RAIN:
                return Rez.Drawables.WxRain;

            case Weather.CONDITION_HEAVY_RAIN:
                return Rez.Drawables.WxHeavyRain;

            case Weather.CONDITION_SNOW:
            case Weather.CONDITION_LIGHT_SNOW:
            case Weather.CONDITION_HEAVY_SNOW:
            case Weather.CONDITION_CHANCE_OF_SNOW:
            case Weather.CONDITION_CLOUDY_CHANCE_OF_SNOW:
            case Weather.CONDITION_FLURRIES:
                return Rez.Drawables.WxSnow;

            case Weather.CONDITION_WINTRY_MIX:
            case Weather.CONDITION_LIGHT_RAIN_SNOW:
            case Weather.CONDITION_HEAVY_RAIN_SNOW:
            case Weather.CONDITION_RAIN_SNOW:
            case Weather.CONDITION_CHANCE_OF_RAIN_SNOW:
            case Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN_SNOW:
            case Weather.CONDITION_SLEET:
                return Rez.Drawables.WxWintryMix;

            case Weather.CONDITION_HAIL:
                return Rez.Drawables.WxHail;

            case Weather.CONDITION_ICE:
            case Weather.CONDITION_ICE_SNOW:
                return Rez.Drawables.WxIce;

            case Weather.CONDITION_THUNDERSTORMS:
            case Weather.CONDITION_SCATTERED_THUNDERSTORMS:
            case Weather.CONDITION_CHANCE_OF_THUNDERSTORMS:
                return Rez.Drawables.WxStorm;

            case Weather.CONDITION_TORNADO:
                return Rez.Drawables.WxTornado;

            case Weather.CONDITION_HURRICANE:
            case Weather.CONDITION_TROPICAL_STORM:
                return Rez.Drawables.WxHurricane;

            case Weather.CONDITION_WINDY:
            case Weather.CONDITION_SQUALL:
                return Rez.Drawables.WxWindy;

            case Weather.CONDITION_FOG:
            case Weather.CONDITION_MIST:
                return Rez.Drawables.WxFog;

            case Weather.CONDITION_HAZY:
            case Weather.CONDITION_HAZE:
                return Rez.Drawables.WxHaze;

            case Weather.CONDITION_DUST:
            case Weather.CONDITION_SAND:
            case Weather.CONDITION_SANDSTORM:
                return Rez.Drawables.WxDust;

            case Weather.CONDITION_SMOKE:
            case Weather.CONDITION_VOLCANIC_ASH:
                return Rez.Drawables.WxSmoke;

            case Weather.CONDITION_UNKNOWN:
                return Rez.Drawables.WxUnknown;

            default:
                return Rez.Drawables.WxCloud;
        }
    }

    // Uses the weather report's own location, so no GPS permission is needed.
    function isNight(now as Weather.CurrentConditions) as Boolean {
        var place = now.observationLocationPosition;
        if (place == null) {
            return false;
        }
        var time = Time.now();
        var sunrise = Weather.getSunrise(place, time);
        var sunset = Weather.getSunset(place, time);
        if (sunrise == null || sunset == null) {
            return false;
        }
        return time.lessThan(sunrise) || time.greaterThan(sunset);
    }
}
