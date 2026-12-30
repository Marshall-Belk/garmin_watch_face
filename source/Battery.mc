import Toybox.Lang;

// The battery's color says at a glance whether to charge. The ranges are here and nowhere
// else; the exact shade belongs to the screen, so that comes from Layout.
module Battery {

    const GREEN_FROM = 20;
    const YELLOW_FROM = 11;

    // Takes the whole number shown on screen, so the color always agrees with the text.
    function color(level as Number) as Number {
        if (level >= GREEN_FROM) {
            return Layout.GREEN;
        }
        return level >= YELLOW_FROM ? Layout.YELLOW : Layout.RED;
    }

    // The same rule for the battery emblem, which is a picture and can't be recolored.
    function picture(level as Number) as ResourceId {
        if (level >= GREEN_FROM) {
            return Rez.Drawables.Battery;
        }
        return level >= YELLOW_FROM ? Rez.Drawables.BatteryYellow : Rez.Drawables.BatteryRed;
    }

    // Width of the fill. Never thinner than minimum, because at 5% an exact fill is a
    // hairline and the red would be invisible just when it matters.
    function fill(level as Number, full as Number, minimum as Number) as Number {
        var width = full * level / 100;
        return width < minimum ? minimum : width;
    }
}
