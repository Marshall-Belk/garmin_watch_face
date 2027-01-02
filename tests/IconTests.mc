import Toybox.Lang;
import Toybox.Test;
import Toybox.Weather;
import Toybox.WatchUi;

(:test)
module IconTests {

    // How many icons can be picked. Change it after adding one to design/icons.csv.
    const COUNT = 63;

    // Runs every icon on the simulated watch, so one that a model can't measure shows "--"
    // instead of crashing the face.
    (:test)
    function everyIconHasPictureAndValue(logger as Logger) as Boolean {
        var count = 0;
        for (var kind = 0; kind < 100; kind++) {
            if (Icons.label(kind) == null) {
                continue;
            }
            count++;
            Test.assertMessage(WatchUi.loadResource(Icons.font(IconData.picture(kind))) != null, "no picture for icon " + kind);
            var text = IconData.text(kind);
            logger.debug("icon " + kind + ": " + text);
            Test.assertMessage(text.length() > 0, "no text for icon " + kind);
        }
        Test.assertEqualMessage(count, COUNT, "number of icons");
        return true;
    }

    // A saved icon that doesn't exist, or can't be picked, becomes the default one.
    (:test)
    function badSettingFallsBack(logger as Logger) as Boolean {
        Test.assertEqualMessage(IconData.kindOr(Icons.UV, Icons.HEART), Icons.UV, "a real icon");
        Test.assertEqualMessage(IconData.kindOr(9999, Icons.HEART), Icons.HEART, "unknown number");
        Test.assertEqualMessage(IconData.kindOr(Icons.WX_SUN, Icons.HEART), Icons.HEART, "a drawing nobody can pick");
        Test.assertEqualMessage(IconData.kindOr(null, Icons.HEART), Icons.HEART, "nothing saved");
        Test.assertEqualMessage(IconData.kindOr("7", Icons.HEART), Icons.HEART, "not a number");
        return true;
    }

    // A missing reading shows a dash, and a real zero shows 0.
    (:test)
    function missingReadings(logger as Logger) as Boolean {
        var none = Metrics.NO_DATA;
        Test.assertEqual(IconData.formatDistance(null, true), none);
        Test.assertEqual(IconData.formatPercent(null), none);
        Test.assertEqual(IconData.formatPercent(0), "0%");
        Test.assertEqual(IconData.formatSwitch(null), none);
        Test.assertEqual(IconData.formatMoveBar(null), none);
        Test.assertEqual(IconData.formatMoveBar(0), "0/5");
        Test.assertEqual(IconData.formatDegrees(null), none);
        Test.assertEqual(IconData.formatHighLow(20, null, false), none);
        Test.assertEqual(IconData.formatWind(null, true), none);
        Test.assertEqual(IconData.formatBearing(null), none);
        Test.assertEqual(IconData.formatAltitude(null, true), none);
        Test.assertEqual(IconData.formatPressure(null, true), none);
        Test.assertEqual(IconData.formatPace(0, true), none);
        Test.assertEqual(IconData.formatComplication(Icons.VO2_RUN, null, true), none);
        Test.assertEqual(IconData.formatComplication(Icons.TRAINING, "", true), none);
        return true;
    }

    // Distance, wind, altitude, pressure and temperature in metric and in US units.
    (:test)
    function units(logger as Logger) as Boolean {
        Test.assertEqualMessage(IconData.formatDistance(5000, true), "5.0", "km");
        Test.assertEqualMessage(IconData.formatDistance(5000, false), "3.1", "miles");
        Test.assertEqualMessage(IconData.formatDistance(160934.4, false), "100", "no decimal from 100");
        Test.assertEqualMessage(IconData.formatWind(10, true), "36", "km/h");
        Test.assertEqualMessage(IconData.formatWind(10, false), "22", "mph");
        Test.assertEqualMessage(IconData.formatAltitude(378, false), "378", "meters");
        Test.assertEqualMessage(IconData.formatAltitude(378, true), "1,240", "feet");
        Test.assertEqualMessage(IconData.formatPressure(101325, false), "1013", "hPa");
        Test.assertEqualMessage(IconData.formatPressure(101325, true), "29.92", "inches");
        Test.assertEqualMessage(IconData.formatHighLow(25, 16, false), "25/16", "Celsius");
        Test.assertEqualMessage(IconData.formatHighLow(25, -40, true), "77/-40", "Fahrenheit");
        return true;
    }

    // Degrees become the right one of eight directions, all the way around.
    (:test)
    function windDirections(logger as Logger) as Boolean {
        Test.assertEqualMessage(IconData.formatBearing(0), "N", "north");
        Test.assertEqualMessage(IconData.formatBearing(22), "N", "last degree of north");
        Test.assertEqualMessage(IconData.formatBearing(23), "NE", "first of northeast");
        Test.assertEqualMessage(IconData.formatBearing(180), "S", "south");
        Test.assertEqualMessage(IconData.formatBearing(315), "NW", "northwest");
        Test.assertEqualMessage(IconData.formatBearing(350), "N", "wraps around");
        Test.assertEqualMessage(IconData.formatBearing(-90), "W", "counted the other way");
        return true;
    }

    // How VO2 max, race times, paces and weekly distance are written.
    (:test)
    function trainingValues(logger as Logger) as Boolean {
        Test.assertEqualMessage(IconData.formatComplication(Icons.VO2_RUN, 48, true), "48", "VO2 max");
        Test.assertEqualMessage(IconData.formatComplication(Icons.TIME_5K, 1420, true), "23:40", "under an hour");
        Test.assertEqualMessage(IconData.formatComplication(Icons.TIME_HALF, 3600, true), "1:00", "exactly an hour");
        Test.assertEqualMessage(IconData.formatComplication(Icons.TIME_FULL, 13920, true), "3:52", "hours and minutes");
        Test.assertEqualMessage(IconData.formatComplication(Icons.PACE_5K, 3.5, true), "4:46", "per km");
        Test.assertEqualMessage(IconData.formatComplication(Icons.PACE_5K, 3.5, false), "7:40", "per mile");
        Test.assertEqualMessage(IconData.formatComplication(Icons.WEEK_RUN, 29000.0, false), "18.0", "miles this week");
        Test.assertEqualMessage(IconData.formatComplication(Icons.TRAINING, "Peaking", true), "Peaking", "words pass through");
        return true;
    }

    // A forecast belongs to the right day, also when a day has 23 hours.
    (:test)
    function forecastDays(logger as Logger) as Boolean {
        var day = 86400;
        Test.assertEqualMessage(IconData.daysAhead(day, day), 0, "midnight today");
        Test.assertEqualMessage(IconData.daysAhead(day, day + 43200), 0, "noon today");
        Test.assertEqualMessage(IconData.daysAhead(day, day * 2), 1, "midnight tomorrow");
        Test.assertEqualMessage(IconData.daysAhead(day, day * 2 - 3600), 1, "tomorrow after a 23-hour day");
        Test.assertEqualMessage(IconData.daysAhead(day, day - 43200), -1, "yesterday");
        return true;
    }

    // Each of Garmin's 54 weather conditions, numbered from 0, has a picture that loads.
    (:test)
    function weatherConditions(logger as Logger) as Boolean {
        for (var condition = 0; condition < 54; condition++) {
            Test.assert(WatchUi.loadResource(Icons.font(Metrics.conditionIcon(condition, false))) != null);
        }
        Test.assert(Metrics.conditionIcon(Weather.CONDITION_CLEAR, false) == Icons.WX_SUN);
        Test.assert(Metrics.conditionIcon(Weather.CONDITION_CLEAR, true) == Icons.WX_MOON);
        Test.assert(Metrics.conditionIcon(Weather.CONDITION_HEAVY_RAIN, false) == Icons.WX_HEAVY_RAIN);
        Test.assert(Metrics.conditionIcon(Weather.CONDITION_TORNADO, false) == Icons.WX_TORNADO);
        Test.assert(Metrics.conditionIcon(null, false) == Icons.WX_UNKNOWN);
        return true;
    }
}
