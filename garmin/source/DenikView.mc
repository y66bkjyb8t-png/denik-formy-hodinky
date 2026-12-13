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
    hidden var _keys as Array<String> = [];      // day keys "YYYY-MM-DD"
    hidden var _labels as Array<String> = [];    // "Po 4. 1."
    hidden var _items as Array<Array> = [];      // per day: [[tag, text], ...]
    hidden var _updated as String = "";          // when the plan was copied from the Deník (Prague time)
    hidden var _day as Number = 0;
    hidden var _scroll as Number = 0;
    hidden var _status as String = "";
    hidden var _rows as Array<Array> = [];       // wrapped rows of the shown day: [color, font, text, gapBefore]
    hidden var _dirty as Boolean = true;         // rows need rebuilding
    hidden var _more as Boolean = false;

    function initialize() {
        View.initialize();
    }

    function onShow() as Void {
        var txt = Application.Storage.getValue("txt");
        if (txt instanceof String && _keys.size() == 0) {
            parse(txt);
            _day = indexOfToday();
        }
        _status = _keys.size() > 0 ? "Aktualizuji..." : "Načítám...";
        fetch();
    }

    // ----- download -----
    function fetch() as Void {
        if (!System.getDeviceSettings().phoneConnected) {
            _status = _keys.size() > 0 ? "Bez telefonu, uložená verze" : "Připoj telefon";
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
        var content = null;
        if (data instanceof Dictionary) {
            content = data.get("content");
        }
        if (code == 200 && content instanceof String) {
            // GitHub returns the file as base64 with a line break every 60 characters.
            var txt = StringUtil.convertEncodedString(removeNewlines(content), {
                :fromRepresentation => StringUtil.REPRESENTATION_STRING_BASE64,
                :toRepresentation => StringUtil.REPRESENTATION_STRING_PLAIN_TEXT
            });
            if (txt instanceof String) {
                Application.Storage.setValue("txt", txt);
                var keep = _keys.size() > 0 ? _keys[_day] : "";
                parse(txt);
                _day = keep.length() > 0 ? indexOfKey(keep) : indexOfToday();
                _status = staleNote();
            } else {
                _status = "Data nejdou přečíst";
            }
        } else if (code == 401 || code == 403) {
            _status = "Token nepasuje (" + code + ")";
        } else if (code == 404) {
            _status = "Plán nenalezen (404)";
        } else {
            _status = (_keys.size() > 0 ? "Offline, uložená verze" : "Chyba spojení") + " (" + code + ")";
        }
        WatchUi.requestUpdate();
    }

    // ----- parsing plan.txt -----
    function parse(txt as String) as Void {
        var keys = [] as Array<String>;
        var labels = [] as Array<String>;
        var items = [] as Array<Array>;
        var cur = null as Array or Null;
        var rest = txt;
        while (rest.length() > 0) {
            var i = rest.find("\n");
            var line = rest;
            if (i == null) {
                rest = "";
            } else {
                line = sub(rest, 0, i);
                rest = sub(rest, i + 1, rest.length());
            }
            var p = line.find("|");
            if (p == null || p == 0) {
                continue;
            }
            var tag = sub(line, 0, p);
            var val = sub(line, p + 1, line.length());
            if (tag.equals("@")) {
                _updated = val;
            } else if (tag.equals("#")) {
                var q = val.find("|");
                if (q == null) {
                    keys.add(val);
                    labels.add(val);
                } else {
                    keys.add(sub(val, 0, q));
                    labels.add(sub(val, q + 1, val.length()));
                }
                cur = [] as Array;
                items.add(cur);
            } else if (cur != null) {
                cur.add([tag, val]);
            }
        }
        _keys = keys;
        _labels = labels;
        _items = items;
        _dirty = true;
        _scroll = 0;
        // One short line per day for the glance.
        var g = {} as Dictionary<String, String>;
        for (var k = 0; k < keys.size(); k++) {
            g.put(keys[k], summary(items[k]));
        }
        Application.Storage.setValue("g", g);
    }

    // "Posilovna A · Lehký běh 25 min": the session titles up to " - ".
    function summary(items as Array) as String {
        var out = "";
        for (var i = 0; i < items.size(); i++) {
            var it = items[i] as Array;
            var tag = it[0] as String;
            if (tag.equals("P") || tag.equals("B") || tag.equals("Q") || tag.equals("R") || tag.equals("W") || tag.equals("V") || tag.equals("O")) {
                var t = it[1] as String;
                var cut = t.find(" - ");
                if (cut != null) {
                    t = sub(t, 0, cut);
                }
                out = out.length() == 0 ? t : out + " · " + t;
            }
        }
        return out.length() == 0 ? "Nic naplánováno" : out;
    }

    function indexOfKey(key as String) as Number {
        for (var i = 0; i < _keys.size(); i++) {
            if (_keys[i].equals(key)) {
                return i;
            }
        }
        return indexOfToday();
    }

    // Today, or the first later day in the file, or the last day when the file is old.
    function indexOfToday() as Number {
        var t = keyNum(todayKey());
        for (var i = 0; i < _keys.size(); i++) {
            if (keyNum(_keys[i]) >= t) {
                return i;
            }
        }
        return _keys.size() > 0 ? _keys.size() - 1 : 0;
    }

    function staleNote() as String {
        if (_keys.size() == 0) {
            return "Plán je prázdný";
        }
        if (keyNum(_keys[_keys.size() - 1]) < keyNum(todayKey())) {
            return "Plán je starý, chybí synchronizace";
        }
        return "";
    }

    function removeNewlines(s as String) as String {
        var out = "";
        var rest = s;
        var i = rest.find("\n");
        while (i != null) {
            out += sub(rest, 0, i);
            rest = sub(rest, i + 1, rest.length());
            i = rest.find("\n");
        }
        return out + rest;
    }

    // ----- navigation (called by the delegate) -----
    function nextDay() as Void {
        if (_keys.size() > 1) {
            _day = (_day + 1) % _keys.size();
            _scroll = 0;
            _dirty = true;
            WatchUi.requestUpdate();
        }
    }

    function scrollBy(n as Number) as Void {
        if (n > 0 && !_more) {
            return;
        }
        _scroll += n;
        if (_scroll > _rows.size() - 1) {
            _scroll = _rows.size() - 1;
        }
        if (_scroll < 0) {
            _scroll = 0;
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

    function wrap(dc as Graphics.Dc, text as String, font as Graphics.FontType, maxW as Number) as Array<String> {
        var out = [] as Array<String>;
        var line = "";
        var rest = text;
        while (rest.length() > 0) {
            var i = rest.find(" ");
            var word = rest;
            if (i == null) {
                rest = "";
            } else {
                word = sub(rest, 0, i);
                rest = sub(rest, i + 1, rest.length());
            }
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

    function buildRows(dc as Graphics.Dc) as Void {
        var rows = [] as Array<Array>;
        if (_day < _items.size()) {
            var maxW = (dc.getWidth() * 0.70).toNumber();
            var items = _items[_day];
            for (var i = 0; i < items.size(); i++) {
                var it = items[i] as Array;
                var st = style(it[0] as String);
                var font = st[1] as Graphics.FontType;
                var lines = wrap(dc, it[1] as String, font, maxW);
                for (var j = 0; j < lines.size(); j++) {
                    rows.add([st[0], font, lines[j], (j == 0 && i > 0) ? st[2] : 0]);
                }
            }
        }
        _rows = rows;
        _dirty = false;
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

    function onUpdate(dc as Graphics.Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        if (_dirty) {
            buildRows(dc);
        }

        // Header: day and "dnes" / "zítra"
        var y = (h * 0.08).toNumber();
        var head = "Deník formy";
        var note = "";
        if (_day < _keys.size()) {
            head = _labels[_day];
            note = dayNote(_keys[_day]);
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
        if (_keys.size() == 0) {
            dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h / 2, Graphics.FONT_TINY, _status.length() > 0 ? _status : "Žádná data", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // Rows of the day, from the scroll position down to the bottom edge
        var i = _scroll;
        while (i < _rows.size()) {
            var r = _rows[i];
            var font = r[1] as Graphics.FontType;
            var gap = r[3] as Number;
            var fh = dc.getFontHeight(font);
            if (y + gap + fh > bottom) {
                break;
            }
            y += gap;
            dc.setColor(r[0] as Number, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, font, r[2] as String, Graphics.TEXT_JUSTIFY_LEFT);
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
        var foot = _status.length() > 0 ? _status : (_updated.length() > 0 ? "z Deníku " + _updated : "");
        dc.setColor(0x888888, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, fy, Graphics.FONT_XTINY, foot, Graphics.TEXT_JUSTIFY_CENTER);
    }
}
