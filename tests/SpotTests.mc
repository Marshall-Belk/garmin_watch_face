import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
module SpotTests {

    // An emblem missing from every group could never be chosen on the watch.
    (:test)
    function everyEmblemIsInOneGroup(logger as Logger) as Boolean {
        var seen = [] as Array<Number>;
        for (var group = 0; group < Emblems.GROUP_COUNT; group++) {
            Test.assert(WatchUi.loadResource(Emblems.groupLabel(group)) != null);
            var kinds = Emblems.inGroup(group);
            for (var i = 0; i < kinds.size(); i++) {
                Test.assertMessage(seen.indexOf(kinds[i]) < 0, "emblem " + kinds[i] + " is in two groups");
                var label = Emblems.label(kinds[i]);
                Test.assertMessage(label != null && WatchUi.loadResource(label) != null, "no name for emblem " + kinds[i]);
                seen.add(kinds[i]);
            }
        }
        Test.assertEqualMessage(seen.size(), 63, "number of emblems in the menu");
        return true;
    }

    (:test)
    function menuOffersWhatTheWatchHas(logger as Logger) as Boolean {
        var count = 0;
        for (var group = 0; group < Emblems.GROUP_COUNT; group++) {
            count += EmblemData.offered(group).size();
        }
        Test.assertEqualMessage(count, WatchValues.AVAILABLE ? 63 : 47, "emblems on offer");
        return true;
    }

    // Puts the old choice back, because the simulator keeps saved settings.
    (:test)
    function choiceIsSaved(logger as Logger) as Boolean {
        for (var spot = 0; spot < Spots.COUNT; spot++) {
            var before = Spots.kind(spot);
            Spots.save(spot, Emblems.UV);
            var after = Spots.kind(spot);
            Spots.save(spot, before);
            Test.assertEqualMessage(after, Emblems.UV, "spot " + spot);
            Test.assertEqualMessage(Spots.kind(spot), before, "spot " + spot + " restored");
        }
        return true;
    }

    // Every emblem opens an app when held, except these, which Garmin has none for.
    (:test)
    function emblemsOpenTheirApps(logger as Logger) as Boolean {
        var none = [Emblems.MOVE_BAR, Emblems.WATCH_TEMP, Emblems.ALARMS, Emblems.PHONE, Emblems.DND,
                    Emblems.WIFI, Emblems.LTE, Emblems.TONES, Emblems.VIBRATION,
                    Emblems.NIGHT_MODE] as Array<Number>;
        for (var group = 0; group < Emblems.GROUP_COUNT; group++) {
            var kinds = Emblems.inGroup(group);
            for (var i = 0; i < kinds.size(); i++) {
                var type = EmblemData.appType(kinds[i]);
                if (none.indexOf(kinds[i]) >= 0) {
                    Test.assertMessage(type == null, "emblem " + kinds[i] + " has no app");
                } else {
                    Test.assertMessage(type != null && type >= 1 && type <= 42, "emblem " + kinds[i]);
                }
            }
        }
        Test.assertMessage(EmblemData.appType(Emblems.HEART) == 18, "HEART");
        Test.assertMessage(EmblemData.appType(Emblems.STEPS) == 2, "STEPS");
        Test.assertMessage(EmblemData.appType(Emblems.BOLT) == 23, "BOLT");
        Test.assertMessage(EmblemData.appType(Emblems.UV) == 8, "UV");
        Test.assertMessage(EmblemData.appType(Emblems.SLEEP_SCORE) == 42, "SLEEP_SCORE");
        return true;
    }

    // Holding the weather or the battery counts, but not the middle of anything near them.
    (:test)
    function touchRowsStayApart(logger as Logger) as Boolean {
        var half = LayoutTests.px(Layout.ICON_SIZE) / 2;
        var spots = LayoutTests.px(Layout.SPOTS_Y) + half;
        var date = Graphics.getFontHeight(LayoutTests.font(Rez.Fonts.DateFont)) / 2;
        var time = Graphics.getFontHeight(LayoutTests.font(Rez.Fonts.TimeFont)) / 2;
        var points = [
            [LayoutTests.px(Layout.LEFT_X), LayoutTests.px(Layout.LEFT_Y) + half],
            [LayoutTests.px(Layout.MIDDLE_X), spots],
            [LayoutTests.px(Layout.RIGHT_X), spots],
            [LayoutTests.px(Layout.DATE_X), LayoutTests.px(Layout.DATE_Y) + date],
            [LayoutTests.px(208), LayoutTests.px(Layout.TIME_Y) + time]
        ] as Array<Array<Number>>;
        for (var i = 0; i < points.size(); i++) {
            Test.assertMessage(!touchesWeather(points[i][0], points[i][1]), "weather, point " + i);
            Test.assertMessage(!touchesBattery(points[i][0], points[i][1]), "battery, point " + i);
        }
        Test.assertMessage(touchesWeather(LayoutTests.px(Layout.WEATHER_X),
            LayoutTests.px(Layout.WEATHER_Y + Layout.WEATHER_SIZE / 2)), "weather");
        Test.assertMessage(touchesBattery(LayoutTests.px(208),
            LayoutTests.px(Layout.BATTERY_Y + Layout.BATTERY_HEIGHT / 2)), "battery");
        return true;
    }

    // Same areas as appAt() in FineLineView.
    function touchesWeather(touchX as Number, touchY as Number) as Boolean {
        return Spots.isTouched(touchX, touchY, LayoutTests.px(Layout.WEATHER_X), LayoutTests.px(Layout.WEATHER_Y),
                               LayoutTests.px(Spots.ROW_WIDTH), LayoutTests.px(Layout.WEATHER_SIZE),
                               LayoutTests.px(Spots.TOUCH_MARGIN));
    }

    function touchesBattery(touchX as Number, touchY as Number) as Boolean {
        return Spots.isTouched(touchX, touchY, LayoutTests.px(208), LayoutTests.px(Layout.BATTERY_TEXT_Y),
                               LayoutTests.px(Spots.ROW_WIDTH), LayoutTests.px(Spots.VALUE_HEIGHT),
                               LayoutTests.px(Spots.TOUCH_MARGIN));
    }

    // Holding the emblem or its value counts. The time above, the battery below and the
    // neighboring spot don't.
    (:test)
    function touchStaysInItsSpot(logger as Logger) as Boolean {
        var x = LayoutTests.px(Layout.LEFT_X);
        var y = LayoutTests.px(Layout.LEFT_Y);
        var drop = LayoutTests.px(Layout.VALUE_DROP);
        Test.assertMessage(touchesLeft(x, y + LayoutTests.px(Layout.ICON_SIZE) / 2), "emblem");
        Test.assertMessage(touchesLeft(x, y + drop + LayoutTests.px(18)), "value");
        Test.assertMessage(!touchesLeft(x, y - LayoutTests.px(30)), "above");
        Test.assertMessage(!touchesLeft(x, y + drop + LayoutTests.px(60)), "below");
        Test.assertMessage(!touchesLeft(LayoutTests.px(Layout.MIDDLE_X), y), "next spot");
        return true;
    }

    function touchesLeft(touchX as Number, touchY as Number) as Boolean {
        return Spots.isTouched(touchX, touchY, LayoutTests.px(Layout.LEFT_X), LayoutTests.px(Layout.LEFT_Y),
                               LayoutTests.px(Layout.SPOT_WIDTH),
                               LayoutTests.px(Layout.VALUE_DROP + Spots.VALUE_HEIGHT),
                               LayoutTests.px(Spots.TOUCH_MARGIN));
    }
}
