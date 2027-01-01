import Toybox.Application.Properties;
import Toybox.Application.Storage;
import Toybox.Lang;
import Toybox.Test;
import Toybox.WatchUi;

(:test)
module ThemeTests {

    // Two colors for a letter of Icons.SLOTS: its own and the pale one.
    function slot(colors as Array<Number>, letter as String) as Array<Number> {
        var at = (Icons.SLOTS.find(letter) as Number) * 2;
        return [colors[at], colors[at + 1]] as Array<Number>;
    }

    function same(logger as Logger, name as String, found as Array<Number>, expected as Array<Number>) as Void {
        Test.assertEqualMessage(found.size(), expected.size(), name + ": number of colors");
        for (var i = 0; i < found.size(); i++) {
            Test.assertEqualMessage(found[i], expected[i], name + ": color " + i);
        }
    }

    // The default is the face as first designed: empty digits and the drawings' own colors.
    (:test)
    function vanillaIsTheDefault(logger as Logger) as Boolean {
        Test.assertEqualMessage(Palette.THEMES[0], 0, "the default theme");
        Test.assertEqualMessage(Palette.ACCENTS[0], Themes.NO_ACCENT, "no accent by default");
        Test.assertMessage(Palette.accent(Themes.NO_ACCENT) == null, "no accent has no color");
        Test.assertMessage(IconColors.digits(0, 0) == null, "empty digits");
        var vanilla = Palette.theme(0);
        same(logger, "weekday", IconColors.of(Icons.WEEKDAY, 0, 0),
             [Palette.WHITE, slot(vanilla, "b")[0], slot(vanilla, "y")[0]] as Array<Number>);
        return true;
    }

    // Every theme and accent has its colors and name, and no two accents look the same.
    (:test)
    function everyChoiceIsComplete(logger as Logger) as Boolean {
        for (var i = 0; i < Palette.THEMES.size(); i++) {
            var theme = Palette.THEMES[i];
            Test.assertEqualMessage(Palette.theme(theme).size(), Icons.SLOTS.length() * 2, "colors of theme " + theme);
            Test.assertMessage(WatchUi.loadResource(Palette.themeLabel(theme)) != null, "name of theme " + theme);
            Test.assertMessage(WatchUi.loadResource(Palette.themeIcon(theme)) != null, "drawing of theme " + theme);
            var digits = Palette.digits(theme);
            Test.assertMessage(digits == null || digits.size() == 5, "four digits and a colon in theme " + theme);
        }
        for (var i = 1; i < Palette.ACCENTS.size(); i++) {
            var shades = Palette.accent(Palette.ACCENTS[i]);
            Test.assertMessage(shades != null && shades.size() == 4, "shades of accent " + Palette.ACCENTS[i]);
            Test.assertMessage(WatchUi.loadResource(Palette.accentLabel(Palette.ACCENTS[i])) != null, "name of accent " + i);
            for (var other = 1; other < i; other++) {
                var earlier = Palette.accent(Palette.ACCENTS[other]) as Array<Number>;
                Test.assertMessage((shades as Array<Number>)[0] != earlier[0], "accents " + i + " and " + other + " look the same");
            }
        }
        return true;
    }

    // Every icon needs a color for each of its layers, in every look.
    (:test)
    function everyLayerGetsAColor(logger as Logger) as Boolean {
        for (var group = 0; group < Icons.GROUP_COUNT; group++) {
            var kinds = Icons.inGroup(group);
            for (var i = 0; i < kinds.size(); i++) {
                var count = Icons.layers(kinds[i]).length();
                Test.assertMessage(count > 0, "layers of icon " + kinds[i]);
                Test.assertEqualMessage(IconColors.of(kinds[i], Palette.THEMES[Palette.THEMES.size() - 1], 0).size(), count, "theme, icon " + kinds[i]);
                Test.assertEqualMessage(IconColors.of(kinds[i], 0, Palette.ACCENTS[Palette.ACCENTS.size() - 1]).size(), count, "accent, icon " + kinds[i]);
            }
        }
        return true;
    }

    // A theme colors the icons, but leaves weather and batteries alone.
    (:test)
    function themeColorsIconsButNotWeather(logger as Logger) as Boolean {
        for (var i = 1; i < Palette.THEMES.size(); i++) {
            var theme = Palette.THEMES[i];
            var colors = Palette.theme(theme);
            var red = slot(colors, "r");
            same(logger, "heart", IconColors.of(Icons.HEART, theme, 0), [red[0]] as Array<Number>);
            // White areas take the pale shade of the first color, here red. Gray stays.
            same(logger, "watch temperature", IconColors.of(Icons.WATCH_TEMP, theme, 0),
                 [Palette.GRAY, red[1], red[0]] as Array<Number>);
            same(logger, "rain", IconColors.of(Icons.WX_RAIN, theme, 0), IconColors.of(Icons.WX_RAIN, 0, 0));
            same(logger, "tomorrow", IconColors.of(Icons.DAY_1, theme, 0), IconColors.of(Icons.DAY_1, 0, 0));
            same(logger, "battery", IconColors.of(Icons.BATTERY, theme, 0), IconColors.of(Icons.BATTERY, 0, 0));
        }
        return true;
    }

    // An accent colors the digits and every icon, but leaves batteries alone and keeps snow and
    // clouds white.
    (:test)
    function accentColorsAllButTheBattery(logger as Logger) as Boolean {
        for (var i = 1; i < Palette.ACCENTS.size(); i++) {
            var accent = Palette.ACCENTS[i];
            var theme = Palette.THEMES[Palette.THEMES.size() - 1];
            var shades = Palette.accent(accent) as Array<Number>;
            same(logger, "calories", IconColors.of(Icons.CALORIES, theme, accent), [shades[0], shades[1]] as Array<Number>);
            same(logger, "watch temperature", IconColors.of(Icons.WATCH_TEMP, theme, accent),
                 [shades[2], shades[3], shades[0]] as Array<Number>);
            // White stays white in the weather, as snow and clouds do.
            same(logger, "rain", IconColors.of(Icons.WX_RAIN, theme, accent), [Palette.WHITE, shades[0]] as Array<Number>);
            same(logger, "battery", IconColors.of(Icons.BATTERY_RED, theme, accent), IconColors.of(Icons.BATTERY_RED, 0, 0));
            same(logger, "digits", IconColors.digits(theme, accent) as Array<Number>,
                 [shades[0], shades[0], shades[0], shades[0], shades[0]] as Array<Number>);
        }
        return true;
    }

    // A saved theme or accent that doesn't exist becomes the default one.
    (:test)
    function badSettingFallsBack(logger as Logger) as Boolean {
        var bad = [null, -1, 99, "1", 1.0, true] as Array<Object?>;
        for (var i = 0; i < bad.size(); i++) {
            Test.assertEqualMessage(Themes.known(bad[i], Palette.THEMES), 0, "theme " + bad[i]);
            Test.assertEqualMessage(Themes.known(bad[i], Palette.ACCENTS), 0, "accent " + bad[i]);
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

    // A new theme takes the accent off, in the menu and on the phone, and only that once.
    // Puts the old choices back, because the simulator keeps saved settings.
    (:test)
    function pickingAThemeTakesTheAccentOff(logger as Logger) as Boolean {
        var theme = Themes.theme();
        var accent = Themes.accent();
        var lastTheme = Palette.THEMES[Palette.THEMES.size() - 1];
        var lastAccent = Palette.ACCENTS[Palette.ACCENTS.size() - 1];

        Themes.saveTheme(0);
        Themes.saveAccent(lastAccent);
        var kept = Themes.accent();
        Themes.saveTheme(lastTheme);
        var afterMenu = [Themes.theme(), Themes.accent()] as Array<Number>;

        // The phone writes the property itself and then the face settles.
        Themes.saveTheme(0);
        Themes.saveAccent(lastAccent);
        Properties.setValue(Themes.THEME_KEY, lastTheme);
        Themes.settle();
        var afterPhone = [Themes.theme(), Themes.accent()] as Array<Number>;
        // Later starts must not take off an accent chosen since.
        Themes.saveAccent(lastAccent);
        Themes.settle();
        var later = Themes.accent();

        // Before the face has ever run, nothing counts as changed.
        Storage.deleteValue(Themes.SEEN_KEY);
        Themes.settle();
        var first = Themes.accent();

        Themes.saveTheme(theme);
        Themes.saveAccent(accent);
        Test.assertEqualMessage(kept, lastAccent, "accent is saved");
        same(logger, "menu", afterMenu, [lastTheme, 0] as Array<Number>);
        if (Palette.THEMES.size() > 1) {
            same(logger, "phone", afterPhone, [lastTheme, 0] as Array<Number>);
        }
        Test.assertEqualMessage(later, lastAccent, "accent stays at the next start");
        Test.assertEqualMessage(first, lastAccent, "accent stays at the first start");
        return true;
    }

    // The accent is only taken off when the theme changed and the accent didn't.
    (:test)
    function changingBothOnThePhoneKeepsBoth(logger as Logger) as Boolean {
        Test.assertMessage(Themes.hidesNewTheme(Themes.pair(0, 3), Themes.pair(1, 3)), "only the theme changed");
        Test.assertMessage(!Themes.hidesNewTheme(Themes.pair(0, 3), Themes.pair(1, 4)), "both changed");
        Test.assertMessage(!Themes.hidesNewTheme(Themes.pair(1, 3), Themes.pair(1, 4)), "only the accent changed");
        Test.assertMessage(!Themes.hidesNewTheme(Themes.pair(0, 0), Themes.pair(1, 0)), "no accent to take off");
        return true;
    }

    // The Theme and Accent menus list every choice, in the order of the tables.
    (:test)
    function menusOfferEveryChoice(logger as Logger) as Boolean {
        if (Palette.THEMES.size() == 1) {
            return true;
        }
        var themes = ColorMenus.themes();
        for (var i = 0; i < Palette.THEMES.size(); i++) {
            Test.assertEqualMessage(themes.findItemById(Palette.THEMES[i]), i, "theme " + i);
        }
        var accents = ColorMenus.accents();
        for (var i = 0; i < Palette.ACCENTS.size(); i++) {
            Test.assertEqualMessage(accents.findItemById(Palette.ACCENTS[i]), i, "accent " + i);
        }
        return true;
    }

    // The colors sit exactly under the outline only if both fonts are spaced the same.
    (:test)
    function fillLinesUpWithTheOutline(logger as Logger) as Boolean {
        var fill = Palette.fillFont();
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
