<img src="assets/icon.svg" width="64" height="64" alt="">

# Explorer: the watch face that keeps you going

A Connect IQ watch face for Garmin watches with memory-in-pixel (MIP) screens. A thin 24-hour sky
ring shows where the sun is, how much light is left and when rain or snow is coming. The time
fills up as you walk towards your step goal, and big digits keep it easy to read at night.

![Explorer on a Forerunner 55 in the Connect IQ simulator](docs/screenshots/explorer-watch.png)

*Simulator screenshot on a Forerunner 55. Weather, location and the fields are the simulator's
sample data.*

## Features

- **24-hour sky ring.** Midnight at the bottom, noon at the top. Night, the three twilights,
  golden hour and day each get their own colour, and a sun (or the moon in its current phase)
  marks the time. You choose which phases are coloured.
- **Rain and snow on the ring.** A cyan dash for each coming hour with a 50 % chance of rain or
  more, white for snow, read from the forecast your phone sends to the watch.
- **Step goal in the clock.** The digits fill from the bottom as you near your step goal. After
  each goal they refill in the next colour, and the steps field shows your progress as a
  multiple of the goal (0.6x, 1.0x, 2.5x) after the step count.
- **Smart countdown.** One line that counts down to the next change of light: "4h40m until
  dark" by day, "9h20m until morning" at night. You choose where light and dark change: at
  sunrise and sunset, or at civil, nautical or astronomical twilight. Four phases counts the
  twilight separately: "1h20m until dawn", "Twilight for 34m", "4h40m until dusk", "Dusk for
  19m".
- **Sun times, date and weather.** Civil dawn and dusk (the default) or sunrise and sunset.
- **Up to six data fields** in two rows of three, each row centred on what it holds: heart rate,
  resting heart rate, Body Battery, stress, Pulse Ox, recovery time, steps, step goal %,
  distance, calories, active minutes, floors, altitude, battery days (hours under 2 days) or %,
  notifications, temperature, feels like, today's high and low, chance of rain, humidity, wind,
  pressure, sunrise, sunset, day length change or moon.
- **24-hour time with a leading zero** by default (09:05), or 24-hour without it, 12-hour, or
  whatever the watch is set to.
- **Seconds after a wrist raise**, then gone again to save battery.
- **Follows you when you travel.** It uses the newest location the watch knows (your last
  activity, or the weather location from your phone), or a fixed place you set.
- **Light on the battery.** No background tasks, no GPS, sensors read at most every 5 minutes,
  and the whole face is drawn once a minute.

Everything is set in the Connect IQ app or Garmin Express. See [docs/DESIGN.md](docs/DESIGN.md)
for how it works.

## Watches

Round MIP watches with Connect IQ 3.3 or later: Forerunner 55, 245, 255, 745, 945 and 955;
fēnix 5 Plus, 6, 7, 8 Solar and 9 Pro Solar (all sizes, with the matching quatix, tactix and
Enduro models); Enduro, Enduro 3 and 4; Descent Mk2; MARQ (first generation); vívoactive 4 and
4S. The full list is in [manifest.xml](manifest.xml).

AMOLED watches are not supported: their burn-in rules call for a different always-on design.

## Build

You need a JDK, the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) (installed with
the SDK Manager, including the devices you want to build for) and a developer key:

    openssl genrsa -out developer_key.pem 4096
    openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out developer_key.der -nocrypt

`build.sh` looks for the key at `~/.local/share/garmin-ciq/developer_key.der` (or set `CIQ_KEY`)
and for the SDK in the SDK Manager's settings (or set `CIQ_SDK`).

    ./build.sh            # release build for the Forerunner 55: bin/explorer.prg
    ./build.sh sim        # debug build, run it in the simulator
    ./build.sh test       # unit tests in the simulator
    ./build.sh all        # release build for every watch in manifest.xml
    ./build.sh install    # release build, copy it to a watch plugged in over USB
    ./build.sh package    # bin/explorer.iq for the Connect IQ Store
    ./build.sh beta       # bin/explorer-beta.iq, the same face under a private beta app ID
    ./build.sh demo       # a scripted day in the simulator, used for the store video

`DEVICE=fenix7 ./build.sh sim` picks another watch. On Linux the simulator needs a desktop
session; output goes to `bin/simulator.log`. On KDE Plasma, `CIQ_SIM_HIDDEN=1 ./build.sh test`
runs it off-screen, so tests don't pop up a window.

Fonts and launcher icons for each screen size are generated and committed. After changing one,
run `tools/mkresources.sh` (needs Python 3 with Pillow).

## Licence

MIT, see [LICENSE](LICENSE). The sun maths is ported from suncalc (BSD-2-Clause) and the clock
fonts are OFL; see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Garmin and the watch names are trademarks of Garmin Ltd. or its subsidiaries. This project is not
made or endorsed by Garmin.
