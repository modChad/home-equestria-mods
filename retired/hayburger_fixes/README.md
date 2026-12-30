# Hayburger Fixes

> **Retired (2026-12-30):** the game has since reworked its Hayburger, and this mod no longer fits it: it does not load on newer versions. Switch it off and delete `hayburger-fixes-v1.0.0.pck`.

- **Version:** 1.0.0
- **Author:** modChad
- **Made for:** Home: Equestria 0.3.2-maredev
- **Works on:** desktop (VR attempted, not tested)

Fixes for the Hayburger restaurant:

- **Customers get in:** the doorway was missing from the ponies' walking map, so customers bunched up outside and gave up. They now walk in, and a pony who is already inside goes straight to the counter.
- **Customers get out:** fed ponies waiting to leave get their turn at the door instead of waiting behind a stream of new customers.
- **Queue:** three ponies order side by side at the counter; up to three more wait in single file behind them and step up when a place frees.
- **Bell:** a short bell dings when a pony places her order.
- **Stuck burger:** if a customer leaves before you serve her and no other ticket matches the burger on the tray, the tray is cleared so you can build the next one.
- **Scraps bin:** holding food over the bin makes the whole bin glow with the hint "LMB to dispose".
- **Picking a customer up** pauses her visit instead of cancelling it. Put her down inside and she goes back to the counter.
- **Repeat orders:** a pony served at the counter won't come back as a counter customer for 4 in-game hours. Self-service and planned meals are unaffected.
- **Stuck customers:** a pony who fails to reach the restaurant three times in a row is moved back to her spawn point.
- **Doorway kept clear:** ponies no longer stop to rest, sit or lie down in the doorway or the street just outside it.

## Install

Put `hayburger-fixes-v1.0.0.pck` in your mods folder.

## Things to know

- The repeat-order limit lasts for the play session; it isn't saved.
- The log mentions the mod when it fixes the doorway at load and when it sends a stuck pony back to her spawn point (lines start with `[hayburger_fixes]`).
