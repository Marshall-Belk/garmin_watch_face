import Toybox.Lang;

// The battery's color says at a glance whether to charge. The ranges are here and nowhere
// else; the exact shade belongs to the screen, so that comes from Palette.
module Battery {

    const GREEN_FROM = 20;
    const YELLOW_FROM = 11;

    // Takes the whole number shown on screen, so the color always agrees with the text.
    function color(level as Number) as Number {
        if (level >= GREEN_FROM) {
            return Palette.BATTERY_GREEN;
        }
        return level >= YELLOW_FROM ? Palette.BATTERY_YELLOW : Palette.BATTERY_RED;
    }

    // The same rule for the battery icon, which has a drawing for each color.
    function picture(level as Number) as Number {
        if (level >= GREEN_FROM) {
            return Icons.BATTERY;
        }
        return level >= YELLOW_FROM ? Icons.BATTERY_YELLOW : Icons.BATTERY_RED;
    }

    // Width of the fill. Never thinner than minimum, because at 5% an exact fill is a
    // hairline and the red would be invisible just when it matters.
    function fill(level as Number, full as Number, minimum as Number) as Number {
        var width = full * level / 100;
        return width < minimum ? minimum : width;
    }
}
