import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Draws the 24-hour sky ring, its optional hour ticks and the sun or moon marker.
// The FR55 has 8 colours, so mid tones are faked with concentric 1-px stripes.
module SkyRing {
    // Exact palette colours. (Graphics.COLOR_BLUE is 0x00AAFF, which the FR55 shows as cyan.)
    const BLACK = 0x000000;
    const BLUE = 0x0000FF;
    const CYAN = 0x00FFFF;
    const RED = 0xFF0000;
    const MAGENTA = 0xFF00FF;
    const YELLOW = 0xFFFF00;
    const WHITE = 0xFFFFFF;

    const TICKS_NONE = 0;
    const TICKS_CARDINAL = 1;
    const TICKS_ALL = 2;

    // cx, cy: screen centre. outer: outermost ring radius. width: ring width in px.
    // shown: ring phases to colour (Sky.shownBand). dim: draw every other stripe only (night),
    // so the time stands out.
    function drawRing(dc as Graphics.Dc, cx as Number, cy as Number, outer as Number, width as Number,
                      starts as Array<Number>, bands as Array<Number>, shown as Number, dim as Boolean) as Void {
        dc.setPenWidth(1);
        var n = starts.size();
        for (var k = 0; k < n; k++) {
            var from = starts[k];
            var to = starts[(k + 1) % n];
            if (n > 1 && from == to) {
                continue;
            }
            var cols = Device.stripes(Sky.shownBand(bands[k], shown));
            for (var i = 0; i < width; i++) {
                if (dim && i % 2 == 1) {
                    continue;
                }
                var col = cols[i % cols.size()];
                if (col == BLACK) {
                    continue;
                }
                dc.setColor(col, Graphics.COLOR_TRANSPARENT);
                if (n == 1) {
                    dc.drawCircle(cx, cy, outer - i);
                } else {
                    dc.drawArc(cx, cy, outer - i, Graphics.ARC_CLOCKWISE, Sky.deg(from), Sky.deg(to));
                }
            }
        }
    }

    // 64-colour screens: one wide arc per 10-minute piece, coloured by sun altitude.
    function drawSmooth(dc as Graphics.Dc, cx as Number, cy as Number, outer as Number, width as Number,
                        samples as Array<Float>, shown as Number) as Void {
        var r = outer - width / 2;
        dc.setPenWidth(width);
        var k = 0;
        while (k < 144) {
            var col = Device.skyColor(Sky.shownAltitude(samples[k], shown), k);
            var j = k + 1;
            while (j < 144 && Device.skyColor(Sky.shownAltitude(samples[j], shown), j) == col) {
                j++;
            }
            dc.setColor(col, Graphics.COLOR_TRANSPARENT);
            if (k == 0 && j == 144) {
                dc.drawCircle(cx, cy, r);
            } else {
                dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, Sky.deg(k * 10), Sky.deg(j * 10));
            }
            k = j;
        }
        dc.setPenWidth(1);
    }

    // Short white notches on the inside edge of the ring.
    function drawTicks(dc as Graphics.Dc, cx as Number, cy as Number, inner as Number, mode as Number) as Void {
        if (mode == TICKS_NONE) {
            return;
        }
        dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        var step = mode == TICKS_ALL ? 60 : 360;
        for (var m = 0; m < 1440; m += step) {
            var a = Math.toRadians(Sky.deg(m));
            var len = (m % 360 == 0) ? 4 : 2;
            var c = Math.cos(a);
            var s = Math.sin(a);
            dc.drawLine(cx + (inner * c).toNumber(), cy - (inner * s).toNumber(),
                        cx + ((inner - len) * c).toNumber(), cy - ((inner - len) * s).toNumber());
        }
    }

    // Rain forecast: a 2 px dash just inside the ring for each coming hour with a high chance
    // of rain (cyan) or snow (white). Small gaps keep the hours apart, so the number of hours can
    // be counted. hours: start times; snow: matching flags. r: outer radius of the dashes.
    function drawRain(dc as Graphics.Dc, cx as Number, cy as Number, r as Number,
                      hours as Array<Number>, snow as Array<Boolean>, now as Number) as Void {
        dc.setPenWidth(1);
        for (var i = 0; i < hours.size(); i++) {
            dc.setColor(snow[i] ? WHITE : CYAN, Graphics.COLOR_TRANSPARENT);
            var from = hours[i] + 300;
            var to = hours[i] + 3300;
            if (from < now) {
                from = now;
            }
            if (to - from < 600) {
                continue;   // under 10 minutes left of this hour: too short to see
            }
            var a = Sky.deg(localMinute(from));
            var b = Sky.deg(localMinute(to));
            dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, a, b);
            dc.drawArc(cx, cy, r - 1, Graphics.ARC_CLOCKWISE, a, b);
        }
    }

    function localMinute(t as Number) as Number {
        var i = Gregorian.info(new Time.Moment(t), Time.FORMAT_SHORT);
        return (i.hour as Number) * 60 + (i.min as Number);
    }

    // Marker centre on the ring for a local minute of the day.
    function markerPos(cx as Number, cy as Number, radius as Float, minute as Number) as Array<Number> {
        var a = Math.toRadians(Sky.deg(minute));
        return [cx + Math.round(radius * Math.cos(a)).toNumber(), cy - Math.round(radius * Math.sin(a)).toNumber()];
    }

    // Yellow sun with a black outline, so it shows against yellow and cyan bands.
    function drawSun(dc as Graphics.Dc, x as Number, y as Number, r as Number) as Void {
        dc.setColor(BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, Device.COLORS64 ? r + 2 : r + 1);
        if (Device.COLORS64) {
            dc.setColor(0xFFAA00, Graphics.COLOR_TRANSPARENT);   // warm glow
            dc.fillCircle(x, y, r + 1);
        }
        dc.setColor(YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r);
    }

    // Moon showing its phase (0 new, 0.5 full). The lit side is on the right while waxing in
    // the northern hemisphere and mirrored in the southern one.
    function drawMoon(dc as Graphics.Dc, x as Number, y as Number, r as Number, phase as Decimal, south as Boolean) as Void {
        dc.setColor(BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, r + 1);
        if (Device.COLORS64) {
            dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);   // shaded dark side
            dc.fillCircle(x, y, r);
        } else {
            dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawCircle(x, y, r);
        }
        dc.setColor(WHITE, Graphics.COLOR_TRANSPARENT);
        var lit = (1.0 - Math.cos(2.0 * Math.PI * phase)) / 2.0;   // illuminated fraction
        var litRight = (phase < 0.5) != south;
        for (var dy = -r; dy <= r; dy++) {
            var w = Math.sqrt((r * r - dy * dy).toFloat());
            var t = w * (1.0 - 2.0 * lit);   // terminator position from the centre
            var x0 = litRight ? t : -w;
            var x1 = litRight ? w : -t;
            if (x1 > x0) {
                dc.drawLine(x + Math.round(x0).toNumber(), y + dy, x + Math.round(x1).toNumber() + 1, y + dy);
            }
        }
    }
}
