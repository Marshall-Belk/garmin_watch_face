import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

// Entry point named in manifest.xml. The system asks it for the first view.
class FineLineApp extends Application.AppBase {

    private var _view as FineLineView? = null;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        var view = new FineLineView();
        _view = view;
        return [view];
    }

    // The wearer changed the emblems in the Garmin Connect or Connect IQ phone app.
    function onSettingsChanged() as Void {
        var view = _view;
        if (view != null) {
            view.loadSettings();
            WatchUi.requestUpdate();
        }
    }
}
