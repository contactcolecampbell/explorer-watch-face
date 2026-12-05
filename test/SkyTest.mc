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
    var ev = cases[1][5] as Array<Number or Null>;   // Denver winter
    var rise = ev[SolarCalc.SUNRISE] as Number;
    var set = ev[SolarCalc.SUNSET] as Number;
    var naut = ev[SolarCalc.NAUT_DUSK] as Number;
    var astro = ev[SolarCalc.ASTRO_DUSK] as Number;
    var tomorrow = rise + 86400;
    var a = Sky.countdown(rise - 3600, ev, tomorrow, Sky.DAY, false);
    var b = Sky.countdown(set - 100, ev, tomorrow, Sky.DAY, false);
    var c = Sky.countdown(set + 60, ev, tomorrow, Sky.DAY, false);
    var d = Sky.countdown(astro + 60, ev, tomorrow, Sky.DAY, false);
    var e = Sky.countdown(set + 60, ev, tomorrow, Sky.DAY, true);   // civil dusk target
    var polarDay = Sky.countdown(0, cases[3][5] as Array<Number or Null>, null, Sky.DAY, false);
    var polarNight = Sky.countdown(0, cases[4][5] as Array<Number or Null>, null, Sky.CIVIL, false);
    var ok = a[0] == Sky.CD_SUNRISE_IN && a[1] == 3600
        && b[0] == Sky.CD_DAYLIGHT && b[1] == 100
        && c[0] == Sky.CD_DARK_IN && c[1] == naut - set - 60
        && d[0] == Sky.CD_SUNRISE_IN && d[1] == tomorrow - astro - 60
        && e[0] == Sky.CD_DAYLIGHT
        && polarDay[0] == Sky.CD_NO_SUNSET && polarNight[0] == Sky.CD_NO_SUNRISE;
    if (!ok) {
        logger.error("" + a + b + c + d + e + polarDay + polarNight);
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
function countdownMessagesFollowTicks(logger as Test.Logger) as Boolean {
    var all = Sky.SHOW_ALL_MESSAGES;
    var noLight = all & ~Sky.MSG_DAYLIGHT;
    return Sky.messageShown(Sky.CD_DAYLIGHT, all)
        && !Sky.messageShown(Sky.CD_DAYLIGHT, noLight)
        && !Sky.messageShown(Sky.CD_NO_SUNSET, noLight)
        && Sky.messageShown(Sky.CD_SUNRISE_IN, noLight)
        && Sky.messageShown(Sky.CD_DARK_IN, noLight)
        && !Sky.messageShown(Sky.CD_NO_SUNRISE, Sky.MSG_DARK)
        && !Sky.messageShown(Sky.CD_NONE, all);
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
