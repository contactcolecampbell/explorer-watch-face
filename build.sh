#!/usr/bin/env bash
# Build the Explorer watch face.
#   ./build.sh            release build of bin/explorer.prg (Forerunner 55)
#   ./build.sh sim        debug build, then run it in the Connect IQ simulator
#   ./build.sh test       build with unit tests and run them in the simulator
#   ./build.sh all        release build for every watch in manifest.xml (checks they all compile)
#   ./build.sh beta       bin/explorer-beta.iq: the store package under the beta app ID
#   ./build.sh package    bin/explorer.iq: the store package for the public release
#   ./build.sh install    release build, then copy it to a watch mounted over USB
#   ./build.sh demo       a scripted day in the simulator, for the store video (never shipped)
# DEVICE=<product id> picks another watch from manifest.xml for release, sim, test and install.
# CIQ_SIM_HIDDEN=1 runs the simulator off-screen (KDE Plasma), so tests don't take focus.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

# The beta is a separate private store app: same code, its own app ID. Never change either ID
# once uploaded, or the store treats the upload as a new app and users lose their settings.
BETA_ID=68117ef3e098420ba0bf8df2694d1f53

mode="${1:-release}"
case $mode in
    release|sim|test|all|beta|package|install|demo) ;;
    *) echo "Unknown mode '$mode'. Use: release, sim, test, all, beta, package, install or demo." >&2; exit 2 ;;
esac

sdk="${CIQ_SDK:-}"
cfg="$HOME/.Garmin/ConnectIQ/current-sdk.cfg"
if [[ -z $sdk && -f $cfg ]]; then
    sdk="$(<"$cfg")"
fi
sdk="${sdk%/}"
if [[ -z $sdk || ! -x $sdk/bin/monkeyc ]]; then
    echo "Connect IQ SDK not found. See README.md, or set CIQ_SDK=/path/to/sdk." >&2
    exit 1
fi
if ! command -v java >/dev/null; then
    echo "Java not found. See README.md." >&2
    exit 1
fi

# The signing key stays outside the repository. Store updates must be signed with the same key,
# so back it up somewhere safe.
key="${CIQ_KEY:-$HOME/.local/share/garmin-ciq/developer_key.der}"
if [[ ! -f $key ]]; then
    echo "Signing key not found at $key. See README.md (or set CIQ_KEY)." >&2
    exit 1
fi

dev="${DEVICE:-fr55}"
prg="bin/explorer.prg"
[[ $dev != fr55 ]] && prg="bin/explorer-$dev.prg"

mkdir -p bin
mc=("$sdk/bin/monkeyc" -f monkey.jungle -y "$key" -w)

start_sim() {
    if pgrep -f "^$sdk/bin/simulator" >/dev/null; then
        return
    fi
    if [[ -n ${CIQ_SIM_HIDDEN:-} ]] && command -v kwin_wayland >/dev/null; then
        # CIQ_SIM_HIDDEN=1 (KDE Plasma): run the simulator in a virtual KWin with its own D-Bus,
        # so it never appears on the desktop or takes focus. Good for tests.
        export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
        setsid env -u DBUS_SESSION_BUS_ADDRESS -u DISPLAY -u WAYLAND_DISPLAY dbus-run-session -- \
            kwin_wayland --virtual --socket ciq-sim --width 1400 --height 1100 --no-lockscreen \
            --no-global-shortcuts --no-kactivities --exit-with-session "$sdk/bin/simulator" \
            >bin/simulator.log 2>&1 </dev/null &
        sleep 8
        return
    fi
    # The shell may lack display variables; use the desktop session's Wayland socket.
    export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    if [[ -z ${WAYLAND_DISPLAY:-} && -z ${DISPLAY:-} ]]; then
        WAYLAND_DISPLAY="$(cd "$XDG_RUNTIME_DIR" && ls wayland-? 2>/dev/null | head -n1)"
        export WAYLAND_DISPLAY
    fi
    # Detach the simulator and send its noise to a log, so pipes from this script can close.
    setsid "$sdk/bin/connectiq" >bin/simulator.log 2>&1 </dev/null &
    sleep 6
}

products() {
    grep -o '<iq:product id="[^"]*"' manifest.xml | cut -d'"' -f2
}

case $mode in
    release|install)
        "${mc[@]}" -d "$dev" -o "$prg" -r
        ;;
    sim)
        "${mc[@]}" -d "$dev" -o "$prg"
        start_sim
        "$sdk/bin/monkeydo" "$prg" "$dev"
        ;;
    test)
        "${mc[@]}" -d "$dev" -o bin/explorer-test.prg --unit-test
        start_sim
        "$sdk/bin/monkeydo" bin/explorer-test.prg "$dev" -t
        ;;
    all)
        mkdir -p bin/all
        for p in $(products); do
            printf '%-24s' "$p"
            if out="$("${mc[@]}" -d "$p" -o "bin/all/$p.prg" -r 2>&1)"; then
                printf '%6s bytes\n' "$(stat -c %s "bin/all/$p.prg")"
            else
                echo "FAILED"
                echo "$out" | grep -v '^WARNING' >&2
                exit 1
            fi
        done
        ;;
    package)
        "${mc[@]}" -e -o bin/explorer.iq -r
        echo "Public release: upload bin/explorer.iq at https://apps.garmin.com/developer/ (see docs/STORE.md)."
        ;;
    beta)
        # A copy of the project with the beta app ID swapped into its manifest.
        prod_id="$(grep -o 'iq:application [^>]*id="[0-9a-f]*"' manifest.xml | grep -o '[0-9a-f]\{32\}')"
        rm -rf bin/beta-project
        mkdir -p bin/beta-project
        cp -r monkey.jungle source test device resources resources-* bin/beta-project/
        sed "s/$prod_id/$BETA_ID/" manifest.xml >bin/beta-project/manifest.xml
        "$sdk/bin/monkeyc" -f bin/beta-project/monkey.jungle -y "$key" -w -e -o bin/explorer-beta.iq -r
        echo "Beta: upload bin/explorer-beta.iq at https://apps.garmin.com/developer/ with \"Beta App\" ticked (see docs/STORE.md)."
        ;;
    demo)
        # A copy of the project with the demo code in, run as a watch app so a timer can redraw it.
        rm -rf bin/demo-project
        mkdir -p bin/demo-project
        cp -r monkey.jungle source test device demo resources resources-* bin/demo-project/
        sed -i -e 's/excludeAnnotations = demo/excludeAnnotations = nodemo/' \
            -e 's/^\(base\|fr55\)\.sourcePath = \(.*\)$/\1.sourcePath = \2;demo/' bin/demo-project/monkey.jungle
        # Its own app ID too, so the simulator doesn't run a cached copy of the face instead.
        sed -e 's/type="watchface"/type="watch-app"/' -e 's/id="[0-9a-f]\{32\}"/id="de30de30de30de30de30de30de30de30"/' \
            manifest.xml >bin/demo-project/manifest.xml
        "$sdk/bin/monkeyc" -f bin/demo-project/monkey.jungle -y "$key" -w -d "$dev" -o bin/explorer-demo.prg
        start_sim
        "$sdk/bin/monkeydo" bin/explorer-demo.prg "$dev"
        ;;
esac

if [[ $mode == install ]]; then
    dest="${GARMIN_APPS:-}"
    if [[ -z $dest ]]; then
        for d in /run/media/"$USER"/GARMIN/GARMIN/APPS /run/media/"$USER"/GARMIN/APPS; do
            [[ -d $d ]] && dest="$d" && break
        done
    fi
    if [[ -z $dest || ! -d $dest ]]; then
        echo "Watch not found. Plug it in (it mounts as GARMIN), or set GARMIN_APPS=/path/to/GARMIN/APPS." >&2
        exit 1
    fi
    # The face was called Sun Ring before; drop that copy so the watch doesn't list it twice.
    rm -f "$dest/sun-ring.prg"
    cp "$prg" "$dest/explorer.prg"
    sync
    echo "Copied to $dest/explorer.prg. Eject the watch, then pick Explorer as the watch face."
fi
