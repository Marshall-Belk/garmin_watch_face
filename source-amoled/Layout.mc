import Toybox.Graphics;
import Toybox.Lang;

// Bright, full-color screens. This is the design as drawn, in a 416 px square.
module Layout {
    const BACKGROUND = 0xFBF5E6;
    const INK = 0x111111;
    const GREEN = 0x6CC47A;
    const PEN = 2;

    const WEATHER_X = 208;
    const WEATHER_Y = 30;
    const WEATHER_TEXT_Y = 33;
    const DATE_X = 208;
    const DATE_Y = 72;
    const TIME_Y = 100;

    // Icon sizes match the FULL_COLOR style in tools/build_assets.py.
    const ICON_SIZE = 46;
    const WEATHER_SIZE = 34;

    // Each metric is an icon with its value below.
    const HEART_X = 108;
    const HEART_Y = 254;
    const STEPS_X = 208;
    const BODY_X = 308;
    const METRICS_Y = 254;
    const VALUE_DROP = 50;

    const BATTERY_Y = 354;
    const BATTERY_TEXT_Y = 350;
    const BATTERY_WIDTH = 30;
    const BATTERY_HEIGHT = 16;

    function drawBackground(dc as Graphics.Dc) as Void {
        dc.setColor(INK, BACKGROUND);
        dc.clear();
    }

    // These screens have no separate round window. See source-mono/.
    function windowCenter() as [Number, Number]? {
        return null;
    }
}
