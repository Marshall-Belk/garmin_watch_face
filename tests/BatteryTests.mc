import Toybox.Lang;
import Toybox.Test;

(:test)
module BatteryTests {

    // Both sides of each edge, because an off-by-one there is the likeliest mistake.
    (:test)
    function colorChangesAtTheRightLevels(logger as Logger) as Boolean {
        Test.assertEqualMessage(Battery.color(100), Layout.GREEN, "100% is green");
        Test.assertEqualMessage(Battery.color(20), Layout.GREEN, "20% is the last green");
        Test.assertEqualMessage(Battery.color(19), Layout.YELLOW, "19% is the first yellow");
        Test.assertEqualMessage(Battery.color(11), Layout.YELLOW, "11% is the last yellow");
        Test.assertEqualMessage(Battery.color(10), Layout.RED, "10% is the first red");
        Test.assertEqualMessage(Battery.color(0), Layout.RED, "0% is red");
        return true;
    }

    // Drains a full battery one percent at a time: exactly two changes, in the right order.
    (:test)
    function colorNeverGoesBack(logger as Logger) as Boolean {
        var seen = [Battery.color(100)] as Array<Number>;
        for (var level = 99; level >= 0; level--) {
            var color = Battery.color(level);
            if (color != seen[seen.size() - 1]) {
                seen.add(color);
            }
        }
        Test.assertEqualMessage(seen.size(), 3, "two changes from full to empty");
        return seen[0] == Layout.GREEN && seen[1] == Layout.YELLOW && seen[2] == Layout.RED;
    }

    // The emblem and the drawn battery can both be on screen, so they must agree.
    (:test)
    function emblemMatchesTheColor(logger as Logger) as Boolean {
        for (var level = 0; level <= 100; level++) {
            var color = Battery.color(level);
            var expected = color == Layout.GREEN ? Rez.Drawables.Battery
                : (color == Layout.YELLOW ? Rez.Drawables.BatteryYellow : Rez.Drawables.BatteryRed);
            Test.assertMessage(Battery.picture(level) == expected, "different at " + level + "%");
        }
        return true;
    }

    (:test)
    function fillStaysVisibleAndInside(logger as Logger) as Boolean {
        Test.assertEqualMessage(Battery.fill(0, 28, 6), 6, "empty still shows some red");
        Test.assertEqualMessage(Battery.fill(50, 28, 6), 14, "half");
        Test.assertEqualMessage(Battery.fill(100, 28, 6), 28, "full doesn't cross the outline");
        return true;
    }
}
