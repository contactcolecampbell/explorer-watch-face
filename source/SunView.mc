import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

// Explorer watch face. See docs/DESIGN.md for the design.
// Battery: the full frame is rendered once per minute into a cached bitmap; the per-second
// updates after a wrist raise only copy it. The layout is designed for the Forerunner 55's
// 208 px screen and scaled to bigger ones.
class SunView extends WatchUi.WatchFace {
    private const MARKER_R = 5;
    private const LOCATION_CHECK_S = 300;

    // Row centres (px from the top of the 208 px screen; y() scales them).
    private const ROW_SUN_Y = 54;
    private const ROW_DATE_Y = 34;
    private const TIME_Y = 96;
    private const ROW_COUNT_Y = 136;
    private const ROW_A_Y = 155;     // fields 1-3
    private const ROW_B_Y = 174;     // fields 4-6
    private const FIELD_GAP = 12;    // between neighbouring fields of a row
    private const FIELD_GAP_MIN = 6; // tighter gap when a row is too wide for the screen
    private const GOAL_GAP = 5;      // between the step count and the goal multiple after it
    private const SIDE_DY = 20;      // the seconds sit this far below the time's centre
    private const FRAME_HEADROOM = 16384;   // memory to keep free for drawing after the frame

    // Palette colours (see SkyRing).
    private const WHITE = 0xFFFFFF;
    private const BLUE = 0x0000FF;
    private const CYAN = 0x00FFFF;

    private var _cx as Number = 104;
    private var _cy as Number = 104;
    private var _outer as Number = 103;
    private var _model as SkyModel = new SkyModel();
    private var _lastLocationCheck as Number = -LOCATION_CHECK_S;
    private var _timeFont as Graphics.FontType = Graphics.FONT_NUMBER_THAI_HOT;
    private var _smallFont as Graphics.FontType = Graphics.FONT_TINY;
    private var _frame as Graphics.BufferedBitmap? = null;          // in app memory (Connect IQ 3)
    private var _frameRef as Graphics.BufferedBitmapReference? = null;   // in the graphics pool (4+)
    private var _frameOpts as Dictionary = {};
    private var _frameMinute as Number = -1;
    private var _dirty as Boolean = true;
    private var _s as Float = 1.0;
    private var _awake as Boolean = false;   // high-power mode after a wrist raise
    private var _timeW as Number = 150;      // width of the time, for the seconds beside it
    private var _goalText as String = "";    // step goal multiple ("0.6x"), shown after the step count
    private var _goalColor as Number = 0xFFFFFF;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Graphics.Dc) as Void {
        _cx = dc.getWidth() / 2;
        _cy = dc.getHeight() / 2;
        _outer = _cx - 1;
        loadFonts();
        _s = dc.getWidth() / 208.0;
        makeFrame(dc.getWidth(), dc.getHeight());
    }

    // The cached frame. Connect IQ 4 and later keep it in the graphics pool, outside the face's
    // memory limit. Older watches take it from the face's own memory, so it's only made when
    // enough is left over afterwards; otherwise every update draws straight to the screen.
    private function makeFrame(w as Number, h as Number) as Void {
        var opts = {:width => w, :height => h};
        var pal = Device.framePalette();
        if (pal != null) {
            opts[:palette] = pal;
        }
        _frameOpts = opts;
        _frame = null;
        _frameRef = null;
        if (Graphics has :createBufferedBitmap) {
            _frameRef = Graphics.createBufferedBitmap(opts);
            return;
        }
        var colors = pal != null ? pal.size() : 256;
        var bits = colors <= 2 ? 1 : colors <= 4 ? 2 : colors <= 16 ? 4 : 8;
        if (System.getSystemStats().freeMemory - w * h * bits / 8 >= FRAME_HEADROOM) {
            _frame = new Graphics.BufferedBitmap(opts);
        }
    }

    // The frame to render into, or null to draw on the screen. The graphics pool can drop its
    // bitmap at any time; then a new one is made and redrawn.
    private function frame() as Graphics.BufferedBitmap? {
        var ref = _frameRef;
        if (ref == null) {
            return _frame;
        }
        var b = ref.get();
        if (b == null) {
            ref = Graphics.createBufferedBitmap(_frameOpts);
            _frameRef = ref;
            b = ref.get();
            _dirty = true;
        }
        return b as Graphics.BufferedBitmap?;
    }

    // Pixels scaled from the 208 px design.
    private function px(v as Numeric) as Number {
        return (v * _s + 0.5).toNumber();
    }

    private function ringWidth() as Number {
        return px(Settings.ringWidth());
    }

    // Row position designed for the 208 px screen, scaled to this one.
    private function y(v as Number) as Number {
        return _cy + ((v - 104) * _s).toNumber();
    }

    private function loadFonts() as Void {
        _smallFont = WatchUi.loadResource(Rez.Fonts.SmallOswald) as Graphics.FontType;
        var f = Settings.timeFont();
        if (f == Settings.FONT_OSWALD) {
            _timeFont = WatchUi.loadResource(Rez.Fonts.TimeOswald) as Graphics.FontType;
        } else if (f == Settings.FONT_LEAGUE) {
            _timeFont = WatchUi.loadResource(Rez.Fonts.TimeLeague) as Graphics.FontType;
        } else if (f == Settings.FONT_BARLOW) {
            _timeFont = WatchUi.loadResource(Rez.Fonts.TimeBarlow) as Graphics.FontType;
        } else if (f == Settings.FONT_FIRA) {
            _timeFont = WatchUi.loadResource(Rez.Fonts.TimeFira) as Graphics.FontType;
        } else {
            _timeFont = Graphics.FONT_NUMBER_THAI_HOT;
        }
    }

    // Settings changed: reload fonts, recompute everything, redraw.
    function invalidate() as Void {
        Settings.reload();
        loadFonts();
        _model.invalidate();
        _lastLocationCheck = -LOCATION_CHECK_S;
        _dirty = true;
    }

    (:nodemo)
    function onUpdate(dc as Graphics.Dc) as Void {
        var clock = System.getClockTime();
        var minute = clock.hour * 60 + clock.min;
        var now = Time.now().value();
        var frame = frame();
        if (frame == null) {
            render(dc, clock, minute, now);
            drawSeconds(dc, clock);
            return;
        }
        if (_dirty || minute != _frameMinute) {
            render(frame.getDc(), clock, minute, now);
            _frameMinute = minute;
            _dirty = false;
        }
        dc.drawBitmap(0, 0, frame);
        drawSeconds(dc, clock);
    }

    // Demo build: the next frame of the scripted day, drawn straight to the screen.
    (:demo)
    function onUpdate(dc as Graphics.Dc) as Void {
        Demo.start();
        var minute = Demo.minute();
        var clock = System.getClockTime();
        clock.hour = minute / 60;
        clock.min = minute % 60;
        render(dc, clock, minute, Demo.epoch());
        System.println("demo frame " + Demo.frame());
    }

    // Seconds only while awake: the system already redraws every second for a few seconds after
    // a wrist raise, so this adds no wake-ups. In low-power mode they disappear.
    private function drawSeconds(dc as Graphics.Dc, clock as System.ClockTime) as Void {
        if (!_awake || !Settings.showSeconds()) {
            return;
        }
        sideText(dc, clock.sec.format("%02d"), _timeW, y(TIME_Y), Device.SECONDARY);
    }

    function onExitSleep() as Void {
        _awake = true;
        WatchUi.requestUpdate();
    }

    function onEnterSleep() as Void {
        _awake = false;
        WatchUi.requestUpdate();
    }

    private function render(dc as Graphics.Dc, clock as System.ClockTime, minute as Number, now as Number) as Void {
        var force = now - _lastLocationCheck >= LOCATION_CHECK_S;
        if (force) {
            _lastLocationCheck = now;
            _model.update(LocationSource.get(Settings.manualLocation()));
        } else if (_model.hasData()) {
            _model.update([_model.lat, _model.lon]);   // catches a new local day
        }
        Fields.refreshSlow(now, false);

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        drawSky(dc, minute, now);
        drawTime(dc, clock);
        drawSunRow(dc);
        drawDateRow(dc, now);
        drawCountdown(dc, now, minute);
        drawFields(dc, now);
        logMemory();
    }

    // Debug builds print memory use after each render; release builds compile this out.
    (:debug)
    private function logMemory() as Void {
        var st = System.getSystemStats();
        System.println("mem used " + st.usedMemory + " of " + st.totalMemory + (_frame != null || _frameRef != null ? ", frame" : ", no frame") + ", location " + (_model.hasData() ? _model.lat + "," + _model.lon : "none")
                       + ", body battery " + Fields._bodyBattery + ", stress " + Fields._stress);
    }

    (:release)
    private function logMemory() as Void {
    }

    private function drawSky(dc as Graphics.Dc, minute as Number, now as Number) as Void {
        var width = ringWidth();
        if (!Settings.showRing()) {
            return;
        }
        if (!_model.hasData()) {
            dc.setColor(BLUE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(1);
            dc.drawCircle(_cx, _cy, _outer);
            return;
        }
        var band = Sky.bandAt(_model.segStarts, _model.segBands, minute);
        var dim = Settings.nightDim() && band <= Sky.NAUTICAL;
        var samples = _model.altSamples;
        if (Device.COLORS64 && samples != null) {
            SkyRing.drawSmooth(dc, _cx, _cy, _outer, width, samples, Settings.ringPhases());
        } else {
            SkyRing.drawRing(dc, _cx, _cy, _outer, width, _model.segStarts, _model.segBands, Settings.ringPhases(), dim);
        }
        SkyRing.drawTicks(dc, _cx, _cy, _outer - width, Settings.hourTicks());
        if (Settings.rainMarks() && !Fields.weatherStale(now)) {
            SkyRing.drawRain(dc, _cx, _cy, _outer - width - 2, Fields.rainHours(), Fields.snowHours(), now);
        }

        var pos = SkyRing.markerPos(_cx, _cy, (_outer - (width - 1) / 2.0).toFloat(), minute);
        if (band >= Sky.GOLDEN) {
            SkyRing.drawSun(dc, pos[0], pos[1], px(MARKER_R));
        } else if (Settings.moonMarker()) {
            SkyRing.drawMoon(dc, pos[0], pos[1], px(MARKER_R), SolarCalc.moonPhase(now), _model.lat < 0.0d);
        } else {
            SkyRing.drawSun(dc, pos[0], pos[1], px(MARKER_R - 2));
        }
    }

    // The time. With the "fill the clock" step style, the digits fill from the bottom as the
    // day's steps near the goal, and after each goal they refill in the next colour. The steps
    // as a multiple of the goal (0.1x, 0.6x, 1.0x, 2.5x) are kept for the steps field, which
    // shows them after the step count in the clock's colour: there's no room beside the time.
    private function drawTime(dc as Graphics.Dc, clock as System.ClockTime) as Void {
        var text = Fmt.clock(clock.hour, clock.min);
        var tw = dc.getTextWidthInPixels(text, _timeFont);
        var ty = y(TIME_Y);
        var just = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        _timeW = tw;
        _goalText = "";
        var ratio = Settings.stepStyle() != Settings.STEPS_OFF ? stepRatio() : null;
        if (ratio == null) {
            dc.setColor(Settings.timeColor(), Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, ty, _timeFont, text, just);
            return;
        }
        var lap = ratio.toNumber();
        var cols = lapColors(lap);
        dc.setColor(cols[0], Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, ty, _timeFont, text, just);
        _goalText = Fmt.goalMultiple(ratio);
        _goalColor = cols[0];
        var box = digitBox(dc, ty);
        var h = ((box[1] - box[0]) * (ratio - lap)).toNumber();
        if (h <= 0) {
            return;
        }
        dc.setClip(_cx - tw / 2 - 2, box[1] - h, tw + 4, h);
        dc.setColor(cols[1], Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, ty, _timeFont, text, just);
        dc.clearClip();
    }

    // Small text right of the time, for the seconds. It stays inside the rain marks when there's
    // room and never covers the digits. A black backing stops a rain mark under it from running
    // into the text.
    private function sideText(dc as Graphics.Dc, text as String, tw as Number, ty as Number,
                              color as Number) as Void {
        var dims = dc.getTextDimensions(text, Graphics.FONT_XTINY);
        var w = dims[0];
        var h = dims[1];
        var yy = ty + px(SIDE_DY);
        var dy = (yy - _cy).abs();
        var r = _outer - ringWidth() - 5;   // just inside the rain marks
        var reach = r > dy ? Math.sqrt((r * r - dy * dy).toFloat()).toNumber() : 0;
        var x = tw / 2 + 3;                          // centre to the text's near edge
        if (x + w > reach) {
            x = reach - w;
        }
        if (x < tw / 2 + 1) {
            x = tw / 2 + 1;
        }
        var left = _cx + x;
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.fillRectangle(left - 1, yy - h / 2, w + 2, h);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left, yy, Graphics.FONT_XTINY, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Today's steps as a share of the step goal (1.5 = one and a half goals), or null.
    private function stepRatio() as Float? {
        var am = ActivityMonitor.getInfo();
        var steps = Fields.steps(am);
        var goal = am.stepGoal;
        if (steps == null || goal == null || goal <= 0) {
            return null;
        }
        return steps.toFloat() / goal;
    }

    // Clock colours for the step goal: [goals already met, filling towards the next goal].
    // The time colour first, then the accent colour, then other bright colours not yet used.
    private function lapColors(lap as Number) as Array<Number> {
        var seq = [Settings.timeColor()] as Array<Number>;
        var more = [Settings.accentColor(), 0x00FF00, 0x00FFFF, 0xFF00FF, 0xFF0000, 0xFFFF00, 0xFFFFFF] as Array<Number>;
        for (var i = 0; i < more.size(); i++) {
            if (seq.indexOf(more[i]) < 0) {
                seq.add(more[i]);
            }
        }
        var last = seq.size() - 1;
        return [seq[lap < last ? lap : last], seq[lap + 1 < last ? lap + 1 : last]] as Array<Number>;
    }

    // The digits' pixel rows: [first row, row after the last], so a fill clipped to the bottom
    // reaches the last row. tools/mkfont.py cuts the custom fonts to the digits, so their box is
    // the font height; the system font has padding above and below.
    private function digitBox(dc as Graphics.Dc, ty as Number) as Array<Number> {
        var h = dc.getFontHeight(_timeFont);
        var top = ty - h / 2;
        if (Settings.timeFont() == Settings.FONT_SYSTEM) {
            return [top + Graphics.getFontDescent(_timeFont), top + Graphics.getFontAscent(_timeFont)] as Array<Number>;
        }
        return [top, top + h] as Array<Number>;
    }

    // Top row: sunrise and sunset (or civil dawn and dusk).
    private function drawSunRow(dc as Graphics.Dc) as Void {
        if (!_model.hasData()) {
            dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, y(ROW_SUN_Y), Graphics.FONT_XTINY, "NO LOCATION",
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        var civil = Settings.sunTimesCivil();
        var rise = _model.event(civil ? SolarCalc.CIVIL_DAWN : SolarCalc.SUNRISE);
        var set = _model.event(civil ? SolarCalc.CIVIL_DUSK : SolarCalc.SUNSET);
        iconText(dc, Icons.SUN_UP, Fmt.hm(rise), _cx - px(30), y(ROW_SUN_Y), Graphics.FONT_XTINY, WHITE, 0.0, false);
        iconText(dc, Icons.SUN_DOWN, Fmt.hm(set), _cx + px(30), y(ROW_SUN_Y), Graphics.FONT_XTINY, WHITE, 0.0, false);
    }

    // Second row: date, then weather if enabled.
    private function drawDateRow(dc as Graphics.Dc, now as Number) as Void {
        var info = Gregorian.info(new Time.Moment(now), Time.FORMAT_MEDIUM);
        var date = (info.day_of_week as String).toUpper() + " " + (info.day as Number).format("%d");
        var w = Fields.weather();
        if (!Settings.showWeather() || w == null || w.temperature == null) {
            dc.setColor(Device.SECONDARY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(_cx, y(ROW_DATE_Y), Graphics.FONT_TINY, date,
                        Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        // Centre date and weather as one group, so a long date doesn't push the row sideways.
        var t = Fmt.temp(w.temperature as Numeric);
        var stale = Fields.weatherStale(now);
        var dw = dc.getTextWidthInPixels(date, Graphics.FONT_TINY);
        var tw = dc.getTextWidthInPixels(t, Graphics.FONT_TINY) + Icons.SPACE;
        var left = _cx - (dw + 10 + tw) / 2;
        dc.setColor(Device.SECONDARY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left, y(ROW_DATE_Y), Graphics.FONT_TINY, date,
                    Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        iconText(dc, Fields.weatherIcon(w), t, left + dw + 10 + tw / 2, y(ROW_DATE_Y), Graphics.FONT_TINY,
                 stale ? CYAN : WHITE, 0.0, false);
    }

    private function drawCountdown(dc as Graphics.Dc, now as Number, minute as Number) as Void {
        var days = _model.days;
        var mode = Settings.countdownMode();
        if (days == null || mode == Sky.COUNT_OFF) {
            return;
        }
        var cd = Sky.countdown(now, days, _model.noonBand, Settings.dayLevel(),
                               mode == Sky.COUNT_FOUR ? Settings.nightLevel() : -1);
        var d = Fmt.duration(cd[1]);
        var text;
        var color = CYAN;
        switch (cd[0]) {
            case Sky.CD_UNTIL_MORNING: text = d + " until morning"; break;
            case Sky.CD_UNTIL_DARK:    text = d + " until dark"; color = Settings.accentColor(); break;
            case Sky.CD_UNTIL_DAWN:    text = d + " until dawn"; break;
            case Sky.CD_TWILIGHT:      text = "Twilight for " + d; break;
            case Sky.CD_UNTIL_DUSK:    text = d + " until dusk"; color = Settings.accentColor(); break;
            case Sky.CD_UNTIL_SUNSET:  text = d + " until sunset"; color = Settings.accentColor(); break;
            case Sky.CD_DUSK:          text = "Dusk for " + d; break;
            case Sky.CD_NO_SUNSET:     text = "No sunset today"; color = Settings.accentColor(); break;
            case Sky.CD_NO_SUNRISE:    text = "No sunrise today"; break;
            default: return;
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(_cx, y(ROW_COUNT_Y), _smallFont, text,
                    Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Fields 1-3 on the upper row and 4-6 on the bottom row. Each row centres the fields it has
    // on their real widths, so it re-centres whenever a field is added, removed or changes
    // width. If the upper row is empty, the bottom row moves up into its place.
    private function drawFields(dc as Graphics.Dc, now as Number) as Void {
        var a = rowFields(0);
        var b = rowFields(3);
        if (a.size() == 0) {
            a = b;
            b = [] as Array<Number>;
        }
        drawFieldRow(dc, a, y(ROW_A_Y), now);
        drawFieldRow(dc, b, y(ROW_B_Y), now);
    }

    // The fields set for one row (slots from..from+2), leaving out the ones set to None.
    private function rowFields(from as Number) as Array<Number> {
        var ids = [] as Array<Number>;
        for (var i = from; i < from + 3; i++) {
            if (Settings.field(i) != Fields.NONE) {
                ids.add(Settings.field(i));
            }
        }
        return ids;
    }

    // Draws one row of fields centred on the screen, in the face's small Oswald font (the system
    // fonts' zero looks like a capital O). It uses wide gaps if the row fits inside the ring at
    // that height, then tight gaps; if it's still too wide, it leaves out its last field and tries
    // again, so nothing runs off the screen. The step goal multiple follows the step count as
    // part of the steps field, but only when the whole row still fits with it.
    private function drawFieldRow(dc as Graphics.Dc, ids as Array<Number>, y as Number, now as Number) as Void {
        var n = ids.size();
        if (n == 0) {
            return;
        }
        var reads = [] as Array<Array>;
        for (var i = 0; i < n; i++) {
            reads.add(Fields.read(ids[i], _model, now));
        }
        var widths = fieldWidths(dc, reads, _smallFont);
        var avail = rowWidth(y, dc.getFontHeight(_smallFont));
        var wide = px(FIELD_GAP);
        var tight = px(FIELD_GAP_MIN);
        var goalAt = _goalText.length() > 0 ? ids.indexOf(Fields.STEPS) : -1;
        var goalW = 0;
        if (goalAt >= 0) {
            goalW = px(GOAL_GAP) + dc.getTextWidthInPixels(_goalText, _smallFont);
            if (span(widths, tight, n) + goalW > avail) {
                goalAt = -1;
                goalW = 0;
            } else {
                widths[goalAt] += goalW;
            }
        }
        var gap = wide;
        while (n > 1 && span(widths, wide, n) > avail) {
            if (span(widths, tight, n) <= avail) {
                gap = tight;
                break;
            }
            n--;
        }
        var x = _cx - span(widths, gap, n) / 2;
        for (var k = 0; k < n; k++) {
            if (k == goalAt) {
                drawRead(dc, ids[k], reads[k], x + (widths[k] - goalW) / 2, y, _smallFont);
                dc.setColor(_goalColor, Graphics.COLOR_TRANSPARENT);
                dc.drawText(x + widths[k], y, _smallFont, _goalText,
                            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
            } else {
                drawRead(dc, ids[k], reads[k], x + widths[k] / 2, y, _smallFont);
            }
            x += widths[k] + gap;
        }
    }

    private function fieldWidths(dc as Graphics.Dc, reads as Array<Array>, font as Graphics.FontType) as Array<Number> {
        var w = [] as Array<Number>;
        for (var i = 0; i < reads.size(); i++) {
            w.add(Icons.SPACE + dc.getTextWidthInPixels(reads[i][1] as String, font));
        }
        return w;
    }

    // Width of the first n fields of a row, with a gap between each pair.
    private function span(widths as Array<Number>, gap as Number, n as Number) as Number {
        var t = gap * (n - 1);
        for (var i = 0; i < n; i++) {
            t += widths[i];
        }
        return t;
    }

    // Usable width of a text row at y, inside the ring and the rain marks. The digits' far edge
    // (about 0.3 of the font height from the row centre) must stay inside the circle.
    private function rowWidth(y as Number, fontH as Number) as Number {
        var r = _outer - ringWidth() - 4;
        var dy = (y - _cy).abs() + fontH * 3 / 10;
        return dy < r ? (2.0 * Math.sqrt((r * r - dy * dy).toFloat())).toNumber() : 0;
    }

    // A field already read with Fields.read, as icon and text centred on x.
    private function drawRead(dc as Graphics.Dc, id as Number, f as Array, x as Number, y as Number,
                              font as Graphics.FontType) as Void {
        iconText(dc, f[0] as Number, f[1] as String, x, y, font,
                 (f[3] as Boolean) && id != Fields.NOTIFICATIONS ? CYAN : WHITE, f[2] as Float, f[3] as Boolean);
    }

    // Icon then text, centred on x as a pair.
    private function iconText(dc as Graphics.Dc, icon as Number, text as String, x as Number, y as Number,
                              font as Graphics.FontType, color as Number, level as Float, dim as Boolean) as Void {
        var tw = dc.getTextWidthInPixels(text, font);
        var left = x - (Icons.SPACE + tw) / 2;
        Icons.draw(dc, icon, left + 5, y, level, dim);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + Icons.SPACE, y, font, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
