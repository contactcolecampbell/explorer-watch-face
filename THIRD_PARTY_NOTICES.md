# Third-party notices

Explorer's own code is under the MIT licence (`LICENSE`). These parts come from other projects and
keep their own licences.

## suncalc (sun position maths)

`source/SolarCalc.mc` ports the sun equations of [suncalc](https://github.com/mourner/suncalc).

```
Copyright (c) 2014, Vladimir Agafonkin
All rights reserved.

Redistribution and use in source and binary forms, with or without modification, are
permitted provided that the following conditions are met:

   1. Redistributions of source code must retain the above copyright notice, this list of
      conditions and the following disclaimer.

   2. Redistributions in binary form must reproduce the above copyright notice, this list
      of conditions and the following disclaimer in the documentation and/or other materials
      provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND ANY
EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE
COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE
GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED
AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## Fonts (SIL Open Font License 1.1)

The clock and countdown fonts in `resources/fonts/` and `resources-round-*/fonts/` are 1-bit
bitmap versions of these fonts, made with `tools/mkfont.py`. They are Modified Versions under the
SIL Open Font License 1.1 and stay under that licence. The original font files and their full
licence texts are in `fonts-src/`.

| Font | Copyright | Licence |
|---|---|---|
| Oswald | Copyright 2016 The Oswald Project Authors (https://github.com/googlefonts/OswaldFont) | `fonts-src/oswald/OFL.txt` |
| League Gothic | Copyright 2010 The League Gothic Project Authors (https://github.com/theleagueof/league-gothic) | `fonts-src/leaguegothic/OFL.txt` |
| Barlow Condensed | Copyright 2017 The Barlow Project Authors (https://github.com/jpt/barlow) | `fonts-src/barlowcondensed/OFL.txt` |
| Fira Sans Condensed | Digitized data copyright 2012-2018: The Mozilla Foundation, Telefonica S.A., Carrois Corporate GbR and bBox Type GmbH | `fonts-src/firasanscondensed/OFL.txt` |

None of these fonts declares a Reserved Font Name.

## Garmin

Garmin, Forerunner, fēnix and the other watch names are trademarks of Garmin Ltd. or its
subsidiaries. Explorer is not made or endorsed by Garmin. Building it needs the Connect IQ SDK,
which has its own licence agreement and is not part of this repository.
