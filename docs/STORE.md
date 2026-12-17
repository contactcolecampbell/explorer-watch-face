# Connect IQ Store: beta and release

Explorer has two store apps built from the same code:

| | App ID | Build | Who sees it |
|---|---|---|---|
| Beta | `68117ef3e098420ba0bf8df2694d1f53` (in `build.sh`) | `./build.sh beta` → `bin/explorer-beta.iq` | Only the uploader's Garmin account |
| Release | `0ec14f27df544d579bd3e507013d27b0` (in `manifest.xml`) | `./build.sh package` → `bin/explorer.iq` | Everyone, after Garmin's review |

Never change either ID after its first upload: the store would treat it as a new app, and
people would lose their settings. Every upload must be signed with the same developer key, so
keep a backup of it somewhere safe (a password manager, or an encrypted drive).

## Beta

The beta is the way to test phone settings, which don't work on side-loaded faces.

1. `./build.sh beta`
2. Sign in at <https://apps.garmin.com/developer/> and choose **Upload an App**.
3. Pick `bin/explorer-beta.iq`, tick **Beta App**, and fill in the listing below.
4. On the phone: Connect IQ app (or Garmin Connect → Connect IQ Store) → **My Apps** or the beta
   link from the developer dashboard → install Explorer on the watch.
5. Change settings in Garmin Connect or the Connect IQ app; the face picks them up after the
   next sync.
6. To update the beta, upload a new `bin/explorer-beta.iq` to the same app. Bump the version
   number in the upload form each time.

A side-loaded copy (`./build.sh install`) uses the release ID, so it is a separate app from the
beta on the watch. Remove one of them from the watch face list to avoid confusion.

## Release

1. `./build.sh all` (every watch compiles) and `./build.sh test` (unit tests pass).
2. `./build.sh package`
3. Upload `bin/explorer.iq` as a new app, **without** ticking Beta App, with the listing below.
4. Garmin reviews it, usually within 72 hours. Until then you can install it yourself for
   testing. If it's rejected, the email says why; fix it and upload again.
5. Later updates: upload a new `bin/explorer.iq` to the same app with a higher version.

## Listing

**Title:** Explorer - The Watch Face That Keeps You Going

**Category:** Watch face

**Short description:** A 24-hour sky ring with sun phases, rain and snow, a countdown to dark
or morning, and a clock that fills with your steps.

**Description:**

> Explorer shows your day at a glance. A thin 24-hour ring around the edge shows night,
> twilight, golden hour and day where you are, with a sun marker by day and the moon in its
> current phase at night. Coming rain is marked hour by hour in cyan, and snow in white.
>
> The time is big and bold for easy reading at night, and its digits fill up as you walk towards
> your step goal. Each time you reach it they refill in a new colour, and the steps field shows
> your progress as a multiple of the goal (0.6x, 1.0x, 2.5x) after the step count.
>
> One line under the time counts down to the next change of light: "4h40m until dark" by day,
> "9h20m until morning" at night. You choose where light and dark change: at sunrise and sunset,
> or at civil, nautical or astronomical twilight. Four phases counts the twilight separately:
> "1h20m until dawn", "Twilight for 34m", "4h40m until dusk", "Dusk for 19m".
>
> Also on the face: civil dawn and dusk (or sunrise and sunset), the date and weather, seconds
> after a wrist raise, and up to six data fields in two rows. Choose from heart rate, resting
> heart rate, Body Battery, stress, Pulse Ox, recovery time, steps, step goal %, distance,
> calories, active minutes, floors, altitude, battery days (hours when under 2 days) or %,
> notifications, temperature, feels like, today's high and low, chance of rain, humidity, wind,
> pressure, sunrise, sunset, day length change and moon. Each row centres on the fields it holds.
>
> Settings in the Connect IQ app or Garmin Express:
> - time format (24-hour with a leading zero by default, 24-hour, 12-hour or same as the watch),
>   four clock fonts or the system font, time and accent colours, the step goal fill and seconds
> - up to six data fields, three per row (set any to None)
> - the sun times row (civil dawn and dusk, or sunrise and sunset) and the weather
> - the countdown: off, two phases or four, and where day and night start and end
> - the sky ring: on or off, width, hour marks, moon, dimming at night, rain and snow marks, and
>   which sun phases get their own colour
> - a fixed location instead of following the watch
>
> Explorer follows you when you travel: it uses the newest location your watch knows, from your
> last activity or from the weather your phone sends. It never turns on GPS. It runs no
> background tasks and draws the face once a minute, so it's light on the battery.
>
> Weather and the rain forecast need the watch connected to Garmin Connect on your phone. Fields
> your watch has no sensor for show "--".
>
> Free and open source (MIT): https://github.com/contactcolecampbell/explorer-watch-face
> Sun maths based on suncalc, (c) 2014 Vladimir Agafonkin, BSD-2-Clause. Fonts under the SIL
> Open Font License: Oswald, League Gothic, Barlow Condensed and Fira Sans Condensed.

**What's new** (changes since the last upload of the same app):

| App | Version | What's new |
|---|---|---|
| Beta | 1.0.0 | First beta. |
| Beta | 1.0.1 | Data fields in the face's own font. Countdown in two or four phases, with a choice of where day and night change. |
| Beta | 1.0.2 | The two-phase countdown reads "4h40m until dark" and "9h20m until morning", wherever you set the day to start and end. The battery field shows hours instead of days when less than 2 days are left. |
| Beta | 1.0.3 | The step goal count beside the clock shows your progress from 0.1x, with one decimal (0.4x, 1.0x, 2.5x). |
| Beta | 1.0.4 | The step goal multiple (0.6x, 1.0x, 2.5x) moved from beside the clock, where it ran off the screen, to the steps field, after the step count. |
| Release | 1.0.0 | First release. |

**Screenshots** (each under the store's 150 KB limit): `docs/screenshots/explorer-watch.png` (on
the watch), `explorer-face.png` (the face alone) and `explorer-fields.png` (two rows of fields,
with resting heart rate and the moon) and `explorer-fenix7.png` (a fēnix 7 with six fields). Take more in the simulator for other watches if you like
(`DEVICE=fenix7 ./build.sh sim`).

**Hero image:** `docs/screenshots/explorer-hero.png` (1440×720). **Cover image:**
`docs/screenshots/explorer-cover.png` (500×500).

**Video:** a 15-second preview (1920×1080, silent) made from `./build.sh demo`. That build
runs the face as a watch app with a scripted day: the clock, steps, rain and snow, weather,
location and fields come from `demo/Demo.mc`, and a timer draws a new frame every second. The
frames are screenshots from the simulator. The store takes a video link, so upload the file to
YouTube first. The `(:demo)` code is left out of every other build (`excludeAnnotations` in
`monkey.jungle`).

**Icons for the store on the watch** (128×128): `docs/screenshots/explorer-icon-64.png` for
"Device 64 Color" (only Garmin's 64 palette colours) and `explorer-icon-24bit.png` for "Device 24
bit Color".

**Other form fields:**

| Field | Value |
|---|---|
| Version | 1.0.0 for each app's first upload, raised on every upload (the beta is at 1.0.4) |
| Price | Free; no in-app purchases or trial |
| Languages | English |
| Website / source | https://github.com/contactcolecampbell/explorer-watch-face |
| Support | https://github.com/contactcolecampbell/explorer-watch-face/issues |
| Keywords | sunrise, sunset, daylight, twilight, golden hour, moon phase, weather, rain forecast, snow, steps, step goal, body battery, heart rate, data fields, 24 hour, outdoor, hiking, running |
| ANT+ profiles | None |
| Companion app or web service | None |

## Permissions and privacy

The store shows the permissions from `manifest.xml`:

- **Positioning:** reads the last known location to work out sun times. The face never starts
  GPS.
- **Sensor history:** reads Body Battery, stress, altitude, Pulse Ox and pressure history for the
  data fields.
- **User profile:** reads your resting heart rate for the resting heart rate field.

Explorer has no internet or phone communication permission. Nothing leaves the watch. It keeps
two small items in the watch's app storage: the last location it used, and the battery drain
rate it learns for the battery-days estimate.

Privacy policy text for the form:

> Explorer does not collect, send or share any personal data. It has no internet or phone
> communication permission, so nothing leaves your watch. It reads your watch's last known
> location to calculate sun times, and your sensor history and resting heart rate for the data
> fields you choose, only to draw the face. It keeps two small values in the watch's app storage: the last location it
> used and the battery drain rate it learns for the battery-days estimate. Removing the watch face
> deletes them.
