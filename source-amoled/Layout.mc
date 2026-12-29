import Toybox.Graphics;
import Toybox.Lang;

// Bright, high-resolution screens. This is the design as drawn.
module Layout {
    const BACKGROUND = 0xFBF5E6;
    const INK = 0x111111;
    const GREEN = 0x6CC47A;
    const PEN = 2;

    // Icon sizes match ICONS and WEATHER in tools/build_assets.py.
    const ICON_SIZE = 46;
    const WEATHER_SIZE = 34;
    const WEATHER_Y = 30;
    const WEATHER_TEXT_Y = 33;
    const DATE_Y = 72;
    const TIME_Y = 100;
    const COLUMN_GAP = 100;
    const ICON_Y = 254;
    const VALUE_Y = 304;

    const BATTERY_Y = 354;
    const BATTERY_TEXT_Y = 350;
    const BATTERY_WIDTH = 30;
    const BATTERY_HEIGHT = 16;

    function drawBackground(dc as Graphics.Dc) as Void {
        dc.setColor(INK, BACKGROUND);
        dc.clear();
    }
}
