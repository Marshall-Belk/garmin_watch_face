import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Test;
import Toybox.WatchUi;

// Checks that the widest text of each row stays on the screen. Every screen size has its own
// fonts, so this is the reason to run the tests on more than one watch.
(:test)
module LayoutTests {

    // Same scaling as px() in FineLineView.
    function px(design as Number) as Number {
        var settings = System.getDeviceSettings();
        var size = settings.screenWidth < settings.screenHeight ? settings.screenWidth : settings.screenHeight;
        return (design * size + 208) / 416;
    }

    function font(id as ResourceId) as FontType {
        return WatchUi.loadResource(id) as FontType;
    }

    function widthOf(text as String, id as ResourceId) as Number {
        return canvas().getTextWidthInPixels(text, font(id));
    }

    // Measuring text needs something to draw on, and a test has no screen.
    function canvas() as Dc {
        var options = { :width => 8, :height => 8 };
        var bitmap;
        if (Graphics has :createBufferedBitmap) {
            var ref = Graphics.createBufferedBitmap(options);
            // Called by name because SDK 9.3.0, which GitHub uses, rejects ref.get() when
            // building for the Forerunner 55, even though that watch never gets here.
            bitmap = new Lang.Method(ref, :get).invoke() as BufferedBitmap;
        } else {
            bitmap = new Graphics.BufferedBitmap(options);
        }
        return bitmap.getDc();
    }

    // Between 30% and 70% of a line's height every digit has its full width. Above and below,
    // digits curve inward much as the screen does, so checking there would fail text that fits.
    function fits(logger as Logger, name as String, x as Number, y as Number, width as Number, id as ResourceId) as Boolean {
        var radius = px(416) / 2;
        var line = Graphics.getFontHeight(font(id));
        var side = (px(x) - radius).abs() + width / 2;
        var above = (px(y) + line * 30 / 100 - radius).abs();
        var below = (px(y) + line * 70 / 100 - radius).abs();
        var far = above > below ? above : below;
        var round = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_ROUND;
        var ok = round ? side * side + far * far <= radius * radius : side <= radius && far <= radius;
        if (!ok) {
            logger.error(name + " goes off the screen");
        }
        return ok;
    }

    // The widest weather, date, time, values and battery stay inside the round or square screen.
    (:test)
    function rowsFitTheScreen(logger as Logger) as Boolean {
        var weather = px(Layout.WEATHER_SIZE) + px(7) + widthOf("-40°", Rez.Fonts.DateFont);
        var battery = px(Layout.BATTERY_WIDTH) + px(15) + widthOf("100%", Rez.Fonts.SmallFont);
        var values = Layout.SPOTS_Y + Layout.VALUE_DROP;
        var ok = fits(logger, "weather", Layout.WEATHER_X, Layout.WEATHER_TEXT_Y, weather, Rez.Fonts.DateFont);
        ok = fits(logger, "date", Layout.DATE_X, Layout.DATE_Y, widthOf("Wed, Nov 30", Rez.Fonts.DateFont), Rez.Fonts.DateFont) && ok;
        ok = fits(logger, "time", 208, Layout.TIME_Y, widthOf("22:22", Rez.Fonts.TimeFont), Rez.Fonts.TimeFont) && ok;
        ok = fits(logger, "heart rate", Layout.LEFT_X, values, widthOf("200", Rez.Fonts.ValueFont), Rez.Fonts.ValueFont) && ok;
        ok = fits(logger, "Body Battery", Layout.RIGHT_X, values, widthOf("100", Rez.Fonts.ValueFont), Rez.Fonts.ValueFont) && ok;
        return fits(logger, "watch battery", 208, Layout.BATTERY_TEXT_Y, battery, Rez.Fonts.SmallFont) && ok;
    }

    // In the order the face tries them.
    const NUMBER_FONTS = [Rez.Fonts.ValueFont, Rez.Fonts.SmallFont, Rez.Fonts.TinyFont] as Array<ResourceId>;
    const WORD_FONTS = [Rez.Fonts.DateFont, Rez.Fonts.TinyFont] as Array<ResourceId>;

    // Picks a font and shortens the text as the face does. Returns what would be shown, or
    // null if it goes off the screen in the left or right spot.
    function shownInSpot(logger as Logger, dc as Dc, text as String) as String? {
        var ids = SpotText.isNumber(text) ? NUMBER_FONTS : WORD_FONTS;
        var fonts = [] as Array<FontType>;
        for (var i = 0; i < ids.size(); i++) {
            fonts.add(font(ids[i]));
        }
        var width = px(Layout.SPOT_WIDTH);
        var used = SpotText.font(dc, text, width, fonts, fonts);
        var shown = SpotText.fit(dc, text, width, used);
        var id = ids[fonts.indexOf(used)];
        var y = Layout.SPOTS_Y + Layout.VALUE_DROP;
        var wide = dc.getTextWidthInPixels(shown, used);
        var ok = fits(logger, text + " on the left", Layout.LEFT_X, y, wide, id);
        ok = fits(logger, text + " on the right", Layout.RIGHT_X, y, wide, id) && ok;
        return ok ? shown : null;
    }

    // The widest value of every format, in every spot. A number that lost its last digit
    // would be a wrong number, so none may be cut.
    (:test)
    function everyValueFitsEverySpot(logger as Logger) as Boolean {
        var values = ["200", "99,999", "29,029", "-1,412", "100%", "99h", "199.9", "26.2", "5/5",
                      "-40/-40", "104/78", "-40°", "102°", "29.92", "1013", "23:59", "12:59", "30",
                      "102(+30)", "NW", "SW", "On", "Off", "Wed", "Mon", "--"] as Array<String>;
        var dc = canvas();
        var ok = true;
        for (var i = 0; i < values.size(); i++) {
            var shown = shownInSpot(logger, dc, values[i]);
            if (shown == null || !shown.equals(values[i])) {
                logger.error(values[i] + " is shown as " + shown);
                ok = false;
            }
        }
        return ok;
    }

    // Words may be shortened, but never so far that two of them look the same.
    (:test)
    function trainingWordsStayDistinct(logger as Logger) as Boolean {
        var words = ["No Status", "No Result", "Detraining", "Recovery", "Maintaining", "Productive",
                     "Peaking", "Overreaching", "Unproductive", "Strained", "Paused"] as Array<String>;
        var dc = canvas();
        var seen = [] as Array<String>;
        for (var i = 0; i < words.size(); i++) {
            var shown = shownInSpot(logger, dc, words[i]);
            logger.debug(words[i] + " is shown as " + shown);
            if (shown == null || shown.length() < 6 || seen.indexOf(shown) >= 0) {
                logger.error(words[i] + " is not recognizable as " + shown);
                return false;
            }
            seen.add(shown);
        }
        return true;
    }

    // With a full-width value in every spot, there is still space between them.
    (:test)
    function spotsDoNotOverlap(logger as Logger) as Boolean {
        return px(Layout.MIDDLE_X) - px(Layout.LEFT_X) > px(Layout.SPOT_WIDTH)
            && px(Layout.RIGHT_X) - px(Layout.MIDDLE_X) > px(Layout.SPOT_WIDTH);
    }

    // The longest step count leaves a gap to the values beside it.
    (:test)
    function valuesDoNotTouch(logger as Logger) as Boolean {
        var steps = widthOf("99,999", Rez.Fonts.ValueFont) / 2;
        var left = px(Layout.MIDDLE_X) - px(Layout.LEFT_X) - steps - widthOf("200", Rez.Fonts.ValueFont) / 2;
        var right = px(Layout.RIGHT_X) - px(Layout.MIDDLE_X) - steps - widthOf("100", Rez.Fonts.ValueFont) / 2;
        logger.debug("gaps around steps: " + left + " and " + right + " px");
        return left > 0 && right > 0;
    }
}
