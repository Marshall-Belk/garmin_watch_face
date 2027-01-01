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
        return [view, new FineLineDelegate(view)];
    }

    // The Customize menu that some watches show for a watch face.
    function getSettingsView() as [Views] or [Views, InputDelegates] or Null {
        var menu = new SpotMenu();
        return [menu, new SpotMenuDelegate(menu)];
    }

    // Called by the watch after a change on the phone, and by our own menu.
    function onSettingsChanged() as Void {
        var view = _view;
        if (view != null) {
            view.loadSettings();
            WatchUi.requestUpdate();
        }
    }
}
