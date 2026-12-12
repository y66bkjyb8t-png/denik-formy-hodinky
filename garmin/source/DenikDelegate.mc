import Toybox.Lang;
import Toybox.WatchUi;

// Buttons and touch: down / swipe up = scroll down, up / swipe down = scroll up,
// start-stop or tap = next day, back = leave.
class DenikDelegate extends WatchUi.BehaviorDelegate {
    hidden var _view;

    function initialize(view) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() as Boolean {
        _view.scrollBy(3);
        return true;
    }

    function onPreviousPage() as Boolean {
        _view.scrollBy(-3);
        return true;
    }

    function onSelect() as Boolean {
        _view.nextDay();
        return true;
    }
}
