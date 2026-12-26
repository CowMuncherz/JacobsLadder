# Jacobs Ladder

A Spider Solitaire style game built in Godot 4.8. Rules reference: https://en.wikipedia.org/wiki/Spider_(solitaire)

## Milestone 1: example cards and basic play

- [x] Card values 1 to 13 instead of ace, jack, queen, king
- [x] Four placeholder suits with KJV references: Olive Branch (Genesis 8:11), Cross (Galatians 6:14), Crown (Revelation 2:10), Flame (Acts 2:3)
- [x] Rank in the top-left corner, suit in the top-right, high contrast
- [x] Spider rules: 1, 2 or 4 suits, dealing, completed runs, undo, score
- [x] Drag or tap to move; layouts for landscape and portrait screens
- [x] A message when no moves are left, with undo, a new game or the main menu. It does not notice games that can no longer be won while cards can still be moved

## Suits in the game

`SUITS` in `scripts/rules.gd` sets the four suits, in order: one-suit games use the first and two-suit games the first two.
Pomegranate took the place of Flame, as both are red. All four suits and the card back have finished PNGs, so the placeholder SVGs are no longer used.

## Milestone 2: main menu and card collection

- [x] Main menu: the painting is the menu, and its painted buttons work
- [x] Card collection: every card, filtered by suit
- [x] Both work in landscape and portrait
- [x] Tab shows the card under the pointer in a large view, on the table and in the collection; left and right go through the cards, any other key or a click closes it. Notes at the bottom of the table and the top of the collection say so. In the collection a click or tap on a card opens it too

The table is `assets/screens/gameplay_background.jpg`, trimmed to fill the screen and turned on its side in portrait.

`scripts/main_menu.gd` and `scripts/collection.gd` draw the pictures in `assets/screens` (2752 x 1536). Button positions are
pixels on those pictures, listed at the top of each script: change them there if a picture changes. The lettering is Noto Serif
Bold, as on the cards. `tests/test_screens.gd` presses every button at several screen shapes.

## High scores

- [x] The five best finished games for each difficulty, on a screen of their own, opened from the main menu or after a win
- [x] The win message says whether it is a new high score

`scripts/scores.gd` keeps them in `user://high_scores.cfg`: on the device itself, or in the browser for the web version. They are not shared
between devices. The frame around this screen and the card collection is drawn by `scripts/framed.gd`.

## Options and hints

- [x] Options screen, opened with the Settings button on the main menu
- [x] Hints can be turned on or off; they are on at first
- [x] "Request a Hint" on the table lights up a card with an arrow to where it can go. Asking again shows the next best move, and it says when dealing is best

`scripts/settings.gd` keeps the options in `user://options.cfg`. `hints()` in `scripts/rules.gd` puts the moves in order. The menu picture is now
`main_menu_options.jpg`; the older `main_menu.jpg` is left out of the download.

## Playing on phones and tablets

The same controls work with a finger, with these additions:

- [x] Long-press a card to see it large (a mouse can do this too), swipe to go through the cards, tap to close
- [x] Very small cards get a large number and suit across the top (`SMALL` in `scripts/board.gd`)
- [x] Controls stay clear of notches, and Android's Back button goes back one screen
- [x] Draws only when something changes, to spare the battery

## Web version

`export_presets.cfg` builds the game for browsers on PCs, phones and tablets, into `build/web` (not kept in git). When `main` changes on
GitHub, `.github/workflows/web.yml` runs the tests, builds the game and publishes it on GitHub Pages.

- [x] Web build, tried in a desktop browser and in one acting as a phone
- [x] Published on GitHub Pages: https://cowmuncherz.github.io/JacobsLadder/
- [ ] Tested on a real phone and tablet

The table and the collection use the half-size cards in `assets/cards/small`, made by `tools/make_small.py`; the full-size cards are loaded one at a
time for the large view. Paintings, templates, tests and tools are left out of the download (`exclude_filter`).

## Later

- [x] Final card artwork

## Replacing the artwork

Put a PNG in `assets/cards` with the card's name, such as `olivebranch_01.png` or `back.png`. It is used in place of the
SVG of the same name. Keep the 1696 x 2528 shape (`SHAPE` in `scripts/board.gd`), turn on Mipmaps > Generate in
Godot's Import tab so it stays smooth when small, and leave the top 30% for rank and suit: that strip is all
that shows when cards overlap. `tools/make_cards.py` regenerates the placeholder set.

## Suit templates

`assets/cards/olivebranch_template.png` is the blank Olive Branch card. It is made from `suit-olivebranch.jpg` by
`python3 tools/make_template.py olivebranch`. Clear areas on it, in pixels on the 1696 x 2528 card:

| Area | Left, top | Right, bottom |
| --- | --- | --- |
| Picture (inside the arch, which curves in above y = 800) | 250, 259 | 1445, 1978 |
| Name panel | 230, 2099 | 1470, 2385 |
| Top-left corner, above the olive sprig | 65, 65 | 370, 350 |
| Top-right corner, above the olive sprig | 1326, 65 | 1631, 350 |

`assets/cards/pomegranate_template.png` (1664 x 2496) is made the same way from `suit-pomegranate.jpg`. Its clear areas
are in `DESIGNS` in `tools/make_card.py`; each new suit needs an entry there.

## Card back

`python3 tools/make_back.py` makes `back.png` from the painting `card_back.jpg`: Jacob's ladder, Genesis 28:12. The painted
card should fill the whole picture; the script gives it the same size and corners as the finished cards.

## Finished cards

`python3 tools/make_card.py olivebranch 1 2` builds cards 1 and 2 from the template, their paintings
(`suit_olivebranch_card01art.jpg` and so on) and `card_verses.txt`. A suit can have its own list, such as `card_verses-pomegranate.txt`. Verses are quoted from the KJV.
The number goes in the top-left corner and the suit symbol in the top-right: a drawing copied from the template, or a painted cross for the Cross suit.
The two small olive sprigs on the Olive Branch template are painted over on finished cards (`clear` in `DESIGNS`), leaving only the large one in the corner.

- [x] Olive Branch 1: Noah's Ark, Genesis 9:13
- [x] Olive Branch 2: Parting of the Red Sea, Exodus 14:21-22
- [x] Olive Branch 3: Aaron Tending the Lamps, Leviticus 24:2-4
- [x] Olive Branch 4: Giant Cluster of Grapes, Numbers 13:23
- [x] Olive Branch 5: Moses on Mount Nebo, Deuteronomy 34:1-4
- [x] Olive Branch 6: Crossing the River Jordan, Joshua 3:17
- [x] Olive Branch 7: Deborah Beneath the Palm, Judges 4:4-5
- [x] Olive Branch 8: Ruth and Naomi in the Field, Ruth 2:2
- [x] Olive Branch 9: David Anointed by Samuel, 1 Samuel 16:13
- [x] Olive Branch 10: David Dancing for the Ark, 2 Samuel 6:14-15
- [x] Olive Branch 11: Queen of Sheba Visits Solomon, 1 Kings 10:1-2
- [x] Olive Branch 12: Elijah and the Chariot of Fire, 2 Kings 2:11
- [x] Olive Branch 13: David's Musicians, 1 Chronicles 15:16
- [x] Pomegranate 1: Dedication of the Temple, 2 Chronicles 5:13-14
- [x] Pomegranate 2: Reading the Law, Ezra 7:10
- [x] Pomegranate 3: Rebuilding the Walls, Nehemiah 4:6
- [x] Pomegranate 4: Queen Esther, Esther 4:14
- [x] Pomegranate 5: The Morning Stars, Job 38:7
- [x] Pomegranate 6: The Good Shepherd, Psalm 23:2
- [x] Pomegranate 7: Light and Wisdom, Proverbs 4:18
- [x] Pomegranate 8: A Time for Every Season, Ecclesiastes 3:1
- [x] Pomegranate 9: Roses and Lilies, Song of Solomon 2:1
- [x] Pomegranate 10: The Wolf and the Lamb, Isaiah 11:6
- [x] Pomegranate 11: The Potter and the Clay, Jeremiah 18:6
- [x] Pomegranate 12: New Morning Mercies, Lamentations 3:22-23
- [x] Pomegranate 13: The Healing River, Ezekiel 47:12
- [x] Crown 1: Creation of Light, Genesis 1:3
- [x] Crown 2: Abraham & the Stars, Genesis 15:5
- [x] Crown 3: Joseph’s Coat, Genesis 37:3
- [x] Crown 4: The Burning Bush, Exodus 3:2
- [x] Crown 5: Walls of Jericho, Joshua 6:20
- [x] Crown 6: Gideon’s Torches, Judges 7:20
- [x] Crown 7: Samson & the Honeycomb, Judges 14:14
- [x] Crown 8: David’s Five Stones, 1 Samuel 17:40
- [x] Crown 9: Solomon’s Wisdom, 1 Kings 3:12
- [x] Crown 10: The Great Fish, Jonah 2:10
- [x] Crown 11: The Fiery Furnace, Daniel 3:25
- [x] Crown 12: Esther’s Banquet, Esther 5:6
- [x] Crown 13: The Dove & Olive Leaf, Genesis 8:11
