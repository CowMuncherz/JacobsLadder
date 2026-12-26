#!/usr/bin/env python3
"""Turns the card back painting (assets/cards/card_back.jpg) into the back the game uses.

Usage: python3 tools/make_back.py     (needs: pip install pillow)
Writes assets/cards/back.png, the same size and with the same rounded corners as the finished cards.
The painting shows a card lying on a grey surface: the surface and the card's shadow are cut away.
Its bottom corners are rounder than the game's, so the slivers of shadow there are filled with paper.
"""
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageStat

CARDS = Path(__file__).resolve().parent.parent / "assets" / "cards"
CARD = (61, 58, 1637, 2467)  # The card within the painting: left, top, right, bottom.
GAME_SIZE = (848, 1264)      # As in make_card.py.
PAINTED_RADIUS = 122         # Just inside the roundest corner in the painting.
RADIUS = 52                  # As in make_template.py, at half size.
SMOOTH = 4                   # The corners are drawn this many times larger, then reduced, for soft edges.


def rounded(size, radius):
    """A mask of a card with rounded corners, with soft edges."""
    w, h = size[0] * SMOOTH, size[1] * SMOOTH
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius * SMOOTH, fill=255)
    return mask.resize(size, Image.Resampling.BOX)


def main():
    w, h = GAME_SIZE
    # The painted card is 2.5% taller than the game's shape, too little to notice once fitted to it.
    card = Image.open(CARDS / "card_back.jpg").convert("RGB").crop(CARD)
    strip = card.crop((200, card.height - 30, card.width - 200, card.height - 5))
    paper = Image.new("RGB", card.size, tuple(round(v) for v in ImageStat.Stat(strip).mean))
    card = Image.composite(card, paper, rounded(card.size, PAINTED_RADIUS))
    card = card.resize(GAME_SIZE, Image.Resampling.LANCZOS)
    mask = rounded(GAME_SIZE, RADIUS)

    # The border is near-white paper, so anything darker along the edge is surface or shadow.
    dark = card.getchannel("B").point(lambda b: 255 if b < 205 else 0)
    ImageDraw.Draw(dark).rounded_rectangle((5, 5, w - 6, h - 6), RADIUS, fill=0)
    left = ImageChops.multiply(dark, mask.point(lambda a: 255 if a > 127 else 0))
    if left.getbbox():
        sys.exit(f"Surface still visible on {left.histogram()[255]} pixels within {left.getbbox()}: adjust CARD")

    card.putalpha(mask)
    out = CARDS / "back.png"
    card.save(out, optimize=True)
    print(f"Wrote {out} ({w} x {h})")


main()
