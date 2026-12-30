import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
module ThemeTests {

    // The default is the face without a theme, so nothing may be colored or loaded for it.
    (:test)
    function originalChangesNothing(logger as Logger) as Boolean {
        Test.assertEqualMessage(ThemeColors.NUMBERS[0], 0, "the default");
        Test.assertMessage(ThemeColors.digits(0) == null, "empty digits");
        Test.assertMessage(ThemeColors.picture(0, Emblems.HEART) == null, "usual heart");
        return true;
    }

    (:test)
    function sorbetIsComplete(logger as Logger) as Boolean {
        if (ThemeColors.NUMBERS.size() == 1) {
            return ThemeColors.digits(1) == null && ThemeColors.fillFont() == null;
        }
        var colors = ThemeColors.digits(1);
        Test.assertMessage(colors != null && colors.size() == 5, "four digits and a colon");
        var changed = [Emblems.HEART, Emblems.STEPS, Emblems.BOLT] as Array<Number>;
        for (var i = 0; i < changed.size(); i++) {
            var id = ThemeColors.picture(1, changed[i]);
            Test.assertMessage(id != null && WatchUi.loadResource(id) != null, "picture for emblem " + changed[i]);
        }
        return ThemeColors.picture(1, Emblems.UV) == null;
    }

    (:test)
    function badSettingFallsBackToOriginal(logger as Logger) as Boolean {
        var bad = [null, -1, 99, "1", 1.0, true] as Array<Object?>;
        for (var i = 0; i < bad.size(); i++) {
            Test.assertEqualMessage(Themes.themeOr(bad[i]), 0, "setting " + bad[i]);
        }
        return true;
    }

    // The colon and minutes keep their colors when the hour has one digit.
    (:test)
    function shortTimesDropTheFirstColor(logger as Logger) as Boolean {
        var colors = [1, 2, 3, 4, 5] as Array<Number>;
        for (var i = 0; i < 5; i++) {
            Test.assertEqualMessage(Themes.digitColor(colors, i, "10:09".length()), i + 1, "10:09, character " + i);
        }
        for (var i = 0; i < 4; i++) {
            Test.assertEqualMessage(Themes.digitColor(colors, i, "9:05".length()), i + 2, "9:05, character " + i);
        }
        return true;
    }

    // Puts the old choice back, because the simulator keeps saved settings.
    (:test)
    function menuGoesThroughEveryThemeAndSaves(logger as Logger) as Boolean {
        var before = Themes.chosen();
        var theme = before;
        for (var i = 0; i < ThemeColors.NUMBERS.size(); i++) {
            theme = Themes.next(theme);
            Themes.save(theme);
            Test.assertEqualMessage(Themes.chosen(), theme, "saved theme");
            Test.assertMessage(WatchUi.loadResource(ThemeColors.label(theme)) != null, "name of theme " + theme);
        }
        return theme == before;
    }

    // The colors sit exactly under the outline only if both fonts are spaced the same.
    (:test)
    function fillLinesUpWithTheOutline(logger as Logger) as Boolean {
        var fill = ThemeColors.fillFont();
        if (fill == null) {
            return true;
        }
        var texts = ["10:09", "9:05", "23:48", "7:16"] as Array<String>;
        for (var i = 0; i < texts.size(); i++) {
            Test.assertEqualMessage(LayoutTests.widthOf(texts[i], fill), LayoutTests.widthOf(texts[i], Rez.Fonts.TimeFont), texts[i]);
        }
        return true;
    }
}
