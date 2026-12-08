# Optimare

- **Version:** 1.5.5
- **By:** modChad
- **Made for:** Home: Equestria 0.3.2-maredev
- **Works on:** desktop and VR

General performance tweaks for the game's own models, made with the Quest 3 in mind. Each version takes on a little more; the look stays the same.

## 1.5.5: Invisible pony workaround (game 0.3.3.4)

- **Ponies turning invisible.** The game hides ponies that are outside your view so it doesn't draw them. Since 0.3.3.4 that check runs in new native code that hides ponies in plain view and doesn't show them again. The game still has its older script version of the same check; Optimare switches to it (in memory only; the game's files aren't changed). Costs a few hundredths of a millisecond a frame.
- **Ctrl+Alt+Shift+O** switches between the game's native check and the workaround, to compare.
- The pony inspect (Ctrl+Alt+Shift+V) and the report now show whether a pony was hidden by that check.

## 1.5.4: New inspect key

- The pony inspect moved to **Ctrl+Alt+Shift+V**. The game opens its inventory on Ctrl+Alt+I before mods can see it.

## 1.5.3: Hotkey fix

- Optimare's Ctrl+Alt keys are now caught before the game's own keys. Ctrl+Alt+I opened the inventory instead of the pony inspect.

## 1.5.2: Invisible pony tools

On game 0.3.3.4 ponies sometimes turn invisible and come back later (a game bug; it happens without mods too). Two keys to help track it down:

- **Ctrl+Alt+I** (Ctrl+Alt+Shift+V since 1.5.4) while a pony is invisible: writes every pony within 20 m to `pony_inspect.txt` (and the log): which body she's showing, and whether each of her meshes is on, off or outside the camera's view layers.
- **Ctrl+Alt+O**: turns occlusion culling off and on. If an invisible pony comes back when it's off, a house "blocker" was hiding her.

## 1.5.1: Mod ponies on game 0.3.3.4

- **Fixes mod ponies on 0.3.3.4.** The game now builds ponies on a new native node. Ponies from older mods (Apogee and Delta Vee from apogee, the Dazzlings from dazzlings_ponified, Anonfilly) still used the old one, so their movement script couldn't attach and the log filled with "pony has no profile". Optimare switches those ponies to the new node as the game starts, in memory only; the mods' own files aren't changed. Does nothing on older game versions.
- **Texture copies removed.** Game 0.3.3.4 now compresses those textures itself, so Optimare's copies were no longer used. The pack is back to about 7 MB.

## 1.5.0: Game textures and unfplap request scan

- **Compressed game textures.** 215 of the game's own textures ship uncompressed. Optimare carries compressed copies (made from the 0.3.3-maredev game files) and swaps them in as they load. That's up to ~850 MB less video memory if everything were loaded; how much you save depends on what's around you. Masks and textures the game's scripts read are left alone. If a game update or another mod changes the original file, Optimare uses the original instead. Flat cartoon art can look slightly blocky right up close. The report gets a GAME TEXTURES line.
- **unfplap request scan.** unfplap checks every mare twice a second to see if one wants to come and ask you (~7 ms in one frame). While no mare is within 12 m (the sleep distance), Optimare holds that scan, so only mares that close can come and ask. The report shows whether it's held.
- The pack is now about 67 MB.

## 1.4.1: Accurate timing

- Godot's own physics and main-thread timers report the *worst* step of the last second, not an average, so 1.4.0's probe and the report's physics line were unreliable. Optimare now times frames itself: two clock nodes run first and last every step and frame, and everything in between is averaged.
- **Report:** the main thread is split into nodes' `_process`, nodes' `_physics_process` (per step x steps), engine physics, and everything else.
- **Probe:** waits out its own startup hitch, re-measures the baseline before every group, pauses each group for 2 s, and logs the order groups were tested in and whether each was switched back on. Takes about 4-5 minutes in a busy world.

## 1.4.0: Physics probe

- **Ctrl+Alt+P** in a world: Godot can't time other scripts one by one, so the probe switches groups off instead. It measures a baseline, then pauses each group of scripts (a game folder like `world/characters`, or one mod) for about a second, measures again and switches them back on exactly as they were. The drop is that group's cost. Results go to `physics_probe.txt`, biggest first. It takes about a minute; ponies and mods in each group stand still for their second.
- unfplap fix: far mares' anatomy controllers are now paused too (duplicate node names had hidden them), and so are the services under each mare's unfplap runtime.

## 1.3.0: unfplap

Only does anything when unfplap is installed; its files are not changed.

- **Far mares sleep.** A mare who isn't in an act and is more than 12 m away has unfplap's per-frame work paused (her runtime, anatomy controller, teat jiggle and fluid). Within 10 m it all runs again. Measured with unfplap on, that work ran for every mare in the world all the time. A far mare won't start an approach or request until you're near her.
- **Compressed textures.** unfplap's three 2048x2048 player anatomy textures are swapped for compressed copies at startup: about 53 MB less video memory.
- The performance report gets an UNFPLAP line: how many mares are asleep and whether the textures were swapped.

## 1.2.0: Performance report

The VRAM report grew into a full performance report. **Ctrl+Alt+V** in a world measures for 3 seconds, then writes `vram_report.txt` (game's user folder, also printed in the log). Sections:

- **Where and when:** position, zone, zones loaded, time of day, preset. Compare runs taken in the same spot.
- **Frame:** average and worst frame time, GPU vs main-thread (CPU) time, the physics step per frame, and which one is likely holding you back. Draw calls, objects and triangles for the main view vs shadows.
- **Memory:** renderer totals, terrain, shadow map sizes, screen and 3D resolution, MSAA.
- **Textures:** by folder, the 30 biggest, and every uncompressed one with what compressing it would save.
- **Meshes:** memory by place, then the triangles actually drawn (visible and in range; shadow casters counted separately).
- **Materials:** how many, custom shaders, see-through ones.
- **Lights:** how many, and how many cast shadows.
- **Running every frame:** scripts with `_process` / `_physics_process`, mods marked.
- **Physics and nodes:** active bodies, collision pairs, node count, orphan (leaked) nodes.
- **Per mod:** nodes, triangles drawn, textures and every-frame nodes for each mod.

**Ctrl+Alt+H** turns the stutter log on or off: every frame that takes over twice the recent average (and over 25 ms) goes to `stutter_log.txt` with the scenes added that frame.

## 1.1.0: VRAM report

Press **Ctrl+Alt+V** in a world to see where your video memory goes. It's written to `vram_report.txt` in the game's user folder and printed in the log. It shows:

- the renderer's totals (video memory, textures, buffers)
- terrain regions loaded
- textures used by materials, by folder, plus the 30 biggest
- meshes, by zone or building

Texture and mesh sizes are estimates (Godot gives no exact per-item size); the totals are exact. It only reads, it changes nothing. Replaces the separate VRAM Report debug tool.

## 1.0.0: Celestia and Luna

| Triangles | Celestia | Luna |
|---|---|---|
| Shoes | 14,336 → 3,840 | unchanged (2,304) |
| Folded wings (both) | 13,888 → 8,448 | 10,944 → 4,736 |
| Open wings (both) | 13,568 → 8,192 | 10,624 → 5,120 |
| Crown | 3,440 → 1,792 | 3,392 → 1,536 |
| Collar | 3,120 → 1,664 | 3,072 → 1,536 |
| **Total** | 48,352 → 23,936 | 28,032 → 12,928 |

Bodies, manes, tails and horns are untouched. Every vertex is kept, so mods that work from the meshes (Idle Life's shoe check, Princess Wings, Grooming) still line up.

## Install

Put `optimare-v1.4.0.pck` in the game's `mods` folder, switch it on in **Settings → Mods** and restart the game.

## Things to know

- It replaces the game's own model files, so after a game update the game switches it off until a version for the new game is out.

## Building

1. From the project root: `godot --headless --xr-mode off --path . --script res://mods/optimare/tools/reduce.gd` (writes `build/optimare/stage/`; the targets are in `TARGETS` at the top of the script).
2. With unfplap's pack at hand: `godot --headless --xr-mode off --path . --script res://mods/optimare/tools/unfplap_textures.gd -- <unfplap.pck>` (writes `mods/optimare/unfplap/*.res`).
3. `mods/build_packs.sh optimare` (packs with `tools/pack.gd`, which also adds `main.gd`, the VRAM report).
