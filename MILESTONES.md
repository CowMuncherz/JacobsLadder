# Jacobs Ladder

A Spider Solitaire style game built in Godot 4.8. Rules reference: https://en.wikipedia.org/wiki/Spider_(solitaire)

## Milestone 1: example cards and basic play

- [x] Card values 1 to 13 instead of ace, jack, queen, king
- [x] Four placeholder suits with KJV references: Dove (Matthew 3:16), Cross (Galatians 6:14), Crown (Revelation 2:10), Flame (Acts 2:3)
- [x] Rank in the top-left corner, suit in the top-right, high contrast
- [x] Spider rules: 1, 2 or 4 suits, dealing, completed runs, undo, score
- [x] Drag or tap to move; layouts for landscape and portrait screens

## Later

- [ ] Web build hosted on GitHub, tested on a real phone and tablet
- [ ] Final card artwork

## Replacing the artwork

Put a PNG in `assets/cards` with the card's name, such as `dove_01.png` or `back.png`. It is used in place of the
SVG of the same name. Keep the 5:7 shape and leave the top 30% for rank and suit: that strip is all
that shows when cards overlap. `tools/make_cards.py` regenerates the placeholder set.
