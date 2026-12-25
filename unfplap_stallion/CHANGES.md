# Stallion Parts for unfplap: changes by modChad

Stallion Parts for unfplap is **Anon's** patch (0.4.8, part of the Pony Parity bundle). modChad's changes are listed
here; every other file is Anon's 0.4.8 byte for byte.

## 0.4.9 (2026-12-13)

- **unfplap works again with the patch installed.** 0.4.8 listed its extensions with `ext/dialogue_api.gd` before
  `ext/eligibility_api.gd`. Compiling the dialogue extension loads unfplap's `dialogue/api.gd`, which loads
  `memory/api.gd`, which loads `eligibility/api.gd` before the patch has extended it. unfplap's memory service then
  expected the original eligibility class, `memory.wire(eligibility)` failed its type check at startup
  (`res://mods/unfplap/main.gd:210`), and unfplap stopped setting itself up there: its anatomy, initiation, offer, HUD
  and roster services were never attached. The anatomy never showed (whatever the Anatomy setting, as a human too).
  `mod.json` now lists `eligibility_api`, `anatomy_player`, `pose_specs`, `anatomy_shapes`, `dialogue_api`,
  `fan_sensor`: no extension's compile loads a script that one later in the list extends.
- **Missionary lying beside her on a bed.** unfplap offers a pony player the missionary only when the mare lying on
  the bed is in front of his view (about 39 degrees), which she never is lying side by side, and the game holds a
  lying view to 70 degrees either side. New `ext/fan_sensor.gd` (extends unfplap's `offer/fan_sensor.gd`): when
  unfplap's own scan finds nopony, the nearest mare lying down within 1.6 m of him on the same bed is the candidate,
  whichever way he faces. Only while the missionary is open to him (Stallion Parts' provider: an adult stallion pony
  with the parts on and "Missionary" on). unfplap's own checks then decide as before.
- `mod.json`: version 0.4.8 → 0.4.9, author "Anon (modifications by modChad)".
- Not yet tested in game.
