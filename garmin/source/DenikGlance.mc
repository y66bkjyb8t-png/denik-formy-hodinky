import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Glance in the widget loop: "Deník formy" and today's sessions in one or two lines.
// It only reads what the main view stored; the download happens when the widget is opened.
(:glance)
class DenikGlance extends WatchUi.GlanceView {
    function initialize() {
        GlanceView.initialize();
    }

    function onUpdate(dc) {
        var g = Application.Storage.getValue("g");
        var line = null;
        if (g instanceof Dictionary) {
            line = g[todayKey()];
        }
        if (line == null) {
            line = "Otevři pro načtení plánu";
        }
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_TRANSPARENT, Graphics.COLOR_TRANSPARENT);
        dc.clear();
        dc.setColor(0x55AAFF, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, h / 2 - dc.getFontHeight(Graphics.FONT_GLANCE), Graphics.FONT_GLANCE, "DENÍK FORMY", Graphics.TEXT_JUSTIFY_LEFT);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(0, h / 2, Graphics.FONT_GLANCE, fit(dc, line, dc.getWidth()), Graphics.TEXT_JUSTIFY_LEFT);
    }

    // Shorten with "..." so the line fits the glance width.
    function fit(dc, s as String, w) as String {
        if (dc.getTextWidthInPixels(s, Graphics.FONT_GLANCE) <= w) {
            return s;
        }
        var n = s.length();
        while (n > 4 && dc.getTextWidthInPixels(s.substring(0, n) + "...", Graphics.FONT_GLANCE) > w) {
            n -= 1;
        }
        return s.substring(0, n) + "...";
    }
}
