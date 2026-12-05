#!/usr/bin/env python3
"""Draw the launcher icon: a thin sky ring with a sun on it, in the 8 pure colours every
supported watch can show.

    python3 -I tools/mkicon.py [SIZE] [OUT.png]

SIZE is the launcher icon size from the device's compiler.json (default 35, the Forerunner 55).
"""
import math
import sys
from PIL import Image, ImageDraw

size = int(sys.argv[1]) if len(sys.argv) > 1 else 35
out = sys.argv[2] if len(sys.argv) > 2 else "resources/drawables/launcher_icon.png"
k = size / 35.0   # the design is drawn on a 35 px grid


def s(v):
    return round(v * k)


img = Image.new("RGB", (size, size), (0, 0, 0))
d = ImageDraw.Draw(img)
box = (s(2), s(2), size - 1 - s(2), size - 1 - s(2))
ring = max(2, s(3))
d.ellipse(box, outline=(0, 0, 255), width=ring)                         # night
d.arc(box, start=160, end=380, fill=(0, 255, 255), width=ring)          # day (PIL: clockwise from 3 o'clock)
c = (size - 1) / 2.0
r = 15 * k
a = math.radians(-60)
x, y = c + r * math.cos(a), c + r * math.sin(a)
sun = 4 * k
d.ellipse((x - sun, y - sun, x + sun, y + sun), fill=(255, 255, 0), outline=(0, 0, 0))
img.save(out)
