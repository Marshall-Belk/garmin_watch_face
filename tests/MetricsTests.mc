import Toybox.Lang;
import Toybox.Test;

// The compiler leaves (:test) code out of normal builds, so none of this reaches a watch.
(:test)
module MetricsTests {

    // 12-hour time: midnight and noon are 12, with no leading zero.
    (:test)
    function time12Hour(logger as Logger) as Boolean {
        Test.assertEqualMessage(Metrics.formatTime(0, 5, false), "12:05", "just after midnight");
        Test.assertEqualMessage(Metrics.formatTime(9, 41, false), "9:41", "no leading zero");
        Test.assertEqualMessage(Metrics.formatTime(12, 0, false), "12:00", "noon");
        Test.assertEqualMessage(Metrics.formatTime(23, 59, false), "11:59", "just before midnight");
        return true;
    }

    // 24-hour time: midnight is 00, with a leading zero.
    (:test)
    function time24Hour(logger as Logger) as Boolean {
        Test.assertEqualMessage(Metrics.formatTime(0, 5, true), "00:05", "just after midnight");
        Test.assertEqualMessage(Metrics.formatTime(9, 41, true), "09:41", "leading zero");
        Test.assertEqualMessage(Metrics.formatTime(23, 59, true), "23:59", "just before midnight");
        return true;
    }

    // The right day and month names: Garmin counts both from 1, our name lists from 0.
    (:test)
    function dateNames(logger as Logger) as Boolean {
        Test.assertEqualMessage(Metrics.formatDate(1, 1, 1), "Sun, Jan 1", "first of each list");
        Test.assertEqualMessage(Metrics.formatDate(7, 12, 31), "Sat, Dec 31", "last of each list");
        return true;
    }

    // Steps get a comma from 1,000, and a real zero isn't shown as a missing reading.
    (:test)
    function steps(logger as Logger) as Boolean {
        Test.assertEqualMessage(Metrics.formatSteps(null), "--", "no reading");
        Test.assertEqualMessage(Metrics.formatSteps(0), "0", "zero is a reading");
        Test.assertEqualMessage(Metrics.formatSteps(999), "999", "no comma yet");
        Test.assertEqualMessage(Metrics.formatSteps(1000), "1,000", "first comma");
        Test.assertEqualMessage(Metrics.formatSteps(12045), "12,045", "zero after the comma");
        return true;
    }

    // Celsius and Fahrenheit, below zero too, and never -0.
    (:test)
    function temperature(logger as Logger) as Boolean {
        Test.assertEqualMessage(Metrics.formatTemperature(9, false), "9°", "Celsius");
        Test.assertEqualMessage(Metrics.formatTemperature(-4, false), "-4°", "below zero");
        Test.assertEqualMessage(Metrics.formatTemperature(9, true), "48°", "Fahrenheit");
        Test.assertEqualMessage(Metrics.formatTemperature(-40, true), "-40°", "same on both scales");
        Test.assertEqualMessage(Metrics.formatTemperature(-18, true), "0°", "-0.4 is 0, not -0");
        return true;
    }
}
