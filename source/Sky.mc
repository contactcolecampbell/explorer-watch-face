import Toybox.Lang;

// Pure helpers for the 24-hour sky ring: light bands, segments and angles. No UI, no Toybox state.
module Sky {
    // Light bands, darkest first.
    enum {
        NIGHT,      // sun below -18
        ASTRO,      // -18 .. -12
        NAUTICAL,   // -12 .. -6
        CIVIL,      // -6 .. -0.833
        GOLDEN,     // -0.833 .. +6
        DAY         // above +6
    }

    // The band that starts at sun event i (SolarCalc.ASTRO_DAWN .. SolarCalc.ASTRO_DUSK).
    // Rising events step up one band; setting events step down.
    function bandAfterEvent(i as Number) as Number {
        return i < 5 ? i + 1 : 9 - i;
    }

    function bandForAltitude(alt as Numeric) as Number {
        if (alt >= 6.0) {
            return DAY;
        }
        if (alt >= -0.833) {
            return GOLDEN;
        }
        if (alt >= -6.0) {
            return CIVIL;
        }
        if (alt >= -12.0) {
            return NAUTICAL;
        }
        if (alt >= -18.0) {
            return ASTRO;
        }
        return NIGHT;
    }

    // Builds the ring segments for one day.
    // eventMin: 10 entries (SolarCalc order), each the local minute of the day (0..1439) or null.
    // fallbackBand: the band for the whole day when no event happens (polar day or night).
    // Returns [starts, bands]: segment k runs from starts[k] to starts[k + 1], and the last one
    // wraps past midnight to starts[0]. Starts are sorted ascending.
    function buildSegments(eventMin as Array<Number or Null>, fallbackBand as Number) as Array<Array<Number> > {
        var starts = [] as Array<Number>;
        var bands = [] as Array<Number>;
        for (var i = 0; i < 10; i++) {
            var m = eventMin[i];
            if (m == null) {
                continue;
            }
            // Insertion sort; there are at most 10 events.
            var at = starts.size();
            while (at > 0 && starts[at - 1] > m) {
                at--;
            }
            starts = insertAt(starts, at, m);
            bands = insertAt(bands, at, bandAfterEvent(i));
        }
        if (starts.size() == 0) {
            return [[0], [fallbackBand]];
        }
        return [starts, bands];
    }

    function insertAt(a as Array<Number>, at as Number, v as Number) as Array<Number> {
        var head = a.slice(0, at);
        head.add(v);
        return head.addAll(a.slice(at, null));
    }

    // The band at a local minute of the day, given buildSegments() output.
    function bandAt(starts as Array<Number>, bands as Array<Number>, minute as Number) as Number {
        var n = starts.size();
        var k = n - 1;   // before the first start, we are in the last (wrapping) segment
        for (var i = 0; i < n; i++) {
            if (starts[i] <= minute) {
                k = i;
            }
        }
        return bands[k];
    }

    // Ring phases the user can hide, as bits of a mask: 1 << band. Night and day always show.
    const SHOW_ALL_BANDS = (1 << ASTRO) | (1 << NAUTICAL) | (1 << CIVIL) | (1 << GOLDEN);

    // The band to colour the ring with when some phases are hidden. A hidden twilight merges into
    // the next darker shown band, so with all of them hidden the ring turns from night to day at
    // sunrise. Hidden golden hour merges into day.
    function shownBand(band as Number, shown as Number) as Number {
        if (band == GOLDEN) {
            return (shown & (1 << GOLDEN)) != 0 ? GOLDEN : DAY;
        }
        while (band > NIGHT && band < GOLDEN && (shown & (1 << band)) == 0) {
            band--;
        }
        return band;
    }

    // The same for the smooth 64-colour ring, which colours by sun altitude: a hidden phase takes
    // the colour of the top of the band it merges into. Hidden golden hour also drops the warm
    // tones of a low day sun, so everything below 10 degrees shows as day blue.
    function shownAltitude(alt as Float, shown as Number) as Float {
        var b = bandForAltitude(alt);
        if ((shown & (1 << GOLDEN)) == 0 && alt >= -0.833 && alt < 10.0) {
            return 10.0;
        }
        var s = shownBand(b, shown);
        if (s == b) {
            return alt;
        }
        // Top altitude of each band, NIGHT .. NAUTICAL (CIVIL never merges upwards).
        return [-18.0, -12.0, -6.0][s];
    }

    // Ring angle in drawArc degrees (0 = 3 o'clock, counter-clockwise positive) for a local
    // minute of the day. Midnight at the bottom, noon at the top, time runs clockwise.
    function deg(minute as Numeric) as Float {
        var d = 270.0 - minute.toFloat() / 4.0;
        while (d < 0.0) {
            d += 360.0;
        }
        while (d >= 360.0) {
            d -= 360.0;
        }
        return d;
    }

    // Rain forecast for the ring: the indices of the forecast hours (start times in UTC epoch
    // seconds) with at least minChance % chance of rain or snow that haven't ended yet. Hours
    // 23 h or more ahead are dropped, because they would wrap round onto the coming hours on a
    // 24-hour ring.
    function rainHours(times as Array<Number>, chances as Array<Number or Null>, now as Number,
                       minChance as Number) as Array<Number> {
        var out = [] as Array<Number>;
        for (var i = 0; i < times.size(); i++) {
            var t = times[i];
            var c = chances[i];
            if (c != null && c >= minChance && t + 3600 > now && t < now + 23 * 3600) {
                out.add(i);
            }
        }
        return out;
    }

    // Countdown modes (the CountdownMode setting).
    enum { COUNT_OFF = 0, COUNT_TWO = 1, COUNT_FOUR = 2 }

    // Where day or night starts and ends (the CountdownTarget and NightBoundary settings):
    // 0 sunrise and sunset, 1 civil, 2 nautical, 3 astronomical twilight. Level l rises at
    // SolarCalc index SUNRISE - l and sets at SUNSET + l.
    enum { LEVEL_SUN = 0, LEVEL_CIVIL = 1, LEVEL_NAUTICAL = 2, LEVEL_ASTRO = 3 }

    // Countdown kinds: what the line counts down to.
    enum {
        CD_NONE,
        CD_UNTIL_MORNING,   // two phases, night: to the start of the day
        CD_UNTIL_DARK,      // two phases, day: to the end of the day
        CD_UNTIL_DAWN,      // four phases, night: to the end of the night
        CD_TWILIGHT,        // four phases, morning twilight: to the start of the day
        CD_UNTIL_DUSK,      // four phases, day: to the end of the day
        CD_UNTIL_SUNSET,    // four phases, day ending at sunset
        CD_DUSK,            // four phases, evening twilight: to the start of the night
        CD_NO_SUNSET,       // polar day
        CD_NO_SUNRISE       // polar night
    }

    // The day level a day really has: the chosen one, or the next brighter one if the sun doesn't
    // get that low (no astronomical night in a northern summer). -1 if the sun doesn't even rise
    // and set (polar day or night).
    function dayLevel(ev as Array<Number or Null>, level as Number) as Number {
        for (var l = level; l >= LEVEL_SUN; l--) {
            if (ev[SolarCalc.SUNRISE - l] != null && ev[SolarCalc.SUNSET + l] != null) {
                return l;
            }
        }
        return -1;
    }

    // Returns [kind, seconds to the next change]. days: SolarCalc.getTimes() for yesterday, today
    // and tomorrow (yesterday's dusk can fall after midnight; any entry may be null). noonBand:
    // band at today's solar noon. day: where day starts and ends. night: where night starts and
    // ends for four phases, or -1 for two phases. Four phases needs a night darker than the day;
    // otherwise it counts like two. A night that never comes (the sun doesn't get that low) leaves
    // twilight running through to the next day.
    function countdown(now as Number, days as Array, noonBand as Number, day as Number,
                       night as Number) as Array<Number> {
        var today = days[1] as Array<Number or Null>?;
        if (today == null || dayLevel(today, day) < 0) {
            return [noonBand >= GOLDEN ? CD_NO_SUNSET : CD_NO_SUNRISE, 0];
        }
        var four = night > day;
        for (var d = 0; d < days.size(); d++) {
            var ev = days[d] as Array<Number or Null>?;
            if (ev == null) {
                continue;
            }
            var l = dayLevel(ev, day);
            if (l < 0) {
                continue;
            }
            var rise = ev[SolarCalc.SUNRISE - l] as Number;
            var set = ev[SolarCalc.SUNSET + l] as Number;
            var t = four ? ev[SolarCalc.SUNRISE - night] : null;
            if (t != null && now < t) {
                return [CD_UNTIL_DAWN, t - now];
            }
            if (now < rise) {
                return [four ? CD_TWILIGHT : CD_UNTIL_MORNING, rise - now];
            }
            if (now < set) {
                return [four ? (l == LEVEL_SUN ? CD_UNTIL_SUNSET : CD_UNTIL_DUSK) : CD_UNTIL_DARK, set - now];
            }
            t = four ? ev[SolarCalc.SUNSET + night] : null;
            if (t != null && now < t) {
                return [CD_DUSK, t - now];
            }
        }
        return [CD_NONE, 0];
    }
}
