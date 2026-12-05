#!/usr/bin/env bash
# Regenerate the clock fonts and launcher icons for every screen size, from fonts-src/ and
# tools/mkicon.py. Needs Python 3 with Pillow. The output is committed, so run this only after
# changing a font, a size or the icon.
#
# The face is designed on the Forerunner 55's 208 px screen (resources/). Bigger screens get
# fonts scaled by width / 208 in resources-round-WxH/, which the resource compiler picks by
# screen size. Launcher icon sizes come from each device's compiler.json.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")/.."

ascii="$(python3 -I -c 'print("".join(chr(c) for c in range(32, 127)))')"

fonts() {   # fonts <dir> <screen width>
    local dir=$1 w=$2
    mkdir -p "$dir/fonts"
    px() { python3 -I -c "print(round($1 * $w / 208))"; }
    python3 -I tools/mkfont.py "fonts-src/oswald/Oswald[wght].ttf" "$(px 58)" "$dir/fonts/time_oswald" --axes=600
    python3 -I tools/mkfont.py fonts-src/barlowcondensed/BarlowCondensed-ExtraBold.ttf "$(px 58)" "$dir/fonts/time_barlow"
    python3 -I tools/mkfont.py fonts-src/firasanscondensed/FiraSansCondensed-ExtraBold.ttf "$(px 54)" "$dir/fonts/time_fira"
    python3 -I tools/mkfont.py "fonts-src/leaguegothic/LeagueGothic[wdth].ttf" "$(px 58)" "$dir/fonts/time_league"
    # Countdown line and data fields: printable ASCII plus the degree sign for temperatures.
    python3 -I tools/mkfont.py "fonts-src/oswald/Oswald[wght].ttf" "$(px 14)" "$dir/fonts/small_oswald" "$ascii°" --axes=700
    [[ $dir == resources ]] || cp resources/fonts/fonts.xml "$dir/fonts/fonts.xml"
}

icon() {   # icon <dir> <size>
    mkdir -p "$1/drawables"
    python3 -I tools/mkicon.py "$2" "$1/drawables/launcher_icon.png"
    [[ $1 == resources ]] || cp resources/drawables/drawables.xml "$1/drawables/drawables.xml"
}

fonts resources 208
for w in 218 240 260 280; do
    fonts "resources-round-${w}x${w}" "$w"
done

# Most watches use a 40 px icon; these are the exceptions.
icon resources 40
icon resources-round-208x208 35
for d in vivoactive4s legacysagarey legacyherocaptainmarvel; do
    icon "resources-$d" 30
done
for d in vivoactive4 legacyherofirstavenger legacysagadarthvader; do
    icon "resources-$d" 35
done
