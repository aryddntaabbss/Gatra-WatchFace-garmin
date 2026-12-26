using Toybox.Application;
using Toybox.WatchUi;

class MyWatchFaceApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        var view = new MyWatchFaceView();
        // Jam lama (API < 2.3) belum punya WatchFaceDelegate
        if (WatchUi has :WatchFaceDelegate) {
            return [ view, new MyWatchFaceDelegate(view) ];
        }
        return [ view ];
    }
}
