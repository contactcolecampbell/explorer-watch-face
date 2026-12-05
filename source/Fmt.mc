import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Text formatting that follows the watch's 12/24 h and unit settings.
module Fmt {
    function clock(h as Number, m as Number) as String {
        if (!System.getDeviceSettings().is24Hour) {
            h = h % 12;
            if (h == 0) {
                h = 12;
            }
            return h.format("%d") + ":" + m.format("%02d");
        }
        return h.format("%02d") + ":" + m.format("%02d");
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
        var v = c.toFloat();
        if (System.getDeviceSettings().temperatureUnits == System.UNIT_STATUTE) {
            v = v * 9.0 / 5.0 + 32.0;
        }
        return Math.round(v).toNumber().format("%d") + "°";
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
