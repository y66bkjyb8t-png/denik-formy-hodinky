import Toybox.Application;
import Toybox.Lang;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Storage keys:
//   "txt"  the last downloaded watch/plan.txt (used offline)
//   "g"    { "YYYY-MM-DD" => "one line for the glance" }, written when plan.txt is parsed
(:glance)
class DenikApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        var v = new DenikView();
        return [v, new DenikDelegate(v)];
    }

    function getGlanceView() {
        return [new DenikGlance()];
    }
}

// Today as "YYYY-MM-DD" in the watch's local time.
(:glance)
function todayKey() as String {
    return dateKey(Time.now());
}

(:glance)
function dateKey(m) as String {
    var i = Gregorian.info(m, Time.FORMAT_SHORT);
    return i.year.format("%04d") + "-" + (i.month as Number).format("%02d") + "-" + i.day.format("%02d");
}

// "2027-01-04" -> 20270104, for comparing days without string comparison.
(:glance)
function keyNum(k as String) as Number {
    if (k.length() < 10) {
        return 0;
    }
    return (k.substring(0, 4).toNumber() as Number) * 10000 + (k.substring(5, 7).toNumber() as Number) * 100 + (k.substring(8, 10).toNumber() as Number);
}
