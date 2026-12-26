#!/usr/bin/env python3
"""Makes the half-size copies of the cards that the table and the collection show.

Usage: python3 tools/make_small.py     (needs: pip install pillow)
Reads assets/cards/<suit>_<NN>.png and back.png, and writes assets/cards/small/<same name>.webp. The
full-size cards are loaded one at a time, for the large view, which keeps memory low on phones.
make_card.py and make_back.py do this themselves: run it only after changing a finished card by hand.
"""
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from PIL import Image

CARDS = Path(__file__).resolve().parent.parent / "assets" / "cards"


def save_small(path):
    small = CARDS / "small" / f"{path.stem}.webp"
    small.parent.mkdir(exist_ok=True)
    card = Image.open(path).convert("RGBA")
    card.resize((card.width // 2, card.height // 2), Image.Resampling.LANCZOS).save(small, lossless=True, method=6)
    return small


if __name__ == "__main__":
    cards = sorted(CARDS.glob("*_[01][0-9].png")) + [CARDS / "back.png"]
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(save_small, cards))
    print(f"Wrote {len(cards)} cards to {CARDS / 'small'}")
