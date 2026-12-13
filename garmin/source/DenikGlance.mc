import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Glance in the widget loop: "Deník formy" and today's sessions in one line.
// It only reads what the main view stored; the download happens when the widget is opened.
(:glance)
class DenikGlance extends WatchUi.GlanceView {
    function initialize() {
        GlanceView.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var line = "Otevři pro načtení plánu";
        var g = Application.Storage.getValue("g");
        if (g instanceof Dictionary) {
            var v = g.get(todayKey());
            if (v instanceof String) {
                line = v;
            }
        }
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(0x55AAFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, h / 2 - dc.getFontHeight(Graphics.FONT_GLANCE), Graphics.FONT_GLANCE, "DENÍK FORMY", Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, h / 2, Graphics.FONT_GLANCE, fit(dc, line, dc.getWidth()), Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Shorten with "..." so the line fits the glance width.
    function fit(dc as Graphics.Dc, s as String, w as Number) as String {
        if (dc.getTextWidthInPixels(s, Graphics.FONT_GLANCE) <= w) {
            return s;
        }
        var n = s.length();
        while (n > 4 && dc.getTextWidthInPixels(sub(s, 0, n) + "...", Graphics.FONT_GLANCE) > w) {
            n -= 1;
        }
        return sub(s, 0, n) + "...";
    }
}
