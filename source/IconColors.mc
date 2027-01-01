import Toybox.Lang;

// Which color each layer of an icon gets. The theme or the accent decides, not the drawing,
// so a new theme needs no new pictures. tools/design_tables.py has the same rules for the
// design page.
module IconColors {

    // One color per layer, in the order of Icons.layers().
    function of(icon as Number, theme as Number, accent as Number) as Array<Number> {
        var coloring = Icons.coloring(icon);
        var shades = coloring == Icons.STATUS ? null : Palette.accent(accent);
        if (shades != null) {
            if (coloring == Icons.WEATHER) {
                // Snow and clouds stay white.
                shades[3] = Palette.WHITE;
            }
            return withAccent(Icons.layers(icon), shades);
        }
        // The default theme is the drawing's own colors, which weather and battery keep.
        return withTheme(Icons.layers(icon), Palette.theme(coloring == Icons.THEMED ? theme : Palette.THEMES[0]));
    }

    // White areas take the pale shade of the icon's first color. Gray stays.
    function withTheme(layers as String, colors as Array<Number>) as Array<Number> {
        var first = firstSlot(layers);
        var result = [] as Array<Number>;
        for (var i = 0; i < layers.length(); i++) {
            var layer = layers.substring(i, i + 1) as String;
            if (layer.equals(Icons.WHITE_LAYER)) {
                result.add(first == null ? Palette.WHITE : colors[first * 2 + 1]);
            } else if (layer.equals(Icons.GRAY_LAYER)) {
                result.add(Palette.GRAY);
            } else {
                result.add(colors[(Icons.SLOTS.find(layer) as Number) * 2]);
            }
        }
        return result;
    }

    // The icon's first color becomes the accent and every other a lighter shade of it.
    function withAccent(layers as String, shades as Array<Number>) as Array<Number> {
        var first = firstSlot(layers);
        var result = [] as Array<Number>;
        for (var i = 0; i < layers.length(); i++) {
            var layer = layers.substring(i, i + 1) as String;
            if (layer.equals(Icons.WHITE_LAYER)) {
                result.add(shades[3]);
            } else if (layer.equals(Icons.GRAY_LAYER)) {
                result.add(shades[2]);
            } else {
                result.add(Icons.SLOTS.find(layer) == first ? shades[0] : shades[1]);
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
