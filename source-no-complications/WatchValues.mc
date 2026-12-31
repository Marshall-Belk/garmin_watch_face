import Toybox.Lang;

// For watches older than Connect IQ 4.2, which don't share these values with watch faces.
// Same functions as source-complications/, so the rest of the code needs no checks.
module WatchValues {

    const AVAILABLE = false;

    function follow(types as Array<Number>, onChange as Method() as Void) as Void {
    }

    function read(type as Number) as Object? {
        return null;
    }

    function open(type as Number) as Boolean {
        return false;
    }
}
