# Pin the Tail on the Pony

- **Version:** 0.4.3
- **By:** modChad
- **Made for:** Home: Equestria 0.3.1-maredev
- **Works on:** desktop and VR

A party game poster on the wall of Sugarcube Corner. Put the blindfold on, get spun around, and pin the tail. Your best shot is chalked up beside it. Ponies know the game, call out warmer or colder, tease bad pins, and can have a go themselves.

## Install

Put `pin-the-tail-v0.4.3.pck` in the game's `mods` folder and switch it on in **Settings → Mods**. It replaces the copy bundled with the game; devanon's fixes to that copy are built in.

## Changes

### 0.4.3
- Fits the new Sugarcube Corner of game 0.5.1. Its west wall moved in, which left the poster hanging outside the building. In the new shop the poster now hangs on the east wall, between the window and the front corner.
- The old shop keeps the old spot on the west wall. The mod looks at which shop is standing, so this also works if another mod brings the old layout back.
- Ponies having a go line up to suit the wall the poster is on.
- A mod that rebuilds the shop can choose the poster's wall itself.
- Folds in two fixes by devanon from the copy bundled with the game: on desktop, the mod no longer looks for the poster when you are far from it, and it gives up cleanly if the shop unloads before the poster is hung.

### 0.4.2
- Tails are much lighter to draw: 144 triangles and one draw call each, down from about 21,500 triangles and six draw calls. With the most tails out (25), that is about 3,600 triangles instead of about 540,000. Same size, colours and layout.
- Everything (poster, frame, text, basket, score card and tails) stops drawing past 6 m: it is inside Sugarcube Corner, so nothing needs drawing from outside. Before, the poster drew to 60 m and pinned or saved tails were never culled.
- Folds in devanon's patch 1.0.0: with the AI off, the mod no longer searches for the AI client every physics tick.
