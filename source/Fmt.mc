import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Text formatting: the time format setting, and the watch's unit settings.
module Fmt {
    // A time of day in the chosen format: 24-hour with a leading zero (the default), 24-hour,
    // 12-hour, or whatever the watch is set to.
    function clock(h as Number, m as Number) as String {
        var f = Settings.timeFormat();
        if (f == Settings.TIME_WATCH) {
            f = System.getDeviceSettings().is24Hour ? Settings.TIME_24_ZERO : Settings.TIME_12;
        }
        if (f == Settings.TIME_12) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
        }
        return h.format(f == Settings.TIME_24_ZERO ? "%02d" : "%d") + ":" + m.format("%02d");
    }

    // Local clock time of a UTC epoch, or "--:--".
    function hm(epoch as Number?) as String {
        if (epoch == null) {
            return "--:--";
        }
        var i = Gregorian.info(new Time.Moment(epoch), Time.FORMAT_SHORT);
        return clock(i.hour as Number, i.min as Number);
    }

    // "3h05m" or "34m" (rounded up to the minute).
    function duration(sec as Number) as String {
        var m = (sec + 59) / 60;
        if (m >= 60) {
            return (m / 60).format("%d") + "h" + (m % 60).format("%02d") + "m";
        }
        return m.format("%d") + "m";
    }

    // Battery time left: whole days ("5d"), or whole hours under 2 days ("47h", "<1h").
    function batteryLeft(days as Numeric) as String {
        if (days >= 2) {
            return days.toNumber().format("%d") + "d";
        }
        var h = (days.toFloat() * 24.0).toNumber();
        return h < 1 ? "<1h" : h.format("%d") + "h";
    }

    // Step goals met as a multiple with one decimal, cut down rather than rounded so "1.0x"
    // only shows once the goal is met: 0.1x, 0.9x, 1.0x, 2.5x. Empty below 0.1.
    function goalMultiple(ratio as Float) as String {
        var tenths = (ratio * 10.0).toNumber();
        if (tenths < 1) {
            return "";
        }
        return (tenths / 10).format("%d") + "." + (tenths % 10).format("%d") + "x";
    }

    // "+1m42s", "-58s"
    function signedDuration(sec as Number) as String {
        var sign = sec < 0 ? "-" : "+";
        var a = sec.abs();
        if (a >= 60) {
            return sign + (a / 60).format("%d") + "m" + (a % 60).format("%02d") + "s";
        }
        return sign + a.format("%d") + "s";
    }

    // Celsius in, shown in the watch's units, e.g. "21°".
    function temp(c as Numeric) as String {
        return tempNum(c) + "°";
    }

    // The same without the degree sign, e.g. "21".
    function tempNum(c as Numeric) as String {
        var v = c.toFloat();
        if (System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE) {
            v = v * 9.0 / 5.0 + 32.0;
        }
        return Math.round(v).toNumber().format("%d");
    }

    // Metres per second in, "12km/h" or "8mph" by the watch's distance units.
    function speed(ms as Numeric) as String {
        if (System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE) {
            return Math.round(ms.toFloat() * 2.23694).toNumber().format("%d") + "mph";
        }
        return Math.round(ms.toFloat() * 3.6).toNumber().format("%d") + "km/h";
    }

    // Moon phase (0 new, 0.5 full) in, the lit share of the disc in percent.
    function moonLit(phase as Decimal) as Number {
        return Math.round(50.0 * (1.0 - Math.cos(2.0 * Math.PI * phase))).toNumber();
    }

    // "8412", "12.3k"
    function kilo(n as Number) as String {
        if (n >= 10000) {
            return (n / 1000.0).format("%.1f") + "k";
        }
        return n.format("%d");
    }

    // Centimetres in, "5.2" km or mi.
    function distance(cm as Number) as String {
        var km = cm / 100000.0;
        if (System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE) {
            km = km / 1.609344;
        }
        return km.format("%.1f");
    }
}
