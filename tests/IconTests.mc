import Toybox.Lang;
import Toybox.Test;
import Toybox.Weather;
import Toybox.WatchUi;

(:test)
module EmblemTests {

    // Runs every emblem on the simulated watch, so one that a model can't measure shows "--"
    // instead of crashing the face.
    (:test)
    function everyEmblemHasPictureAndValue(logger as Logger) as Boolean {
        var count = 0;
        for (var kind = 0; kind < 100; kind++) {
            if (Emblems.picture(kind) == null) {
                continue;
            }
            count++;
            Test.assertMessage(WatchUi.loadResource(EmblemData.picture(kind)) != null, "no picture for emblem " + kind);
            var text = EmblemData.text(kind);
            logger.debug("emblem " + kind + ": " + text);
            Test.assertMessage(text.length() > 0, "no text for emblem " + kind);
        }
        Test.assertEqualMessage(count, 63, "number of emblems");
        return true;
    }

    (:test)
    function badSettingFallsBack(logger as Logger) as Boolean {
        Test.assertEqualMessage(EmblemData.kindOr(Emblems.UV, Emblems.HEART), Emblems.UV, "a real emblem");
        Test.assertEqualMessage(EmblemData.kindOr(9999, Emblems.HEART), Emblems.HEART, "unknown number");
        Test.assertEqualMessage(EmblemData.kindOr(null, Emblems.HEART), Emblems.HEART, "nothing saved");
        Test.assertEqualMessage(EmblemData.kindOr("7", Emblems.HEART), Emblems.HEART, "not a number");
        return true;
    }

    // A dash is right for a missing reading and wrong for a real zero.
    (:test)
    function missingReadings(logger as Logger) as Boolean {
        var none = Metrics.NO_DATA;
        Test.assertEqual(EmblemData.formatDistance(null, true), none);
        Test.assertEqual(EmblemData.formatPercent(null), none);
        Test.assertEqual(EmblemData.formatPercent(0), "0%");
        Test.assertEqual(EmblemData.formatSwitch(null), none);
        Test.assertEqual(EmblemData.formatMoveBar(null), none);
        Test.assertEqual(EmblemData.formatMoveBar(0), "0/5");
        Test.assertEqual(EmblemData.formatDegrees(null), none);
        Test.assertEqual(EmblemData.formatHighLow(20, null, false), none);
        Test.assertEqual(EmblemData.formatWind(null, true), none);
        Test.assertEqual(EmblemData.formatBearing(null), none);
        Test.assertEqual(EmblemData.formatAltitude(null, true), none);
        Test.assertEqual(EmblemData.formatPressure(null, true), none);
        Test.assertEqual(EmblemData.formatPace(0, true), none);
        Test.assertEqual(EmblemData.formatComplication(Emblems.VO2_RUN, null, true), none);
        Test.assertEqual(EmblemData.formatComplication(Emblems.TRAINING, "", true), none);
        return true;
    }

    (:test)
    function units(logger as Logger) as Boolean {
        Test.assertEqualMessage(EmblemData.formatDistance(5000, true), "5.0", "km");
        Test.assertEqualMessage(EmblemData.formatDistance(5000, false), "3.1", "miles");
        Test.assertEqualMessage(EmblemData.formatDistance(160934.4, false), "100", "no decimal from 100");
        Test.assertEqualMessage(EmblemData.formatWind(10, true), "36", "km/h");
        Test.assertEqualMessage(EmblemData.formatWind(10, false), "22", "mph");
        Test.assertEqualMessage(EmblemData.formatAltitude(378, false), "378", "meters");
        Test.assertEqualMessage(EmblemData.formatAltitude(378, true), "1,240", "feet");
        Test.assertEqualMessage(EmblemData.formatPressure(101325, false), "1013", "hPa");
        Test.assertEqualMessage(EmblemData.formatPressure(101325, true), "29.92", "inches");
        Test.assertEqualMessage(EmblemData.formatHighLow(25, 16, false), "25/16", "Celsius");
        Test.assertEqualMessage(EmblemData.formatHighLow(25, -40, true), "77/-40", "Fahrenheit");
        return true;
    }

    (:test)
    function windDirections(logger as Logger) as Boolean {
        Test.assertEqualMessage(EmblemData.formatBearing(0), "N", "north");
        Test.assertEqualMessage(EmblemData.formatBearing(22), "N", "last degree of north");
        Test.assertEqualMessage(EmblemData.formatBearing(23), "NE", "first of northeast");
        Test.assertEqualMessage(EmblemData.formatBearing(180), "S", "south");
        Test.assertEqualMessage(EmblemData.formatBearing(315), "NW", "northwest");
        Test.assertEqualMessage(EmblemData.formatBearing(350), "N", "wraps around");
        Test.assertEqualMessage(EmblemData.formatBearing(-90), "W", "counted the other way");
        return true;
    }

    (:test)
    function trainingValues(logger as Logger) as Boolean {
        Test.assertEqualMessage(EmblemData.formatComplication(Emblems.VO2_RUN, 48, true), "48", "VO2 max");
        Test.assertEqualMessage(EmblemData.formatComplication(Emblems.TIME_5K, 1420, true), "23:40", "under an hour");
        Test.assertEqualMessage(EmblemData.formatComplication(Emblems.TIME_HALF, 3600, true), "1:00", "exactly an hour");
        Test.assertEqualMessage(EmblemData.formatComplication(Emblems.TIME_FULL, 13920, true), "3:52", "hours and minutes");
        Test.assertEqualMessage(EmblemData.formatComplication(Emblems.PACE_5K, 3.5, true), "4:46", "per km");
        Test.assertEqualMessage(EmblemData.formatComplication(Emblems.PACE_5K, 3.5, false), "7:40", "per mile");
        Test.assertEqualMessage(EmblemData.formatComplication(Emblems.WEEK_RUN, 29000.0, false), "18.0", "miles this week");
        Test.assertEqualMessage(EmblemData.formatComplication(Emblems.TRAINING, "Peaking", true), "Peaking", "words pass through");
        return true;
    }

    (:test)
    function forecastDays(logger as Logger) as Boolean {
        var day = 86400;
        Test.assertEqualMessage(EmblemData.daysAhead(day, day), 0, "midnight today");
        Test.assertEqualMessage(EmblemData.daysAhead(day, day + 43200), 0, "noon today");
        Test.assertEqualMessage(EmblemData.daysAhead(day, day * 2), 1, "midnight tomorrow");
        Test.assertEqualMessage(EmblemData.daysAhead(day, day * 2 - 3600), 1, "tomorrow after a 23-hour day");
        Test.assertEqualMessage(EmblemData.daysAhead(day, day - 43200), -1, "yesterday");
        return true;
    }

    // Garmin has 54 conditions, numbered from 0. Every one needs a picture that loads.
    (:test)
    function weatherConditions(logger as Logger) as Boolean {
        for (var condition = 0; condition < 54; condition++) {
            Test.assert(WatchUi.loadResource(Metrics.conditionIcon(condition, false)) != null);
        }
        Test.assert(Metrics.conditionIcon(Weather.CONDITION_CLEAR, false) == Rez.Drawables.WxSun);
        Test.assert(Metrics.conditionIcon(Weather.CONDITION_CLEAR, true) == Rez.Drawables.WxMoon);
        Test.assert(Metrics.conditionIcon(Weather.CONDITION_HEAVY_RAIN, false) == Rez.Drawables.WxHeavyRain);
        Test.assert(Metrics.conditionIcon(Weather.CONDITION_TORNADO, false) == Rez.Drawables.WxTornado);
        Test.assert(Metrics.conditionIcon(null, false) == Rez.Drawables.WxUnknown);
        return true;
    }
}
