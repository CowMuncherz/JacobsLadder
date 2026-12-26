#!/usr/bin/env python3
"""Turns the card back painting (assets/cards/card_back.jpg) into the back the game uses.

Usage: python3 tools/make_back.py     (needs: pip install pillow)
Writes assets/cards/back.png, the same size and with the same rounded corners as the finished cards.
The painting is a card that fills the picture, with white outside its corners. Those corners are a little
rounder than the game's, so the slivers of white left inside are filled with the colour of the border.
"""
import sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageStat
from make_small import save_small

CARDS = Path(__file__).resolve().parent.parent / "assets" / "cards"
GAME_SIZE = (848, 1264)      # As in make_card.py.
PAINTED_RADIUS = 66          # Just inside the roundest corner in the painting, at game size.
RADIUS = 52                  # As in make_template.py, at half size.
SMOOTH = 4                   # The corners are drawn this many times larger, then reduced, for soft edges.


def rounded(radius):
    """A mask of a card with rounded corners, with soft edges."""
    w, h = GAME_SIZE[0] * SMOOTH, GAME_SIZE[1] * SMOOTH
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, w - 1, h - 1), radius * SMOOTH, fill=255)
    return mask.resize(GAME_SIZE, Image.Resampling.BOX)


def main():
    w, h = GAME_SIZE
    card = Image.open(CARDS / "card_back.jpg").convert("RGB")
    if abs(card.width / card.height - w / h) > 0.01:
        sys.exit(f"The painting is {card.width} x {card.height}, not the shape of a card: crop it first")
    if card.size != GAME_SIZE:
        card = card.resize(GAME_SIZE, Image.Resampling.LANCZOS)

    border = tuple(round(v) for v in ImageStat.Stat(card.crop((100, 3, w - 100, 12))).mean)
    fill = Image.new("RGB", GAME_SIZE, border)
    card = Image.composite(card, fill, rounded(PAINTED_RADIUS))
    mask = rounded(RADIUS)

    # The outer edge should be all border. Anything else there is background around the card.
    odd = ImageChops.difference(card, fill).convert("L").point(lambda d: 255 if d > 60 else 0)
    ImageDraw.Draw(odd).rounded_rectangle((5, 5, w - 6, h - 6), RADIUS, fill=0)
    left = ImageChops.multiply(odd, mask.point(lambda a: 255 if a > 127 else 0)).getbbox()
    if left:
        sys.exit(f"Background still visible within {left}: crop the painting or increase PAINTED_RADIUS")

    card.putalpha(mask)
    out = CARDS / "back.png"
    card.save(out, optimize=True)
    save_small(out)
    print(f"Wrote {out} ({w} x {h})")


main()
