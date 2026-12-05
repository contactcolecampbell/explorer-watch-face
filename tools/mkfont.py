#!/usr/bin/env python3
"""Make a 1-bit (no anti-aliasing) BMFont for the Connect IQ resource compiler.

    python3 -I tools/mkfont.py FONT.ttf HEIGHT OUT_BASENAME [CHARS] [--axes=600[,100]]

HEIGHT is the digit height in pixels. Writes OUT_BASENAME.fnt and OUT_BASENAME.png
(white glyphs on transparent). Only CHARS are included (default "0123456789:") to save memory.
Prints the stem width of "1" so strokes can be checked (they should be at least 5 px on MIP).
"""
import os
import sys
from PIL import Image, ImageDraw, ImageFont


AXES = None   # variable-font axis values, e.g. weight 600 for Oswald SemiBold


def font_for_height(path, height):
    size = height
    for _ in range(40):
        f = ImageFont.truetype(path, size)
        if AXES:
            f.set_variation_by_axes(AXES)
        _, y0, _, y1 = f.getbbox("0", anchor="ls")
        h = y1 - y0
        if h == height:
            return f
        size += 1 if h < height else -1
    return f


def render(font, ch):
    x0, y0, x1, y1 = font.getbbox(ch, anchor="ls")
    img = Image.new("L", (max(1, x1 - x0), max(1, y1 - y0)), 0)
    d = ImageDraw.Draw(img)
    d.fontmode = "1"   # no anti-aliasing
    d.text((-x0, -y0), ch, font=font, fill=255, anchor="ls")
    return img.point(lambda v: 255 if v >= 128 else 0), x0, y0


def stem_width(img):
    row = img.height // 2
    best = run = 0
    for x in range(img.width):
        run = run + 1 if img.getpixel((x, row)) else 0
        best = max(best, run)
    return best


def main():
    global AXES
    args = [a for a in sys.argv[1:] if not a.startswith("--axes=")]
    for a in sys.argv[1:]:
        if a.startswith("--axes="):
            AXES = [float(v) for v in a[len("--axes="):].split(",")]
    path, height, out = args[0], int(args[1]), args[2]
    chars = args[3] if len(args) > 3 else "0123456789:"
    font = font_for_height(path, height)
    glyphs = [(ch,) + render(font, ch) for ch in chars]
    top = min(g[3] for g in glyphs)          # highest glyph top, relative to the baseline
    bottom = max(g[3] + g[1].height for g in glyphs)
    pad = 1
    width = sum(g[1].width + pad for g in glyphs)
    atlas = Image.new("RGBA", (width, bottom - top), (0, 0, 0, 0))
    lines = []
    x = 0
    for ch, img, x0, y0 in glyphs:
        white = Image.new("RGBA", img.size, (255, 255, 255, 255))
        atlas.paste(white, (x, 0), img)
        lines.append(f"char id={ord(ch)} x={x} y=0 width={img.width} height={img.height} "
                     f"xoffset={x0} yoffset={y0 - top} xadvance={round(font.getlength(ch))} page=0 chnl=15")
        x += img.width + pad
    # Re-pack so each glyph sits at y=0 in the atlas but keeps its yoffset.
    name = os.path.basename(out)
    with open(out + ".fnt", "w") as f:
        f.write(f'info face="{name}" size={height} bold=0 italic=0 charset="" unicode=1 stretchH=100 '
                f'smooth=0 aa=1 padding=0,0,0,0 spacing={pad},0\n')
        f.write(f"common lineHeight={bottom - top} base={-top} scaleW={atlas.width} scaleH={atlas.height} "
                f"pages=1 packed=0\n")
        f.write(f'page id=0 file="{name}.png"\n')
        f.write(f"chars count={len(glyphs)}\n")
        f.write("\n".join(lines) + "\n")
    atlas.save(out + ".png")
    one = next((g[1] for g in glyphs if g[0] == "1"), None)
    stem = stem_width(one) if one else 0
    print(f"{name}: {len(glyphs)} glyphs, atlas {atlas.width}x{atlas.height}, stem of '1' = {stem} px")


if __name__ == "__main__":
    main()
