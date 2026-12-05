import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class SunApp extends Application.AppBase {
    private var _view as SunView?;

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        _view = new SunView();
        return [_view];
    }

    // Phone or simulator settings changed: drop caches and redraw.
    function onSettingsChanged() as Void {
        if (_view != null) {
            _view.invalidate();
        }
        WatchUi.requestUpdate();
    }
}
