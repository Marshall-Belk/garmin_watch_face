import Toybox.Lang;

// Which color each layer of an icon gets. The theme or the accent decides, not the drawing,
// so a new theme needs no new pictures. tools/design_tables.py has the same rules for the
// design page.
module IconColors {

    // One color per layer, in the order of Icons.layers().
    function of(icon as Number, theme as Number, accent as Number) as Array<Number> {
        var layers = Icons.layers(icon);
        var first = firstSlot(layers);
        var coloring = Icons.coloring(icon);
        // The default theme is the drawing's own colors, which weather and battery keep.
        var colors = Palette.theme(coloring == Icons.THEMED ? theme : Palette.THEMES[0]);
        // White areas take the pale shade of the icon's first color. Gray stays.
        var white = first == null ? Palette.WHITE : colors[first * 2 + 1];
        var gray = Palette.GRAY;
        var shades = coloring == Icons.STATUS ? null : Palette.accent(accent);
        if (shades != null) {
            // Snow and clouds stay white.
            white = coloring == Icons.WEATHER ? Palette.WHITE : shades[3];
            gray = shades[2];
        }
        var result = [] as Array<Number>;
        for (var i = 0; i < layers.length(); i++) {
            var layer = layers.substring(i, i + 1) as String;
            var slot = Icons.SLOTS.find(layer);
            if (slot == null) {
                result.add(layer.equals(Icons.WHITE_LAYER) ? white : gray);
            } else if (shades != null) {
                // The icon's first color becomes the accent and every other a lighter shade of it.
                result.add(slot == first ? shades[0] : shades[1]);
            } else {
                result.add(colors[slot * 2]);
            }
        }
        return result;
    }

    // The place in Icons.SLOTS of the first layer that is neither white nor gray.
    function firstSlot(layers as String) as Number? {
        for (var i = 0; i < layers.length(); i++) {
            var slot = Icons.SLOTS.find(layers.substring(i, i + 1) as String);
            if (slot != null) {
                return slot;
            }
        }
        return null;
    }

    // The colors of the time's digits, or null to leave them empty.
    function digits(theme as Number, accent as Number) as Array<Number>? {
        var shades = Palette.accent(accent);
        if (shades == null) {
            return Palette.digits(theme);
        }
        var main = shades[0];
        return [main, main, main, main, main] as Array<Number>;
    }
}
