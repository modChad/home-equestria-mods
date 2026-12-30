# Lively Manes and Tails

- **Version:** 2.1.1
- **By:** modChad
- **Made for:** Home: Equestria 0.5.1.4-maredev
- **Works on:** desktop (VR attempted, not tested)

Every pony's tail bends, wags, lashes, tucks and flicks like the show's, instead of swinging as one stiff piece, and every pony's mane bounces, swings and streams behind her as she moves, tuned to how her mane is drawn. Only the top of the tail (the dock) is moved like muscle; the rest is hair that it throws around, so the hair lags, whips and settles.

## What it changes

- **Feelings:** a wag when she's happy, one slow swish when amused, a quick swish for a crooked smile, a lash when she's cross, a tucked tail when shy, sad or scared, a jolt up when surprised, and a twitching tip when suspicious or confused.
- **Excitement:** tail raised with a fast wag.
- **Movement:** the tail bobs with her stride when walking and trotting, starts to lift at a fast trot, and runs with her at a gallop. It trails when she sets off, swings on when she stops and swings wide in a turn.
- **Each tail to its design:** long smooth tails (Fluttershy, Twilight Sparkle, Rainbow Dash) stream out level behind her. Curly and wavy ones (Pinkie Pie, Rarity, Golden Harvest) bounce up with every stride. Tied and plaited ones (Applejack, Sugar Belle) lift less and swing slower, broad ones (Vinyl Scratch, Octavia) lean back half way, and short ones (Big McIntosh, Flash Sentry) lift stiffly.
- **Standing about:** a lazy sway now and then, and a rare flick of the tip. Sitting or lying down, only a small sway.
- **Sitting and lying:** her tail rests on the floor, bed, couch or spa table instead of going through it, laid out behind her or curled round to one side (your choice). Past the end of a couch, bed or table it drapes down over the edge. Asleep, it twitches now and then.
- **Manes:** long and shoulder-length manes flow: they hang in strands from the crown, stream back smoothly as she runs, swing on when she stops and follow a turn of her head without creasing. Short, spiky and styled manes bounce gently with her stride. The bangs move too, and Applejack's mane tie moves with its lock. Fluttershy's long tail end also bends and evens out at a gallop. Switch: **Manes and tail tips**.
- **Each mane to its design:** spikes (Vinyl Scratch, Lightning Dust) keep their shape, swept-back cuts (the Wonderbolts) stay firm, Tempest Shadow's mohawk hardly bends, set and combed hair swings less, curls (Coco Pommel, Diamond Tiara, Bon Bon) spring like coils, very long hair (Clear Sky, Vapor Trail) trails behind, and Tree Hugger's dreadlocks swing heavy.
- **Bows, hats and buns:** bows in the mane (Apple Bloom, Flitter) flap at about half the hair's strength. Daring Do's hat, Diamond Tiara's tiara, Tree Hugger's headband, Coco Pommel's and Stellar Flare's clip and Moon Dancer's and Raven Inkwell's buns stay put.
- **Under a hat:** hair under a hat holds still and only what hangs below the brim moves, so it never pokes through: Applejack's and Braeburn's hats, Nurse Redheart's cap, and any hat, beanie, goggles or headphones a pony puts on (checked only when one goes on or comes off).
- **Moving hair limit:** only the nearest ponies' manes and tails move (8 by default); the rest keep the game's own. Setting: **Moving hair**.
- Kept out of the ground and her hind legs. Nothing moves while she's carried, ridden or far away.

## Settings

**Settings → More → Lively Manes and Tails:** sitting and lying (laid out, curled or off), strength, how many ponies' hair moves at once (**Moving hair**, 1 to 24, default 8; fewer is faster), on/off for feelings, excitement, movement, idle sway and tip flicks, manes and tail tips, and on/off for each of the Mane Six.

## Install

Put `lively-manes-and-tails-v2.1.1.pck` in the game's `mods` folder and switch it on in **Settings → Mods**. It switches on and off straight away. Remove any older `lively-manes-and-tails-*.pck` or `lively-tails-*.pck` first.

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

- Every pony is changed except Celestia and Luna, whose hair belongs to Flowing Manes. Ponies added by other mods get the default mane and tail if they're built like the game's ponies. No game file is replaced.
- Flowing manes keep off her head, neck and sides, but not her horn, wings or legs. Short manes don't collide at all.
- Idle Life's own tail swish still happens; during a Lively Manes and Tails motion it just doesn't show.

## Credits

- The mane and tail-tip technique (giving rigid hair its own spring chain at runtime) was inspired by Anon's Queen Chrysalis mod.

## Changes

- **2.1.1:** the console's `help` shows other mods' help again, with this mod's lines below it. `mane tune` only takes numbers in a sensible range. A pony from another mod with a broken tail rig keeps the game's own tail instead of causing errors.
- **2.1.0:** manes flow. Long and shoulder-length manes stream back smoothly at a run and no longer crease or stick at the shoulder when she turns her head. Tails run with her: smooth ones stream level, curly ones bounce with each stride, and all of them swing as she starts, stops and turns. The tail tip no longer jumps on a sudden stop, and tails go into her legs less. Applejack's hair tie moves with her mane again on newer versions of the game.
- **2.0.1:** manes resume correctly after a pony is parked or hidden and shown again. Hidden and parked ponies are skipped when choosing moving manes. Mane and tail chain builds are faster, and multiple new ponies build one per frame instead of together. Tracking and cleanup are steadier for new, removed and returning ponies. A tail with more than six bones (a mod's pony) no longer breaks the tail animation, and the `tail`/`mane` console commands no longer change how the console's own handlers run. Thanks to rumpcrusader for the mane fixes.
- **2.0.0:** every pony's mane and tail, not just the Mane Six's. Subtler mane springs. Each mane tuned to its design (spikes, curls, long hair, mohawk, dreadlocks), bows that flap softly, and hats, tiaras, headbands and buns that stay put. Hair under a hat (worn or her own) holds still. **Moving hair** setting: only the nearest ponies' hair moves. Fixed Applejack's mane tie after the game renamed her, and a mane left behind when the game had unhooked it from its skeleton.
- **1.0.0:** first release. All the Mane Six's manes and tails; fixed a blocky far-away mane sometimes showing under the moving one; `mane show on|off`.
- **0.2.2:** all the Mane Six's manes move like their tails: each mane is split into strips along the neck, bending from where the hair grows, with their own springs (a bounce with each stride, a whip on turns, streaming back at a gallop; limited so a lock can't fold over). Bangs move too. Applejack's mane tie moves with its lock.
- **0.2.1:** each lock of mane gets its own chain (her mane no longer gets pushed out of shape standing still); the tail tip's floor no longer lands on her own body.
- **0.2.0:** manes and tail tips that swing (Fluttershy first): the hair locked to one bone gets a chain of its own with spring physics, built when she loads (nothing on disk changes, Lighter Hair's meshes included).
- **0.1.2:** renamed from Lively Tails (manes will follow in this mod; your settings carry over). The tail streams out behind her at a gallop (`tail gallop`). Remove any old `lively-tails-*.pck`: don't run both.
- **0.1.1:** the tail drapes down over the end of a couch, bed or table instead of sticking straight out; a small twitch now and then while she sleeps; the surfaces under her tail follow what they're on (Rainbow Dash's drifting cloud house); steadier on furniture edges.
- **0.1.0:** first test pack.
