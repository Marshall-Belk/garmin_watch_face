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

    // Measuring text needs something to draw on, and a test has no screen.
    function widthOf(text as String, id as ResourceId) as Number {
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
        return bitmap.getDc().getTextWidthInPixels(text, font(id));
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

    (:test)
    function rowsFitTheScreen(logger as Logger) as Boolean {
        var weather = px(Layout.WEATHER_SIZE) + px(7) + widthOf("-40°", Rez.Fonts.DateFont);
        var battery = px(Layout.BATTERY_WIDTH) + px(15) + widthOf("100%", Rez.Fonts.SmallFont);
        var values = Layout.METRICS_Y + Layout.VALUE_DROP;
        var ok = fits(logger, "weather", Layout.WEATHER_X, Layout.WEATHER_TEXT_Y, weather, Rez.Fonts.DateFont);
        ok = fits(logger, "date", Layout.DATE_X, Layout.DATE_Y, widthOf("Wed, Nov 30", Rez.Fonts.DateFont), Rez.Fonts.DateFont) && ok;
        ok = fits(logger, "time", 208, Layout.TIME_Y, widthOf("22:22", Rez.Fonts.TimeFont), Rez.Fonts.TimeFont) && ok;
        ok = fits(logger, "heart rate", Layout.HEART_X, values, widthOf("200", Rez.Fonts.ValueFont), Rez.Fonts.ValueFont) && ok;
        ok = fits(logger, "Body Battery", Layout.BODY_X, values, widthOf("100", Rez.Fonts.ValueFont), Rez.Fonts.ValueFont) && ok;
        return fits(logger, "watch battery", 208, Layout.BATTERY_TEXT_Y, battery, Rez.Fonts.SmallFont) && ok;
    }

    (:test)
    function valuesDoNotTouch(logger as Logger) as Boolean {
        var steps = widthOf("99,999", Rez.Fonts.ValueFont) / 2;
        var left = px(Layout.STEPS_X) - px(Layout.HEART_X) - steps - widthOf("200", Rez.Fonts.ValueFont) / 2;
        var right = px(Layout.BODY_X) - px(Layout.STEPS_X) - steps - widthOf("100", Rez.Fonts.ValueFont) / 2;
        logger.debug("gaps around steps: " + left + " and " + right + " px");
        return left > 0 && right > 0;
    }
}
