import Toybox.Application.Properties;
import Toybox.Lang;

// Which emblem each data spot shows. The phone settings and the menu on the watch both store
// their choice here, so it doesn't matter which one the wearer uses.
module Spots {

    const COUNT = 3;
    // Left to right. Must match the property names in resources/settings/settings.xml.
    const KEYS = ["LeftSpot", "MiddleSpot", "RightSpot"] as Array<String>;
    const DEFAULTS = [Emblems.HEART, Emblems.STEPS, Emblems.BOLT] as Array<Number>;

    function kind(spot as Number) as Number {
        return EmblemData.kindOr(Properties.getValue(KEYS[spot]), DEFAULTS[spot]);
    }

    function save(spot as Number, kind as Number) as Void {
        Properties.setValue(KEYS[spot], kind);
    }
}
