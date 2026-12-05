#!/usr/bin/env python3
"""Reference sun event times for the SolarCalc unit tests.

Uses the NOAA solar calculator equations, which are independent of the suncalc.js algorithm
ported to Monkey C. Agreement within a couple of minutes shows the port is right.

    python3 -I tools/solar_ref.py            # print a table
    python3 -I tools/solar_ref.py --monkeyc  # write test/SolarFixtures.mc
"""
import math
import sys
from datetime import datetime, timedelta, timezone

# Sun altitude (degrees) for each event pair, in the order SolarCalc.getTimes returns them.
# Index layout must match SolarCalc: rising events then setting events.
ANGLES = [-18.0, -12.0, -6.0, -0.833, 6.0]
NAMES_RISE = ["astroDawn", "nautDawn", "civilDawn", "sunrise", "goldenEnd"]
NAMES_SET = ["goldenStart", "sunset", "civilDusk", "nautDusk", "astroDusk"]

# (name, lat, lon, local date, UTC offset hours on that date)
CASES = [
    ("denverSummer", 39.74, -104.99, (2026, 6, 21), -6),
    ("denverWinter", 39.74, -104.99, (2026, 12, 21), -7),
    ("denverDst", 39.74, -104.99, (2026, 3, 8), -6),
    ("tromsoSummer", 69.65, 18.96, (2026, 6, 21), 2),
    ("tromsoWinter", 69.65, 18.96, (2026, 12, 21), 1),
    ("quito", -0.18, -78.47, (2026, 3, 20), -5),
    ("sydney", -33.87, 151.21, (2026, 12, 21), 11),
]


def julian_day(dt):
    return dt.timestamp() / 86400.0 + 2440587.5


def sun_params(jd):
    """Return (declination deg, equation of time minutes) for a Julian day."""
    jc = (jd - 2451545.0) / 36525.0
    l0 = (280.46646 + jc * (36000.76983 + jc * 0.0003032)) % 360.0
    m = 357.52911 + jc * (35999.05029 - 0.0001537 * jc)
    e = 0.016708634 - jc * (0.000042037 + 0.0000001267 * jc)
    mr = math.radians(m)
    c = (math.sin(mr) * (1.914602 - jc * (0.004817 + 0.000014 * jc))
         + math.sin(2 * mr) * (0.019993 - 0.000101 * jc)
         + math.sin(3 * mr) * 0.000289)
    true_long = l0 + c
    omega = 125.04 - 1934.136 * jc
    app_long = true_long - 0.00569 - 0.00478 * math.sin(math.radians(omega))
    mean_obliq = 23.0 + (26.0 + (21.448 - jc * (46.815 + jc * (0.00059 - jc * 0.001813))) / 60.0) / 60.0
    obliq = mean_obliq + 0.00256 * math.cos(math.radians(omega))
    decl = math.degrees(math.asin(math.sin(math.radians(obliq)) * math.sin(math.radians(app_long))))
    y = math.tan(math.radians(obliq / 2.0)) ** 2
    l0r = math.radians(l0)
    eqt = 4.0 * math.degrees(
        y * math.sin(2 * l0r) - 2 * e * math.sin(mr) + 4 * e * y * math.sin(mr) * math.cos(2 * l0r)
        - 0.5 * y * y * math.sin(4 * l0r) - 1.25 * e * e * math.sin(2 * mr))
    return decl, eqt


def event_minutes(day_utc, lat, lon, angle, rising):
    """Minutes after day_utc (UTC midnight) of the event, or None if the sun never crosses angle."""
    guess = 720.0
    for _ in range(4):
        decl, eqt = sun_params(julian_day(day_utc + timedelta(minutes=guess)))
        noon = 720.0 - 4.0 * lon - eqt
        zen = math.radians(90.0 - angle)
        cos_ha = (math.cos(zen) / (math.cos(math.radians(lat)) * math.cos(math.radians(decl)))
                  - math.tan(math.radians(lat)) * math.tan(math.radians(decl)))
        if cos_ha < -1.0 or cos_ha > 1.0:
            return None
        ha = math.degrees(math.acos(cos_ha))
        guess = noon - 4.0 * ha if rising else noon + 4.0 * ha
    return guess


def noon_minutes(day_utc, lon):
    guess = 720.0 - 4.0 * lon
    for _ in range(3):
        _, eqt = sun_params(julian_day(day_utc + timedelta(minutes=guess)))
        guess = 720.0 - 4.0 * lon - eqt
    return guess


def case_events(lat, lon, ymd, offset):
    local_noon = datetime(*ymd, 12, tzinfo=timezone(timedelta(hours=offset)))
    # The UTC day whose solar noon is closest to local noon.
    day_utc = datetime(*ymd, tzinfo=timezone.utc)
    best = None
    for shift in (-1, 0, 1):
        d = day_utc + timedelta(days=shift)
        n = d + timedelta(minutes=noon_minutes(d, lon))
        if best is None or abs((n - local_noon).total_seconds()) < abs((best[1] - local_noon).total_seconds()):
            best = (d, n)
    day_utc, noon = best

    def ev(angle, rising):
        m = event_minutes(day_utc, lat, lon, angle, rising)
        return None if m is None else int(round((day_utc + timedelta(minutes=m)).timestamp()))

    rise = [ev(a, True) for a in ANGLES]
    sets = [ev(a, False) for a in reversed(ANGLES)]
    return int(local_noon.timestamp()), int(round(noon.timestamp())), rise + sets


def main():
    rows = []
    for name, lat, lon, ymd, off in CASES:
        local_noon, noon, events = case_events(lat, lon, ymd, off)
        rows.append((name, lat, lon, local_noon, noon, events))

    if "--monkeyc" not in sys.argv:
        for name, lat, lon, local_noon, noon, events in rows:
            print(f"{name}  noon {datetime.fromtimestamp(noon, timezone.utc):%H:%M}Z")
            for label, t in zip(NAMES_RISE + NAMES_SET, events):
                s = "--" if t is None else f"{datetime.fromtimestamp(t, timezone.utc):%Y-%m-%d %H:%M}Z"
                print(f"    {label:12s} {s}")
        return

    out = ["// Generated by tools/solar_ref.py --monkeyc (NOAA equations). Do not edit by hand.",
           "import Toybox.Lang;", "",
           "(:test)", "module SolarFixtures {",
           "    // [name, lat, lon, localNoonEpoch, solarNoonEpoch, [events...]]",
           "    // Events: astroDawn, nautDawn, civilDawn, sunrise, goldenEnd,",
           "    //         goldenStart, sunset, civilDusk, nautDusk, astroDusk (UTC epoch s, null = none)",
           "    function cases() as Array<Array> {", "        return ["]
    for name, lat, lon, local_noon, noon, events in rows:
        ev = ", ".join("null" if t is None else str(t) for t in events)
        out.append(f'            ["{name}", {lat}d, {lon}d, {local_noon}, {noon}, [{ev}]],')
    out += ["        ];", "    }", "}", ""]
    with open("test/SolarFixtures.mc", "w") as f:
        f.write("\n".join(out))
    print("wrote test/SolarFixtures.mc")


if __name__ == "__main__":
    main()
