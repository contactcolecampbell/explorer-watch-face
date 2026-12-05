import Toybox.Lang;
import Toybox.Test;

// Event times must match the NOAA reference (tools/solar_ref.py) within 2 minutes,
// and must be null on exactly the same polar days.
(:test)
function solarEventsMatchNoaa(logger as Test.Logger) as Boolean {
    var cases = SolarFixtures.cases();
    var ok = true;
    for (var c = 0; c < cases.size(); c++) {
        var row = cases[c];
        var name = row[0] as String;
        var got = SolarCalc.getTimes(row[3] as Number, row[1] as Double, row[2] as Double);
        var want = row[5] as Array;
        for (var i = 0; i <= SolarCalc.SOLAR_NOON; i++) {
            var w = (i == SolarCalc.SOLAR_NOON) ? row[4] : want[i];
            var g = got[i];
            if (w == null || g == null) {
                if (w != g) {
                    logger.error(name + " event " + i + ": want " + w + ", got " + g);
                    ok = false;
                }
            } else {
                var diff = ((g as Number) - (w as Number)).abs();
                if (diff > 120) {
                    logger.error(name + " event " + i + " off by " + diff + " s");
                    ok = false;
                }
            }
        }
    }
    return ok;
}

// At the reference sunrise, the computed altitude should be about -0.833 degrees.
(:test)
function solarAltitudeAtSunrise(logger as Test.Logger) as Boolean {
    var cases = SolarFixtures.cases();
    var ok = true;
    for (var c = 0; c < cases.size(); c++) {
        var row = cases[c];
        var t = (row[5] as Array)[SolarCalc.SUNRISE];
        if (t == null) {
            continue;
        }
        var alt = SolarCalc.altitude(t as Number, row[1] as Double, row[2] as Double);
        if ((alt + 0.833d).abs() > 0.6d) {
            logger.error((row[0] as String) + " altitude at sunrise " + alt);
            ok = false;
        }
    }
    return ok;
}

// Known phases: total solar eclipse new moon 2024-04-08 18:21 UTC,
// full moon 2024-01-25 17:54 UTC. Allow about a day (0.035 of a cycle).
(:test)
function moonPhaseKnownDates(logger as Test.Logger) as Boolean {
    var newMoon = SolarCalc.moonPhase(1712600460);
    var fullMoon = SolarCalc.moonPhase(1706205240);
    var newOk = newMoon < 0.035d || newMoon > 0.965d;
    var fullOk = (fullMoon - 0.5d).abs() < 0.035d;
    if (!newOk || !fullOk) {
        logger.error("new " + newMoon + ", full " + fullMoon);
    }
    return newOk && fullOk;
}
