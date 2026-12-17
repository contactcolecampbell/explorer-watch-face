# Explorer: design notes

How the face works and why, for anyone changing the code. The layout was designed on the
Forerunner 55 (208×208, 8 colours) and scales to the bigger round MIP screens.

## Layout

```
             · · · ☀ · · ·           ring: 24 hours, noon at the top, sun or moon at the time
          SAT 5     ☁ 21°            date and weather
         ▲06:42      ▼17:58          sun times (sunrise/sunset or civil dawn/dusk)
              21:47      34           time; seconds on the right
        4h40m until dark             smart countdown
        ♥ 62   ⚡ 88   ▭ 7d           fields 1-3 (upper row)
           👣 3222 0.6x               fields 4-6 (bottom row); goal multiple after the steps
```

Row positions are in `SunView.mc`, in pixels of the 208 px design; `y()` and `px()` scale them
by `screen width / 208`. System fonts already grow with the screen. The custom fonts come in one
size per screen (see Resources).

**Data fields.** Six slots, three per row. Each row leaves out the slots set to None and centres
the rest; if the upper row is empty, the bottom row moves up. Fields use the face's small Oswald
font (the same as the countdown line), not a system font: the system fonts' zero looks like a
capital O. `SunView.drawFieldRow` measures each field (icon plus text) and fits it into the chord
of the circle at that height, inside the ring and rain marks (`rowWidth`): wide gaps, then tight
gaps, then it leaves out the row's last field and tries again. On the Forerunner 55 the bottom row
is about 107 px wide, room for two or three short fields. Rows are measured every render, so a
field can drop out while its value is long (a 5-digit step count) and come back later.

**Time.** White (or yellow) on black in a heavy 1-bit font. On a reflective MIP screen brightness
depends on how many sub-pixels are lit: white is brightest, blue darkest, so blue is avoided for
text. Strokes are at least 5 px, because thin 1-bit strokes vanish in dim light.

## Sky ring

- **Angles.** `Sky.deg(minute) = 270 − minute / 4`, in `drawArc` degrees (0° at 3 o'clock,
  counter-clockwise positive). 06:00 is on the left, 12:00 at the top, 18:00 on the right.
- **Bands** by sun altitude: night below −18°, astronomical twilight −18 to −12, nautical −12 to
  −6, civil −6 to −0.833, golden hour −0.833 to +6, day above +6.
- **8-colour screens** (Forerunner 55) fake mid tones with concentric 1 px stripes per band
  (`device/mono8/Device.mc`): night black-black-blue, astronomical black-blue, nautical blue,
  civil blue-magenta, golden red-yellow, day cyan. 2-D dithering with `drawPoint` is too slow.
- **64-colour screens** colour each 10-minute piece by the sun's altitude, with dithered stops
  from navy through violet and orange to sky blue (`device/color64/Device.mc`).
- **Phase toggles.** `Sky.shownBand` merges a hidden twilight into the next darker shown band
  and hidden golden hour into day, so with every phase off the ring is just day and night.
  `Sky.shownAltitude` does the same for the smooth ring.
- **Markers.** A yellow sun with a black outline by day. At night, the moon showing its phase
  (mirrored in the southern hemisphere). The ring dims to every other stripe at night so the time
  stands out.
- **Rain and snow.** A 2 px dash just inside the ring for each forecast hour with at least 50 %
  chance of precipitation (`Weather.getHourlyForecast`). The dashes stop 5 minutes short of each
  hour's ends so hours can be counted. White means snow: a snow or ice condition code, or 0 °C or
  colder. Hours 23 h or more ahead are dropped, since they would wrap onto the coming hours.
  Hidden when the weather is more than 2 hours old.

## Smart countdown

The line counts down to the next change of light. "Day starts and ends at" picks the day's
edges (level 0 sunrise and sunset, 1 civil, 2 nautical, 3 astronomical twilight); "Night starts
and ends at" picks the night's edges for four phases.

| Phase | Two phases | Four phases |
|---|---|---|
| Night | `9h40m until morning` | `1h20m until dawn` (to the night's edge) |
| Morning twilight | | `Twilight for 34m` (to the day's edge) |
| Day | `4h40m until dark` | `4h40m until dusk` |
| Evening twilight | | `Dusk for 34m` (to the night's edge) |
| Polar day or night | `No sunset today` / `No sunrise today` | same |

Two phases always say "until dark" and "until morning", wherever the day's edges are. In four
phases with the day at sunrise and sunset, the day reads `until sunset`. `Sky.countdown` takes
yesterday's, today's and tomorrow's sun times (`SkyModel.days`) and returns the first edge after
now, so a dusk that runs past midnight still counts. Edge cases:

- Four phases with a night no darker than the day counts like two phases.
- If the sun doesn't get as low as the day's edge (no astronomical night in a northern summer),
  the day uses the next brighter level that it does reach.
- If it doesn't get as low as the night's edge, there is no night: the evening twilight shows
  `Twilight for` and counts to the next day's start.

## Step goal in the clock

The time is drawn in its colour, then drawn again in the next colour, clipped to the bottom
share of the digits (steps ÷ goal). After each goal the digits refill in the next colour: time
colour, accent colour, then green, cyan, magenta, red, yellow and white, skipping repeats.

The steps as a multiple of the goal (`Fmt.goalMultiple`: one decimal from 0.1x, cut down so 1.0x
only shows once the goal is met) follow the step count in the steps field, in the colour of the
goals already met: `3222 0.6x`. `SunView.drawFieldRow` adds them only when the whole row still
fits, so a full row keeps its fields and loses the multiple; with no steps field on the face it
isn't shown. It can't sit beside the time like the seconds: in Oswald the time is 122 to 166 px
wide on the 208 px screen, which leaves 8 to 30 px inside the ring and rain marks, and `0.6x` is about 28 px
wide in the seconds' font.

## Location

Watch faces can't start GPS. Every 5 minutes `LocationSource` takes the newest valid fix from:
the last activity's GPS position, the weather observation location the phone sends, and the last
location it saved. A fixed location in settings overrides them. Sun events are recomputed when
the local day changes or the location moves more than about 5 km. Times use the watch's time
zone, so travel and DST work.

## Battery and memory

- No background service, no temporal events, no `onPartialUpdate`: the face never wakes the
  watch on its own.
- The full frame is drawn once a minute into a cached `BufferedBitmap`. After a wrist raise the
  system calls `onUpdate` every second for a few seconds; those calls copy the cached frame and
  add the seconds.
- On Connect IQ 4 and later the frame lives in the graphics pool, outside the face's memory
  limit. On older watches it comes from the face's own memory, so it's only made when 16 kB
  stays free afterwards. The Forerunner 55's 8-colour frame (22 kB) fits; the 64-colour frames
  on older 240-280 px watches don't, and those draw straight to the screen each update.
- Sun maths runs once per day. Weather, body battery, stress and the other history reads happen
  at most every 5 minutes. Settings are cached until they change.
- Battery days come from `System.Stats.batteryInDays` where the watch has it. Otherwise the face
  learns the drain rate itself (`Fields.batteryEstimate`). Under 2 days the field shows hours
  instead (`47h`, then `<1h`).

Measured in the simulator (debug build, memory used of the face's limit): Forerunner 55 76 of
94 kB, with 41.8 kB free when the frame is made against the 38 kB it needs (frame plus 16 kB); Forerunner 245 52 of 94 kB; fēnix 6 53 of 110 kB; fēnix 6X Pro 53 of 127 kB; fēnix 7,
Forerunner 255S and Enduro 3 about 38 of 127 kB; vívoactive 4S 100 of 520 kB.

## Settings

Defined in `resources/settings/`, read through `Settings.mc`. Phone settings need the face to be
installed from the Connect IQ Store (or its beta), not side-loaded.

| Group | Settings |
|---|---|
| Time | format (24 h with leading zero by default; also used for sun times), font, time colour, accent colour, step goal fill, seconds after a wrist raise |
| Data fields | fields 1-3 (upper row), fields 4-6 (bottom row) |
| Sun and weather | sun times row, weather next to the date |
| Countdown | off, two phases or four phases; day starts and ends at (sunrise and sunset, civil, nautical, astronomical twilight); night starts and ends at (civil, nautical, astronomical; four phases only) |
| Sky ring (switch) | width, hour marks, moon phase, dim at night, rain and snow marks |
| Sun phases on the ring | golden hour, civil, nautical, astronomical twilight (checkboxes) |
| Fixed location (switch) | latitude, longitude |

Property ids and field ids are stored on users' watches: never reuse or renumber them.

## Code layout

```
source/SunApp.mc        app entry; settings changes call SunView.invalidate()
source/SunView.mc       layout, drawing order, frame cache, wrist-raise seconds
source/SkyRing.mc       ring, ticks, rain marks, sun and moon markers
source/Sky.mc           pure helpers: bands, phase toggles, angles, rain hours, countdown
source/SkyModel.mc      today's sun events and ring segments, cached per day and place
source/SolarCalc.mc     sun times, altitude and moon phase (port of suncalc)
source/LocationSource.mc  newest known location
source/Fields.mc        data fields, weather, battery estimate
source/Settings.mc      typed settings with defaults
source/Fmt.mc, Icons.mc formatting and 10 px icons drawn with primitives
device/mono8/           8-colour palette and stripes (Forerunner 55)
device/color64/         64-colour sky colours (every other watch)
demo/                   scripted day for the store video (./build.sh demo only)
test/                   unit tests, run with ./build.sh test
tools/                  font, icon and test fixture generators
```

`monkey.jungle` picks the device folder: `device/color64` by default, `device/mono8` for the
Forerunner 55.

## Resources

`tools/mkresources.sh` regenerates every font and launcher icon:

- `resources/fonts/`: the 208 px fonts. `resources-round-WxH/fonts/` hold the same fonts scaled
  to 218, 240, 260 and 280 px screens; the resource compiler picks them by screen size.
- Launcher icons are 40 px by default, 35 px on the Forerunner 55, vívoactive 4 and its
  editions, and 30 px on the vívoactive 4S and its editions (sizes from each device's
  `compiler.json`).

## Tests

`./build.sh test` runs the unit tests in the simulator: sun times against NOAA reference values
(`tools/solar_ref.py`, including polar day and night, the equator and the southern hemisphere),
moon phase, ring segments, phase toggles, countdown, location choice, battery estimate and rain
hours.
