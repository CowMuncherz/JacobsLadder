#!/usr/bin/env python3
"""Generates the placeholder card art (Milestone 1).

Usage: python3 tools/make_cards.py [font.ttf]     (needs: pip install fonttools)
Text is written as outlines because Godot's SVG importer does not render fonts.
Artwork area is 250 x 350. The strip y < 108 is reserved for rank and suit.
"""
import sys
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.boundsPen import BoundsPen

FONT = sys.argv[1] if len(sys.argv) > 1 else "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
ROOT = Path(__file__).resolve().parent.parent / "assets"
font = TTFont(FONT); glyphs = font.getGlyphSet(); cmap = font.getBestCmap()

# name: (colour, KJV reference, icon drawn in white in a 100 x 100 box; {c} = colour)
SUITS = {
    "olivebranch": ("#3d5a2a", "GENESIS 8:11",
        '<g transform="translate(9 5) scale(.84)"><path d="M28 92C34 66 48 42 70 20" fill="none" stroke="#fff" stroke-width="4.5" stroke-linecap="round"/>'
        '<path transform="translate(38 72) rotate(185) scale(1)" d="M0 0C6 -11 22 -13 34 0C22 9 8 9 0 0Z"/>'
        '<path transform="translate(42 65) rotate(-5) scale(1)" d="M0 0C6 -11 22 -13 34 0C22 9 8 9 0 0Z"/>'
        '<path transform="translate(45 54) rotate(205) scale(1)" d="M0 0C6 -11 22 -13 34 0C22 9 8 9 0 0Z"/>'
        '<path transform="translate(50 46) rotate(10) scale(1)" d="M0 0C6 -11 22 -13 34 0C22 9 8 9 0 0Z"/>'
        '<path transform="translate(55 37) rotate(222) scale(1)" d="M0 0C6 -11 22 -13 34 0C22 9 8 9 0 0Z"/>'
        '<path transform="translate(60 31) rotate(22) scale(1)" d="M0 0C6 -11 22 -13 34 0C22 9 8 9 0 0Z"/>'
        '<path transform="translate(68 22) rotate(-62) scale(1)" d="M0 0C6 -11 22 -13 34 0C22 9 8 9 0 0Z"/></g>'),
    "pomegranate": ("#8f1d36", "EXODUS 28:34",
        '<path d="M50 34C72 32 84 46 84 62C84 80 69 92 50 92C31 92 16 80 16 62C16 46 28 32 50 34Z"/>'
        '<path d="M40 38L30 9L43 20L50 6L57 20L70 9L60 38Z"/>'
        '<path d="M50 46C64 48 70 56 70 64C70 74 61 81 50 81C39 81 30 74 30 64C30 56 36 48 50 46Z" fill="{c}"/>'
        '<circle cx="50" cy="55" r="5"/><circle cx="40" cy="62" r="5"/><circle cx="60" cy="62" r="5"/>'
        '<circle cx="50" cy="67" r="5"/><circle cx="42" cy="73" r="4"/><circle cx="58" cy="73" r="4"/>'),
    "cross": ("#1c1c22", "GALATIANS 6:14", '<path d="M42 14H58V34H78V50H58V87H42V50H22V34H42Z"/>'),
    "crown": ("#855300", "REVELATION 2:10",
        '<path d="M22 66L15 34L34 48L50 22L66 48L85 34L78 66Z"/><path d="M22 71H78V80H22Z"/>'
        '<circle cx="15" cy="31" r="5"/><circle cx="50" cy="19" r="5"/><circle cx="85" cy="31" r="5"/>'),
    "flame": ("#b01c1c", "ACTS 2:3",
        '<path d="M52 10C56 30 78 40 78 62A28 27 0 0 1 22 62C22 47 32 41 34 27C41 32 45 39 45 45C52 36 54 24 52 10Z"/>'
        '<path d="M51 50C53 60 63 64 63 73A13 12 0 0 1 37 73C37 65 48 61 51 50Z" fill="{c}"/>'),
}

LABELS = {"olivebranch": "OLIVE BRANCH"}  # Suits whose printed name differs from the file name.

def text(s, x, y, w, h, fill):
    """Outlined text: h tall, at most w wide, left edge x, top y."""
    d, adv, x0, x1, top = [], 0, None, 0, 0
    for ch in s:
        g = glyphs[cmap[ord(ch)]]; p = SVGPathPen(glyphs); b = BoundsPen(glyphs)
        g.draw(p); g.draw(b)
        if b.bounds:
            x0 = adv + b.bounds[0] if x0 is None else x0
            x1 = adv + b.bounds[2]; top = max(top, b.bounds[3])
        d.append(f'<path transform="translate({adv} 0)" d="{p.getCommands()}"/>'); adv += g.width
    sy = h / top; sx = min(sy, w / (x1 - x0))
    return (f'<g fill="{fill}" transform="translate({x - x0*sx:.2f} {y + h}) scale({sx:.5f} {-sy:.5f})">{"".join(d)}</g>', (x1 - x0) * sx)

def centred(s, cy, w, h, fill):
    width = text(s, 0, cy, w, h, fill)[1]
    return text(s, 125 - width / 2, cy, w, h, fill)[0]

def badge(name, x, y, size):
    c, _, art = SUITS[name]
    return (f'<g transform="translate({x} {y}) scale({size/100})"><circle cx="50" cy="50" r="50" fill="{c}"/>'
            f'<g fill="#fff" transform="translate(8 8) scale(.84)">{art.format(c=c)}</g></g>')

def svg(body, w=250, h=350, k=1.5):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{int(w*k)}" height="{int(h*k)}" '
            f'viewBox="0 0 {w} {h}">{body}</svg>\n')

def main():
    cards = ROOT / "cards"; suits = ROOT / "suits"
    cards.mkdir(parents=True, exist_ok=True); suits.mkdir(parents=True, exist_ok=True)
    for name, (c, ref, _) in SUITS.items():
        (suits / f"{name}.svg").write_text(svg(badge(name, 0, 0, 100), 100, 100))
        for rank in range(1, 14):
            body = '<rect x="2" y="2" width="246" height="346" rx="18" fill="#fffdf6" stroke="#2b2b2b" stroke-width="4"/>'
            body += text(str(rank), 15, 17, 118, 82, c)[0]        # top-left: rank
            body += badge(name, 147, 13, 90)                      # top-right: suit
            body += f'<path d="M20 116H230" stroke="{c}" stroke-width="2" opacity=".35"/>'
            body += badge(name, 60, 140, 130)
            body += centred(LABELS.get(name, name.upper()), 287, 200, 19, c) + centred(ref, 316, 200, 12, "#4a4a4a")
            (cards / f"{name}_{rank:02d}.svg").write_text(svg(body))
    gold = "#e3bd62"
    back = (f'<rect x="2" y="2" width="246" height="346" rx="18" fill="#1b2a57" stroke="#fffdf6" stroke-width="4"/>'
            f'<rect x="16" y="16" width="218" height="318" rx="10" fill="none" stroke="{gold}" stroke-width="3"/>'
            f'<g stroke="{gold}" stroke-width="9" stroke-linecap="round"><path d="M72 312L102 52M178 312L148 52"/>')
    for i in range(8):
        y = 290 - i * 31; inset = (312 - y) * 30 / 260
        back += f'<path d="M{72+inset:.1f} {y}H{178-inset:.1f}"/>'
    (cards / "back.svg").write_text(svg(back + "</g>"))

main()
