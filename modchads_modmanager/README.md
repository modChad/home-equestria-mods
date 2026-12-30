# modChads modManager

- **Version:** 1.1.5
- **Author:** modChad
- **Made for:** Home: Equestria 0.3.1-maredev
- **Works on:** desktop (VR attempted, not tested)

A better **Settings → Mods**, in the game's own colours and fonts.

## Reload game

At the right of the tab bar: **Reload game** saves the open world and restarts the game at the **main menu** (press twice). It lights up when mod changes are waiting. The list under it can load straight **into your last save** or a chosen one instead. This replaces the Mod Reloader mod, which is retired: remove `mod-reloader-v1.0.0.pck` from your mods folder.

## Bundled Mods and User Mods

- **Two lists:** **Bundled Mods** (they come with the game; switch between those on by default and off by default) and **User Mods** (the ones in your mods folder).

- **Search** by name, author or description, and **sort** A–Z, on first, by author or by **load order** (numbered; a mod's details show its place too).
- **Patches:** a patch for another mod has its own row marked "Patch for …". It has no switch: it goes on and off with the mod it patches.
- **Filters:** All, On, Off, Needs restart, Has settings, each with a count.
- **Compact rows:** name, version and author with badges, a one-line description and an Off | On switch. The arrow opens the full description, the game's notes and the list of game files a mod replaces.
- **Restart notice** naming the mods that change at the next start.
- **Clean up old files:** when you've updated a mod and the older copy is still in your mods folder, **Clean up N old files** (press twice) moves them into an `old` folder inside your mods folder, which the game ignores. Empty it whenever you like. Problems has a **Move to old/** button on each one too. Nothing is deleted, and files that come with the game are never touched.
- **All on / All off** for the mods shown (scenario mods and bundled mods that are off by default are left out).
- **Settings** button on mods that add their own page to the settings sidebar, such as Flowing Manes.

## Problems

This tab appears only when something is wrong (the mod lists show a "See what's wrong" notice too). One card per problem, in plain words, with what to do and buttons that do it (show the mod in its list, switch it off, open the mods folder, look for an update). When mods.pones.top lists a newer version **by the same author** (an author named Anon or Anonymous never counts, as anyone can post under those names), the card offers **Update**, installed the same careful way as Install below; otherwise it says why and links the listing's page:

- a mod held back because it was made for an older game and replaces game files,
- a mod that could not be loaded, whose code does not run, or that needs another mod,
- an older copy of a mod you have twice in your mods folder (the game's built-in copy of a mod you have a newer version of is fine: it is just marked "Replaced by your …" under Bundled Mods),
- a scenario mod held back because another one is on,
- a mod that replaces core game scripts (saving and loading),
- a patch made for another version of the mod it patches,
- two mods that are on replacing the same game file, naming the one whose version is used (the one that loads last).

If mods.pones.top can't be reached, the tab says so and offers **Try again**; it doesn't keep asking by itself.

## Browse online

- The listings at [mods.pones.top](https://mods.pones.top/), newest first, with **newer versions of mods you have** at the top. Search, and filter by Updates for my mods, Not installed, Security check passed or Highest rated.
- Each listing shows its version, author, the site's security check result and whether you have it.
- **Install** (press twice) downloads the mod's `.pck` into your mods folder; it loads the next time the game starts. One-click installs and updates only download a `.pck` from **GitHub** whose security check found nothing; anything else (another host, a `.zip`, findings, not checked yet) shows why and links the listing's page instead.
- **Only the checked file is installed:** before downloading, modManager asks mods.pones.top for the fingerprint (SHA-256) of the exact file its security check looked at. The download is installed only if it matches; if the author changed the file since, or the site has no check of it yet, nothing is installed and you get the listing's page instead. Every redirect on the way has to stay on GitHub (or u.pone.rs, if allowed).
- **Clear file names:** installed mods are saved as `<name>-v<version>.pck` (for example `kissing-v1.2.13.pck`), so you can tell what each file is. An update sits next to the older copy, which **Clean up old files** can then tidy away. A file belonging to a different mod is never overwritten, and an old copy is only replaced once the new one is safely in place.
- **Downloads from u.pone.rs** (off by default): press **Allow** twice to also allow one-click installs from u.pone.rs and of listings whose security check had findings, still only when the file matches the one the site checked. **Stop** turns it off. Red-flagged listings and the content block are never allowed.
- **Filtered, no switch:** adult listings, listings about fillies, foals or colts, and a list of known restricted entries are never shown and can't be installed from this menu. The site has no reliable rating, so the menu reads each listing's own text and errs on the side of hiding. The bottom of the tab says how many are hidden. Your installed mods are never filtered.
- **Open website** opens mods.pones.top in your browser.
- A listing whose security check didn't finish says why, for example that the site couldn't download the file.
- Listings the site's security check red-flags are hidden too.
- The list is fetched when you open the tab (at most every 10 minutes) or press Refresh; it never polls.

## Install

Put `modchads-modmanager-v1.1.5.pck` in the game's `mods` folder, switch it on in **Settings → Mods** and restart the game.

## Things to know

- It changes only the Mods tab of the settings page (it extends `world/ui/settings_page.gd`), so a game update to that page may need a new version.
- Mods can run code on your computer. Listings are posted by players and are not checked by the game's developer.

## Changes

- **1.1.5** (2026-12-30): a mod built into the game no longer counts as a problem when you have a newer copy of it; it is marked "Replaced by your …" instead.
- **1.1.4** (2026-12-30): patches for other mods are shown; load order view, and conflicts say which mod wins; Browse says how many listings the filter hides and why a security check didn't finish; the Problems tab no longer asks mods.pones.top over and over when it can't be reached, and waits as long as the site asks.
- **1.1.3** (2026-12-30): based on the version built into the game (separate Bundled Mods and User Mods lists, Open website button, stricter listing filter in place of the Adult listings switch). Milky Way is listed again. Listings with several downloads (a `.pck` and a `.zip`) install again: the `.pck` is compared with its own security review, not the first one on the page.
- **1.1.2** (2026-12-10): fixes from the mods.pones.top security review of 1.1.1. Installs and updates only go ahead when the download's SHA-256 matches the file the site's review checked (unreviewed listings get Open page); every redirect is checked against the allowed hosts; updates are only offered from a listing with the same name and the same author (never Anon/Anonymous, never via search aliases); downloads get their own temporary file, are saved as `<name>-v<version>.pck`, never overwrite a different mod's file and never lose the old copy if saving fails; Clean up old files moves exactly the file the game recorded; Reload only relaunches an AppImage when the game really runs from that AppImage.
- **1.1.1** (2026-11-29): Clean up old files: older copies of updated mods can be moved to an `old` folder in your mods folder (Installed card, or Move to old/ in Problems).
- **1.1.0** (2026-11-27): renamed to modChads modManager (settings reset); optional u.pone.rs downloads switch; Open page links fixed (`/mod/37`, not `/mod/37.0`); GitHub `/blob/` download links are fetched as `/raw/`, and release-page links (`/releases/tag/<tag>`) are looked up through GitHub's API to find that release's `.pck`; three listings added to the hard block.
- **1.0.0** (2026-11-26): first release.
