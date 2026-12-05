import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Lang;
import Toybox.SensorHistory;
import Toybox.System;
import Toybox.Time;
import Toybox.UserProfile;
import Toybox.Weather;

// Configurable data fields. Each read returns [iconId, text, level, dim]; text is "--" when
// the data is missing. Slow sources (SensorHistory, weather) are cached for 5 minutes.
module Fields {
    // Field ids, stored in settings. Keep values stable once published.
    enum {
        NONE = 0,
        HEART_RATE = 1,
        STEPS = 2,
        BATTERY_DAYS = 3,
        NOTIFICATIONS = 4,
        CALORIES = 5,
        DISTANCE = 6,
        ACTIVE_MINUTES = 7,
        BODY_BATTERY = 8,
        STRESS = 9,
        BATTERY_PERCENT = 10,
        RECOVERY = 11,
        TEMPERATURE = 12,
        RAIN_CHANCE = 13,
        DAY_LENGTH_CHANGE = 14,
        SUNRISE = 15,
        SUNSET = 16,
        FLOORS = 17,        // watches with a barometer or Pulse Ox sensor
        ALTITUDE = 18,
        PULSE_OX = 19,
        PRESSURE = 20,
        STEP_GOAL = 21,     // % of today's step goal
        RESTING_HR = 22,
        FEELS_LIKE = 23,
        HIGH_LOW = 24,      // today's forecast high and low
        HUMIDITY = 25,
        WIND = 26,
        MOON = 27           // moon illumination
    }

    const SLOW_S = 300;
    var _slowAt as Number = -SLOW_S;
    var _bodyBattery as Number? = null;
    var _stress as Number? = null;
    var _weather as Weather.CurrentConditions? = null;
    var _rain as Array<Number> = [] as Array<Number>;   // start times of coming rainy hours
    var _snow as Array<Boolean> = [] as Array<Boolean>; // per rainy hour: snow rather than rain
    const RAIN_MIN_CHANCE = 50;   // % chance of rain for a mark on the ring
    var _batteryDays as Float? = null;
    var _altitude as Float? = null;     // metres
    var _pulseOx as Number? = null;     // %
    var _pressure as Float? = null;     // pascals

    // Battery days estimate. The FR55 has no System.Stats.batteryInDays, so the face learns the
    // drain rate itself: [anchorEpoch, anchorPercent, ratePerDay or -1] in Storage. The anchor
    // resets while charging; a rate needs at least 12 h and a 2 % drop; the window slides after
    // 3 days so the estimate follows recent use.
    const BATTERY_KEY = "batt";

    function batteryEstimate(state as Array<Numeric>?, now as Number, pct as Float, charging as Boolean) as Array<Numeric> {
        if (state == null || state.size() < 3) {
            return [now, pct, -1.0] as Array<Numeric>;
        }
        var t0 = state[0].toNumber();
        var p0 = state[1].toFloat();
        var rate = state[2].toFloat();
        if (charging || pct > p0 + 0.5) {
            return [now, pct, rate] as Array<Numeric>;
        }
        var dt = now - t0;
        var drop = p0 - pct;
        if (dt >= 43200 && drop >= 2.0) {
            rate = drop / (dt / 86400.0);
            if (dt > 259200) {
                return [now, pct, rate] as Array<Numeric>;
            }
        }
        return [t0, p0, rate] as Array<Numeric>;
    }

    function updateBattery(now as Number) as Void {
        var stats = System.getSystemStats();
        var charging = (stats has :charging) && stats.charging == true;
        var state = batteryEstimate(Application.Storage.getValue(BATTERY_KEY) as Array<Numeric>?, now, stats.battery, charging);
        Application.Storage.setValue(BATTERY_KEY, state);
        var rate = state[2].toFloat();
        // Until a rate is learned, assume the FR55's rated 2 weeks in smartwatch mode.
        _batteryDays = stats.battery / (rate > 0.0 ? rate : 100.0 / 14.0);
    }

    // Re-reads the slow sources at most every 5 minutes. force: after settings change.
    function refreshSlow(now as Number, force as Boolean) as Void {
        if (!force && now - _slowAt < SLOW_S) {
            return;
        }
        _slowAt = now;
        _bodyBattery = null;
        _stress = null;
        if (Toybox has :SensorHistory) {
            if (SensorHistory has :getBodyBatteryHistory) {
                _bodyBattery = sample(SensorHistory.getBodyBatteryHistory(recent()));
            }
            if (SensorHistory has :getStressHistory) {
                _stress = sample(SensorHistory.getStressHistory(recent()));
            }
            _altitude = null;
            _pulseOx = null;
            _pressure = null;
            if (SensorHistory has :getElevationHistory) {
                _altitude = sampleF(SensorHistory.getElevationHistory(recent()));
            }
            if (SensorHistory has :getOxygenSaturationHistory) {
                _pulseOx = sample(SensorHistory.getOxygenSaturationHistory(recent()));
            }
            if (SensorHistory has :getPressureHistory) {
                _pressure = sampleF(SensorHistory.getPressureHistory(recent()));
            }
        }
        _weather = currentWeather();
        refreshRain(now);
        updateBattery(now);
    }

    // The last 2 hours of a sensor history, newest first.
    function recent() as { :period as Time.Duration, :order as SensorHistory.Order } {
        return {:period => new Time.Duration(7200), :order => SensorHistory.ORDER_NEWEST_FIRST};
    }

    // The newest sample that has a value. On the watch the newest sample is often empty: body
    // battery and stress are only filled in every few minutes, and not while moving.
    function newest(it as SensorHistory.SensorHistoryIterator?) as Numeric? {
        if (it == null) {
            return null;
        }
        var s = it.next();
        while (s != null) {
            if (s.data != null) {
                return s.data as Numeric;
            }
            s = it.next();
        }
        return null;
    }

    function sample(it as SensorHistory.SensorHistoryIterator?) as Number? {
        var v = newest(it);
        return v != null ? v.toNumber() : null;
    }

    function sampleF(it as SensorHistory.SensorHistoryIterator?) as Float? {
        var v = newest(it);
        return v != null ? v.toFloat() : null;
    }

    // Hourly forecast -> rainy hours for the ring. Only kept as a few numbers, not the forecast.
    function refreshRain(now as Number) as Void {
        _rain = [] as Array<Number>;
        _snow = [] as Array<Boolean>;
        if (!Settings.rainMarks() || !(Toybox has :Weather) || !(Weather has :getHourlyForecast)) {
            return;
        }
        var fc = Weather.getHourlyForecast();
        if (fc == null) {
            return;
        }
        var times = [] as Array<Number>;
        var chances = [] as Array<Number or Null>;
        var snow = [] as Array<Boolean>;
        for (var i = 0; i < fc.size(); i++) {
            var t = fc[i].forecastTime;
            if (t != null) {
                times.add(t.value());
                chances.add(fc[i].precipitationChance);
                var temp = fc[i].temperature;   // always Celsius
                snow.add(isSnow(fc[i].condition) || (temp != null && temp <= 0));
            }
        }
        var keep = Sky.rainHours(times, chances, now, RAIN_MIN_CHANCE);
        for (var k = 0; k < keep.size(); k++) {
            _rain.add(times[keep[k]]);
            _snow.add(snow[keep[k]]);
        }
    }

    (:nodemo)
    function currentWeather() as Weather.CurrentConditions? {
        return (Toybox has :Weather) ? Weather.getCurrentConditions() : null;
    }

    (:nodemo)
    function rainHours() as Array<Number> {
        return _rain;
    }

    (:nodemo)
    function snowHours() as Array<Boolean> {
        return _snow;
    }

    (:nodemo)
    function steps(am as ActivityMonitor.Info) as Number? {
        return am.steps;
    }

    // Demo build: scripted weather, rain marks and steps (see demo/Demo.mc).
    (:demo)
    function currentWeather() as Weather.CurrentConditions? {
        return Demo.weather(Weather.getCurrentConditions());
    }

    (:demo)
    function rainHours() as Array<Number> {
        return Demo.rain();
    }

    (:demo)
    function snowHours() as Array<Boolean> {
        return Demo.snow();
    }

    (:demo)
    function steps(am as ActivityMonitor.Info) as Number? {
        return Demo.steps(am);
    }

    function weather() as Weather.CurrentConditions? {
        return _weather;
    }

    // Weather older than 2 hours is shown dimmed.
    (:demo)
    function weatherStale(now as Number) as Boolean {
        return false;
    }

    (:nodemo)
    function weatherStale(now as Number) as Boolean {
        if (_weather == null || _weather.observationTime == null) {
            return true;
        }
        return now - (_weather.observationTime as Time.Moment).value() > 7200;
    }

    function heartRate() as Number? {
        var info = Activity.getActivityInfo();
        if (info != null && info.currentHeartRate != null) {
            return info.currentHeartRate;
        }
        var it = ActivityMonitor.getHeartRateHistory(1, true);
        var s = it.next();
        if (s != null && s.heartRate != null && s.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
            return s.heartRate;
        }
        return null;
    }

    function read(id as Number, model as SkyModel, now as Number) as Array {
        var am = ActivityMonitor.getInfo();
        var ds = System.getDeviceSettings();
        var stats = System.getSystemStats();
        switch (id) {
            case HEART_RATE: {
                var hr = heartRate();
                return [Icons.HEART, hr != null ? hr.format("%d") : "--", 0.0, false];
            }
            case STEPS: {
                var st = steps(am);
                return [Icons.STEPS, st != null ? Fmt.kilo(st) : "--", 0.0, false];
            }
            case BATTERY_DAYS: {
                var level = stats.battery / 100.0;
                var d = (stats has :batteryInDays && stats.batteryInDays != null) ? stats.batteryInDays : _batteryDays;
                if (d != null) {
                    return [Icons.BATTERY, d < 1.0 ? "<1d" : d.toNumber().format("%d") + "d", level, false];
                }
                return [Icons.BATTERY, stats.battery.toNumber().format("%d") + "%", level, false];
            }
            case BATTERY_PERCENT:
                return [Icons.BATTERY, stats.battery.toNumber().format("%d") + "%", stats.battery / 100.0, false];
            case NOTIFICATIONS:
                return [Icons.BELL, ds.notificationCount.format("%d"), 0.0, !ds.phoneConnected];
            case CALORIES:
                return [Icons.FLAME, am.calories != null ? Fmt.kilo(am.calories as Number) : "--", 0.0, false];
            case DISTANCE:
                return [Icons.ROUTE, am.distance != null ? Fmt.distance(am.distance as Number) : "--", 0.0, false];
            case ACTIVE_MINUTES: {
                var amw = am.activeMinutesWeek;
                return [Icons.ACTIVE, amw != null ? amw.total.format("%d") : "--", 0.0, false];
            }
            case BODY_BATTERY:
                return [Icons.BOLT, _bodyBattery != null ? _bodyBattery.format("%d") : "--", 0.0, false];
            case STRESS:
                return [Icons.WAVE, _stress != null ? _stress.format("%d") : "--", 0.0, false];
            case RECOVERY: {
                var rec = (am has :timeToRecovery) ? am.timeToRecovery : null;
                return [Icons.CLOCK, rec != null ? rec.format("%d") + "h" : "--", 0.0, false];
            }
            case TEMPERATURE: {
                var w = _weather;
                var t = (w != null && w.temperature != null) ? Fmt.temp(w.temperature as Numeric) : "--";
                return [weatherIcon(w), t, 0.0, weatherStale(now)];
            }
            case RAIN_CHANCE: {
                var w = _weather;
                var p = (w != null && w.precipitationChance != null) ? (w.precipitationChance as Number).format("%d") + "%" : "--";
                return [Icons.DROP, p, 0.0, weatherStale(now)];
            }
            case DAY_LENGTH_CHANGE: {
                var dl = model.dayLengthDelta;
                return [Icons.DELTA, dl != null ? Fmt.signedDuration(dl) : "--", 0.0, false];
            }
            case FLOORS: {
                var fl = (am has :floorsClimbed) ? am.floorsClimbed : null;
                return [Icons.STAIRS, fl != null ? fl.format("%d") : "--", 0.0, false];
            }
            case ALTITUDE: {
                var alt = _altitude;
                if (alt == null) {
                    return [Icons.MOUNTAIN, "--", 0.0, false];
                }
                var statute = ds.elevationUnits == System.UNIT_STATUTE;
                var v = statute ? alt * 3.28084 : alt;
                return [Icons.MOUNTAIN, v.toNumber().format("%d") + (statute ? "ft" : "m"), 0.0, false];
            }
            case PULSE_OX:
                return [Icons.O2, _pulseOx != null ? _pulseOx.format("%d") + "%" : "--", 0.0, false];
            case PRESSURE:
                return [Icons.GAUGE, _pressure != null ? (_pressure / 100.0).toNumber().format("%d") : "--", 0.0, false];
            case STEP_GOAL: {
                var goal = am.stepGoal;
                var st = steps(am);
                var ok = st != null && goal != null && goal > 0;
                return [Icons.STEPS, ok ? (100 * (st as Number) / (goal as Number)).format("%d") + "%" : "--", 0.0, false];
            }
            case RESTING_HR: {
                var p = UserProfile.getProfile();
                var rhr = p.restingHeartRate;
                if (rhr == null && p has :averageRestingHeartRate) {
                    rhr = p.averageRestingHeartRate;
                }
                return [Icons.HEART_REST, rhr != null ? rhr.format("%d") : "--", 0.0, false];
            }
            case FEELS_LIKE: {
                var w = _weather;
                var f = (w != null && w.feelsLikeTemperature != null) ? Fmt.temp(w.feelsLikeTemperature as Numeric) : "--";
                return [Icons.THERMO, f, 0.0, weatherStale(now)];
            }
            case HIGH_LOW: {
                var w = _weather;
                var ok = w != null && w.highTemperature != null && w.lowTemperature != null;
                return [Icons.THERMO, ok ? Fmt.tempNum(w.highTemperature as Numeric) + "/" + Fmt.temp(w.lowTemperature as Numeric) : "--",
                        0.0, weatherStale(now)];
            }
            case HUMIDITY: {
                var w = _weather;
                var h = (w != null && w.relativeHumidity != null) ? (w.relativeHumidity as Number).format("%d") + "%" : "--";
                return [Icons.HUMID, h, 0.0, weatherStale(now)];
            }
            case WIND: {
                var w = _weather;
                var ws = (w != null && w has :windSpeed && w.windSpeed != null) ? Fmt.speed(w.windSpeed as Numeric) : "--";
                return [Icons.WIND, ws, 0.0, weatherStale(now)];
            }
            case MOON:
                return [Icons.MOON, Fmt.moonLit(SolarCalc.moonPhase(now)).format("%d") + "%", 0.0, false];
            case SUNRISE:
                return [Icons.SUN_UP, Fmt.hm(model.event(SolarCalc.SUNRISE)), 0.0, false];
            case SUNSET:
                return [Icons.SUN_DOWN, Fmt.hm(model.event(SolarCalc.SUNSET)), 0.0, false];
            default:
                return [Icons.NONE, "", 0.0, false];
        }
    }

    // Weather.CONDITION_* codes with snow or ice: snow, wintry mix, (light/heavy) snow,
    // rain and snow, ice, chance of snow, flurries, freezing rain, sleet, ice and snow.
    function isSnow(c as Number?) as Boolean {
        return c != null && [4, 7, 16, 17, 18, 19, 21, 34, 43, 44, 46, 47, 48, 49, 50, 51].indexOf(c) >= 0;
    }

    // Groups the ~50 Garmin weather conditions into four icons.
    function weatherIcon(w as Weather.CurrentConditions?) as Number {
        if (w == null || w.condition == null) {
            return Icons.W_CLOUD;
        }
        var c = w.condition as Number;
        if ([0, 22, 23, 40].indexOf(c) >= 0) {
            return Icons.W_SUN;
        }
        if (isSnow(c)) {
            return Icons.W_SNOW;
        }
        if ([3, 6, 10, 11, 12, 13, 14, 15, 24, 25, 26, 27, 28, 31, 32, 36, 41, 42, 45].indexOf(c) >= 0) {
            return Icons.W_RAIN;
        }
        return Icons.W_CLOUD;
    }
}
