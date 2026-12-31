import Toybox.Complications;
import Toybox.Lang;

// Values the watch calculates itself, such as VO2 max, which Garmin calls complications.
// They need the ComplicationSubscriber permission and Connect IQ 4.2. Older watches get
// source-no-complications/ instead, because this file doesn't even compile for them.
module WatchValues {

    const AVAILABLE = true;

    var _onChange as Method() as Void or Null = null;

    // Asks the watch to report changes to these complication types.
    function follow(types as Array<Number>, onChange as Method() as Void) as Void {
        _onChange = onChange;
        Complications.unsubscribeFromAllUpdates();
        Complications.registerComplicationChangeCallback(new Lang.Method(WatchValues, :changed));
        for (var i = 0; i < types.size(); i++) {
            try {
                Complications.subscribeToUpdates(new Complications.Id(types[i] as Complications.Type));
            } catch (e) {
                // This model doesn't offer it, so read() returns null.
            }
        }
    }

    function changed(id as Complications.Id) as Void {
        var onChange = _onChange;
        if (onChange != null) {
            onChange.invoke();
        }
    }

    function read(type as Number) as Object? {
        try {
            return Complications.getComplication(new Complications.Id(type as Complications.Type)).value;
        } catch (e) {
            return null;
        }
    }

    // Leaves the face for the watch's own app behind this complication type.
    function open(type as Number) as Boolean {
        try {
            Complications.exitTo(new Complications.Id(type as Complications.Type));
            return true;
        } catch (e) {
            // This model has no such app.
            return false;
        }
    }
}
