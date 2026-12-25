#!/usr/bin/env python3
"""Builds finished cards: suit template + painting + number + verse.

Usage: python3 tools/make_card.py <suit> <number> [number ...]     (needs: pip install pillow numpy)
Example: python3 tools/make_card.py olivebranch 1 2

Writes assets/cards/<suit>_<NN>.png, which the game uses in place of the placeholder SVG.
Reads from assets/cards: <suit>_template.png (from make_template.py), suit_<suit>_card<NN>art.jpg
and card_verses.txt. The painting goes behind the gold lines and the wheat inside the arch.
"""
import re
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

CARDS = Path(__file__).resolve().parent.parent / "assets" / "cards"
FONTS = Path("/usr/share/fonts/noto")
NUMBER_FONT = FONTS / "NotoSerif-Bold.ttf"
VERSE_FONT = FONTS / "NotoSerif-Italic.ttf"
REFERENCE_FONT = FONTS / "NotoSerif-Bold.ttf"

# Positions on the 1696 x 2528 template (left, top, right, bottom).
CHANNEL = (848, 243)                  # A point between the arch's two gold lines.
PICTURE = (240, 250, 1456, 1988)      # The arch opening, reaching just under its inner line.
PANEL = (275, 2118, 1425, 2368)       # Text area of the name panel.
NUMBER = (70, 66, 366, 334)           # Top-left corner, above the olive sprig.
GREEN, BROWN = "#33452b", "#4a3517"
GAME_WIDTH = 848                      # Half size: sharp on screen without wasting memory.


def verse(number):
    """Returns (text, reference) from card_verses.txt, a tab-separated table."""
    for line in (CARDS / "card_verses.txt").read_text(encoding="utf-8").splitlines()[1:]:
        cells = line.split("\t")
        if cells[0].strip() == str(number):
            text = cells[3].strip().strip('"')
            return f"\u201c{text}\u201d", re.sub(r"\s*\(.*\)", "", cells[2]).strip()
    sys.exit(f"No verse for card {number}")


def arch_mask(ink):
    """White inside the arch, found from the closed gap between its two gold lines."""
    gap = Image.fromarray(np.where(ink > 0.25, 0, 255).astype("uint8")).copy()  # A copy, as array images are read-only.
    ImageDraw.floodfill(gap, CHANNEL, 128)
    walls = Image.fromarray(np.where(np.asarray(gap) == 128, 255, 0).astype("uint8")).copy()
    ImageDraw.floodfill(walls, (0, 0), 255)
    inside = walls.point(lambda v: 255 - v)
    share = np.asarray(inside).mean() / 255
    if not 0.40 < share < 0.50:
        sys.exit(f"Could not find the arch (area {share:.2f})")
    return inside.filter(ImageFilter.MinFilter(7)).filter(ImageFilter.GaussianBlur(1))


def place_picture(card, art):
    rgb = np.asarray(card.convert("RGB")).astype(float)
    # Ink is whatever is darker or more golden than the paper around it.
    paper = np.asarray(card.convert("RGB").resize((106, 158), Image.Resampling.BOX)
                       .filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(3))
                       .resize(card.size, Image.Resampling.BICUBIC)).astype(float)
    ink = np.clip(((paper - rgb)[..., 2] - 14) / 50, 0, 1)
    mask = np.asarray(arch_mask(ink)) / 255
    x0, y0, x1, y1 = PICTURE
    layer = Image.new("RGB", card.size)
    layer.paste(ImageOps.fit(art, (x1 - x0, y1 - y0), Image.Resampling.LANCZOS), (x0, y0))
    amount = (mask * (1 - ink))[..., None]
    out = Image.fromarray((rgb * (1 - amount) + np.asarray(layer) * amount).round().astype("uint8"))
    out.putalpha(card.getchannel("A"))
    return out


def fitted(draw, lines, path, width, limit):
    """Largest font, up to limit, at which every line fits the width."""
    size = limit
    while max(draw.textlength(s, ImageFont.truetype(path, size)) for s in lines) > width:
        size -= 1
    return ImageFont.truetype(path, size)


def draw_number(card, text):
    draw = ImageDraw.Draw(card)
    x0, y0, x1, y1 = NUMBER
    size = 700
    while True:
        font = ImageFont.truetype(NUMBER_FONT, size)
        box = draw.textbbox((0, 0), text, font)
        if box[2] - box[0] <= x1 - x0 and box[3] - box[1] <= y1 - y0:
            break
        size -= 2
    at = ((x0 + x1 - box[0] - box[2]) / 2, (y0 + y1 - box[1] - box[3]) / 2)
    draw.text(at, text, GREEN, font)


def draw_verse(card, text, reference):
    draw = ImageDraw.Draw(card)
    x0, y0, x1, y1 = PANEL
    words = text.split()
    splits = [[" ".join(words[:i]), " ".join(words[i:])] for i in range(1, len(words))]
    lines = min(splits, key=lambda s: max(draw.textlength(t, ImageFont.truetype(VERSE_FONT, 50)) for t in s))
    font = fitted(draw, lines, VERSE_FONT, x1 - x0, 78)
    small = fitted(draw, [reference], REFERENCE_FONT, x1 - x0, 50)
    step = font.size * 1.12
    height = step * len(lines) + small.size * 1.3
    y = (y0 + y1 - height) / 2
    middle = (x0 + x1) / 2
    for s in lines:
        draw.text((middle, y + step / 2), s, BROWN, font, anchor="mm")
        y += step
    draw.text((middle, y + small.size * 0.75), reference, GREEN, small, anchor="mm")


def build(suit, number):
    card = Image.open(CARDS / f"{suit}_template.png")
    art = Image.open(CARDS / f"suit_{suit}_card{number:02d}art.jpg").convert("RGB")
    card = place_picture(card, art)
    draw_number(card, str(number))
    draw_verse(card, *verse(number))
    return card


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    for number in map(int, sys.argv[2:]):
        result = build(sys.argv[1], number)
        size = (GAME_WIDTH, round(GAME_WIDTH * result.height / result.width))
        out = CARDS / f"{sys.argv[1]}_{number:02d}.png"
        result.resize(size, Image.Resampling.LANCZOS).save(out, optimize=True)
        print(f"Wrote {out} ({size[0]} x {size[1]})")
