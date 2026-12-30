extends RefCounted
## Fishing: what bites, from where the float landed. Data in species.json.
## Water type comes from the water body's name (world/water/world_water.gd): HorsevilleCanals,
## River_<id>_<n>, Lake_<id>, Sea. All of the town's rivers and lakes are the one HorsevilleCanals
## mesh, so near the pier (Marigold Lake) it counts as a lake. Depth is the water surface minus the ground below the float.
## About 1 bite in 12 is junk; a rare fish now and then replaces its common kind when its
## conditions hold (time of day, water, how full the moon is).

const DATA := "res://mods/fishing/species.json"
static var _doc: Dictionary = {}

static func doc() -> Dictionary:
	if _doc.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if parsed is Dictionary: _doc = parsed
	return _doc

static func species() -> Dictionary: return doc().get("species", {})
static func rare() -> Dictionary: return doc().get("rare", {})
static func legends() -> Dictionary: return doc().get("legends", {})
static func baits() -> Dictionary: return doc().get("baits", {})
static func bottles() -> Array: return doc().get("bottles", [])
## The data row of any fish: common, rare or legend.
static func row(id: String) -> Dictionary:
	for table: Dictionary in [species(), rare(), legends()]:
		if table.has(id): return table[id]
	return {}
static func junk() -> Dictionary: return doc().get("junk", {}).get("items", {})

## Name for any id: species, rare or junk.
static func name_of(id: String) -> String:
	for table: Dictionary in [species(), rare(), legends(), junk()]:
		if table.has(id): return str(table[id].get("name", id.capitalize()))
	return id.capitalize()

## Every fish id: commons, rares, legends (the log's page order).
static func fish_ids() -> Array:
	return species().keys() + rare().keys() + legends().keys()

const WATER_LABELS := {"canal": "town river", "river": "river", "lake": "lake", "sea": "sea", "cantertown": "Cantertown canals", "everfree": "Everfree lake"}

## "canal", "river", "lake", "sea", "cantertown", "everfree" (a lake under the dark forest) or "" for a water collider.
static func water_kind(collider: Object, at := Vector3.INF) -> String:
	var node := collider as Node
	for _i in 3:
		if node == null: break
		var n := String(node.name)
		if n.begins_with("HorsevilleCanals"): return "lake" if _by_the_pier(node, at) else "canal"
		if n.begins_with("River_"): return "river"
		if n.begins_with("Lake_"): return "everfree" if at.is_finite() and preload("res://world/life/everfree_habitat.gd").strength(at) > .5 else "lake"
		if n.begins_with("Sea"): return "sea"
		node = node.get_parent()
	var up := collider as Node
	while up != null:
		if "cantertown" in String(up.name).to_lower() or "cantertown" in up.scene_file_path.to_lower(): return "cantertown"
		up = up.get_parent()
	return "river"  # baked native water (older scenes): flowing water is the safest guess

## Within 60 m of the fishing pier.
static func _by_the_pier(node: Node, at: Vector3) -> bool:
	if not at.is_finite() or not node.is_inside_tree(): return false
	for dock: Node in node.get_tree().get_nodes_in_group("fishing_docks"):
		if dock is Node3D and (dock as Node3D).global_position.distance_to(at) < 60.0: return true
	return false

static func time_band(hour: float) -> String:
	if hour >= 5.0 and hour < 8.0: return "dawn"
	if hour >= 8.0 and hour < 17.0: return "day"
	if hour >= 17.0 and hour < 20.0: return "dusk"
	return "night"

## {id, name, length, size_t[, rare][, legend][, junk, keep, line]} or {} when nothing lives there.
## `more`: {"rain": 0..1, "bait": id of baits(), "legends": true for the player's line, "gone": [legends
## that already bit this season]}.
static func pick(kind: String, depth: float, hour: float, rng: RandomNumberGenerator, moon := 0.0, season := "", more := {}) -> Dictionary:
	var rain := float(more.get("rain", 0.0)); var bait := str(more.get("bait", ""))
	var band := time_band(hour)
	if bool(more.get("legends", false)):
		for lid: String in legends():
			var l: Dictionary = legends()[lid]
			if lid in (more.get("gone", []) as Array) or not legend_here(l, kind, band, season, rain): continue
			if rng.randf() < float(l.get("chance", 0.0)) * (3.0 if bait == str(l.get("bait", "-")) else 1.0):
				var lt := rng.randf()
				return {"id": lid, "name": l.name, "length": lerpf(float(l.size[0]), float(l.size[1]), lt), "size_t": 1.0, "rare": true, "legend": true}
	var j: Dictionary = doc().get("junk", {})
	if rng.randf() < float(j.get("chance", 0.0)) * (.6 if bait != "" else 1.0):
		var got := _weighted(junk(), rng, func(row_: Dictionary) -> float: return float(row_.get("weight", 1.0)))
		if got != "":
			var row_: Dictionary = junk()[got]
			return {"id": got, "name": row_.name, "length": float(row_.get("base", .2)), "size_t": 0.0, "junk": true,
				"keep": bool(row_.get("keep", false)), "line": str(row_.get("line", ""))}
	var id := _weighted(species(), rng, func(s: Dictionary) -> float:
		var w: float = float(s.habitat.get(kind, 0.0)) * float(s.time.get(band, 1.0)) * float((s.get("season", {}) as Dictionary).get(season, 1.0))
		w *= lerpf(1.0, float(s.get("rain", 1.0)), clampf(rain * 2.0, 0.0, 1.0)) * float((s.get("bait", {}) as Dictionary).get(bait, 1.0))
		var d: Array = s.depth
		# Outside its depth range a fish is rarer, not impossible (depth is a rough read).
		if depth < float(d[0]): w *= .35
		elif depth > float(d[1]): w *= .6
		return w)
	if id == "": return {}
	var size: Array = species()[id].size
	var fish_name: String = species()[id].name
	var is_rare := false
	for rid: String in rare():
		var r: Dictionary = rare()[rid]
		if str(r.get("of", "")) != id: continue
		if r.has("time") and not band in r.time: continue
		if r.has("habitat") and not kind in r.habitat: continue
		if r.has("moon") and moon < float(r.moon): continue
		if rng.randf() < float(r.get("chance", 0.0)):
			id = rid; size = r.size; fish_name = r.name; is_rare = true; break
	# Sizes lean small: big ones are the stories.
	var t := pow(rng.randf(), 1.8)
	var out := {"id": id, "name": fish_name, "length": lerpf(float(size[0]), float(size[1]), t), "size_t": t}
	if is_rare: out["rare"] = true
	return out

static func legend_here(l: Dictionary, kind: String, band: String, season: String, rain: float) -> bool:
	if not kind in l.habitat: return false
	if l.has("time") and not band in l.time: return false
	if l.has("season") and season != "" and not season in l.season: return false
	return rain >= float(l.get("rain", 0.0))

static func _weighted(table: Dictionary, rng: RandomNumberGenerator, weight: Callable) -> String:
	var total := 0.0; var rows: Array = []
	for key: String in table:
		var w: float = weight.call(table[key]); rows.append([key, w]); total += w
	if total <= 0.0: return ""
	var roll := rng.randf() * total
	for r: Array in rows:
		roll -= r[1]
		if roll <= 0.0: return r[0]
	return rows.back()[0]
