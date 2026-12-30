# modChads modManager

- **Version:** 1.2.2
- **Author:** modChad
- **Made for:** Home: Equestria 0.3.2-maredev
- **Works on:** desktop (VR attempted, not tested)

A better **Settings → Mods**, in the game's own colours and fonts.

## Reload game

At the right of the tab bar: **Reload game** saves the open world and restarts the game at the **main menu** (press twice). If the save fails it tells you and doesn't restart, unless you press twice again to go without saving. It lights up when mod changes are waiting. The list under it can load straight **into your last save** or a chosen one instead. This replaces the Mod Reloader mod, which is retired: remove `mod-reloader-v1.0.0.pck` from your mods folder.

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

## Mods that don't work together

- **"Doesn't work with …"** marks two mods that change the same part of the game in ways that can't be combined. modManager compares the mods you have by reading them; it never runs them to find out. The label is faint while one of the two is off.
- **"Broken on this game version"** marks a mod known not to fit the game you have. It is checked against your own game, so it only shows where it is true.
- **Browse online** shows both labels before you install, from a short list of known cases, and the first press of Install says so too. Nothing is blocked: the choice is yours.
- No label doesn't mean two mods are sure to get along. Only clashes that can be seen in their files are found.

## Problems

This tab appears only when something is wrong (the mod lists show a "See what's wrong" notice too). One card per problem, in plain words, with what to do and buttons that do it (show the mod in its list, switch it off, open the mods folder, look for an update). When mods.pones.top lists a newer version **by the same author** (an author named Anon or Anonymous never counts, as anyone can post under those names), the card offers **Update** (a mod you installed from here only takes updates from the listing it came from), installed the same careful way as Install below; otherwise it says why and links the listing's page:

- a mod held back because it was made for an older game and replaces game files,
- a mod that could not be loaded, whose code does not run, or that needs another mod,
- an older copy of a mod you have twice in your mods folder (the game's built-in copy of a mod you have a newer version of is fine: it is just marked "Replaced by your …" under Bundled Mods),
- a scenario mod held back because another one is on,
- a mod that replaces core game scripts (saving and loading),
- a patch made for another version of the mod it patches,
- two mods that are on and don't work together, with a button to switch one off,
- two mods that are on replacing the same game file, naming the one whose version is used (the one that loads last).

If mods.pones.top can't be reached, the tab says so and offers **Try again**; it doesn't keep asking by itself.

## Browse online

- The listings at [mods.pones.top](https://mods.pones.top/), newest first, with **newer versions of mods you have** at the top. Search, and filter by Updates for my mods, Not installed, Security check passed or Highest rated.
- Each listing shows its version, author, the site's security check result and whether you have it.
- **Install** (press twice) downloads the mod's `.pck` into your mods folder; it loads the next time the game starts. The first press asks the site for its check of that exact file and shows the result; you then have ten seconds to press again. One-click installs need a `.pck` on **GitHub** that the site has looked at and found nothing wrong with so far. The site rarely finishes a check, so "incomplete" doesn't block an install, but it doesn't mean the mod is safe either. Anything else (another host, a `.zip`, findings, not checked yet) shows why and links the listing's page instead.
- **Only the checked file is installed:** at the first press, modManager asks mods.pones.top for the fingerprint (SHA-256) of the exact file its security check looked at. The download is installed only if it matches; if the author changed the file since, or the site has no check of it yet, nothing is installed and you get the listing's page instead. Every redirect on the way has to stay on GitHub (or u.pone.rs, if allowed).
- **Mods you already have** are recognised by name and author, by the listing you installed them from, or by the file name modManager gave them, as some mods call themselves something else than their listing. If a download turns out to be the very file you have, nothing changes and it says so. A mod you added by hand can be offered an update by its name and author; modManager then reminds you to check that it really is the same author.
- **Clear file names:** installed mods are saved as `<name>-v<version>.pck` (for example `kissing-v1.2.13.pck`), so you can tell what each file is. An update sits next to the older copy, which **Clean up old files** can then tidy away. A file belonging to a different mod, or one modManager doesn't know the origin of, is never overwritten, and an old copy is only replaced once the new one is safely in place.
- **Two more switches** at the bottom, both off by default (press **Allow** twice; **Stop** turns one off): **Downloads from u.pone.rs**, and **Mods with security findings**. Either way, only the exact file the site checked is installed, and red-flagged and filtered listings never are.
- **NSFW mods** are hidden until you switch them on at the bottom of the tab (off by default, press **Allow** twice). The site doesn't rate its listings, so modManager goes by each listing's own text and can miss some.
- **Always hidden, whatever the switch says:** mods about fillies, foals or colts (apart from a few harmless ones cleared by hand), any adult listing that mentions a child character, and blocked listings. The bottom of the tab says how many. Your installed mods are never filtered.
- **Open website** opens mods.pones.top in your browser.
- A listing whose security check didn't finish says why, for example that the site couldn't download the file.
- Listings the site's security check red-flags are hidden too.
- The list is fetched when you open the tab (at most every 10 minutes) or press Refresh; it never polls.

## Install

Put `modchads-modmanager-v1.2.2.pck` in the game's `mods` folder, switch it on in **Settings → Mods** and restart the game.

## Things to know

- It changes only the Mods tab of the settings page (it extends `world/ui/settings_page.gd`), so a game update to that page may need a new version.
- Mods can run code on your computer. Listings are posted by players and are not checked by the game's developer.

## Changes

- **1.2.2** (2026-12-30): fixes from the mods.pones.top security review of 1.2.1. The first press of Install shows the check of the exact file, and the second only counts for what was shown; a mod keeps the listing it was installed from; a reminder when an update is matched by name only; files of unknown origin are never overwritten; the GitHub release lookup stays on GitHub; logs cut everything private from links; Clean up doesn't follow a linked `old` folder; the clash check only reads a mod's own scripts; a leftover "load this save" note is ignored if it can't be removed. A failed install can be tried again after Refresh.
- **1.2.1** (2026-12-30): mods whose own name differs from their listing's are recognised as installed (and get updates); installing the exact file you already have says so instead of failing; no repeated update offers when a pack carries an older version number than its listing; a site security check that failed to run counts as unfinished instead of stopping the install.
- **1.2.0** (2026-12-30): shows which mods don't work together and which are broken on your game version, in the mod lists, Problems and Browse online. From the mods.pones.top security review of 1.1.5: a security result modManager doesn't know stops the install; if a replaced file can't be put back, the message says what it is called now; the reload log leaves out launch arguments and folders.
- **1.1.6** (2026-12-30): fixes from the mods.pones.top security review of 1.1.4. An install needs the site's review of that exact file and release; the review can only come from the site itself; mods with findings have their own switch, apart from u.pone.rs; the result is shown before you confirm; a mod installed from here only takes updates from its own listing; a file is only replaced by the same mod; logs leave out the private parts of links; Reload stops if the game couldn't save. New **NSFW mods** switch (off by default); mods about fillies stay blocked whatever it says.
- **1.1.5** (2026-12-30): a mod built into the game no longer counts as a problem when you have a newer copy of it; it is marked "Replaced by your …" instead.
- **1.1.4** (2026-12-30): patches for other mods are shown; load order view, and conflicts say which mod wins; Browse says how many listings the filter hides and why a security check didn't finish; the Problems tab no longer asks mods.pones.top over and over when it can't be reached, and waits as long as the site asks.
- **1.1.3** (2026-12-30): based on the version built into the game (separate Bundled Mods and User Mods lists, Open website button, stricter listing filter in place of the Adult listings switch). Milky Way is listed again. Listings with several downloads (a `.pck` and a `.zip`) install again: the `.pck` is compared with its own security review, not the first one on the page.
- **1.1.2** (2026-12-10): fixes from the mods.pones.top security review of 1.1.1. Installs and updates only go ahead when the download's SHA-256 matches the file the site's review checked (unreviewed listings get Open page); every redirect is checked against the allowed hosts; updates are only offered from a listing with the same name and the same author (never Anon/Anonymous, never via search aliases); downloads get their own temporary file, are saved as `<name>-v<version>.pck`, never overwrite a different mod's file and never lose the old copy if saving fails; Clean up old files moves exactly the file the game recorded; Reload only relaunches an AppImage when the game really runs from that AppImage.
- **1.1.1** (2026-11-29): Clean up old files: older copies of updated mods can be moved to an `old` folder in your mods folder (Installed card, or Move to old/ in Problems).
- **1.1.0** (2026-11-27): renamed to modChads modManager (settings reset); optional u.pone.rs downloads switch; Open page links fixed (`/mod/37`, not `/mod/37.0`); GitHub `/blob/` download links are fetched as `/raw/`, and release-page links (`/releases/tag/<tag>`) are looked up through GitHub's API to find that release's `.pck`; three listings added to the hard block.
- **1.0.0** (2026-11-26): first release.
