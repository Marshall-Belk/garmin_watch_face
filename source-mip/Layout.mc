import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Round reflective screens, 208 to 280 px, with 8 or 64 colors. None of them has a cream,
// so the background mixes it from white and yellow pixels, which the eye blends into
// off-white. Small text is larger relative to the screen, because at this pixel count it
// would be unreadable, and rows move to fit it.
module Layout {
    const INK = 0x000000;
    const PEN = 1;

    // The only code that depends on the color count, so it is chosen by tag in
    // monkey.jungle. The pattern and icons differ too, but those are resources.
    (:colors8) const GREEN = 0x00FF00;
    (:colors64) const GREEN = 0x55AA55;
    (:colors8) const YELLOW = 0xFFFF00;
    (:colors64) const YELLOW = 0xFFAA00;
    const RED = 0xFF0000;

    const WEATHER_X = 208;
    const WEATHER_Y = 18;
    const WEATHER_TEXT_Y = 20;
    const DATE_X = 208;
    const DATE_Y = 60;
    const TIME_Y = 90;

    // Icon sizes match the LARGE_TEXT styles in tools/build_assets.py.
    const ICON_SIZE = 46;
    const WEATHER_SIZE = 40;

    // The three data spots. Each is an emblem with its value below.
    const LEFT_X = 96;
    const LEFT_Y = 236;
    const MIDDLE_X = 208;
    const RIGHT_X = 320;
    const SPOTS_Y = 236;
    // The widest a value can be before it crowds the next spot.
    const SPOT_WIDTH = 108;
    const VALUE_DROP = 52;

    const BATTERY_Y = 346;
    const BATTERY_TEXT_Y = 336;
    const BATTERY_WIDTH = 42;
    const BATTERY_HEIGHT = 22;

    // Matches PAPER_TILE in tools/build_assets.py. Repeating a small tile uses far less
    // memory than a full-screen picture, and far fewer calls than drawing each dot.
    const PAPER_TILE = 40;
    var _paper as WatchUi.BitmapResource? = null;

    function drawBackground(dc as Graphics.Dc) as Void {
        var paper = _paper;
        if (paper == null) {
            paper = WatchUi.loadResource(Rez.Drawables.Paper) as WatchUi.BitmapResource;
            _paper = paper;
        }
        for (var y = 0; y < dc.getHeight(); y += PAPER_TILE) {
            for (var x = 0; x < dc.getWidth(); x += PAPER_TILE) {
                dc.drawBitmap(x, y, paper);
            }
        }
    }

    // These screens have no separate round window. See source-mono/.
    function windowCenter() as [Number, Number]? {
        return null;
    }
}
