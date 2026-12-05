import Toybox.ActivityMonitor;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;
import Toybox.Weather;

// Demo build only (./build.sh demo), never shipped: a scripted day for the store video. Every
// FRAME_MS a timer moves to the next frame and redraws; other redraws repeat the same frame. The face takes its clock,
// steps, fields, rain marks, weather and location from here (the (:demo) functions).
module Demo {
    const FRAME_MS = 1000;
    // Scene lengths in frames (the video plays them at 15 frames a second).
    const DAY = 83;      // 04:30 to 23:30: sun, twilights, countdown, digits filling with steps
    const RAIN = 45;     // 13:00 on: rain, then snow, appear hour by hour on the ring
    const FIELDS = 38;   // fields switched on one by one, each row re-centring

    var _frame as Number = 0;
    var _timer as Timer.Timer? = null;
    var _ticker as DemoTicker? = null;

    function start() as Void {
        if (_timer == null) {
            _ticker = new DemoTicker();
            _timer = new Timer.Timer();
            _timer.start(_ticker.method(:tick), FRAME_MS, true);
        }
    }

    function frame() as Number {
        return _frame;
    }

    function advance() as Void {
        if (_frame < DAY + RAIN + FIELDS) {
            _frame++;
        }
    }

    // Minute of the day shown in this frame.
    function minute() as Number {
        var f = _frame;
        if (f < DAY) {
            return 270 + f * 1140 / (DAY - 1);
        }
        f -= DAY;
        return 13 * 60 + (f < RAIN + FIELDS ? f : RAIN + FIELDS - 1);
    }

    function epoch() as Number {
        return Time.today().value() + minute() * 60;
    }

    // Steps climb from 07:00 to 21:00, to 1.35 step goals.
    function steps(am as ActivityMonitor.Info) as Number {
        var goal = am.stepGoal != null && am.stepGoal > 0 ? am.stepGoal as Number : 10000;
        var t = (minute() - 420) / 840.0;
        t = t < 0 ? 0.0 : t > 1 ? 1.0 : t;
        return (goal * 1.35 * t).toNumber();
    }

    // Heart rate, Body Battery and battery days above; steps below. In the fields scene they
    // switch on one by one: the upper row, then resting heart rate, moon and feels like below.
    function field(i as Number) as Number {
        var f = _frame - DAY - RAIN;
        if (f < 0) {
            return [1, 8, 3, 2, 0, 0][i] as Number;
        }
        var all = [1, 8, 3, 22, 27, 23] as Array<Number>;
        return i <= f * 6 / FIELDS ? all[i] : 0;
    }

    // Rain from 14:00 to 18:00, then snow from 19:00 to 23:00, appearing hour by hour.
    function rain() as Array<Number> {
        var hours = [] as Array<Number>;
        var shown = _frame < DAY ? 0 : (_frame - DAY) / 4 + 1;
        var base = Time.today().value();
        var list = [14, 15, 16, 17, 19, 20, 21, 22] as Array<Number>;
        for (var i = 0; i < list.size() && i < shown; i++) {
            hours.add(base + list[i] * 3600);
        }
        return hours;
    }

    function snow() as Array<Boolean> {
        var s = [] as Array<Boolean>;
        var n = rain().size();
        for (var i = 0; i < n; i++) {
            s.add(i >= 4);
        }
        return s;
    }

    // A cold, snowy afternoon (Celsius; the watch converts).
    function weather(w as Weather.CurrentConditions?) as Weather.CurrentConditions? {
        if (w != null) {
            w.temperature = 1;
            w.feelsLikeTemperature = -3.0;
            w.highTemperature = 4;
            w.lowTemperature = -4;
            w.condition = Weather.CONDITION_CLOUDY;
        }
        return w;
    }

    // 40° N, on the meridian of the watch's time zone, so sun times look like a usual winter day.
    function location() as Array<Numeric> {
        return [40.0, System.getClockTime().timeZoneOffset / 240.0] as Array<Numeric>;
    }
}

class DemoTicker {
    function initialize() {
    }

    function tick() as Void {
        Demo.advance();
        WatchUi.requestUpdate();
    }
}
