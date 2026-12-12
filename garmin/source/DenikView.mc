import Toybox.Application;
import Toybox.Communications;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.StringUtil;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

// Main view: one day of the plan. Up/down (or swipe) scrolls, select (or tap) moves to the next day.
// On open it shows the stored copy at once, then downloads watch/plan.txt from GitHub through the phone.
class DenikView extends WatchUi.View {
    hidden var _days = [];      // [{:key => "YYYY-MM-DD", :label => "Po 4. 1.", :items => [[tag, text], ...]}]
    hidden var _updated = null; // when the plan was copied from the Deník (Prague time)
    hidden var _day = 0;
    hidden var _scroll = 0;
    hidden var _status = null;
    hidden var _rows = null;    // wrapped rows of the shown day: [color, font, text, gapBefore]
    hidden var _more = false;

    function initialize() {
        View.initialize();
    }

    function onShow() {
        var txt = Application.Storage.getValue("txt");
        if (txt instanceof String && _days.size() == 0) {
            parse(txt);
            _day = indexOfToday();
        }
        _status = _days.size() > 0 ? "Aktualizuji..." : "Načítám...";
        fetch();
    }

    // ----- download -----
    function fetch() as Void {
        if (!System.getDeviceSettings().phoneConnected) {
            _status = _days.size() > 0 ? "Bez telefonu, uložená verze" : "Připoj telefon";
            WatchUi.requestUpdate();
            return;
        }
        var url = "https://api.github.com/repos/" + Config.REPO + "/contents/watch/plan.txt";
        var opts = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => {
                "Authorization" => "Bearer " + Config.TOKEN,
                "Accept" => "application/vnd.github+json",
                "X-GitHub-Api-Version" => "2022-11-28",
                "User-Agent" => "DenikFormyWatch"
            },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, null, opts, method(:onResponse));
    }

    function onResponse(code as Number, data as Dictionary or String or Null) as Void {
        if (code == 200 && data instanceof Dictionary && data["content"] instanceof String) {
            try {
                // GitHub returns the file as base64 with a line break every 60 characters.
                var bytes = StringUtil.convertEncodedString(removeNewlines(data["content"] as String), {
                    :fromRepresentation => StringUtil.REPRESENTATION_STRING_BASE64,
                    :toRepresentation => StringUtil.REPRESENTATION_BYTE_ARRAY
                });
                var txt = StringUtil.utf8ArrayToString(bytes as ByteArray);
                Application.Storage.setValue("txt", txt);
                var keep = _days.size() > 0 ? _days[_day][:key] : null;
                parse(txt);
                _day = keep != null ? indexOfKey(keep) : indexOfToday();
                _status = staleNote();
            } catch (e) {
                _status = "Data nejdou přečíst";
            }
        } else if (code == 401 || code == 403) {
            _status = "Token nepasuje (" + code + ")";
        } else if (code == 404) {
            _status = "Plán nenalezen (404)";
        } else {
            _status = (_days.size() > 0 ? "Offline, uložená verze" : "Chyba spojení") + " (" + code + ")";
        }
        WatchUi.requestUpdate();
    }

    // ----- parsing plan.txt -----
    function parse(txt as String) as Void {
        var days = [];
        var cur = null;
        var rest = txt;
        while (rest.length() > 0) {
            var i = rest.find("\n");
            var line = (i == null) ? rest : rest.substring(0, i);
            rest = (i == null) ? "" : rest.substring(i + 1, rest.length());
            var p = line.find("|");
            if (p == null || p == 0) {
                continue;
            }
            var tag = line.substring(0, p);
            var val = line.substring(p + 1, line.length());
            if (tag.equals("@")) {
                _updated = val;
            } else if (tag.equals("#")) {
                var q = val.find("|");
                cur = {
                    :key => (q == null) ? val : val.substring(0, q),
                    :label => (q == null) ? val : val.substring(q + 1, val.length()),
                    :items => []
                };
                days.add(cur);
            } else if (cur != null) {
                (cur[:items] as Array).add([tag, val]);
            }
        }
        _days = days;
        _rows = null;
        _scroll = 0;
        // One short line per day for the glance.
        var g = {};
        for (var k = 0; k < days.size(); k++) {
            g[days[k][:key]] = summary(days[k][:items] as Array);
        }
        Application.Storage.setValue("g", g);
    }

    // "Posilovna A · Lehký běh 25 min": the session titles up to " - ".
    function summary(items as Array) as String {
        var out = "";
        for (var i = 0; i < items.size(); i++) {
            var tag = items[i][0] as String;
            if (tag.equals("P") || tag.equals("B") || tag.equals("Q") || tag.equals("R") || tag.equals("W") || tag.equals("V") || tag.equals("O")) {
                var t = items[i][1] as String;
                var cut = t.find(" - ");
                if (cut != null) {
                    t = t.substring(0, cut);
                }
                out = out.length() == 0 ? t : out + " · " + t;
            }
        }
        return out.length() == 0 ? "Nic naplánováno" : out;
    }

    function indexOfKey(key as String) as Number {
        for (var i = 0; i < _days.size(); i++) {
            if ((_days[i][:key] as String).equals(key)) {
                return i;
            }
        }
        return indexOfToday();
    }

    // Today, or the first later day in the file, or the last day when the file is old.
    function indexOfToday() as Number {
        var t = todayKey();
        for (var i = 0; i < _days.size(); i++) {
            if (keyNum(_days[i][:key] as String) >= keyNum(t)) {
                return i;
            }
        }
        return _days.size() > 0 ? _days.size() - 1 : 0;
    }

    function staleNote() {
        if (_days.size() == 0) {
            return "Plán je prázdný";
        }
        if (keyNum(_days[_days.size() - 1][:key] as String) < keyNum(todayKey())) {
            return "Plán je starý, chybí synchronizace";
        }
        return null;
    }

    function removeNewlines(s as String) as String {
        var out = "";
        var i = s.find("\n");
        while (i != null) {
            out += s.substring(0, i);
            s = s.substring(i + 1, s.length());
            i = s.find("\n");
        }
        return out + s;
    }

    // ----- navigation (called by the delegate) -----
    function nextDay() as Void {
        if (_days.size() > 1) {
            _day = (_day + 1) % _days.size();
            _scroll = 0;
            _rows = null;
            WatchUi.requestUpdate();
        }
    }

    function scrollBy(n as Number) as Void {
        if (_rows == null) {
            return;
        }
        if (n > 0 && !_more) {
            return;
        }
        _scroll += n;
        if (_scroll < 0) {
            _scroll = 0;
        }
        if (_scroll > _rows.size() - 1) {
            _scroll = _rows.size() - 1;
        }
        WatchUi.requestUpdate();
    }

    // ----- drawing -----
    // [color, font, gap before the first line]
    function style(tag as String) as Array {
        if (tag.equals("B")) { return [0x55AAFF, Graphics.FONT_SMALL, 8]; }
        if (tag.equals("Q") || tag.equals("R")) { return [0xFF5FB4, Graphics.FONT_SMALL, 8]; }
        if (tag.equals("P")) { return [0x43D69B, Graphics.FONT_SMALL, 8]; }
        if (tag.equals("W")) { return [0xFFB64D, Graphics.FONT_SMALL, 8]; }
        if (tag.equals("V")) { return [0xAAAAAA, Graphics.FONT_SMALL, 8]; }
        if (tag.equals("O")) { return [Graphics.COLOR_WHITE, Graphics.FONT_SMALL, 8]; }
        if (tag.equals("S")) { return [0x43D69B, Graphics.FONT_TINY, 2]; }
        if (tag.equals("D")) { return [0xFFB64D, Graphics.FONT_TINY, 2]; }
        if (tag.equals("E")) { return [Graphics.COLOR_WHITE, Graphics.FONT_TINY, 2]; }
        return [0xB3BBE2, Graphics.FONT_XTINY, 2];
    }

    function wrap(dc, text as String, font, maxW) as Array {
        var out = [];
        var line = "";
        var rest = text;
        while (rest.length() > 0) {
            var i = rest.find(" ");
            var word = (i == null) ? rest : rest.substring(0, i);
            rest = (i == null) ? "" : rest.substring(i + 1, rest.length());
            var cand = line.length() == 0 ? word : line + " " + word;
            if (line.length() == 0 || dc.getTextWidthInPixels(cand, font) <= maxW) {
                line = cand;
            } else {
                out.add(line);
                line = word;
            }
        }
        if (line.length() > 0) {
            out.add(line);
        }
        return out;
    }

    function buildRows(dc) as Void {
        var rows = [];
        if (_days.size() > 0) {
            var maxW = (dc.getWidth() * 0.70).toNumber();
            var items = _days[_day][:items] as Array;
            for (var i = 0; i < items.size(); i++) {
                var st = style(items[i][0] as String);
                var lines = wrap(dc, items[i][1] as String, st[1], maxW);
                for (var j = 0; j < lines.size(); j++) {
                    rows.add([st[0], st[1], lines[j], (j == 0 && i > 0) ? st[2] : 0]);
                }
            }
        }
        _rows = rows;
    }

    function dayNote(key as String) as String {
        if (key.equals(todayKey())) {
            return "dnes";
        }
        if (key.equals(dateKey(Time.now().add(new Time.Duration(86400))))) {
            return "zítra";
        }
        return "";
    }

    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        if (_rows == null) {
            buildRows(dc);
        }

        // Header: day and "dnes" / "zítra"
        var y = (h * 0.08).toNumber();
        var head = "Deník formy";
        var note = "";
        if (_days.size() > 0) {
            head = _days[_day][:label] as String;
            note = dayNote(_days[_day][:key] as String);
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, y, Graphics.FONT_SMALL, head, Graphics.TEXT_JUSTIFY_CENTER);
        y += dc.getFontHeight(Graphics.FONT_SMALL);
        if (note.length() > 0) {
            dc.setColor(0x55AAFF, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, y - 4, Graphics.FONT_XTINY, note, Graphics.TEXT_JUSTIFY_CENTER);
            y += dc.getFontHeight(Graphics.FONT_XTINY) - 4;
        }
        y += 6;

        var bottom = (h * 0.82).toNumber();
        var x = (w * 0.15).toNumber();
        if (_days.size() == 0) {
            dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h / 2, Graphics.FONT_TINY, _status != null ? _status : "Žádná data", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // Rows of the day, from the scroll position down to the bottom edge
        var i = _scroll;
        while (i < _rows.size()) {
            var r = _rows[i];
            var fh = dc.getFontHeight(r[1]);
            if (y + r[3] + fh > bottom) {
                break;
            }
            y += r[3];
            dc.setColor(r[0], Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, r[1], r[2], Graphics.TEXT_JUSTIFY_LEFT);
            y += fh;
            i += 1;
        }
        _more = i < _rows.size();

        // Footer: a small arrow when more follows, otherwise the status or the time of the last copy
        var fy = bottom + 4;
        if (_more) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([[w / 2 - 9, fy], [w / 2 + 9, fy], [w / 2, fy + 10]]);
            fy += 14;
        }
        var foot = _status != null ? _status : (_updated != null ? "z Deníku " + _updated : "");
        dc.setColor(0x888888, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, fy, Graphics.FONT_XTINY, foot, Graphics.TEXT_JUSTIFY_CENTER);
    }
}
