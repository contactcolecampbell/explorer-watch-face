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

    // Smart countdown kinds.
    enum {
        CD_NONE,
        CD_SUNRISE_IN,   // before sunrise (tonight or this morning)
        CD_DAYLIGHT,     // daylight left until sunset (or civil dusk)
        CD_DARK_IN,      // after sunset, until nautical dusk
        CD_NO_SUNSET,    // polar day
        CD_NO_SUNRISE    // polar night
    }

    // Returns [kind, seconds]. events: SolarCalc.getTimes() for today; nextSunrise: tomorrow's
    // sunrise or null; noonBand: band at solar noon; toCivil: count daylight to civil dusk.
    function countdown(now as Number, events as Array<Number or Null>, nextSunrise as Number?,
                       noonBand as Number, toCivil as Boolean) as Array<Number> {
        var rise = events[SolarCalc.SUNRISE];
        var set = events[SolarCalc.SUNSET];
        if (rise == null && set == null) {
            return [noonBand >= GOLDEN ? CD_NO_SUNSET : CD_NO_SUNRISE, 0];
        }
        if (rise != null && now < rise) {
            return [CD_SUNRISE_IN, rise - now];
        }
        var end = set;
        if (toCivil && events[SolarCalc.CIVIL_DUSK] != null) {
            end = events[SolarCalc.CIVIL_DUSK];
        }
        if (end != null && now < end) {
            return [CD_DAYLIGHT, end - now];
        }
        var dark = events[SolarCalc.NAUT_DUSK];
        if (dark != null && now < dark) {
            return [CD_DARK_IN, dark - now];
        }
        if (nextSunrise != null && now < nextSunrise) {
            return [CD_SUNRISE_IN, nextSunrise - now];
        }
        return [CD_NONE, 0];
    }

    // Countdown messages the user can turn off, as bits of a mask.
    enum { MSG_SUNRISE = 1, MSG_DAYLIGHT = 2, MSG_DARK = 4 }
    const SHOW_ALL_MESSAGES = 7;

    // Whether a countdown kind is shown. "No sunrise today" goes with the sunrise message and
    // "No sunset today" with the daylight one. A hidden message leaves the row empty for its part
    // of the day rather than showing a different countdown.
    function messageShown(kind as Number, shown as Number) as Boolean {
        switch (kind) {
            case CD_SUNRISE_IN:
            case CD_NO_SUNRISE:
                return (shown & MSG_SUNRISE) != 0;
            case CD_DAYLIGHT:
            case CD_NO_SUNSET:
                return (shown & MSG_DAYLIGHT) != 0;
            case CD_DARK_IN:
                return (shown & MSG_DARK) != 0;
        }
        return false;
    }
}
