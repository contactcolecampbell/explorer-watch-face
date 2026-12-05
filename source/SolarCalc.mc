import Toybox.Lang;
import Toybox.Math;

// Sun position, sun event times and moon phase. Pure maths, no UI.
// Sun equations ported from suncalc.js (c) 2014 Vladimir Agafonkin, BSD-2-Clause:
// https://github.com/mourner/suncalc
// All times are UTC epoch seconds. Latitude and longitude are in degrees (east positive).
module SolarCalc {
    // Indices into the array returned by getTimes(). Rising events mirror setting events:
    // index i (0..4) pairs with index 9 - i at the same sun altitude.
    enum {
        ASTRO_DAWN,     // -18 deg rising
        NAUT_DAWN,      // -12
        CIVIL_DAWN,     // -6
        SUNRISE,        // -0.833 (top of the disc, with refraction)
        GOLDEN_END,     // +6
        GOLDEN_START,   // +6 setting
        SUNSET,         // -0.833
        CIVIL_DUSK,     // -6
        NAUT_DUSK,      // -12
        ASTRO_DUSK,     // -18
        SOLAR_NOON,
        EVENT_COUNT
    }

    const RAD = 0.017453292519943295d;
    const PI = 3.141592653589793d;
    const PI2 = 6.283185307179586d;
    const DAY_S = 86400.0d;
    const J1970 = 2440588.0d;
    const J2000 = 2451545.0d;
    const OBLIQUITY = 0.4090926006005829d;   // 23.4397 deg
    const J0 = 0.0009d;

    // Days since J2000 for a UTC epoch.
    function toDays(epoch as Number) as Double {
        return epoch.toDouble() / DAY_S - 0.5d + J1970 - J2000;
    }

    function fromJulian(j as Decimal) as Number {
        return Math.round((j + 0.5d - J1970) * DAY_S).toNumber();
    }

    function meanAnomaly(d as Decimal) as Decimal {
        return RAD * (357.5291d + 0.98560028d * d);
    }

    function eclipticLongitude(m as Decimal) as Decimal {
        var c = RAD * (1.9148d * Math.sin(m) + 0.02d * Math.sin(2.0d * m) + 0.0003d * Math.sin(3.0d * m));
        return m + c + RAD * 102.9372d + PI;
    }

    // Ecliptic latitude is 0 for the sun, which simplifies both formulas.
    function declination(l as Decimal) as Decimal {
        return Math.asin(Math.sin(l) * Math.sin(OBLIQUITY));
    }

    function rightAscension(l as Decimal) as Decimal {
        return Math.atan2(Math.sin(l) * Math.cos(OBLIQUITY), Math.cos(l));
    }

    function transitJ(ds as Decimal, m as Decimal, l as Decimal) as Decimal {
        return J2000 + ds + 0.0053d * Math.sin(m) - 0.0069d * Math.sin(2.0d * l);
    }

    function clampLat(lat as Numeric) as Double {
        var v = lat.toDouble();
        if (v > 89.9d) {
            return 89.9d;
        }
        if (v < -89.9d) {
            return -89.9d;
        }
        return v;
    }

    // Sun altitude above the horizon in degrees (no refraction).
    function altitude(epoch as Number, lat as Numeric, lon as Numeric) as Decimal {
        var lw = RAD * -lon.toDouble();
        var phi = RAD * clampLat(lat);
        var d = toDays(epoch);
        var l = eclipticLongitude(meanAnomaly(d));
        var dec = declination(l);
        var h = RAD * (280.16d + 360.9856235d * d) - lw - rightAscension(l);
        return Math.asin(Math.sin(phi) * Math.sin(dec) + Math.cos(phi) * Math.cos(dec) * Math.cos(h)) / RAD;
    }

    // Sun event times for the solar day nearest `epoch` (pass local noon of the wanted day).
    // Returns EVENT_COUNT entries, indexed by the enum above. An entry is null when the sun
    // never reaches that altitude that day (polar day or night).
    function getTimes(epoch as Number, lat as Numeric, lon as Numeric) as Array<Number or Null> {
        var lw = RAD * -lon.toDouble();
        var phi = RAD * clampLat(lat);
        var d = toDays(epoch);
        var n = Math.round(d - J0 - lw / PI2);
        var ds = J0 + lw / PI2 + n;
        var m = meanAnomaly(ds);
        var l = eclipticLongitude(m);
        var dec = declination(l);
        var jNoon = transitJ(ds, m, l);

        var out = new Array<Number or Null>[EVENT_COUNT];
        out[SOLAR_NOON] = fromJulian(jNoon);

        var angles = [-18.0d, -12.0d, -6.0d, -0.833d, 6.0d];
        var sinPhiSinDec = Math.sin(phi) * Math.sin(dec);
        var cosPhiCosDec = Math.cos(phi) * Math.cos(dec);
        for (var i = 0; i < 5; i++) {
            var cosH = (Math.sin(angles[i] * RAD) - sinPhiSinDec) / cosPhiCosDec;
            if (cosH >= -1.0d && cosH <= 1.0d) {
                var a = J0 + (Math.acos(cosH) + lw) / PI2 + n;
                var jSet = transitJ(a, m, l);
                out[i] = fromJulian(jNoon - (jSet - jNoon));
                out[9 - i] = fromJulian(jSet);
            }
        }
        return out;
    }

    // Moon phase as a fraction of the synodic month: 0 = new, 0.25 = first quarter,
    // 0.5 = full, 0.75 = last quarter. Mean-motion approximation, good to about a day.
    function moonPhase(epoch as Number) as Decimal {
        var p = (epoch.toDouble() / DAY_S + 2440587.5d - 2451550.1d) / 29.530588853d;
        return p - Math.floor(p);
    }
}
