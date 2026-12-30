#!/usr/bin/env bash
# Builds each mod's .pck into mods/release_packs/ as <name>-v<version>.pck, the name being the mod's
# folder with _ as - and the version from its mod.json (mods/idle_life 1.2.0 ->
# mods/release_packs/idle-life-v1.2.0.pck). A pack of the same name there is replaced.
# A private mod ("private": true in its mod.json) builds into mods/private/ instead, which git ignores:
# private packs are never published.
#   ./build_packs.sh                     every mod here (not "wip": true ones)
#   ./build_packs.sh grooming teleport   just these
# The game's build tool packs every file in a mod's folder, so older packs (.pck at the top of
# the folder) and work folders are set aside in mods/.build_aside/ while the new one builds and
# put back afterwards, even on Ctrl-C. Work folders (2026-12-14, modChad): any folder in a mod
# holding a .gdignore, and source/ errors/ references/ screen_recordings/ blender/ _to_delete/
# at the top of a mod's folder. Nothing a mod loads may live in them.
# The game's built-in mods stay off while building (--bundled-dir none, 2026-12-30): they mount over
# mods/<id>/, so the build read an older mod.json (and would read older text scenes) from them.
# Afterwards update_readme.py brings .github/README.md's download table up to date.
set -u
MODS="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$(dirname "$MODS")"
OUT="$MODS/release_packs"
GODOT="${GODOT:-$PROJECT/tools/godot-4.5/Godot_v4.5-stable_linux.x86_64}"
ASIDE="$MODS/.build_aside"
WORK_DIRS=(source errors references screen_recordings blender _to_delete)
aside_id=""; aside_items=()
# Moves mod <id>'s older packs and work folders into mods/.build_aside/<id>/, same relative paths.
set_aside() {
	local id="$1" root="$MODS/$1" rel p kept old d
	local found=()
	for old in "$root"/*.pck; do [ -e "$old" ] && found+=("$(basename "$old")"); done
	for d in "${WORK_DIRS[@]}"; do [ -d "$root/$d" ] && found+=("$d"); done
	while IFS= read -r rel; do found+=("$rel"); done < <(cd "$root" && find . -mindepth 2 -name .gdignore -printf '%h\n' | sed 's|^\./||')
	aside_id="$id"; aside_items=()
	# Shortest paths first; a folder inside one already set aside goes with it.
	while IFS= read -r rel; do
		[ -n "$rel" ] || continue
		kept=1; for p in "${aside_items[@]}"; do case "$rel/" in "$p"/*) kept=0;; esac; done
		[ $kept = 1 ] || continue
		if [ -e "$ASIDE/$id/$rel" ]; then echo "FAILED  $id (mods/.build_aside/$id/$rel is left from an earlier build: move it back by hand)"; put_back; return 1; fi
		mkdir -p "$ASIDE/$id/$(dirname "$rel")"
		if mv "$root/$rel" "$ASIDE/$id/$rel"; then aside_items+=("$rel")
		else echo "FAILED  $id (cannot move $rel out of the way)"; put_back; return 1; fi
	done < <(printf '%s\n' "${found[@]}" | awk '{ print length($0) "\t" $0 }' | sort -n -s | cut -f2-)
	return 0
}
# Puts back whatever set_aside moved.
put_back() {
	local rel
	for rel in "${aside_items[@]}"; do
		mv "$ASIDE/$aside_id/$rel" "$MODS/$aside_id/$rel" || echo "WARNING $aside_id/$rel is still in mods/.build_aside/$aside_id/: move it back by hand"
	done
	aside_items=()
	[ -n "$aside_id" ] && [ -d "$ASIDE/$aside_id" ] && find "$ASIDE/$aside_id" -depth -type d -empty -delete 2>/dev/null
	aside_id=""
	return 0
}
trap 'put_back; rmdir "$ASIDE" 2>/dev/null; exit 130' INT TERM HUP
mkdir -p "$OUT"
if [ $# -gt 0 ]; then ids=("$@"); else
	ids=(); for f in "$MODS"/*/mod.json; do id="$(basename "$(dirname "$f")")"; [ "$id" = dinnerbone ] && continue
		# In-development mods ("wip": true in mod.json) only build when named: ./build_packs.sh <id>
		if grep -q '"wip"[[:space:]]*:[[:space:]]*true' "$f"; then echo "skipped $id (wip)"; continue; fi
		ids+=("$id"); done
fi
failed=0
for id in "${ids[@]}"; do
	manifest="$MODS/$id/mod.json"
	version="$(grep -o '"version"[[:space:]]*:[[:space:]]*"[^"]*"' "$manifest" 2>/dev/null | sed 's/.*"\([^"]*\)"$/\1/')"
	if [ -z "$version" ]; then echo "FAILED  $id (no version in $id/mod.json)"; failed=1; continue; fi
	name="${id//_/-}-v$version.pck"
	# Private mods ("private": true in mod.json) go to mods/private/, never to release_packs/.
	dest="$OUT"; dest_name="release_packs"
	if grep -q '"private"[[:space:]]*:[[:space:]]*true' "$manifest"; then dest="$MODS/private"; dest_name="private"; mkdir -p "$dest"; fi
	# Game-file replacers (hair_lite, optimare) pack with their own tools/pack.gd, from the files their
	# tools/reduce*.gd script staged in build/<id>/stage/ (run that first; see the mod's README).
	if [ -f "$MODS/$id/tools/pack.gd" ]; then
		if [ ! -d "$PROJECT/build/$id/stage" ]; then echo "FAILED  $id (no build/$id/stage: run its tools/reduce script first)"; failed=1; continue; fi
		cmd=("$GODOT" --headless --xr-mode off --path "$PROJECT" --script "res://mods/$id/tools/pack.gd" -- "$dest/$name" --bundled-dir none)
	else
		cmd=("$GODOT" --headless --xr-mode off --path "$PROJECT" --script res://tools/modding/build_mod.gd -- "$id" --out "$dest/$name" --bundled-dir none)
	fi
	# Older packs and work folders out of the mod's folder while it builds.
	if ! set_aside "$id"; then failed=1; continue; fi
	if "${cmd[@]}" 2>&1 | grep -q '^MOD_BUILT'; then
		echo "built   mods/$dest_name/$name"
	else
		echo "FAILED  $id (run its build command by hand to see why)"; failed=1
	fi
	put_back
done
rmdir "$ASIDE" 2>/dev/null
# The download table in .github/README.md, to match the packs now in release_packs/.
if command -v python3 >/dev/null; then python3 "$MODS/update_readme.py" || failed=1
else echo "python3 not found: update .github/README.md's Mods table by hand"; fi
exit $failed
