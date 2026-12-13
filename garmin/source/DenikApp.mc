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
function dateKey(m as Time.Moment) as String {
    var i = Gregorian.info(m, Time.FORMAT_SHORT);
    return (i.year as Number).format("%04d") + "-" + (i.month as Number).format("%02d") + "-" + (i.day as Number).format("%02d");
}

// substring that never returns null
(:glance)
function sub(s as String, a as Number, b as Number) as String {
    var r = s.substring(a, b);
    return r == null ? "" : r;
}

// "2027-01-04" -> 20270104, for comparing days without string comparison.
(:glance)
function keyNum(k as String) as Number {
    if (k.length() < 10) {
        return 0;
    }
    var y = sub(k, 0, 4).toNumber();
    var m = sub(k, 5, 7).toNumber();
    var d = sub(k, 8, 10).toNumber();
    if (y == null || m == null || d == null) {
        return 0;
    }
    return y * 10000 + m * 100 + d;
}
