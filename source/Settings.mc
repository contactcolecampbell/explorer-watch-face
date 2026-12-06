import Toybox.Application;
import Toybox.Lang;

// Typed, cached access to the user's settings (Connect IQ phone app / Garmin Express).
// Defaults here must match resources/settings/properties.xml.
module Settings {
    enum { FONT_BARLOW = 0, FONT_FIRA = 1, FONT_SYSTEM = 2, FONT_LEAGUE = 3, FONT_OSWALD = 4 }
    enum { STEPS_CLOCK = 0, STEPS_OFF = 2 }   // 1 was the old goal bar
    enum { TIME_24_ZERO = 0, TIME_24 = 1, TIME_12 = 2, TIME_WATCH = 3 }

    var _loaded as Boolean = false;
    var _ringWidth as Number = 6;
    var _showRing as Boolean = true;
    var _ringPhases as Number = Sky.SHOW_ALL_BANDS;
    var _countdownMode as Number = Sky.COUNT_TWO;
    var _dayLevel as Number = Sky.LEVEL_SUN;
    var _nightLevel as Number = Sky.LEVEL_NAUTICAL;
    var _hourTicks as Number = 0;
    var _moonMarker as Boolean = true;
    var _nightDim as Boolean = true;
    var _timeColor as Number = 0xFFFFFF;
    var _accentColor as Number = 0xFFFF00;
    var _timeFont as Number = FONT_OSWALD;
    var _timeFormat as Number = TIME_24_ZERO;
    var _sunTimesCivil as Boolean = true;
    var _showWeather as Boolean = true;
    var _fields as Array<Number> = [1, 8, 3, 2, 0, 0] as Array<Number>;
    var _stepStyle as Number = STEPS_CLOCK;
    var _rainMarks as Boolean = true;
    var _showSeconds as Boolean = true;
    var _manual as Array<Numeric>? = null;

    function reload() as Void {
        _loaded = true;
        _ringWidth = num("RingWidth", 6);
        if (_ringWidth < 2 || _ringWidth > 10) {
            _ringWidth = 6;
        }
        _showRing = bool("ShowRing", true);
        _ringPhases = flags([["RingAstro", 1 << Sky.ASTRO], ["RingNautical", 1 << Sky.NAUTICAL],
                             ["RingCivil", 1 << Sky.CIVIL], ["RingGolden", 1 << Sky.GOLDEN]] as Array<Array>);
        _countdownMode = inRange(num("CountdownMode", Sky.COUNT_TWO), Sky.COUNT_OFF, Sky.COUNT_FOUR, Sky.COUNT_TWO);
        _dayLevel = inRange(num("CountdownTarget", Sky.LEVEL_SUN), Sky.LEVEL_SUN, Sky.LEVEL_ASTRO, Sky.LEVEL_SUN);
        _nightLevel = inRange(num("NightBoundary", Sky.LEVEL_NAUTICAL), Sky.LEVEL_CIVIL, Sky.LEVEL_ASTRO,
                              Sky.LEVEL_NAUTICAL);
        _hourTicks = num("HourTicks", 0);
        _moonMarker = bool("MoonMarker", true);
        _nightDim = bool("NightDim", true);
        _timeColor = num("TimeColor", 0xFFFFFF);
        _accentColor = num("AccentColor", 0xFFFF00);
        _timeFont = num("TimeFont", FONT_OSWALD);
        _timeFormat = num("TimeFormat", TIME_24_ZERO);
        _sunTimesCivil = num("SunTimes", 1) == 1;
        _showWeather = bool("ShowWeather", true);
        _stepStyle = num("StepStyle", STEPS_CLOCK);
        _rainMarks = bool("RainMarks", true);
        _showSeconds = bool("ShowSeconds", true);
        _fields = [num("Field1", 1), num("Field2", 8), num("Field3", 3),
                   num("Field4", 2), num("Field5", 0), num("Field6", 0)] as Array<Number>;
        _manual = null;
        if (bool("UseManualLocation", false)) {
            _manual = [dbl("ManualLat", 0.0d), dbl("ManualLon", 0.0d)] as Array<Numeric>;
        }
    }

    // A checkbox list as a bit mask: pairs of [property, bit]; unset properties count as checked.
    function flags(pairs as Array<Array>) as Number {
        var m = 0;
        for (var i = 0; i < pairs.size(); i++) {
            if (bool(pairs[i][0] as String, true)) {
                m |= pairs[i][1] as Number;
            }
        }
        return m;
    }

    function inRange(v as Number, lo as Number, hi as Number, def as Number) as Number {
        return v >= lo && v <= hi ? v : def;
    }

    function ensure() as Void {
        if (!_loaded) {
            reload();
        }
    }

    function get(key as String) as PropertyValueType? {
        try {
            return Application.Properties.getValue(key);
        } catch (e) {
            return null;
        }
    }

    function num(key as String, def as Number) as Number {
        var v = get(key);
        if (v instanceof Number) {
            return v;
        }
        if (v instanceof Float || v instanceof Double || v instanceof Long) {
            return v.toNumber();
        }
        return def;
    }

    function dbl(key as String, def as Double) as Double {
        var v = get(key);
        if (v instanceof Number || v instanceof Float || v instanceof Double || v instanceof Long) {
            return v.toDouble();
        }
        return def;
    }

    function bool(key as String, def as Boolean) as Boolean {
        var v = get(key);
        return v instanceof Boolean ? v : def;
    }

    function ringWidth() as Number { ensure(); return _ringWidth; }
    function showRing() as Boolean { ensure(); return _showRing; }
    function ringPhases() as Number { ensure(); return _ringPhases; }
    function countdownMode() as Number { ensure(); return _countdownMode; }
    function dayLevel() as Number { ensure(); return _dayLevel; }
    function nightLevel() as Number { ensure(); return _nightLevel; }
    function hourTicks() as Number { ensure(); return _hourTicks; }
    function moonMarker() as Boolean { ensure(); return _moonMarker; }
    function nightDim() as Boolean { ensure(); return _nightDim; }
    function timeColor() as Number { ensure(); return _timeColor; }
    function accentColor() as Number { ensure(); return _accentColor; }
    function timeFont() as Number { ensure(); return _timeFont; }
    function timeFormat() as Number { ensure(); return _timeFormat; }
    function sunTimesCivil() as Boolean { ensure(); return _sunTimesCivil; }
    function showWeather() as Boolean { ensure(); return _showWeather; }
    function stepStyle() as Number { ensure(); return _stepStyle; }
    function rainMarks() as Boolean { ensure(); return _rainMarks; }
    function showSeconds() as Boolean { ensure(); return _showSeconds; }
    (:nodemo)
    function field(i as Number) as Number { ensure(); return _fields[i]; }
    (:nodemo)
    function manualLocation() as Array<Numeric>? { ensure(); return _manual; }
    (:demo)
    function field(i as Number) as Number { return Demo.field(i); }
    (:demo)
    function manualLocation() as Array<Numeric>? { return Demo.location(); }
}
