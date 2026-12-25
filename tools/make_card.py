#!/usr/bin/env python3
"""Builds finished cards: suit template + painting + number + verse.

Usage: python3 tools/make_card.py <suit> <number> [number ...]     (needs: pip install pillow numpy)
Example: python3 tools/make_card.py olivebranch 1 2

Writes assets/cards/<suit>_<NN>.png, which the game uses in place of the placeholder SVG.
Reads from assets/cards: <suit>_template.png (from make_template.py), suit_<suit>_card<NN>art.jpg
and card_verses-<suit>.txt, or card_verses.txt if there is none. The painting goes behind
anything drawn over the arch opening, such as wheat or leaves.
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

# Positions are pixels on that suit's template (left, top, right, bottom).
#   channel  a point between the arch's two gold lines, if the arch is two thin lines
#   opening  or a point inside the arch, if the arch is a solid band
#   picture  the arch opening, reaching just under its inner line
#   panel    text area of the name panel
#   number   top-left corner, above the first decoration
#   colour   number and verse reference
DESIGNS = {
    "olivebranch": {
        "channel": (848, 243), "picture": (240, 250, 1456, 1988), "panel": (275, 2118, 1425, 2368),
        "number": (70, 66, 366, 334), "colour": "#33452b"},
    "pomegranate": {
        "opening": (832, 1000), "picture": (264, 266, 1400, 1750), "panel": (235, 2050, 1430, 2325),
        "number": (70, 50, 366, 280), "colour": "#7d1a2e"},
}
BROWN = "#4a3517"
GAME_SIZE = (848, 1264)               # Half size: sharp on screen without wasting memory.


def verse(suit, number):
    """Returns (text, reference) from the suit's verse list, a tab-separated table."""
    path = CARDS / f"card_verses-{suit}.txt"
    if not path.exists():
        path = CARDS / "card_verses.txt"
    for line in path.read_text(encoding="utf-8").splitlines()[1:]:
        cells = line.split("\t")
        if cells[0].strip() == str(number):
            text = cells[3].strip().strip('"').replace("'", "\u2019")
            return f"\u201c{text}\u201d", re.sub(r"\s*\(.*\)", "", cells[2]).strip()
    sys.exit(f"No verse for card {number}")


def arch_mask(ink, channel):
    """White inside the arch, found from the closed gap between its two gold lines."""
    gap = Image.fromarray(np.where(ink > 0.25, 0, 255).astype("uint8")).copy()  # A copy, as array images are read-only.
    ImageDraw.floodfill(gap, channel, 128)
    walls = Image.fromarray(np.where(np.asarray(gap) == 128, 255, 0).astype("uint8")).copy()
    ImageDraw.floodfill(walls, (0, 0), 255)
    inside = walls.point(lambda v: 255 - v)
    share = np.asarray(inside).mean() / 255
    if not 0.40 < share < 0.50:
        sys.exit(f"Could not find the arch (area {share:.2f})")
    return inside.filter(ImageFilter.MinFilter(7)).filter(ImageFilter.GaussianBlur(1))


def opening_amount(rgb, ink, point):
    """How much painting shows at each pixel of a solid arch: all of it on the paper reached from
    a point inside, fading out under the outline and the leaves around it."""
    paper = Image.fromarray(np.where(rgb.min(axis=2) > 200, 255, 0).astype("uint8")).copy()
    ImageDraw.floodfill(paper, point, 128)
    inside = paper.point(lambda v: 255 if v == 128 else 0)
    # Specks of paper texture inside the opening are not drawing: close them.
    inside = inside.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    share = np.asarray(inside).mean() / 255
    if not 0.30 < share < 0.50:
        sys.exit(f"Could not find the arch (area {share:.2f})")
    core = np.asarray(inside.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(1))) / 255
    edge = np.asarray(inside.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1))) / 255
    return np.maximum(core, edge * (1 - ink))


def place_picture(card, art, design):
    rgb = np.asarray(card.convert("RGB")).astype(float)
    # Ink is whatever is darker or more golden than the paper around it.
    paper = np.asarray(card.convert("RGB").resize((106, 158), Image.Resampling.BOX)
                       .filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(3))
                       .resize(card.size, Image.Resampling.BICUBIC)).astype(float)
    ink = np.clip(((paper - rgb)[..., 2] - 14) / 50, 0, 1)
    if "channel" in design:
        amount = np.asarray(arch_mask(ink, design["channel"])) / 255 * (1 - ink)
    else:
        amount = opening_amount(rgb, ink, design["opening"])
    amount = amount[..., None]
    x0, y0, x1, y1 = design["picture"]
    layer = Image.new("RGB", card.size)
    layer.paste(ImageOps.fit(art, (x1 - x0, y1 - y0), Image.Resampling.LANCZOS), (x0, y0))
    out = Image.fromarray((rgb * (1 - amount) + np.asarray(layer) * amount).round().astype("uint8"))
    out.putalpha(card.getchannel("A"))
    return out


def fitted(draw, lines, path, width, limit):
    """Largest font, up to limit, at which every line fits the width."""
    size = limit
    while max(draw.textlength(s, ImageFont.truetype(path, size)) for s in lines) > width:
        size -= 1
    return ImageFont.truetype(path, size)


def draw_number(card, text, design):
    draw = ImageDraw.Draw(card)
    x0, y0, x1, y1 = design["number"]
    size = 700
    while True:
        font = ImageFont.truetype(NUMBER_FONT, size)
        box = draw.textbbox((0, 0), text, font)
        if box[2] - box[0] <= x1 - x0 and box[3] - box[1] <= y1 - y0:
            break
        size -= 2
    at = ((x0 + x1 - box[0] - box[2]) / 2, (y0 + y1 - box[1] - box[3]) / 2)
    draw.text(at, text, design["colour"], font)


def draw_verse(card, text, reference, design):
    draw = ImageDraw.Draw(card)
    x0, y0, x1, y1 = design["panel"]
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
    draw.text((middle, y + small.size * 0.75), reference, design["colour"], small, anchor="mm")


def build(suit, number):
    design = DESIGNS[suit]
    card = Image.open(CARDS / f"{suit}_template.png")
    art = Image.open(CARDS / f"suit_{suit}_card{number:02d}art.jpg").convert("RGB")
    card = place_picture(card, art, design)
    draw_number(card, str(number), design)
    draw_verse(card, *verse(suit, number), design)
    return card


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in DESIGNS:
        sys.exit(__doc__)
    for number in map(int, sys.argv[2:]):
        result = build(sys.argv[1], number)
        out = CARDS / f"{sys.argv[1]}_{number:02d}.png"
        result.resize(GAME_SIZE, Image.Resampling.LANCZOS).save(out, optimize=True)
        print(f"Wrote {out} ({GAME_SIZE[0]} x {GAME_SIZE[1]})")
