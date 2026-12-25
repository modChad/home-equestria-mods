# VR notes

Neither of us can test in VR, so this is what we've learned from VR players' reports. Read it before
changing anything a VR player touches, and add to it whenever a VR bug teaches us something.
Each mod's reported bugs and their evidence go in `bugs/<mod>/`.

## How VR players play

- **Many play seated.** Their controllers rest at about a pony's head height, so their hands are
  near her face much of the time (Kissing 1.2.15).
- **They don't press keys.** Anything a desktop player does with a key (K, Shift+K, Ctrl) needs a
  VR equivalent, or VR players simply don't have it. Kissing's Shift+K rear toggle is desktop only.
- **They lean and reach instead of pressing.** A VR player may go a whole session without pressing
  the kiss button, so any state the game only clears on a button press stays stuck for them.

## Game behaviour to watch for

- **Locks cleared only by a button press.** `pony_kisser.gd _used_hold` (one kiss attempt per
  press) is set by kisses she starts herself (`begin_from_pony`) and by refusals, and only a press
  clears it. Kissing clears it itself once no kiss runs, the button is up and he has pulled back
  (1.2.14). Look for the same pattern in other game systems.
- **Hands near her face change her pose.** She lifts her head toward the hands to be petted
  (`pony_touch_body.gd`, `hybrid_boop.gd`). That moves her head, so anything measured from her
  head or muzzle changes while his hands are close.
- **`kiss_contact_distance` gives up from behind.** It returns INF when the point is behind her
  face's plane or he's facing the same way she is. With her head tipped up, his mouth sits under
  her chin and counts as behind. Measure to her lips (`Affection.mouth_point()`) as well (1.2.15).
- **Arms round her start a hug.** In VR the game hugs when his hands are round her
  (`pony_kisser.gd _embracing`), easily done seated, and no kiss can start during a hug. Kissing
  turns a hug into a kiss when he leans his lips to hers, and holds hugs off mid-kiss (1.2.16).
- **Bridal carry and beds work in VR too** (`seating.gd _bed_seat` is the VR cuddle bed). Don't
  move or stand up a carried, seated or lying pony.

## Code differences

- **Telling VR apart:** the kisser's `controller` is non-null in VR (`pony_kisser.gd`); the camera
  is an `XRCamera3D` and sizes scale with `XRServer.world_scale`.
- **Desktop-only systems:** the desktop player's eye height (`_stand_eye`, `_eye_height`,
  crouching), `Input.mouse_mode`, and keys read with `Input.is_physical_key_pressed`. Kissing's
  bend down to a pony and Ctrl-crouch are desktop only.
- **Camera near plane:** 1 cm in the headset, 5 cm on desktop, so faces up close clip later in VR.
- **First person:** the player's own body and horn have their own visual layers in first person
  (`unicorn_magic.gd _visual_layer`); keep anything drawn on them on the same layer.

## Controller bindings (Vive Wands, 2026-12-16)

- **The action map is fixed when the game starts**, before mods load, and can't be changed after
  (Godot 4.5 `OpenXRInterface::initialize`). The only way in is an `override.cfg` next to the game
  that points `xr/openxr/default_action_map` at another file.
- **The engine writes every action to the hand trackers each frame**, bound or not. A mod can't
  set an input the map already has (it is reset next frame); it can set names the map lacks, with
  `XRPositionalTracker.set_input`, and `XRController3D` relays them like real ones.
- **Don't swap the trackers:** the game and xr-tools compare `tracker == "left_hand"` in many
  places.
- The game's map has no A/B/X/Y on Vive wands. Details in `mods/notes/vive_wands.md`.

## Other mods build on ours

- Check what extends a mod before renaming or removing anything in it. devanon's Kiss Intensity
  extends Kissing's `main.gd`; removing a variable it used (`_lean_rearm`, 1.2.14) stopped it
  loading. The game log says `<mod> not loaded: could not extend ...` when this happens.

## When a VR bug comes in

- Ask for a screen recording and the game log from that session.
- Add log lines that say why something didn't happen (Kissing logs
  `[kissing] VR lean-in not starting: <reasons>`), so the next report tells us.
- Say in replies and READMEs that a VR fix is untested until a VR player confirms it.
