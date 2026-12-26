# Jacob's Ladder

### ▶ [Play the game now](https://cowmuncherz.github.io/JacobsLadder/)

Runs in your browser on a phone, tablet or computer. Nothing to install.

A cozy, storybook-illustrated **Spider Solitaire** web game built around the **Old Testament**, featuring a custom 52-card deck inspired by the vision of Jacob's Ladder (Genesis 28:12).

Designed with warm watercolor parchment visuals, antique gold ink linework, and distinct suit color palettes for effortless scanning across stacked columns.

---

## Features

* **3 Difficulty Modes**
  * **1 Suit (Easy):** *Olive Branch* (Genesis – 1 Chronicles)
  * **2 Suits (Medium):** *Olive Branch & Pomegranate* (All 26 books through Song of Solomon)
  * **4 Suits (Hard):** Full 52-card Old Testament deck
* **Custom 52-Card Old Testament Deck**
  * Every card features unique watercolor & gouache artwork paired with a corresponding **King James Version (KJV)** scripture verse.
  * **Olive Branch (Sage Green):** Books 1–13 (*Genesis* through *1 Chronicles*)
  * **Pomegranate (Crimson):** Books 14–26 (*2 Chronicles* through *Song of Solomon*)
  * **Cross (Sapphire Blue):** Books 27–39 (*Daniel* through *Malachi*)
  * **Gold Crown (Warm Amber Gold):** 13 iconic Old Testament hero moments & miracles
* **Card Collection Gallery:** Browse and admire all 52 illustrated cards in a dedicated in-game collection viewer.
* **Hints:** The "Request a Hint" button points out a move. Turn it on or off under Settings on the main menu.
* **High-Contrast Tabletop Design:** Deep midnight-blue card backs and a muted twilight slate-navy linen playfield keep cream parchment card faces and corner indices easy to read.

---

## Tech Stack

* **Engine:** Godot 4 (Compatibility / WebGL 2 renderer for smooth 2D browser play)
* **Language:** GDScript
* **Hosting:** HTML5 / Web Export (GitHub Pages ready)
* **Assets:** Modular `2:3` card frames with layered artwork, corner indices, suit icons, and KJV verse banners

---

## Play in Browser

**[https://cowmuncherz.github.io/JacobsLadder/](https://cowmuncherz.github.io/JacobsLadder/)**

The first visit downloads about 42 MB.

---

## Project Structure

```text
├── assets/
│   ├── cards/          # Standalone 2:3 watercolor card artwork
│   ├── frames/         # Modular suit card frame templates & card back
│   └── ui/             # Main menu, collection frame, and playfield textures
├── scenes/             # Main Menu, Gameplay Tableau, Card, and Collection scenes
└── scripts/            # GDScript game logic, deck data, and KJV verse mappings
