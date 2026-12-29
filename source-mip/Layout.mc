import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// 208 px reflective screens such as the Forerunner 55. They show eight pure colors and
// can't blend edges, so the background mixes cream from white and yellow pixels, which
// the eye blends into off-white. Small text is larger relative to the screen, because at
// half the pixels it would be unreadable, and rows move to fit it.
module Layout {
    const INK = 0x000000;
    const GREEN = 0x00FF00;
    const PEN = 1;

    // Icon sizes match ICONS and WEATHER in tools/build_assets.py.
    const ICON_SIZE = 46;
    const WEATHER_SIZE = 40;
    const WEATHER_Y = 18;
    const WEATHER_TEXT_Y = 20;
    const DATE_Y = 60;
    const TIME_Y = 90;
    const COLUMN_GAP = 112;
    const ICON_Y = 236;
    const VALUE_Y = 288;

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
}
''