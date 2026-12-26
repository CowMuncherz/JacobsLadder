#!/usr/bin/env python3
"""Builds finished cards: suit template + painting + number + suit symbol + verse.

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
from make_small import save_small

CARDS = Path(__file__).resolve().parent.parent / "assets" / "cards"
FONTS = Path("/usr/share/fonts/noto")
NUMBER_FONT = FONTS / "NotoSerif-Bold.ttf"
VERSE_FONT = FONTS / "NotoSerif-Italic.ttf"
REFERENCE_FONT = FONTS / "NotoSerif-Bold.ttf"

# Positions are pixels on that suit's template (left, top, right, bottom).
#   channel  a point between the arch's two gold lines, if the arch is two thin lines
#   opening  or a point inside the arch, if the arch is a solid band
#   pockets  points in the gaps that stems close off from the rest of a solid arch's opening
#   picture  the arch opening, reaching just under its inner line
#   panel    text area of the name panel
#   number   top-left corner, above the first decoration
#   symbol   a drawing on the template to copy, enlarged, to the top-right corner opposite the number;
#            without one, a cross is painted there
#   stem     an outline around a part of that drawing to leave out
#   clear    boxes around drawings to paint over with paper, which is copied from directly above each box
#   colour   number and verse reference
DESIGNS = {
    "olivebranch": {
        "channel": (848, 243), "picture": (240, 250, 1456, 1988), "panel": (275, 2118, 1425, 2368),
        "number": (70, 66, 366, 334), "symbol": (1408, 350, 1592, 580),
        "clear": [(100, 344, 284, 573), (1412, 344, 1596, 573)], "colour": "#33452b"},
    "pomegranate": {
        "opening": (832, 1000), "picture": (264, 266, 1400, 1750), "panel": (235, 2050, 1430, 2325),
        "number": (70, 50, 366, 280), "symbol": (1330, 304, 1442, 425), "stem": [(1354, 411), (1364, 417), (1372, 420), (1380, 422), (1380, 426), (1354, 426)],
        "colour": "#7d1a2e"},
    "cross": {
        "opening": (832, 1000), "pockets": [(683, 317), (1080, 367), (1225, 512), (437, 515), (1308, 1212),
                                            (355, 1265), (1308, 1741), (356, 1754)],
        "picture": (344, 278, 1320, 1826), "panel": (285, 2035, 1379, 2250),
        "number": (70, 50, 366, 280), "colour": "#1f3a73"},
    "crown": {
        "opening": (832, 1000), "picture": (340, 230, 1324, 1718), "panel": (290, 1955, 1374, 2275),
        "number": (70, 50, 366, 280), "symbol": (1459, 1186, 1589, 1290), "colour": "#7a4a08"},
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
            text = re.sub(r"\s*\(or alt.*\)$", "", cells[3].strip())  # An alternative verse noted in the list.
            text = text.strip('"').replace("'", "\u2019")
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


def opening_amount(rgb, ink, points):
    """How much painting shows at each pixel of a solid arch: all of it on the paper reached from
    the points inside, fading out under the outline and the leaves around it."""
    paper = Image.fromarray(np.where(rgb.min(axis=2) > 200, 255, 0).astype("uint8")).copy()
    for point in points:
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
        amount = opening_amount(rgb, ink, [design["opening"], *design.get("pockets", [])])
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


def painted_cross():
    """A cross painted like the arch: watercolour blue inside a gold band with brown outlines."""
    w, h, big = 160, 228, 4  # Drawn larger, then reduced, for smooth edges.
    arm, bar, flare = w * 0.13, h * 0.34, w * 0.05  # Half width of an arm, height of the crossbar, widening at the ends.
    cx = w / 2
    points = [(cx - arm - flare, 0), (cx + arm + flare, 0), (cx + arm, bar - arm), (w, bar - arm - flare),
              (w, bar + arm + flare), (cx + arm, bar + arm), (cx + arm + flare, h), (cx - arm - flare, h),
              (cx - arm, bar + arm), (0, bar + arm + flare), (0, bar - arm - flare), (cx - arm, bar - arm)]
    pad = 8
    shape = Image.new("L", ((w + 2 * pad) * big, (h + 2 * pad) * big), 0)
    ImageDraw.Draw(shape).polygon([((x + pad) * big, (y + pad) * big) for x, y in points], fill=255)
    size = (w + 2 * pad, h + 2 * pad)
    # Soft blotches, always the same, so every card gets the same cross.
    noise = Image.fromarray(np.random.default_rng(7).integers(0, 256, (14, 10), dtype="uint8"))
    shade = np.asarray(noise.resize(size, Image.Resampling.BICUBIC))[..., None] / 255
    blue = Image.fromarray((np.array([38, 70, 134]) * (1 - shade) + np.array([82, 122, 186]) * shade).astype("uint8"))
    layers = [(0, "#5f431f"), (3, "#d9b577"), (10, "#2b2a35"), (12.5, blue)]  # Pixels in from the edge, and paint.
    cross = Image.new("RGBA", size)
    done = 0
    for inset, paint in layers:
        while done < inset * big:  # Small steps: one wide filter gives the same shape but is very slow.
            shape = shape.filter(ImageFilter.MinFilter(5))
            done += 2
        mask = shape.resize(size, Image.Resampling.BOX)
        layer = paint if isinstance(paint, Image.Image) else Image.new("RGB", size, paint)
        cross.paste(layer, (0, 0), mask if inset else None)
        if not inset:
            cross.putalpha(mask)
    return cross


def cut_out(template, box, stem=None):
    """The drawing in the middle of the box, without the paper or anything else around it."""
    piece = template.convert("RGB").crop(box)
    rgb = np.asarray(piece).astype(float)
    paper = np.median(np.concatenate([rgb[:6, :6], rgb[:6, -6:]]).reshape(-1, 3), axis=0)
    ink = np.clip((np.abs(rgb - paper).max(axis=2) - 14) / 40, 0, 1)
    if stem:
        cut = Image.new("L", piece.size, 0)
        ImageDraw.Draw(cut).polygon([(x - box[0], y - box[1]) for x, y in stem], fill=255)
        ink[np.asarray(cut) > 0] = 0
    parts = Image.fromarray(np.where(ink > 0.5, 255, 0).astype("uint8")).copy()
    ys, xs = np.nonzero(np.asarray(parts))
    nearest = np.argmin((xs - piece.width / 2) ** 2 + (ys - piece.height / 2) ** 2)
    ImageDraw.floodfill(parts, (int(xs[nearest]), int(ys[nearest])), 128)
    drawing = parts.point(lambda v: 255 if v == 128 else 0)
    # Pale highlights inside the drawing belong to it: only paper reached from the edge is left out.
    around = ImageOps.expand(drawing, 1, 0)
    ImageDraw.floodfill(around, (0, 0), 64)
    solid = around.crop((1, 1, piece.width + 1, piece.height + 1)).point(lambda v: 0 if v == 64 else 255)
    edge = np.asarray(solid.filter(ImageFilter.MaxFilter(3))) / 255
    alpha = np.maximum(np.asarray(solid.filter(ImageFilter.MinFilter(3))) / 255, edge * ink)
    piece.putalpha(Image.fromarray((alpha * 255).round().astype("uint8")))
    return piece.crop(solid.getbbox())


def clear_drawing(card, box):
    """Covers the box with the paper just above it, tinted to match the paper around the box."""
    x0, y0, x1, y1 = box
    w, h, soft = x1 - x0, y1 - y0, 5  # Soft is how far the patch fades in from its edges.
    old = np.asarray(card.convert("RGB").crop(box)).astype(float)
    new = np.asarray(card.convert("RGB").crop((x0, y0 - h, x1, y0))).astype(float)
    ys, xs = np.mgrid[0:h, 0:w]
    inset = np.minimum.reduce([xs, ys, w - 1 - xs, h - 1 - ys])
    # The paper's shade drifts across the card: measure that along the border and spread it evenly over the patch.
    border = inset < soft
    slope = np.stack([xs, ys, np.ones((h, w))], axis=-1)
    tint = np.linalg.lstsq(slope[border], (old - new)[border], rcond=None)[0]
    amount = np.clip((inset + 1) / (soft + 1), 0, 1)[..., None]
    patch = old * (1 - amount) + (new + slope @ tint) * amount
    card.paste(Image.fromarray(patch.round().clip(0, 255).astype("uint8")), (x0, y0))


def draw_symbol(card, symbol, design):
    """Puts the suit symbol in the top-right corner, in a space that mirrors the number's."""
    x0, y0, x1, y1 = design["number"]
    scale = min((x1 - x0) / symbol.width, (y1 - y0) / symbol.height)
    symbol = symbol.resize((round(symbol.width * scale), round(symbol.height * scale)), Image.Resampling.LANCZOS)
    middle = card.width - (x0 + x1) / 2
    card.paste(symbol, (round(middle - symbol.width / 2), round((y0 + y1 - symbol.height) / 2)), symbol)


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
    symbol = cut_out(card, design["symbol"], design.get("stem")) if "symbol" in design else painted_cross()
    for box in design.get("clear", []):  # After the symbol is copied, as it may be one of these drawings.
        clear_drawing(card, box)
    card = place_picture(card, art, design)
    draw_number(card, str(number), design)
    draw_symbol(card, symbol, design)
    draw_verse(card, *verse(suit, number), design)
    return card


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in DESIGNS:
        sys.exit(__doc__)
    for number in map(int, sys.argv[2:]):
        result = build(sys.argv[1], number)
        out = CARDS / f"{sys.argv[1]}_{number:02d}.png"
        result.resize(GAME_SIZE, Image.Resampling.LANCZOS).save(out, optimize=True)
        save_small(out)
        print(f"Wrote {out} ({GAME_SIZE[0]} x {GAME_SIZE[1]})")
