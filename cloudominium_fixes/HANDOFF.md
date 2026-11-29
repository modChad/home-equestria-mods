# Cloudominium Fixes — handoff (not built yet)

Written 2026-11-29 at the end of the Optimare / Mod Menu chat, so a new chat can build this mod from here.
Nothing in this folder is code yet; there is no `mod.json`, so `build_packs.sh` skips it.

## The bug

Rainbow Dash's Cloudominium floats, and things inside it drift relative to the house:

1. **Rainbow Dash slides across her bed while lying on it.** In the user's video
   (`renders/optimare/references/drifting.webm`, 33 s; stills in `renders/optimare/references/frames/`,
   `compare.jpg` = 2 s / 9 s / 14 s / 18 s / 24 s / 32 s) she is by the nightstand at 2 s, mid-bed at 9 s,
   at the pillow at 14 s and back by the nightstand at 18 s. She had been carried and laid in bed by Anon
   (her profile: "He carried me to bed and is actually letting me sleep").
2. **The menus drift** (her profile card in the video; the same as Better Balloon's basket before its fix):
   panels placed in the world when opened don't move with the house.
3. **Likely:** Anon's planted feet aren't carried, so he shuffles / steps on the spot and the camera shifts
   (seen on the balloon before Better Balloon fixed it). Not confirmed for the house yet.

## Why (game code)

- `world/buildings/cloudominium/cloud_drift.gd`: the home's pose is a pure function of
  `TimeOfDay.active_seconds` (`motion(t, pivot)`): waves up to ~6 m (X), 5 m (Z), 0.5 m (Y), one turn per
  hour. It steps every `STEP_SECONDS` = 0.1 s (`_move()`), moving `shell` and `frame`.
  - The **player** is moved by position only (`player.global_position = step * player.global_position`)
    when `holds(_feet(player))` — not his planted feet.
  - **Ponies** ride via `pony.set_moving_support(frame)` (riders refreshed every 1 s in `_update_riders()`,
    for nodes in group `pony_navigators` whose pony has no support and is inside `ABOARD`).
  - **Loose items** on layer 1<<17 are carried (`_carry_loose`).
  - Nothing carries world-placed **panels**.
  - `on_moved: Callable` is already used by `materials.gd` (single slot — don't hijack it).
  - The node is `CloudDrift` under the cloud runtime (`world/game_town_adapters.gd` sets `cloud_drift.game`).
- Ponies on a support follow it in `world/characters/locomotion/pony_locomotion.gd _follow_moving_support()`
  (called from `_physics_process`, ~line 1124). It returns early for `_held`, thrown or flight, and the FAR
  off-beat path (`_clock_gate` / `_clock_skip`) returns before it. Why a pony **lying in bed**
  (`night_rest.gd placed_in_bed()` → `reset_motion(at)` + `request_posture("lie_down")` +
  `posture.impact_flop()`; `cradle_rest.gd lay_down()`) stops following was **not pinned down**. Candidates:
  she isn't (or stops being) a rider while resting, or a resting/posture path skips the follow. A quick
  in-game print of `pony.moving_support` and her position in `frame.to_local()` over a few seconds would tell.

## Plan (agreed with the user)

New separate mod **Cloudominium Fixes** (`mods/cloudominium_fixes/`, id `cloudominium_fixes`, author modChad,
game 0.3.1-maredev), an `entry` Node script — no game files replaced. Find the drift node (e.g.
`Mods.on_node("res://world/buildings/cloudominium/cloud_drift.gd", ...)` or the `CloudDrift` node) and, each
frame, compare `drift.frame.global_transform` with last frame's; when it changed, `motion = now * last.affine_inverse()`:

1. **Resting ponies pinned to the house.** For ponies inside `drift.holds(pos)` whose posture is resting
   (lying / sitting / asleep: `pony.posture.active()` / `pony.resting_hold()` / `pony.sleeping`) and not held,
   thrown or flying: store her transform in the frame's local space when she settles, and after each step
   put her back at `frame.global_transform * local`. That is idempotent, so it stays correct even if the game
   sometimes carries her itself (no double move). Forget the stored pose when she stands, is picked up or leaves.
   Check how her feet/hoof plants and `_stance_root` behave when set directly (`_follow_moving_support()`
   carries `feet`, `_hoof_plants.carry(motion)`, `_stance_root` too — mirror that, or call
   `reset_motion()`; test which looks right).
2. **Panels ride with the house** while Anon is aboard: copy Better Balloon's `_carry_panels(balloon, motion)`
   (`mods/better_balloon/main.gd` ~line 220): briefcase (`inventory.case`, not in hand / not being moved),
   profile card (`inventory.inspector.panel` while `inspector.active`), customizer (`opened`), desktop Tab
   wrist strip (`inventory.wrist` with `_desktop_wrist`), map (`inventory.map_menu` while `_map_open()`).
   `panel.global_transform = motion * panel.global_transform`. Here `inventory` comes from `Mods.game.inventory`
   (the balloon read it from the balloon node).
3. **Anon's planted feet ride with the house** while he's aboard: copy Better Balloon's `_process()` feet
   carry (AnonBody `_feet` entries' `planted` / `from` / `to` positions and `yaw`, plus `_last_hip`), using
   the same `motion`. Find the AnonBody the way Better Balloon's `_anon_body()` does, without the balloon.
   Only if the feet shuffle is confirmed in game.

Order matters: run before the AnonBody plans its steps (Better Balloon uses `_process`), and after
cloud_drift's physics step.

## Constraints (project rules)

- Ask before building; send renders/tests to the user as code to run (the VM has 2 CPUs).
- Sign as modChad; pack name `cloudominium-fixes-v1.0.0.pck` via `mods/build_packs.sh cloudominium_fixes`;
  update `mods/.github/README.md` (update_readme.py does it when the pack exists).
- Don't change other mods without permission (Better Balloon is only a reference; copy its code, don't edit it).
- Desktop first; VR attempted, untested. Avoid clipping.
- `--check-only` doesn't know the `Mods` autoload; compile-check by loading the scripts from a temp scene run
  with the game's autoloads (as done for modChad's Mod Menu: `build/mm_check/check.tscn`).

## Test in game

Lay Rainbow Dash in her bed (carry her there), stand in the room for a minute: she should stay on the same
spot of the mattress. Open her profile card, the briefcase and the Tab menu: they should stay in front of
Anon. Stand still: no footsteps / shuffling.
