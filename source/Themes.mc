import Toybox.Application;
import Toybox.Application.Properties;
import Toybox.Application.Storage;
import Toybox.Lang;

// Which theme and accent color the wearer chose. An accent goes over the theme, so picking a
// theme takes the accent off. Otherwise the new theme wouldn't show. The colors themselves
// come from Palette, because they depend on what the screen can show.
module Themes {

    // Must match the property names in resources/settings/settings.xml.
    const THEME_KEY = "Theme";
    const ACCENT_KEY = "Accent";
    // The choices the face last drew, to notice which one the phone changed.
    const SEEN_KEY = "SeenColors";
    const NO_ACCENT = 0;
    const PAIR = 1000;

    function theme() as Number {
        return known(Properties.getValue(THEME_KEY), Palette.THEMES);
    }

    function accent() as Number {
        return known(Properties.getValue(ACCENT_KEY), Palette.ACCENTS);
    }

    function saveTheme(theme as Number) as Void {
        Properties.setValue(THEME_KEY, theme);
        saveAccent(NO_ACCENT);
    }

    function saveAccent(accent as Number) as Void {
        Properties.setValue(ACCENT_KEY, accent);
        remember();
    }

    // The default for anything this watch doesn't offer, such as a number saved by a newer
    // version of the face. The default is first in each list.
    function known(setting as Object?, offered as Array<Number>) as Number {
        if (setting instanceof Number && offered.indexOf(setting) >= 0) {
            return setting;
        }
        return offered[0];
    }

    // The phone app stores a theme without going through saveTheme(), so the accent is taken
    // off here, before drawing. Someone who changes both at once gets both.
    function settle() as Void {
        var seen = Storage.getValue(SEEN_KEY);
        var now = pair(theme(), accent());
        if (!(seen instanceof Number)) {
            remember();
        } else if (hidesNewTheme(seen, now)) {
            saveAccent(NO_ACCENT);
        } else if (seen != now) {
            remember();
        }
    }

    // Whether only the theme changed between these two pairs, with an accent on top of it.
    function hidesNewTheme(before as Number, now as Number) as Boolean {
        return before / PAIR != now / PAIR && before % PAIR == now % PAIR && now % PAIR != NO_ACCENT;
    }

    // A theme and an accent in one number, because one number is easy to store and compare.
    function pair(theme as Number, accent as Number) as Number {
        return theme * PAIR + accent;
    }

    function remember() as Void {
        Storage.setValue(SEEN_KEY, pair(theme(), accent()));
    }

    // The color of one character of the time. Counted from the right, so that 9:05 leaves out
    // the first color and the colon and minutes keep theirs all day.
    function digitColor(colors as Array<Number>, index as Number, length as Number) as Number {
        return colors[index + colors.size() - length];
    }
}
