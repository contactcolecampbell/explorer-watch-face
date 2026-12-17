import Toybox.Lang;
import Toybox.Test;

(:test)
module SkyTestUtil {
    // Local minutes for a fixture row, using a fixed UTC offset (hours).
    function fixtureMinutes(row as Array, offsetH as Number) as Array<Number or Null> {
        var ev = row[5] as Array;
        var out = new Array<Number or Null>[10];
        for (var i = 0; i < 10; i++) {
            var e = ev[i];
            if (e != null) {
                var local = (e as Number) + offsetH * 3600;
                out[i] = ((local % 86400 + 86400) % 86400) / 60;
            }
        }
        return out;
    }

    // A fixture day moved by dt seconds, with the events at `drop` removed (null).
    function shiftedDay(ev as Array, dt as Number, drop as Array<Number>) as Array<Number or Null> {
        var out = new Array<Number or Null>[ev.size()];
        for (var i = 0; i < ev.size(); i++) {
            var e = ev[i];
            out[i] = (e == null || drop.indexOf(i) >= 0) ? null : (e as Number) + dt;
        }
        return out;
    }

    function sameNumbers(a as Array<Number>, b as Array<Number>) as Boolean {
        if (a.size() != b.size()) {
            return false;
        }
        for (var i = 0; i < a.size(); i++) {
            if (a[i] != b[i]) {
                return false;
            }
        }
        return true;
    }
}

(:test)
function skySegmentsNormalDay(logger as Test.Logger) as Boolean {
    var row = SolarFixtures.cases()[1];   // Denver winter, UTC-7
    var seg = Sky.buildSegments(SkyTestUtil.fixtureMinutes(row, -7), Sky.NIGHT);
    var want = [Sky.ASTRO, Sky.NAUTICAL, Sky.CIVIL, Sky.GOLDEN, Sky.DAY,
                Sky.GOLDEN, Sky.CIVIL, Sky.NAUTICAL, Sky.ASTRO, Sky.NIGHT] as Array<Number>;
    var ok = SkyTestUtil.sameNumbers(seg[1], want) && seg[0][3] == 7 * 60 + 17;   // sunrise 07:17 MST
    if (!ok) {
        logger.error("starts " + seg[0] + " bands " + seg[1]);
    }
    // 03:00 is night (before astronomical dawn, in the wrapping segment), noon is day.
    var night = Sky.bandAt(seg[0], seg[1], 180);
    var noon = Sky.bandAt(seg[0], seg[1], 720);
    return ok && night == Sky.NIGHT && noon == Sky.DAY;
}

(:test)
function skySegmentsPolar(logger as Test.Logger) as Boolean {
    var cases = SolarFixtures.cases();
    // Tromso June: sun never sets; dips into golden light around midnight.
    var summer = Sky.buildSegments(SkyTestUtil.fixtureMinutes(cases[3], 2), Sky.DAY);
    // Tromso December: no sunrise; civil twilight at midday.
    var winter = Sky.buildSegments(SkyTestUtil.fixtureMinutes(cases[4], 1), Sky.NIGHT);
    var okS = SkyTestUtil.sameNumbers(summer[1], [Sky.DAY, Sky.GOLDEN] as Array<Number>);
    var okW = SkyTestUtil.sameNumbers(winter[1], [Sky.ASTRO, Sky.NAUTICAL, Sky.CIVIL, Sky.NAUTICAL, Sky.ASTRO, Sky.NIGHT] as Array<Number>);
    var none = Sky.buildSegments(new Array<Number or Null>[10], Sky.NIGHT);
    var okN = SkyTestUtil.sameNumbers(none[0], [0] as Array<Number>) && SkyTestUtil.sameNumbers(none[1], [Sky.NIGHT] as Array<Number>);
    if (!(okS && okW && okN)) {
        logger.error("summer " + summer + " winter " + winter + " none " + none);
    }
    return okS && okW && okN && Sky.bandAt(winter[0], winter[1], 720) == Sky.CIVIL;
}

(:test)
function skyAngles(logger as Test.Logger) as Boolean {
    var ok = Sky.deg(0) == 270.0 && Sky.deg(360) == 180.0 && Sky.deg(720) == 90.0
        && Sky.deg(1080) == 0.0 && (Sky.deg(1439) - 270.25).abs() < 0.001;
    if (!ok) {
        logger.error("" + Sky.deg(0) + " " + Sky.deg(360) + " " + Sky.deg(720) + " " + Sky.deg(1080) + " " + Sky.deg(1439));
    }
    return ok && Sky.bandForAltitude(-0.5) == Sky.GOLDEN && Sky.bandForAltitude(-20) == Sky.NIGHT;
}

(:test)
function locationPicksNewest(logger as Test.Logger) as Boolean {
    var gpsOld = [39.74, -104.99, 1000] as Array<Numeric>;
    var weatherNew = [51.5, -0.12, 5000] as Array<Numeric>;
    var storedMid = [40.7, -74.0, 3000] as Array<Numeric>;
    var a = LocationSource.pickFreshest([gpsOld, weatherNew, storedMid]);
    var b = LocationSource.pickFreshest([gpsOld, null, storedMid]);
    var c = LocationSource.pickFreshest([[0.0, 0.0, 9999] as Array<Numeric>, [180.0, 180.0, 9999] as Array<Numeric>, gpsOld]);
    var d = LocationSource.pickFreshest([null, null, null]);
    var ok = a == weatherNew && b == storedMid && c == gpsOld && d == null;
    if (!ok) {
        logger.error("a " + a + " b " + b + " c " + c + " d " + d);
    }
    return ok;
}

(:test)
function skyCountdown(logger as Test.Logger) as Boolean {
    var cases = SolarFixtures.cases();
    var ev = SkyTestUtil.shiftedDay(cases[1][5] as Array, 0, [] as Array<Number>);   // Denver winter
    var days = [SkyTestUtil.shiftedDay(ev, -86400, [] as Array<Number>), ev, SkyTestUtil.shiftedDay(ev, 86400, [] as Array<Number>)];
    var tmr = days[2] as Array<Number>;
    var rise = ev[SolarCalc.SUNRISE] as Number;
    var set = ev[SolarCalc.SUNSET] as Number;
    var cDawn = ev[SolarCalc.CIVIL_DAWN] as Number;
    var cDusk = ev[SolarCalc.CIVIL_DUSK] as Number;
    var nDawn = ev[SolarCalc.NAUT_DAWN] as Number;
    var nDusk = ev[SolarCalc.NAUT_DUSK] as Number;
    var yAstroDusk = (days[0] as Array<Number>)[SolarCalc.ASTRO_DUSK];
    var SUN = Sky.LEVEL_SUN;
    var CIV = Sky.LEVEL_CIVIL;
    var NAU = Sky.LEVEL_NAUTICAL;
    var AST = Sky.LEVEL_ASTRO;
    var got = [
        // Two phases at sunrise and sunset.
        Sky.countdown(rise - 3600, days, Sky.DAY, SUN, -1),
        Sky.countdown(set - 100, days, Sky.DAY, SUN, -1),
        Sky.countdown(set + 60, days, Sky.DAY, SUN, -1),
        // Two phases at civil twilight.
        Sky.countdown(cDawn - 60, days, Sky.DAY, CIV, -1),
        Sky.countdown(set + 60, days, Sky.DAY, CIV, -1),
        // Four phases: day at sunrise and sunset, night at nautical twilight.
        Sky.countdown(nDawn - 60, days, Sky.DAY, SUN, NAU),
        Sky.countdown(nDawn + 60, days, Sky.DAY, SUN, NAU),
        Sky.countdown(rise + 60, days, Sky.DAY, SUN, NAU),
        Sky.countdown(set + 60, days, Sky.DAY, SUN, NAU),
        Sky.countdown(nDusk + 60, days, Sky.DAY, SUN, NAU),
        // Four phases with a night no darker than the day counts like two.
        Sky.countdown(set + 60, days, Sky.DAY, NAU, CIV),
        // Yesterday's dusk still running (after midnight in a northern summer).
        Sky.countdown(yAstroDusk - 60, days, Sky.DAY, SUN, AST)
    ];
    var want = [
        [Sky.CD_UNTIL_MORNING, 3600], [Sky.CD_UNTIL_DARK, 100], [Sky.CD_UNTIL_MORNING, tmr[SolarCalc.SUNRISE] - set - 60],
        [Sky.CD_UNTIL_MORNING, 60], [Sky.CD_UNTIL_DARK, cDusk - set - 60],
        [Sky.CD_UNTIL_DAWN, 60], [Sky.CD_TWILIGHT, rise - nDawn - 60], [Sky.CD_UNTIL_SUNSET, set - rise - 60],
        [Sky.CD_DUSK, nDusk - set - 60], [Sky.CD_UNTIL_DAWN, tmr[SolarCalc.NAUT_DAWN] - nDusk - 60],
        [Sky.CD_UNTIL_DARK, nDusk - set - 60],
        [Sky.CD_DUSK, 60]
    ];
    var ok = true;
    for (var i = 0; i < want.size(); i++) {
        var g = got[i] as Array<Number>;
        var w = want[i] as Array<Number>;
        if (g[0] != w[0] || g[1] != w[1]) {
            logger.error("case " + i + " got " + g + " want " + w);
            ok = false;
        }
    }
    return ok;
}

(:test)
function skyCountdownMissingNight(logger as Test.Logger) as Boolean {
    var cases = SolarFixtures.cases();
    // Denver summer without astronomical night, like a northern summer.
    var noAstro = [SolarCalc.ASTRO_DAWN, SolarCalc.ASTRO_DUSK] as Array<Number>;
    var ev = SkyTestUtil.shiftedDay(cases[0][5] as Array, 0, noAstro);
    var days = [SkyTestUtil.shiftedDay(ev, -86400, noAstro), ev, SkyTestUtil.shiftedDay(ev, 86400, noAstro)];
    var set = ev[SolarCalc.SUNSET] as Number;
    var nDusk = ev[SolarCalc.NAUT_DUSK] as Number;
    var tmrRise = (days[2] as Array<Number>)[SolarCalc.SUNRISE];
    // Four phases with an astronomical night that never comes: twilight runs to tomorrow's day.
    var a = Sky.countdown(set + 60, days, Sky.DAY, Sky.LEVEL_SUN, Sky.LEVEL_ASTRO);
    // Day at astronomical twilight falls back to the next brighter one, nautical.
    var b = Sky.countdown(nDusk - 60, days, Sky.DAY, Sky.LEVEL_ASTRO, -1);
    var polarDay = Sky.countdown(0, [null, cases[3][5], null], Sky.DAY, Sky.LEVEL_SUN, -1);
    var polarNight = Sky.countdown(0, [null, cases[4][5], null], Sky.CIVIL, Sky.LEVEL_SUN, Sky.LEVEL_NAUTICAL);
    var ok = a[0] == Sky.CD_TWILIGHT && a[1] == tmrRise - set - 60
        && b[0] == Sky.CD_UNTIL_DARK && b[1] == 60
        && polarDay[0] == Sky.CD_NO_SUNSET && polarNight[0] == Sky.CD_NO_SUNRISE;
    if (!ok) {
        logger.error("" + a + b + polarDay + polarNight);
    }
    return ok;
}

// Battery days estimate: learns 7 %/day after half a day, resets while charging.
(:test)
function batteryEstimateLearnsRate(logger as Test.Logger) as Boolean {
    var s = Fields.batteryEstimate(null, 0, 100.0, false);
    s = Fields.batteryEstimate(s, 21600, 98.25, false);            // 6 h: too early
    var early = s[2].toFloat();
    s = Fields.batteryEstimate(s, 43200, 96.5, false);             // 12 h, 3.5 % drop
    var rate = s[2].toFloat();
    var charged = Fields.batteryEstimate(s, 50000, 100.0, true);   // charging resets the anchor, keeps the rate
    var ok = early < 0.0 && (rate - 7.0).abs() < 0.01 && charged[1].toFloat() == 100.0 && (charged[2].toFloat() - 7.0).abs() < 0.01;
    if (!ok) {
        logger.error("early " + early + " rate " + rate + " charged " + charged);
    }
    return ok;
}

// Step goal multiple: one decimal, cut down, nothing under 0.1x.
(:test)
function goalMultipleOneDecimal(logger as Test.Logger) as Boolean {
    var got = [Fmt.goalMultiple(0.05), Fmt.goalMultiple(0.1), Fmt.goalMultiple(0.99), Fmt.goalMultiple(1.0),
               Fmt.goalMultiple(1.57), Fmt.goalMultiple(12.34)];
    var want = ["", "0.1x", "0.9x", "1.0x", "1.5x", "12.3x"];
    for (var i = 0; i < want.size(); i++) {
        if (!got[i].equals(want[i])) {
            logger.error("got " + got + " want " + want);
            return false;
        }
    }
    return true;
}

// Battery time left: whole days from 2 days up, whole hours below that.
(:test)
function batteryLeftSwitchesToHours(logger as Test.Logger) as Boolean {
    var got = [Fmt.batteryLeft(14.3), Fmt.batteryLeft(2.0), Fmt.batteryLeft(1.99), Fmt.batteryLeft(1.0),
               Fmt.batteryLeft(0.05), Fmt.batteryLeft(0.02)];
    var want = ["14d", "2d", "47h", "24h", "1h", "<1h"];
    for (var i = 0; i < want.size(); i++) {
        if (!got[i].equals(want[i])) {
            logger.error("got " + got + " want " + want);
            return false;
        }
    }
    return true;
}

// Rain marks: keeps the hour under way and later rainy hours; drops ended hours, low or missing
// chances, and hours 23 h ahead (they would wrap onto the coming hours).
(:test)
function rainHoursPicksComingRainyHours(logger as Test.Logger) as Boolean {
    var now = 100000;
    var times = [now - 7200, now - 1800, now + 1800, now + 5400, now + 9000, now + 23 * 3600] as Array<Number>;
    var chances = [90, 60, 40, null, 50, 100] as Array<Number or Null>;
    var got = Sky.rainHours(times, chances, now, 50);
    var ok = SkyTestUtil.sameNumbers(got, [1, 4] as Array<Number>);
    if (!ok) {
        logger.error("got " + got);
    }
    return ok;
}

(:test)
function ringPhasesMergeWhenHidden(logger as Test.Logger) as Boolean {
    var all = Sky.SHOW_ALL_BANDS;
    var noCivil = all & ~(1 << Sky.CIVIL);
    var noTwilight = 1 << Sky.GOLDEN;
    var noGolden = all & ~(1 << Sky.GOLDEN);
    var ok = Sky.shownBand(Sky.CIVIL, all) == Sky.CIVIL
        && Sky.shownBand(Sky.CIVIL, noCivil) == Sky.NAUTICAL
        && Sky.shownBand(Sky.CIVIL, noTwilight) == Sky.NIGHT
        && Sky.shownBand(Sky.ASTRO, noTwilight) == Sky.NIGHT
        && Sky.shownBand(Sky.GOLDEN, noTwilight) == Sky.GOLDEN
        && Sky.shownBand(Sky.GOLDEN, noGolden) == Sky.DAY
        && Sky.shownBand(Sky.NIGHT, 0) == Sky.NIGHT
        && Sky.shownBand(Sky.DAY, 0) == Sky.DAY;
    // Smooth ring: hidden civil twilight takes the top of nautical; hidden golden hour is day blue.
    var okA = Sky.shownAltitude(-3.0, all) == -3.0
        && Sky.shownAltitude(-3.0, noCivil) == -6.0
        && Sky.shownAltitude(-3.0, noTwilight) == -18.0
        && Sky.shownAltitude(-15.0, noTwilight) == -18.0
        && Sky.shownAltitude(3.0, noGolden) == 10.0
        && Sky.shownAltitude(8.0, noGolden) == 10.0
        && Sky.shownAltitude(30.0, 0) == 30.0;
    if (!(ok && okA)) {
        logger.error("bands " + ok + " altitudes " + okA);
    }
    return ok && okA;
}

(:test)
function moonLitFollowsPhase(logger as Test.Logger) as Boolean {
    // New moon dark, quarters half lit, full moon fully lit.
    var got = [Fmt.moonLit(0.0), Fmt.moonLit(0.25), Fmt.moonLit(0.5), Fmt.moonLit(0.75), Fmt.moonLit(0.1)];
    var ok = got[0] == 0 && got[1] == 50 && got[2] == 100 && got[3] == 50 && got[4] == 10;
    if (!ok) {
        logger.error("moon lit " + got);
    }
    return ok;
}
