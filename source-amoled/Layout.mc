import Toybox.Graphics;
import Toybox.Lang;

// Bright, full-color screens. This is the design as drawn, in a 416 px square.
module Layout {
    const BACKGROUND = 0xFBF5E6;
    const INK = 0x111111;
    const GREEN = 0x6CC47A;
    const YELLOW = 0xFFCB3D;
    const RED = 0xEF3E42;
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

    // The three data spots. Each is an emblem with its value below.
    const LEFT_X = 108;
    const LEFT_Y = 254;
    const MIDDLE_X = 208;
    const RIGHT_X = 308;
    const SPOTS_Y = 254;
    // The widest a value can be before it crowds the next spot.
    const SPOT_WIDTH = 96;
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
