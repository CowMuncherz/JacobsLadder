#!/usr/bin/env python3
"""Turns a suit's design (assets/cards/suit-<name>.jpg) into a blank card template.

Usage: python3 tools/make_template.py olivebranch     (needs: pip install pillow)
Writes assets/cards/<name>_template.png at full size. The artwork is copied pixel for pixel;
only the white outside the rounded corners is removed, so the table shows through there.
"""
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw

CARDS = Path(__file__).resolve().parent.parent / "assets" / "cards"
RADIUS = 104  # Just inside the corners drawn in the design, so no white edge is left.
SMOOTH = 4    # The corners are drawn this many times larger, then reduced, for soft edges.


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    name = sys.argv[1]
    card = Image.open(CARDS / f"suit-{name}.jpg").convert("RGB")
    w, h = card.size
    mask = Image.new("L", (w * SMOOTH, h * SMOOTH), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, w * SMOOTH - 1, h * SMOOTH - 1), RADIUS * SMOOTH, fill=255)
    mask = mask.resize((w, h), Image.Resampling.BOX)

    # Paper is cream, so its blue is well below white. Any near-white left inside is a bad fit.
    white = card.getchannel("B").point(lambda b: 255 if b >= 249 else 0)
    corners = Image.new("L", (w, h), 0)
    for x in (0, w - RADIUS):
        for y in (0, h - RADIUS):
            corners.paste(255, (x, y, x + RADIUS, y + RADIUS))
    left = ImageChops.multiply(ImageChops.multiply(white, corners), mask).getbbox()
    if left:
        sys.exit(f"White corner still visible at {left}: increase RADIUS")

    card.putalpha(mask)
    out = CARDS / f"{name}_template.png"
    card.save(out, optimize=True)
    print(f"Wrote {out} ({w} x {h})")


main()
