extends RefCounted
## Which mods don't work together, and which don't fit this version of the game. Advice only: it
## switches nothing off and stops no install.
## - Installed mods (clashes): read, never run. Two mods that extend the same game script clash when
##   both declare the same name there (the later one can't load) or both replace the same function
##   without passing the call on (the earlier one's change is lost).
## - Listings (listing_clashes, listing_broken): a pack can't be read before it is downloaded, so
##   these come from the short lists below, found by comparing every pack on mods.pones.top.

const LOADER := preload("res://world/modding/mod_loader.gd")

## Known clashes: [listing id, mod id, newest version it was seen in ("" = every version)] twice, and why.
const KNOWN := [
	[["127", "night_sky", ""], ["183", "sun_moon_ceremony", ""], "True Night Sky already contains Ceremony of the Sun and Moon."],
	[["127", "night_sky", ""], ["137", "princess_manes", ""], "True Night Sky already contains Ethereal Manes."],
	[["179", "this_really_pisses_me_off", "2.3"], ["51", "glimmer_mod", "1.1.0"], ""],
]
## Mods made for older game scripts: listing id, mod id, newest version it was seen in, and what to
## look for in the game: a function that now takes more than `most` parameters, or a name (`has`) that
## the mod declares too. Nothing is said when the player's game doesn't match.
const OUTDATED := [
	{"listing": "117", "id": "hayburger_fixes", "version": "1.0.0", "script": "res://world/minigames/hayburger/hayburger_customers.gd", "function": "_claim", "most": 4},
	{"listing": "192", "id": "applejacks_lion_costume", "version": "1.0", "script": "res://world/mechanics/gifts/gifts.gd", "function": "received", "most": 4},
	{"listing": "179", "id": "this_really_pisses_me_off", "version": "2.3", "script": "res://world/mechanics/gifts/gifts.gd", "function": "received", "most": 4},
	{"listing": "51", "id": "glimmer_mod", "version": "1.1.0", "script": "res://world/ui/profile/pony_profile_view.gd", "has": "STYLE"},
]
const MOST_TEXT := 1 << 20   # bytes; the loader's own limit for a script in a pack
const NOT_BOTH := "They change the same parts of the game in ways that can't be combined."

## pack file -> [{target, names, functions}] and "a|b" -> clash or {}: packs don't change while the game runs.
static var _read: Dictionary = {}
static var _compared: Dictionary = {}
static var _outdated: Dictionary = {}
static var _name_line := RegEx.create_from_string("(?m)^(?:@\\w+(?:\\([^)\\n]*\\))?\\s+)*(?:static\\s+)?(?:var|const|signal|enum|class)\\s+(\\w+)")
static var _func_line := RegEx.create_from_string("(?m)^(?:@\\w+(?:\\([^)\\n]*\\))?\\s+)*(?:static\\s+)?func\\s+(\\w+)\\s*\\(")
static var _extends_line := RegEx.create_from_string("(?m)^extends\\s+[\"']([^\"']+)[\"']")
static var _next_block := RegEx.create_from_string("(?m)^[^\\s#)]")


## Every pair of installed mods that can't work together: [{a, b, names, on, why, keep}]. a and b are
## pack rows in load order; `on` = both are switched on; `keep` = the file of the one that contains the other.
static func clashes() -> Array:
	var rows: Array = LOADER.packs.filter(func(r: Dictionary) -> bool: return str(r.superseded_by).is_empty())
	var users := {}   # game script -> [row index]
	for i in rows.size():
		for part: Dictionary in _parts(rows[i]):
			if not users.has(part.target): users[part.target] = []
			if not i in users[part.target]: (users[part.target] as Array).append(i)
	var pairs := {}
	for target: String in users:
		var who: Array = users[target]
		for x in who.size():
			for y in range(x + 1, who.size()): pairs[Vector2i(who[x], who[y])] = true
	var out: Array = []
	for pair: Vector2i in pairs:
		var a: Dictionary = rows[pair.x]; var b: Dictionary = rows[pair.y]
		if str(a.patch_of) == str(b.file) or str(b.patch_of) == str(a.file): continue
		var key := "%s|%s" % [a.file, b.file]
		if not _compared.has(key): _compared[key] = _compare(_parts(a), _parts(b))
		if not _compared[key]: continue
		var known := _known(a, b)
		out.append({"a": a, "b": b, "on": LOADER.switched_on(str(a.file)) and LOADER.switched_on(str(b.file)),
			"why": str(known.get("why", "")) if not str(known.get("why", "")).is_empty() else NOT_BOTH, "keep": str(known.get("keep", ""))})
	return out


## The clashes one pack is part of: [{name, on, why}], `name` being the other mod's.
static func of_file(file: String, found: Array) -> Array:
	var out: Array = []
	for c: Dictionary in found:
		if str(c.a.file) == file: out.append({"name": title(c.b), "on": c.on, "why": c.why})
		elif str(c.b.file) == file: out.append({"name": title(c.a), "on": c.on, "why": c.why})
	return out


static func title(row: Dictionary) -> String:
	if not str(row.title).is_empty(): return str(row.title)
	for mod: Dictionary in LOADER.mods:
		if mod.file == row.file: return str(mod.name)
	return str(row.file).get_file().get_basename()


## Whether an installed pack is known not to fit this version of the game.
static func row_broken(row: Dictionary) -> bool:
	for entry: Dictionary in OUTDATED:
		var declared: Dictionary = row.get("declared", {})
		if declared.has(entry.id) and not LOADER.version_older(str(entry.version), str((declared[entry.id] as Dictionary).get("version", ""))) and _outdated_now(entry): return true
	return false


## Whether a listing is known not to fit this version of the game.
static func listing_broken(listing: String, version: String) -> bool:
	for entry: Dictionary in OUTDATED:
		if entry.listing == listing and not LOADER.version_older(str(entry.version), version) and _outdated_now(entry): return true
	return false


## The installed mods a listing is known not to work with: [{name, on, why}].
static func listing_clashes(listing: String, version: String) -> Array:
	var out: Array = []
	for entry: Array in KNOWN:
		for side in 2:
			var mine: Array = entry[side]; var other: Array = entry[1 - side]
			if mine[0] != listing or not _within(mine, version): continue
			for row: Dictionary in LOADER.packs:
				var declared: Dictionary = row.declared
				if str(row.superseded_by).is_empty() and declared.has(other[1]) and _within(other, str((declared[other[1]] as Dictionary).get("version", ""))):
					out.append({"name": title(row), "on": LOADER.switched_on(str(row.file)), "why": str(entry[2]) if not str(entry[2]).is_empty() else NOT_BOTH})
	return out


static func _within(side: Array, version: String) -> bool:
	return str(side[2]).is_empty() or not LOADER.version_older(str(side[2]), version)


## The KNOWN entry for two installed packs: {why, keep}. `keep` only where one contains the other.
static func _known(a: Dictionary, b: Dictionary) -> Dictionary:
	for entry: Array in KNOWN:
		for pair: Array in [[a, b], [b, a]]:
			if (pair[0].declared as Dictionary).has(entry[0][1]) and (pair[1].declared as Dictionary).has(entry[1][1]):
				return {"why": entry[2], "keep": str(pair[0].file) if not str(entry[2]).is_empty() else ""}
	return {}


static func _compare(mine: Array, theirs: Array) -> bool:
	for a: Dictionary in mine:
		for b: Dictionary in theirs:
			if a.target != b.target: continue
			for name: String in a.names:
				if (b.names as Dictionary).has(name) or (b.functions as Dictionary).has(name): return true
			for name: String in a.functions:
				if (b.names as Dictionary).has(name): return true
				if not (b.functions as Dictionary).has(name): continue
				var x: Array = a.functions[name]; var y: Array = b.functions[name]
				if not x[0] and not y[0] and x[1] != y[1]: return true
	return false


## What a pack adds to game scripts, from its text.
static func _parts(row: Dictionary) -> Array:
	var file := str(row.file)
	# Its mods' extends lists are known once it is mounted, which can happen while the game runs.
	var key := file + ("|mounted" if bool(row.mounted) else "")
	if not _read.has(key): _read[key] = _read_pack(row)
	return _read[key]


static func _read_pack(row: Dictionary) -> Array:
	var out: Array = []
	var index := {} if bool(row.mounted) else LOADER.pack_index(str(row.path), int(row.get("offset", 0)))
	for id: String in (row.declared as Dictionary):
		var folder := "res://mods/%s/" % id
		var doc: Variant = LOADER.parse(_text(row, index, folder + "mod.json"))
		if not doc is Dictionary or not (doc as Dictionary).get("extends") is Array: continue
		for path: Variant in (doc as Dictionary).extends:
			if not path is String or not _own(row, path): continue
			var text := _text(row, index, path)
			var found := _extends_line.search(text)
			if found == null: continue
			var target := found.get_string(1)
			if not target.begins_with("res://"): target = (path as String).get_base_dir().path_join(target).simplify_path()
			out.append(_outline(text, target))
	return out


## Whether a path a mod.json names is a script of that pack's own mods (never another file of the
## computer or the game).
static func _own(row: Dictionary, path: String) -> bool:
	if path.simplify_path() != path or path.get_extension() != "gd": return false
	for id: String in (row.declared as Dictionary):
		if path.begins_with("res://mods/%s/" % id): return true
	return false


static func _text(row: Dictionary, index: Dictionary, path: String) -> String:
	if bool(row.mounted):
		var file := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
		return file.get_as_text() if file != null and file.get_length() <= MOST_TEXT else ""
	return LOADER.pack_text(str(row.path), index[path]) if index.has(path) else ""


## {target, names: {name: true}, functions: {name: [passes the call on, its text]}} of one extension.
static func _outline(text: String, target: String) -> Dictionary:
	var names := {}; var functions := {}
	for m: RegExMatch in _name_line.search_all(text): names[m.get_string(1)] = true
	for m: RegExMatch in _func_line.search_all(text):
		var name := m.get_string(1)
		if name in ["_init", "_static_init"]: continue   # GDScript runs every script's own
		var from := text.find("\n", m.get_end())
		var stop := _next_block.search(text, from + 1) if from >= 0 else null
		var body := text.substr(m.get_end(), (stop.get_start() if stop != null else text.length()) - m.get_end())
		# A static function can't use super here: mods look up the script below and call("name").
		var passes := body.contains("super(") or body.contains("super.%s(" % name) or body.contains("call(\"%s\"" % name) or body.contains("call('%s'" % name)
		functions[name] = [passes, body.strip_edges()]
	return {"target": target, "names": names, "functions": functions}


## Whether the game's own script no longer matches what an OUTDATED mod was made for.
static func _outdated_now(entry: Dictionary) -> bool:
	var key := "%s|%s" % [entry.script, entry.get("function", entry.get("has", ""))]
	if _outdated.has(key): return _outdated[key]
	var result := false
	if ResourceLoader.exists(str(entry.script)):
		# Mods may stand on top: the game's own script is the lowest one that still has it.
		var script := load(str(entry.script)) as Script
		while script != null:
			if entry.has("has"): result = result or script.get_script_constant_map().has(entry.has)
			for method: Dictionary in script.get_script_method_list():
				if method.name == entry.get("function", ""): result = (method.args as Array).size() > int(entry.most)
			script = script.get_base_script()
	_outdated[key] = result
	return result
