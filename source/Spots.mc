import Toybox.Application.Properties;
import Toybox.Lang;

// Which emblem each data spot shows. The phone settings and the menu on the watch both store
// their choice here, so it doesn't matter which one the wearer uses.
module Spots {

    const COUNT = 3;
    // For touch, in design units: how tall a value is, and the room allowed around a spot.
    const VALUE_HEIGHT = 36;
    const TOUCH_MARGIN = 8;
    // How wide the weather at the top and the battery at the bottom are for touch.
    const ROW_WIDTH = 130;
    // Left to right. Must match the property names in resources/settings/settings.xml.
    const KEYS = ["LeftSpot", "MiddleSpot", "RightSpot"] as Array<String>;
    const DEFAULTS = [Emblems.HEART, Emblems.STEPS, Emblems.BOLT] as Array<Number>;

    function kind(spot as Number) as Number {
        return EmblemData.kindOr(Properties.getValue(KEYS[spot]), DEFAULTS[spot]);
    }

    function save(spot as Number, kind as Number) as Void {
        Properties.setValue(KEYS[spot], kind);
    }

    // Whether a touch lands on a spot drawn at this x (its center) and y (its top). The area
    // covers the emblem, its value and a margin, because a finger hides what it aims at.
    function isTouched(touchX as Number, touchY as Number, x as Number, y as Number,
                       width as Number, height as Number, margin as Number) as Boolean {
        return (touchX - x).abs() <= width / 2
            && touchY >= y - margin && touchY <= y + height + margin;
    }
}
