import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// An icon, loaded and colored, ready to draw. It is a small font with one character per color
// and one for the outline. A picture can't be recolored on the watch, but text can.
class IconPicture {

    private var _font as FontType;
    private var _layers as Array<String>;
    private var _colors as Array<Number>;

    function initialize(icon as Number, theme as Number, accent as Number) {
        _font = WatchUi.loadResource(Icons.font(icon)) as FontType;
        _colors = IconColors.of(icon, theme, accent);
        var letters = Icons.layers(icon);
        _layers = [] as Array<String>;
        for (var i = 0; i < letters.length(); i++) {
            _layers.add(letters.substring(i, i + 1) as String);
        }
    }

    // From its top left corner. Leaves the pen in ink, ready for the text next to it.
    function draw(dc as Dc, x as Number, y as Number) as Void {
        for (var i = 0; i < _layers.size(); i++) {
            dc.setColor(_colors[i], Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, _font, _layers[i], Graphics.TEXT_JUSTIFY_LEFT);
        }
        dc.setColor(Palette.INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, _font, Icons.INK_LAYER, Graphics.TEXT_JUSTIFY_LEFT);
    }
}
