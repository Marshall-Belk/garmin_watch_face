import Toybox.Application.Properties;
import Toybox.Lang;

// Which color theme the wearer chose. The colors themselves come from ThemeColors, because
// they depend on what the screen can show.
module Themes {

    // Must match the property name in resources/settings/settings.xml.
    const KEY = "Theme";

    function chosen() as Number {
        return themeOr(Properties.getValue(KEY));
    }

    function save(theme as Number) as Void {
        Properties.setValue(KEY, theme);
    }

    // The default for anything this watch has no theme for, such as a number saved by a newer
    // version of the face.
    function themeOr(setting as Object?) as Number {
        if (setting instanceof Number && ThemeColors.NUMBERS.indexOf(setting) >= 0) {
            return setting;
        }
        return ThemeColors.NUMBERS[0];
    }

    // The one after this in the menu, and the first again after the last.
    function next(theme as Number) as Number {
        var numbers = ThemeColors.NUMBERS;
        return numbers[(numbers.indexOf(theme) + 1) % numbers.size()];
    }

    // The color of one character of the time. Counted from the right, so that 9:05 leaves out
    // the first color and the colon and minutes keep theirs all day.
    function digitColor(colors as Array<Number>, index as Number, length as Number) as Number {
        return colors[index + colors.size() - length];
    }
}
