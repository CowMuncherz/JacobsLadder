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
    "dove": ("#174a9c", "MATTHEW 3:16",
        '<path d="M85 41C80 31 68 32 62 40C54 47 40 51 30 57L10 57L18 65L11 74L34 70C50 79 73 72 78 53L91 47Z"/>'
        '<path d="M56 48C55 31 45 19 29 13C28 29 32 43 42 55Z"/>'
        '<path d="M66 49C73 33 71 18 62 8C51 18 46 34 49 56Z" stroke="{c}" stroke-width="3"/>'
        '<circle cx="76" cy="42" r="2.6" fill="{c}"/>'),
    "cross": ("#1c1c22", "GALATIANS 6:14", '<path d="M42 14H58V34H78V50H58V87H42V50H22V34H42Z"/>'),
    "crown": ("#855300", "REVELATION 2:10",
        '<path d="M22 66L15 34L34 48L50 22L66 48L85 34L78 66Z"/><path d="M22 71H78V80H22Z"/>'
        '<circle cx="15" cy="31" r="5"/><circle cx="50" cy="19" r="5"/><circle cx="85" cy="31" r="5"/>'),
    "flame": ("#b01c1c", "ACTS 2:3",
        '<path d="M52 10C56 30 78 40 78 62A28 27 0 0 1 22 62C22 47 32 41 34 27C41 32 45 39 45 45C52 36 54 24 52 10Z"/>'
        '<path d="M51 50C53 60 63 64 63 73A13 12 0 0 1 37 73C37 65 48 61 51 50Z" fill="{c}"/>'),
}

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
            body += centred(name.upper(), 287, 200, 19, c) + centred(ref, 316, 200, 12, "#4a4a4a")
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
