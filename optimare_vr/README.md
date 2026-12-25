# Optimare VR

- **Version:** 1.0.2
- **By:** modChad
- **Made for:** Home: Equestria 0.3.3.5-maredev
- **Works on:** PC VR (the PC runs the game, the headset shows it). Harmless on desktop. Not for the standalone Quest version.
- **Status:** untested in a headset. Neither of us has one, so please report what you get.

Optimare for VR players. Install it **instead of** Optimare. If both are switched on, Optimare VR only adds its VR options and leaves the rest to Optimare.

## 1.0.2: Performance log

- While you are in the headset, Optimare VR writes a performance line to `godot.log` every 10 seconds: frame rate and the headset's refresh rate, average and worst frame time, how many frames took over 50 ms, how long the graphics card takes per frame, the resolution per eye, draw calls, quality preset and how many ponies are around. Nothing changes in the game, and nothing is written on desktop.
- If you report a problem, play for a few minutes (including when it gets slow), then send the whole `godot.log`.

## 1.0.1: Log line fix

- The `[optimare_vr]` line for reports now reaches `godot.log` in the normal player build too. The game only logs errors and warnings there, so 1.0.0's line never showed up.

## Why VR runs badly

In VR the game always draws at 100% of the resolution the headset asks for, and its Render scale setting does nothing there. A Quest 3 over Link asks for about 4128 x 2208, roughly five times the pixels the desktop game draws on "Auto". The game also never turns on foveated rendering.

## VR options

**Settings > More > Optimare VR.** Nothing changes until you choose it.

| Option | Choices | What it does |
| --- | --- | --- |
| Headset resolution | 50% to 100% | How much of the headset's full resolution the game draws. The biggest gain. Try 70% first. |
| Foveated rendering | Off / On / Strong | Full detail in the middle of each eye, less towards the edges. Needs a graphics card with variable rate shading (most cards from the last few years). |
| VR anti-aliasing | Game default / Off | The game smooths edges in VR (MSAA 2x). Off is faster; edges look more jagged. |

- A resolution change made while you are in the headset applies the next time the game starts. Changed on the title screen, it applies when you load a world.
- The other two apply at once.
- The top of the page shows the picture size the headset is getting.
- Settings are saved for you on this computer, for every world.

## Also included, from Optimare 1.5.5

- **Lighter princess models.** Celestia's shoes cut to a quarter; both princesses' wings, crowns and collars roughly halved. Same look.
- **unfplap** (only when it is installed; its files are not changed): idle mares more than 12 m away have unfplap's per-frame work paused, its request scan is held while no mare is within 12 m, and its three player anatomy textures are compressed (about 53 MB less video memory).
- **Mod pony fix:** ponies from older mods (apogee, dazzlings_ponified, anonfilly) work on game 0.3.3.4 and later. In memory only.
- **Invisible pony workaround:** uses the game's older check for which ponies are in view.

Not included: Optimare's performance report, stutter log, physics probe and pony inspect. They are keyboard only; use Optimare on desktop for those.

## Reporting

When the headset view starts, the mod writes one line to the game's log starting with `[optimare_vr]`: the picture size per eye, the options in use, your VR runtime and your graphics card. Please include that line and your frame rate before and after. On Windows the log is `%APPDATA%\home-equestria-public\logs\godot.log`.

Also worth trying without the mod: lowering the render resolution in the Meta Link app or SteamVR does the same job as Headset resolution.

## Building

1. `build/optimare_vr/stage/` must hold the reduced princess files (a copy of `build/optimare/stage/`, made by Optimare's `tools/reduce.gd`).
2. `mods/build_packs.sh optimare_vr` (uses `tools/pack.gd`).
