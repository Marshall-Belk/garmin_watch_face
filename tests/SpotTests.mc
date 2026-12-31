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

    // Only the heart opens an app for now.
    (:test)
    function onlyHeartOpensAnApp(logger as Logger) as Boolean {
        for (var group = 0; group < Emblems.GROUP_COUNT; group++) {
            var kinds = Emblems.inGroup(group);
            for (var i = 0; i < kinds.size(); i++) {
                var opens = EmblemData.appType(kinds[i]) != null;
                Test.assertEqualMessage(opens, kinds[i] == Emblems.HEART, "emblem " + kinds[i]);
            }
        }
        return true;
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
