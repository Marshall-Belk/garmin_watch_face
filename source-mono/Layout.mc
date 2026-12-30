import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Black-and-white Instinct screens, 156 to 176 px. They can show no off-white at all, not
// even as a pattern, because the only other color is black. Most have a small round window
// at the top right that covers part of the screen. The left spot goes there, and the weather
// and date move left to clear it.
module Layout {
    const BACKGROUND = 0xFFFFFF;
    const INK = 0x000000;
    // One ink, so the battery color can't change here. The percentage still tells.
    const GREEN = 0x000000;
    const YELLOW = 0x000000;
    const RED = 0x000000;
    const PEN = 1;

    const WEATHER_X = 150;
    const WEATHER_Y = 26;
    const WEATHER_TEXT_Y = 28;
    const DATE_X = 144;
    const DATE_Y = 82;
    const TIME_Y = 132;

    // Icon sizes match the MONO style in tools/build_assets.py.
    const ICON_SIZE = 46;
    const WEATHER_SIZE = 40;

    // The three data spots. Each is an emblem with its value below.
    const LEFT_X = 340;
    const LEFT_Y = 32;
    const MIDDLE_X = 130;
    const RIGHT_X = 286;
    const SPOTS_Y = 272;
    // The widest a value can be before it crowds the next spot.
    const SPOT_WIDTH = 130;
    const VALUE_DROP = 48;

    const BATTERY_Y = 376;
    const BATTERY_TEXT_Y = 366;
    const BATTERY_WIDTH = 42;
    const BATTERY_HEIGHT = 22;

    function drawBackground(dc as Graphics.Dc) as Void {
        dc.setColor(INK, BACKGROUND);
        dc.clear();
    }

    // The window sits in a slightly different place on each Instinct, so ask the watch.
    // Null on the Instinct Crossover, which has none; the left spot then uses LEFT_X.
    function windowCenter() as [Number, Number]? {
        if (!(WatchUi has :getSubscreen)) {
            return null;
        }
        var box = WatchUi.getSubscreen();
        if (box == null) {
            return null;
        }
        var x = box.x;
        var y = box.y;
        var width = box.width;
        var height = box.height;
        if (x == null || y == null || width == null || height == null) {
            return null;
        }
        return [x + width / 2, y + height / 2];
    }
}
