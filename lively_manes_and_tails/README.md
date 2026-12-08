# Lively Manes and Tails

- **Version:** 1.0.0
- **By:** modChad
- **Made for:** Home: Equestria 0.3.1-maredev
- **Works on:** desktop (VR attempted, not tested)

The Mane Six's tails bend, wag, lash, tuck and flick like the show's, instead of swinging as one stiff piece, and their manes bounce, swing and stream behind them as they move. Only the top of the tail (the dock) is moved like muscle; the rest is hair that it throws around, so the hair lags, whips and settles.

## What it changes

- **Feelings:** a wag when she's happy, one slow swish when amused, a quick swish for a crooked smile, a lash when she's cross, a tucked tail when shy, sad or scared, a jolt up when surprised, and a twitching tip when suspicious or confused.
- **Excitement:** tail raised with a fast wag.
- **Movement:** the tail bobs with her stride when walking and trotting, and streams out behind her, nearly level, at a gallop.
- **Standing about:** a lazy sway now and then, and a rare flick of the tip. Sitting or lying down, only a small sway.
- **Sitting and lying:** her tail rests on the floor, bed, couch or spa table instead of going through it, laid out behind her or curled round to one side (your choice). Past the end of a couch, bed or table it drapes down over the edge. Asleep, it twitches now and then.
- **Manes:** each of the Mane Six's manes bounces with her stride, swings the other way when she turns and streams back at a gallop; the bangs move too, and Applejack's mane tie moves with its lock. Fluttershy's long tail end also bends and evens out at a gallop. Switch: **Manes and tail tips**.
- Kept out of the ground and her hind legs. Nothing moves while she's carried, ridden, flying, asleep or far away.

## Settings

**Settings → More → Lively Manes and Tails:** sitting and lying (laid out, curled or off), strength, on/off for feelings, excitement, movement, idle sway and tip flicks, and on/off for each of the Mane Six.

## Install

Put `lively-manes-and-tails-v1.0.0.pck` in the game's `mods` folder and switch it on in **Settings → Mods**. It switches on and off straight away. Remove any older `lively-manes-and-tails-*.pck` or `lively-tails-*.pck` first.

## Debug command

In the debug console (`) or Settings → Debug's command line:

- `tail list`: every motion
- `tail <motion>`: plays it on the pony you're looking at
- `tail <motion> <pony>`: plays it on that pony (`tail lash applejack`)
- `tail all [pony]`: plays every motion in turn
- `tail stop [pony]`: stops it
- `tail seat lay|curl|off`: how her tail rests when she sits or lies
- `tail perf [seconds]`: measures what Lively Manes and Tails costs a frame
- `tail off` / `tail on`: stops every tail at once / lets them move again
- `mane info [pony]`, `mane reset [pony]`, `mane on|off`, `mane show on|off` (pink dots at the hair joints), `mane tune mane <stiffness> <damping> <air>` (scales, 1 1 1 = as made; tries values live until a restart)

## Things to know

- Only the Mane Six are changed. Celestia's and Luna's tails belong to Flowing Manes. No game file is replaced.
- Idle Life's own tail swish still happens; during a Lively Manes and Tails motion it just doesn't show.

## Credits

- The mane and tail-tip technique (giving rigid hair its own spring chain at runtime) was inspired by Anon's Queen Chrysalis mod.

## Changes

- **1.0.0:** first release. All the Mane Six's manes and tails; fixed a blocky far-away mane sometimes showing under the moving one; `mane show on|off`.
- **0.2.2:** all the Mane Six's manes move like their tails: each mane is split into strips along the neck, bending from where the hair grows, with their own springs (a bounce with each stride, a whip on turns, streaming back at a gallop; limited so a lock can't fold over). Bangs move too. Applejack's mane tie moves with its lock.
- **0.2.1:** each lock of mane gets its own chain (her mane no longer gets pushed out of shape standing still); the tail tip's floor no longer lands on her own body.
- **0.2.0:** manes and tail tips that swing (Fluttershy first): the hair locked to one bone gets a chain of its own with spring physics, built when she loads (nothing on disk changes, Lighter Hair's meshes included).
- **0.1.2:** renamed from Lively Tails (manes will follow in this mod; your settings carry over). The tail streams out behind her at a gallop (`tail gallop`). Remove any old `lively-tails-*.pck`: don't run both.
- **0.1.1:** the tail drapes down over the end of a couch, bed or table instead of sticking straight out; a small twitch now and then while she sleeps; the surfaces under her tail follow what they're on (Rainbow Dash's drifting cloud house); steadier on furniture edges.
- **0.1.0:** first test pack.
