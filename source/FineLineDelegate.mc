import Toybox.Lang;
import Toybox.WatchUi;

// Touch on the face. A watch face is only told about a press and hold; taps and swipes belong
// to the watch. Watches older than Connect IQ 4.2 never call onPress().
class FineLineDelegate extends WatchUi.WatchFaceDelegate {

    private var _view as FineLineView;

    function initialize(view as FineLineView) {
        WatchFaceDelegate.initialize();
        _view = view;
    }

    // False tells the watch that the face didn't use the press.
    function onPress(event as ClickEvent) as Boolean {
        var at = event.getCoordinates();
        var kind = _view.emblemAt(at[0], at[1]);
        var app = kind == null ? null : EmblemData.appType(kind);
        return app != null && WatchValues.open(app);
    }
}
