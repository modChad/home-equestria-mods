extends RefCounted
## Settings → Mods, Browse online: the listings at mods.pones.top (read-only GET of /api/mods, as
## its AGENTS.md describes), newest first, with newer versions of mods you have at the top.
## Only eligible listings reach the cache, update suggestions, links and install controls.
## Open website always goes to the site root in the external browser. Fetched when
## the tab opens (at most every CACHE_SECONDS) or on Refresh, never polled. Install downloads a
## .pck over HTTPS into the mods folder after a second press, checks it is a Godot pack, and the
## game loads it at the next start. One-click installs and updates need a download from a trusted
## host (GitHub) and a security check without findings (install_check). Two switches, both off by
## default, widen that: one allows u.pone.rs, the other listings whose check has findings. The site
## finishes few checks, so an unfinished one doesn't block; the confirm message says so. Red-flagged
## listings and the hard block stay out. Anything else, a .zip or
## no download opens the listing's page instead. The index and downloads are shared with the
## Problems tab (ensure_index, download).

const STYLE := preload("res://world/ui/menu_style.gd")
const LOADER := preload("res://world/modding/mod_loader.gd")
const FILTER := preload("res://mods/modchads_modmanager/menu/content_filter.gd")
const COMPAT := preload("res://mods/modchads_modmanager/menu/compat.gd")
const INDEX := "https://mods.pones.top"
const AGENT := "modChads-modManager/1.2.2 (Home: Equestria)"
const CACHE_SECONDS := 600.0
const PAGE_SIZE := 30
const MOST_BYTES := 400 * 1024 * 1024
const ARM_SECONDS := 5.0
## How long the second press of Install / Update has, to leave time to read what the first one shows.
const CONFIRM_SECONDS := 10.0
const CHECKING := "Checking the site's review…"
## Hosts a one-click install or update may download from (and their subdomains).
const TRUSTED_HOSTS := ["github.com", "githubusercontent.com"]
## Allowed only while the player's "u.pone.rs" switch is on (allow_pone).
const PONE_HOSTS := ["u.pone.rs"]
## Security check states that block a one-click install or update.
const BAD_REVIEWS := ["red_flag", "findings", "mixed"]
## The other states an install may go ahead with. Any the site adds later is refused until it is known here.
const OPEN_REVIEWS := ["no_findings", "incomplete", "stale", "failed"]
const MODES := [["newest", "Newest"], ["mine", "Updates for my mods"], ["new", "Not installed"], ["checked", "Security check passed"], ["rated", "Highest rated"]]
const REVIEW := {"no_findings": ["Security check: no findings", "mint"], "findings": ["Security check: findings", "peach"],
	"incomplete": ["Security check: incomplete", "butter"], "not_reviewed": ["Not checked yet", "faint"],
	"stale": ["Security check: out of date", "butter"], "failed": ["Security check: didn't finish", "butter"], "mixed": ["Security check: downloads differ", "peach"]}

## Kept between visits to the tab (blocked listings are never stored).
static var cache: Array = []
static var cache_at := -1.0
static var hidden_filter := 0
static var hidden_flag := 0
## The player's choices (off by default): downloads from u.pone.rs, and mods whose security check has
## findings. Neither reaches red flags or the hard block.
static var allow_findings := false
## The player's "NSFW mods" choice (off by default). Never reaches the filter's hard block.
static var show_nsfw := false
## "<listing id>|<name>" -> adult or not, for the listings in the cache (the text is read once per fetch).
static var _nsfw: Dictionary = {}
static var hidden_nsfw := 0
static var allow_pone := false
## Switch id -> when its "Allow" was first pressed; a second press within ARM_SECONDS turns it on.
static var _switch_armed: Dictionary = {}
static var _settings_read := false
const SETTINGS_ID := "modchads_modmanager"

static var last_error := ""
## No request before this time (_now() seconds): the site answered 429 or 503 and asked to wait.
static var _wait_until := 0.0
const WAIT_SECONDS := 60.0   # when it gives no usable Retry-After
## listing id -> "Downloading…", "Installed: restart to load", "Failed: …"
static var installing: Dictionary = {}
static var fetching := false
static var _waiters: Array[Callable] = []
## listing id -> {at, what, report} of the first Install / Update press (shared by every view; is_armed).
static var armed: Dictionary = {}

var page
var list: VBoxContainer
var body: VBoxContainer
var chips: HFlowContainer
var query := ""
var mode := "newest"
var shown := PAGE_SIZE
var loading := false



## mods.pones.top ids arrive as JSON numbers, which Godot parses as floats (37 -> "37.0").
static func listing_id(item: Dictionary) -> String:
	var v = item.get("id", "")
	if typeof(v) == TYPE_FLOAT and v == floor(v):
		return str(int(v))
	return str(v)


func _init(settings_page, tab_list: VBoxContainer) -> void:
	page = settings_page; list = tab_list
	_read_settings()
	var fs: int = page.font_size
	var bar := HBoxContainer.new(); bar.add_theme_constant_override("separation", 8); list.add_child(bar)
	var field := LineEdit.new(); field.placeholder_text = "Search mods.pones.top…"; field.clear_button_enabled = true
	field.max_length = 80; field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_font_size_override("font_size", fs - 1); field.focus_entered.connect(page._redraw); bar.add_child(field)
	field.text_changed.connect(func(text: String) -> void: query = text; shown = PAGE_SIZE; fill())
	var refresh: Button = page._button(bar, "Refresh", func() -> void:
		loading = true; fill()
		ensure_index(page, func() -> void:
			loading = false
			if _alive(): fill(), true))
	refresh.add_theme_font_size_override("font_size", fs - 3)
	var website: Button = page._button(bar, "Open website", _open_website)
	website.add_theme_font_size_override("font_size", fs - 3)
	website.tooltip_text = "Open mods.pones.top in your browser"
	chips = HFlowContainer.new(); chips.add_theme_constant_override("h_separation", 6); chips.add_theme_constant_override("v_separation", 6)
	list.add_child(chips)
	body = VBoxContainer.new(); body.add_theme_constant_override("separation", 6)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_child(body)
	fetch()


static func _settings_path() -> String:
	return Mods.data_folder(SETTINGS_ID).path_join("settings.cfg")


static func _read_settings() -> void:
	if _settings_read: return
	_settings_read = true
	var cfg := ConfigFile.new()
	if cfg.load(_settings_path()) == OK:
		allow_pone = cfg.get_value("browse", "allow_pone_rs", false) == true
		allow_findings = cfg.get_value("browse", "allow_findings", false) == true
		show_nsfw = cfg.get_value("browse", "show_nsfw", false) == true


static func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(_settings_path())
	cfg.set_value("browse", "allow_pone_rs", allow_pone)
	cfg.set_value("browse", "allow_findings", allow_findings)
	cfg.set_value("browse", "show_nsfw", show_nsfw)
	DirAccess.make_dir_recursive_absolute(_settings_path().get_base_dir())
	cfg.save(_settings_path())


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _alive() -> bool:
	return is_instance_valid(body) and body.is_inside_tree()


func fetch() -> void:
	loading = true
	if _alive(): fill()
	ensure_index(page, func() -> void:
		loading = false
		if _alive(): fill())


## Calls `done` once the index is in the cache (fetched now when it is missing, stale or `force`).
## One request at a time: callers that ask while it runs are called when it finishes.
static func ensure_index(host: Node, done: Callable, force := false) -> void:
	if not force and cache_at >= 0.0 and _now() - cache_at <= CACHE_SECONDS:
		last_error = ""; done.call(); return
	if not fetching and _now() < _wait_until:
		last_error = "mods.pones.top asked to wait: try again in %d s." % ceili(_wait_until - _now())
		done.call(); return
	_waiters.append(done)
	if fetching: return
	fetching = true; last_error = ""
	var http := HTTPRequest.new(); http.timeout = 20.0; http.body_size_limit = 16 * 1024 * 1024; http.max_redirects = 0
	host.add_child(http)
	http.request_completed.connect(func(result: int, code: int, headers: PackedStringArray, bytes: PackedByteArray) -> void:
		http.queue_free(); _on_index(result, code, headers, bytes))
	var err := http.request(INDEX + "/api/mods", ["Accept: application/json", "User-Agent: " + AGENT])
	if err != OK:
		http.queue_free(); _finish("Could not start the request (error %d)." % err)


static func _finish(why: String) -> void:
	fetching = false; last_error = why
	var waiting := _waiters.duplicate(); _waiters.clear()
	for w: Callable in waiting:
		if w.is_valid(): w.call()



## An adult listing while the player's "NSFW mods" switch is off.
static func hidden_by_choice(item: Dictionary) -> bool:
	if show_nsfw: return false
	var id := listing_id(item)
	if id.is_empty(): return FILTER.is_nsfw(item)
	var key := id + "|" + str(item.get("name", ""))
	if not _nsfw.has(key): _nsfw[key] = FILTER.is_nsfw(item)
	return _nsfw[key]


## The seconds a Retry-After header asks for (1 s to 1 h); WAIT_SECONDS without a usable one.
static func _retry_after(headers: PackedStringArray) -> float:
	for h: String in headers:
		if h.to_lower().begins_with("retry-after:"):
			var value := h.substr(12).strip_edges()
			if value.is_valid_int(): return clampf(float(value), 1.0, 3600.0)
	return WAIT_SECONDS


static func _on_index(result: int, code: int, headers: PackedStringArray, bytes: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS: _finish("Could not reach mods.pones.top (%s)." % _result_text(result)); return
	if code == 429 or code == 503:
		_wait_until = _now() + _retry_after(headers)
		_finish("mods.pones.top is busy and asked to wait: try again in %d s." % ceili(_wait_until - _now())); return
	if code != 200: _finish("mods.pones.top answered %d." % code); return
	var data: Variant = JSON.parse_string(bytes.get_string_from_utf8())
	if not data is Array: _finish("mods.pones.top sent something this menu does not understand."); return
	var kept: Array = []
	hidden_filter = 0; hidden_flag = 0
	for item: Variant in data:
		if FILTER.hard_blocked(item): hidden_filter += 1; continue
		var review: Variant = (item as Dictionary).get("security_review", {})
		if review is Dictionary and str((review as Dictionary).get("state", "")) == "red_flag": hidden_flag += 1; continue
		kept.append(item)
	cache = kept; cache_at = _now(); _nsfw = {}
	for id: String in installing.keys():
		if str(installing[id]).begins_with("Failed"): installing.erase(id)   # a new list: try again
	_finish("")


## Godot's HTTPRequest results in plain words (the number is HTTPRequest.Result).
const RESULTS := {
	0: ["SUCCESS", "it worked"],
	1: ["CHUNKED_BODY_SIZE_MISMATCH", "the server sent a broken reply"],
	2: ["CANT_CONNECT", "could not connect to the server"],
	3: ["CANT_RESOLVE", "no internet, or the server's address can't be found"],
	4: ["CONNECTION_ERROR", "the connection dropped"],
	5: ["TLS_HANDSHAKE_ERROR", "the secure (HTTPS) connection failed"],
	6: ["NO_RESPONSE", "the server didn't answer"],
	7: ["BODY_SIZE_LIMIT_EXCEEDED", "the file is too big"],
	8: ["BODY_DECOMPRESS_FAILED", "the reply couldn't be unpacked"],
	9: ["REQUEST_FAILED", "the request couldn't be sent"],
	10: ["DOWNLOAD_FILE_CANT_OPEN", "couldn't write to the mods folder"],
	11: ["DOWNLOAD_FILE_WRITE_ERROR", "writing the file failed (disk full?)"],
	12: ["REDIRECT_LIMIT_REACHED", "the server sent the download elsewhere more times than allowed"],
	13: ["TIMEOUT", "timed out"],
}


static func _result_text(result: int) -> String:
	return str(RESULTS[result][1]) if RESULTS.has(result) else "unknown error %d" % result


## "result 12 REDIRECT_LIMIT_REACHED (…), HTTP 302" for the log.
static func _result_detail(result: int, code: int) -> String:
	var name := str(RESULTS[result][0]) if RESULTS.has(result) else "?"
	return "Godot result %d %s (%s), HTTP %d" % [result, name, _result_text(result), code]


## Addresses without their query or fragment: signed links carry tokens there, and logs get shared.
static func _redact(text: String) -> String:
	return RegEx.create_from_string("(https?://[^\\s?#]+)[?#]\\S*").sub(text, "$1?…", true)


## One address for the log: everything from its query or fragment on is cut, whatever is in it.
static func _bare(url: String) -> String:
	var end := url.length()
	for mark: String in ["?", "#"]:
		var at := url.find(mark)
		if at >= 0: end = mini(end, at)
	return url if end == url.length() else url.left(end) + "?…"


## Every install step and failure goes to the game's log (and the output console) as
## "[modchads_modmanager] install <name> <version> (listing <id>): …". Failures are warnings.
static func _log(item: Dictionary, text: String, failed := false) -> void:
	var line := "[modchads_modmanager] install %s %s (listing %s): %s" % [str(item.get("name", "")), str(item.get("version", "")), listing_id(item), _redact(text)]
	if failed: push_warning(line)
	print(line)


## Shows the failure on the listing and logs it with the technical detail.
static func _fail(item: Dictionary, why: String, detail: String, changed: Callable) -> void:
	installing[listing_id(item)] = "Failed: %s." % why
	_log(item, "FAILED: %s%s" % [why, (" [" + detail + "]") if not detail.is_empty() else ""], true)
	changed.call()


## Installed mods by name key: {key, version, author, file, source}. Name only (no search aliases: those
## are for finding listings, not for deciding what is an update of what). `source` is the listing it was
## installed from, when modManager installed it (source_of). Older copies that don't load are left out.
static func _installed() -> Dictionary:
	var out := {}
	for row: Dictionary in LOADER.pack_rows():
		if not str(row.get("superseded_by", "")).is_empty(): continue
		var author := str(row.get("author", ""))
		_enter(out, str(row.title), str(row.version), author, str(row.file))
		var declared: Dictionary = row.get("declared", {}) if row.get("declared") is Dictionary else {}
		for id: Variant in declared:
			var info: Variant = declared[id]
			if info is Dictionary: _enter(out, str((info as Dictionary).get("name", "")), str((info as Dictionary).get("version", "")), author, str(row.file))
	for mod: Dictionary in LOADER.mods: _enter(out, str(mod.name), str(mod.version), str(mod.get("author", "")), str(mod.file))
	out.erase("")
	return out


static func _enter(out: Dictionary, name: String, version: String, author: String, file: String) -> void:
	out[_key(name)] = {"key": _key(name), "version": version, "author": author, "file": file, "source": source_of(file)}


## Which listing each pack came from: file name -> {listing, size, sha256,
## mtime, version (the listing's)}, kept in settings.cfg [sources].
## Names and authors on the site are only labels, so a mod installed here takes updates from its own
## listing alone.
static func _remember_source(path: String, item: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(_settings_path())
	cfg.set_value("sources", path.get_file(), {"listing": listing_id(item), "size": _size_of(path), "sha256": FileAccess.get_sha256(path).to_lower(),
		"mtime": FileAccess.get_modified_time(path), "version": str(item.get("version", ""))})
	DirAccess.make_dir_recursive_absolute(_settings_path().get_base_dir())
	cfg.save(_settings_path())
	_sources = {}; _sources_read = false


static var _sources: Dictionary = {}
static var _sources_read := false


## The id of the listing an installed pack came from, or "" when modManager didn't install it (or
## the file was swapped for another since: _still_that_file).
static func source_of(file: String) -> String:
	if not _sources_read:
		_sources_read = true
		var cfg := ConfigFile.new()
		if cfg.load(_settings_path()) == OK and cfg.has_section("sources"):
			for key: String in cfg.get_section_keys("sources"): _sources[key] = cfg.get_value("sources", key)
	var entry: Variant = _sources.get(file)
	if not entry is Dictionary: return ""
	for row: Dictionary in LOADER.packs:
		if str(row.file) == file and _still_that_file(str(row.path), entry): return str((entry as Dictionary).get("listing", ""))
	return ""


## Whether a file is still the one remembered: same size and, when it was written to since, same sha256
## (read once per change). Entries from before 1.2.2 have only the size.
static func _still_that_file(path: String, entry: Dictionary) -> bool:
	if _size_of(path) != int(entry.get("size", -1)): return false
	var sha := str(entry.get("sha256", ""))
	var time := FileAccess.get_modified_time(path)
	if sha.is_empty() or time == int(entry.get("mtime", -1)): return true
	var key := "%s|%d" % [path, time]
	if not _hashed.has(key): _hashed[key] = FileAccess.get_sha256(path).to_lower()
	return _hashed[key] == sha


static var _hashed: Dictionary = {}


static func _size_of(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_length() if f != null else -1


## Whether a listing's author is one of the authors of an installed mod. The installed field can
## name several ("Anon (original), adapted by modChad"); the listing's whole author must equal one
## of them. Anon / Anonymous / no author never match: anyone can post under those names, so such a
## listing is never offered as an update (the player can still open its page).
static func same_author(listing_author: String, installed_author: String) -> bool:
	var want := _key(listing_author)
	if want in ["", "anon", "anonymous"]: return false
	var s := " " + installed_author.to_lower() + " "
	for sep: String in ["(", ")", ",", ";", "&", "/", "+", " and ", "adapted by", "merged by", "edited by", "original", "patch"]:
		s = s.replace(sep, "|")
	for part: String in s.split("|", false):
		if _key(part) == want: return true
	return false


static func _key(text: String) -> String:
	var out := ""
	for c in text.to_lower():
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"): out += c
	return out


## Whether an installed mod (an _installed() entry) is this listing's. Installed from here: only its own
## listing. Otherwise the listing's author must be one of the mod's, and the listing must have the mod's
## name or be what its file is named after (many packs call themselves something else than their
## listing); or the file has the exact name an install of this very listing and version gives it.
static func _is_mine(item: Dictionary, entry: Dictionary) -> bool:
	if not str(entry.source).is_empty(): return str(entry.source) == listing_id(item)
	if str(entry.file) == standard_name(item): return true
	if not same_author(str(item.get("author", "")), str(entry.author)): return false
	return (not str(entry.key).is_empty() and entry.key == _key(str(item.get("name", "")))) or not _version_in_name(item, str(entry.file)).is_empty()


## The version in a file name standard_name() gives this listing's packs, "" for any other file.
static func _version_in_name(item: Dictionary, file: String) -> String:
	var start := _slug(item) + "-v"
	if not file.begins_with(start) or file.get_extension().to_lower() != "pck": return ""
	var version := file.get_basename().substr(start.length())
	return version if version == "Unversioned" or version.left(1).is_valid_int() else ""


## The version of a listing the player has: the pack's own, or the listing's when it was installed if
## that is newer (some packs carry an older number than their listing, which would offer the same
## update for ever).
static func _version_mine(item: Dictionary, entry: Dictionary) -> String:
	var mine := str(entry.version)
	var listed := ""
	if not str(entry.source).is_empty(): listed = str((_sources.get(str(entry.file), {}) as Dictionary).get("version", ""))
	if listed.is_empty(): listed = _version_in_name(item, str(entry.file))
	return listed if not listed.is_empty() and LOADER.version_older(mine, listed) else mine


## The cached listing that updates an installed mod to a newer version, or {} (_is_mine, _version_mine).
static func newer_listing(name: String, mine: String, author: String, file := "") -> Dictionary:
	var entry := {"key": _key(name), "version": mine, "author": author, "file": file, "source": source_of(file) if not file.is_empty() else ""}
	for item: Dictionary in cache:
		if not _is_mine(item, entry): continue
		if LOADER.version_older(_version_mine(item, entry), str(item.get("version", ""))) and not FILTER.hard_blocked(item) and not hidden_by_choice(item): return item
	return {}


## "new", "newer" (you have an older one) or "have"; with the version you have (_is_mine).
static func _status(item: Dictionary, installed: Dictionary) -> Array:
	var best := ""; var found := false
	for entry: Dictionary in installed.values():
		if not _is_mine(item, entry): continue
		var mine := _version_mine(item, entry)
		if not found or LOADER.version_older(best, mine): best = mine
		found = true
	if not found: return ["new", ""]
	return ["newer" if LOADER.version_older(best, str(item.get("version", ""))) else "have", best]


func fill() -> void:
	if not _alive(): return
	for child in body.get_children():
		body.remove_child(child); child.queue_free()
	var fs: int = page.font_size
	_fill_chips()
	if loading:
		page._note(body, "Loading the listings from mods.pones.top…")
		page._redraw(); return
	if not last_error.is_empty():
		page._note(body, last_error)
		var retry: Button = page._button(body, "Try again", func() -> void: fetch())
		retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_footer(); page._redraw(); return
	page._note(body, "Community mods from mods.pones.top. Press Install twice, then restart the game to load your new mod.")
	var installed := _installed()
	var q := query.strip_edges().to_lower()
	var newer: Array = []; var rest: Array = []
	hidden_nsfw = 0
	for item: Dictionary in cache:
		# Recheck even a restored or modified cache.
		if FILTER.hard_blocked(item): continue
		if hidden_by_choice(item):
			hidden_nsfw += 1; continue
		if not q.is_empty():
			var text := " ".join(PackedStringArray([str(item.get("name", "")), str(item.get("short_description", "")), str(item.get("author", "")), str(item.get("search_aliases", ""))])).to_lower()
			var ok := true
			for word in q.split(" ", false):
				if not text.contains(word): ok = false; break
			if not ok: continue
		var status := _status(item, installed)
		if mode == "mine" and status[0] != "newer": continue
		if mode == "new" and status[0] != "new": continue
		if mode == "checked":
			var review: Variant = item.get("security_review", {})
			if not (review is Dictionary and str((review as Dictionary).get("state", "")) == "no_findings"): continue
		if status[0] == "newer" and mode != "rated": newer.append([item, status])
		else: rest.append([item, status])
	if mode == "rated":
		rest.sort_custom(func(a: Array, b: Array) -> bool: return float((a[0] as Dictionary).get("rating", 0)) > float((b[0] as Dictionary).get("rating", 0)))
	if not newer.is_empty():
		_heading("Newer versions of your mods", "%d found" % newer.size())
		for pair: Array in newer: _listing(pair[0], pair[1])
	if mode != "mine":
		_heading("Highest rated" if mode == "rated" else "Listings", "%d" % rest.size())
		if rest.is_empty(): body.add_child(STYLE.label("None match.", "Faint", maxi(12, fs - 4)))
		for i in mini(shown, rest.size()): _listing(rest[i][0], rest[i][1])
		if rest.size() > shown:
			var more: Button = page._button(body, "Show more (%d left)" % (rest.size() - shown), func() -> void: shown += PAGE_SIZE; fill())
			more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	elif newer.is_empty():
		body.add_child(STYLE.label("Every mod you have that is listed there is up to date.", "Faint", maxi(12, fs - 4)))
	_footer()
	page._redraw()


func _fill_chips() -> void:
	for child in chips.get_children():
		chips.remove_child(child); child.queue_free()
	var fs: int = page.font_size
	for entry: Array in MODES:
		var id := str(entry[0])
		var chip: Button = page._button(chips, str(entry[1]), func() -> void: mode = id; shown = PAGE_SIZE; fill())
		chip.theme_type_variation = "Chip"; chip.toggle_mode = true; chip.set_pressed_no_signal(mode == id)
		chip.custom_minimum_size = Vector2(0, fs * 1.6); chip.add_theme_font_size_override("font_size", fs - 4)


func _heading(text: String, detail: String) -> void:
	var fs: int = page.font_size
	var space := Control.new(); space.custom_minimum_size.y = fs * 0.5; body.add_child(space)
	var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 10); body.add_child(line)
	var title := STYLE.label(text, "Heading", fs + 4); title.size_flags_vertical = Control.SIZE_SHRINK_END; line.add_child(title)
	var sub := STYLE.label(detail, "Faint", maxi(12, fs - 5)); sub.size_flags_vertical = Control.SIZE_SHRINK_END; line.add_child(sub)


## The first download that is a .pck over HTTPS, or {}.
## "" when a one-click install or update is allowed, else why not (shown under the button).
static func install_check(item: Dictionary) -> String:
	if FILTER.hard_blocked(item): return "Not available."
	if hidden_by_choice(item): return "NSFW mods are off."
	var pck := _pck(item)
	if pck.is_empty(): return "No .pck download: get it from its page."
	var host := _host_of(str(pck.url))
	if host.is_empty(): return "The download link isn't a plain HTTPS address: get it from its page."
	var trusted := host_ok(str(pck.url))
	var pone := host in PONE_HOSTS
	if not trusted:
		if pone: return "Download is on %s, not GitHub: allow u.pone.rs below or get it from its page." % host
		return "Download is on %s, not GitHub: get it from its page." % host
	var review: Variant = item.get("security_review", {})
	var state := str((review as Dictionary).get("state", "not_reviewed")) if review is Dictionary else "not_reviewed"
	if state == "red_flag": return "The site's security check red-flagged it: read its page first."
	if state == "not_reviewed": return "The site hasn't checked this download yet: get it from its page."
	if state in BAD_REVIEWS and not allow_findings: return "The site's security check found issues: read its page first. To install such mods here, allow them at the bottom of Browse online."
	if not state in OPEN_REVIEWS and not state in BAD_REVIEWS: return "This menu doesn't know the site's security result (%s): get it from its page." % state.left(40)
	return ""


## Why the site's security check has no full result ("" when it has one): its own public reason if
## it gives one, else its progress code in plain words.
static func review_note(item: Dictionary) -> String:
	var review: Variant = item.get("security_review", {})
	if not review is Dictionary: return ""
	if not str((review as Dictionary).get("state", "not_reviewed")) in ["incomplete", "stale", "failed", "not_reviewed"]: return ""
	var reason: Variant = (review as Dictionary).get("reason")
	if reason is String and not (reason as String).strip_edges().is_empty():
		var text := (reason as String).strip_edges().replace("\n", " ")
		return "The site says: " + (text if text.length() <= 160 else text.substr(0, 157) + "…")
	var code: Variant = (review as Dictionary).get("progress")
	if not code is String or (code as String).is_empty(): return ""
	match code as String:
		"download_failed": return "The site couldn't download this file to check it. The link may be out of date."
		"queued": return "Waiting for the site to check it."
		"partial_review": return "The site has checked only part of it."
	return "The site's check stopped early (%s)." % (code as String).replace("_", " ").left(40)


## The host of an https:// address, or "" when it isn't a plain one: anything other than https, a
## user name (@), a port (:) or a backslash in the address part is refused.
static func _host_of(url: String) -> String:
	if not url.begins_with("https://") or url.contains("\\"): return ""
	var authority := url.substr(8).get_slice("/", 0).get_slice("?", 0).get_slice("#", 0)
	if authority.is_empty() or authority.contains("@") or authority.contains(":"): return ""
	return authority.to_lower()


## Whether a download may come from this address (the first link and every redirect): GitHub and
## its file servers, and u.pone.rs while the player allows it.
static func host_ok(url: String) -> bool:
	var host := _host_of(url)
	if host.is_empty(): return false
	var hosts: Array = TRUSTED_HOSTS + (PONE_HOSTS if allow_pone else [])
	for h: String in hosts:
		if host == h or host.ends_with("." + h): return true
	return false


## github.com/<owner>/<repo>/blob/<ref>/<path> is GitHub's file viewer (an HTML page);
## /raw/ at the same place is the file itself.
static func _direct_url(url: String) -> String:
	var parts := url.split("?")[0].split("#")[0].split("/")
	# https: / "" / github.com / owner / repo / blob / ref / path...
	if parts.size() > 6 and parts[2].to_lower() in ["github.com", "www.github.com"] and parts[5] == "blob":
		parts[5] = "raw"
		return "/".join(parts)
	return url


## [owner, repo, tag] for a github.com/<owner>/<repo>/releases/tag/<tag> page, else [].
## Its .pck is looked up through GitHub's API when Install is pressed (_resolve_release).
static func _release_of(url: String) -> Array:
	if not url.begins_with("https://"): return []
	var parts := url.split("?")[0].split("#")[0].split("/")
	if parts.size() == 8 and parts[2].to_lower() in ["github.com", "www.github.com"] and parts[5] == "releases" and parts[6] == "tag" \
			and not parts[3].is_empty() and not parts[4].is_empty() and not parts[7].is_empty():
		return [parts[3], parts[4], parts[7].uri_decode()]
	return []


## The download to install: a direct .pck over HTTPS first, else a GitHub release page (its .pck
## is found through the API when Install is pressed: "release" = [owner, repo, tag]). {} if none.
static func _pck(item: Dictionary) -> Dictionary:
	var downloads: Variant = item.get("downloads", [])
	if not downloads is Array: return {}
	for d: Variant in downloads:
		if not d is Dictionary: continue
		var name := str((d as Dictionary).get("filename", "")).get_file()
		var raw := str((d as Dictionary).get("url", ""))
		if not _release_of(raw).is_empty(): continue
		var url := _direct_url(raw)
		if name.to_lower().ends_with(".pck") and url.begins_with("https://"): return {"filename": name, "url": url, "listed": raw}
	for d: Variant in downloads:
		if not d is Dictionary: continue
		var raw := str((d as Dictionary).get("url", ""))
		var rel := _release_of(raw)
		if not rel.is_empty(): return {"filename": str((d as Dictionary).get("filename", "")).get_file(), "url": raw, "listed": raw, "release": rel}
	return {}


func _listing(item: Dictionary, status: Array) -> void:
	if FILTER.hard_blocked(item): return
	var fs: int = page.font_size
	var id := listing_id(item)
	var card := PanelContainer.new(); card.add_theme_stylebox_override("panel", page._row_idle); body.add_child(card)
	var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 10); card.add_child(line)
	var texts := VBoxContainer.new(); texts.add_theme_constant_override("separation", 3)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL; line.add_child(texts)
	var title := RichTextLabel.new(); title.bbcode_enabled = true; title.fit_content = true; title.scroll_active = false
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_size_override("normal_font_size", fs - 2); title.add_theme_font_size_override("bold_font_size", fs - 2)
	var meta := PackedStringArray()
	if not str(item.get("version", "")).is_empty(): meta.append(str(item.get("version", "")))
	if not str(item.get("author", "")).is_empty(): meta.append(str(item.get("author", "")))
	title.text = "[b]%s[/b]  [color=#%s]%s[/color]" % [_bb(str(item.get("name", ""))), STYLE.MUTED.to_html(false), _bb(" · ".join(meta))]
	texts.add_child(title)
	var short := str(item.get("short_description", "")).strip_edges()
	if short.length() > 220: short = short.substr(0, 217) + "…"
	if not short.is_empty():
		var desc := STYLE.label(short, "Muted", fs - 4); desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; texts.add_child(desc)
	var badges := HFlowContainer.new(); badges.add_theme_constant_override("h_separation", 6); texts.add_child(badges)
	var review: Variant = item.get("security_review", {})
	var state := str((review as Dictionary).get("state", "not_reviewed")) if review is Dictionary else "not_reviewed"
	var r: Array = REVIEW.get(state, ["Security check: %s" % state, "faint"])
	_badge(badges, str(r[0]), _colour(str(r[1])))
	if str(item.get("approval", "")) == "current": _badge(badges, "Approved", STYLE.MINT)
	match str(status[0]):
		"have": _badge(badges, "Installed (%s)" % status[1] if not str(status[1]).is_empty() else "Installed", STYLE.SKY)
		"newer": _badge(badges, "You have %s" % status[1], STYLE.MINT)
	var made_for := str(item.get("game_version", ""))
	if not made_for.is_empty() and made_for != LOADER.game_version(): _badge(badges, "Made for game %s" % made_for, STYLE.FAINT)
	if status[0] != "have":
		if COMPAT.listing_broken(id, str(item.get("version", ""))): _badge(badges, "Broken on this game version", STYLE.CORAL)
		for c: Dictionary in COMPAT.listing_clashes(id, str(item.get("version", ""))):
			_badge(badges, "Doesn't work with %s%s" % [c.name, "" if c.on else " (off)"], STYLE.CORAL if c.on else STYLE.FAINT)
	var unchecked := review_note(item)
	if not unchecked.is_empty():
		var about := STYLE.label(unchecked, "Faint", maxi(11, fs - 6)); about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.size_flags_horizontal = Control.SIZE_EXPAND_FILL; texts.add_child(about)
	var side := VBoxContainer.new(); side.add_theme_constant_override("separation", 6); side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(side)
	var progress := str(installing.get(id, ""))
	var why := install_check(item)
	if not progress.is_empty():
		var note := STYLE.label(progress, "Muted", fs - 4); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = fs * 7; side.add_child(note)
	elif status[0] != "have" and why.is_empty():
		var ready := is_armed(item)
		var caption := ("Press again" if ready else ("Update" if status[0] == "newer" else "Install"))
		var install: Button = page._button(side, caption, func() -> void: press_install(page, item, func() -> void:
			if _alive(): fill()))
		if status[0] == "newer" or ready: install.theme_type_variation = "Primary"
		install.add_theme_font_size_override("font_size", fs - 3)
	elif status[0] != "have":
		var note := STYLE.label(why, "Faint", maxi(11, fs - 6)); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.custom_minimum_size.x = fs * 8; side.add_child(note)
	var open: Button = page._button(side, "Open page", func() -> void: _open_page(item))
	open.theme_type_variation = "Ghost"; open.add_theme_font_size_override("font_size", fs - 4)


## The first press asks the site for its review of the exact file, shows the result and arms the button
## (CONFIRM_SECONDS); the second downloads that file. The confirmation holds only for the version and
## download that were shown. `changed` is called whenever its state moves.
static func press_install(host: Node, item: Dictionary, changed: Callable) -> void:
	if not install_check(item).is_empty(): return
	var id := listing_id(item)
	var pck := _pck(item)
	if is_armed(item):
		var report: Dictionary = armed[id].report
		armed.erase(id)
		_start(host, item, pck, report, changed)
		return
	armed.erase(id)
	_ask_review(host, item, pck, changed, func(report: Dictionary) -> void:
		installing.erase(id)
		armed[id] = {"at": _now(), "what": _shown(item), "report": report}
		Settings.message = _confirm_text(item, pck, report)
		changed.call()
		var tree := host.get_tree() if is_instance_valid(host) and host.is_inside_tree() else null
		if tree != null:
			await tree.create_timer(CONFIRM_SECONDS + 0.1).timeout
			changed.call())


## Whether a second press on this listing would install it now.
static func is_armed(item: Dictionary) -> bool:
	var entry: Variant = armed.get(listing_id(item))
	return entry is Dictionary and _now() - float(entry.at) < CONFIRM_SECONDS and str(entry.what) == _shown(item)


## What a confirmation is for: this version and revision of the listing and its download.
static func _shown(item: Dictionary) -> String:
	var pck := _pck(item)
	return JSON.stringify([str(item.get("version", "")), str(item.get("revision", "")), str(pck.get("listed", "")), str(pck.get("url", ""))])


static func _confirm_text(item: Dictionary, pck: Dictionary, report: Dictionary) -> String:
	var state := str(report.state)
	var text := "Press again to install %s %s by %s from %s. This file's %s%s" % [str(item.get("name", "")), str(item.get("version", "")), str(item.get("author", "Anonymous")), _host_of(str(pck.url)),
		str((REVIEW.get(state, ["Security check: %s" % state]) as Array)[0]).to_lower(), "." if state == "no_findings" and report.fresh else ", so it isn't confirmed safe."]
	if not report.fresh: text += " The check is not recent."
	return text + _unlinked_note(item) + compat_note(item)


## A warning when a listing would update a mod that wasn't installed from it: the match is only by names.
static func _unlinked_note(item: Dictionary) -> String:
	var installed := _installed()
	if _status(item, installed)[0] != "newer": return ""
	for entry: Dictionary in installed.values():
		if _is_mine(item, entry) and not str(entry.source).is_empty(): return ""
	return " You didn't install your copy from this listing: check its page to be sure it is by the same author."


## What the first press adds when the mod is known not to work here ("" when nothing is known).
static func compat_note(item: Dictionary) -> String:
	var version := str(item.get("version", ""))
	var out := " It is broken on this game version." if COMPAT.listing_broken(listing_id(item), version) else ""
	for c: Dictionary in COMPAT.listing_clashes(listing_id(item), version): out += " It doesn't work with %s, which you have%s." % [c.name, "" if c.on else " (switched off)"]
	return out


static func _mods_dir() -> String:
	if OS.has_feature("template") and not OS.has_feature("android"):
		var beside := OS.get_executable_path().get_base_dir().path_join("mods")
		if DirAccess.make_dir_recursive_absolute(beside) == OK: return beside
	var folder := ProjectSettings.globalize_path(LOADER.USER_DIR)
	DirAccess.make_dir_recursive_absolute(folder)
	return folder


## Install / Update:
## 1. first press: the site's review reports for this listing (GET /api/mods/<id>/security-review): the
##    sha256 of this exact file in the release the list shows (_pick_report); none, or a bad verdict,
##    means no install. That request follows no redirect, so only the site itself can name the hash.
##    Second press, with that same report (_start):
## 2. a GitHub release page is resolved to its .pck through GitHub's API (_resolve_release);
## 3. the download, following redirects itself and checking every hop with host_ok (_fetch);
## 4. a Godot pack whose sha256 is the reviewed one, else nothing is installed (_downloaded);
## 5. saved as <name>-v<version>.pck (standard_name) without ever losing a pack (_place).
static func _ask_review(host: Node, item: Dictionary, pck: Dictionary, changed: Callable, done: Callable) -> void:
	var id := listing_id(item)
	installing[id] = CHECKING; changed.call()
	var http := HTTPRequest.new(); http.timeout = 30.0; http.body_size_limit = 4 * 1024 * 1024; http.max_redirects = 0
	host.add_child(http)
	# The page can close while it asks: the button must not stay on "Checking".
	http.tree_exited.connect(func() -> void:
		if str(installing.get(id, "")) == CHECKING: installing.erase(id))
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		var why := ""
		var report := {}
		if code >= 300 and code < 400: why = "mods.pones.top sent the review request elsewhere, which isn't allowed"
		elif result != HTTPRequest.RESULT_SUCCESS: why = "could not reach mods.pones.top (%s)" % _result_text(result)
		elif code == 429: why = "mods.pones.top is busy: try again in a minute"
		elif code != 200: why = "mods.pones.top answered %d for its review" % code
		else:
			report = _pick_report(_reviewed_files(JSON.parse_string(body.get_string_from_utf8())), item, pck)
			why = str(report.why)
		if not why.is_empty():
			_fail(item, why, "security-review request: " + _result_detail(result, code), changed); return
		_log(item, "site review of %s (%s): expect sha256 %s" % [_bare(str(pck.get("listed", pck.url))), report.state, report.sha])
		done.call(report))
	_log(item, "asking mods.pones.top for its review")
	var err := http.request(INDEX + "/api/mods/%s/security-review" % id.uri_encode(), ["User-Agent: " + AGENT, "Accept: application/json"])
	if err != OK:
		http.queue_free(); _fail(item, "could not reach mods.pones.top", "request() error %d %s" % [err, error_string(err)], changed)


## After the second press: gets the file `report` (from the first press) is about.
static func _start(host: Node, item: Dictionary, pck: Dictionary, report: Dictionary, changed: Callable) -> void:
	if FILTER.hard_blocked(item) or (report.state in BAD_REVIEWS and not allow_findings): return
	var shas: Array = [report.sha]
	var have := _have_file(str(report.sha), _mods_dir().path_join(standard_name(item)))
	if not have.is_empty():
		_already(item, have); changed.call(); return
	if pck.has("release"):
		installing[listing_id(item)] = "Finding the download…"; changed.call()
		_resolve_release(host, item, pck, shas, changed)
	else:
		_fetch(host, item, str(pck.url), shas, "", 0, changed)


## The report to install by: {sha, state, why}. It must name the exact download (`pck`) in the very
## release the list shows, and its own verdict must allow an install; else `why` says what is wrong.
static func _pick_report(reports: Array, item: Dictionary, pck: Dictionary) -> Dictionary:
	var listed := str(pck.get("listed", pck.url))
	var mine := reports.filter(func(r: Dictionary) -> bool: return str(r.url) == listed)
	if mine.is_empty():
		var note := review_note(item).trim_suffix(".")
		return {"sha": "", "state": "", "fresh": false, "why": "the site has no review of this exact file: use Open page" + (" (%s)" % note if not note.is_empty() else "")}
	var fresh := mine.filter(func(r: Dictionary) -> bool: return r.fresh)
	var report: Dictionary = fresh[0] if not fresh.is_empty() else mine[0]
	var same := true
	if _is_number(item.get("revision")) and _is_number(report.revision): same = int(item.revision) == int(report.revision)
	else: same = _plain_version(str(item.get("version", ""))) == _plain_version(str(report.version))
	var why := ""
	if not same: why = "the listing changed since this list was loaded: press Refresh in Browse online and try again"
	elif report.state == "red_flag" or report.status == "clamav_detected": why = "the site's security check red-flagged this file"
	elif report.state in BAD_REVIEWS and not allow_findings: why = "the site's security check found issues in this file: read its page first"
	elif report.state == "not_reviewed": why = "the site hasn't checked this file yet: use Open page"
	elif not report.state in OPEN_REVIEWS and not report.state in BAD_REVIEWS: why = "this menu doesn't know the site's security result for this file (%s)" % str(report.state).left(40)
	return {"sha": report.sha, "state": report.state, "fresh": report.fresh, "why": why}


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


static func _plain_version(text: String) -> String:
	return text.strip_edges().to_lower().trim_prefix("v")


## Every file the site checked for the listing's current release: [{url, sha, state, status, version,
## revision, fresh}] (sha = 64 hex digits, lower case). A listing with several downloads (a .pck and
## a .zip) has one report per download; _pick_report() finds the right one.
static func _reviewed_files(data: Variant) -> Array:
	var out: Array = []
	if not data is Dictionary: return out
	var reports: Variant = (data as Dictionary).get("reports", [])
	if not reports is Array: return out
	for r: Variant in reports:
		if not r is Dictionary or (r as Dictionary).get("current_release") != true: continue
		var sha := str((r as Dictionary).get("sha256", "")).strip_edges().to_lower()
		if sha.length() != 64: continue
		var hex := true
		for c in sha:
			if not ((c >= "0" and c <= "9") or (c >= "a" and c <= "f")): hex = false; break
		if hex: out.append({"url": str((r as Dictionary).get("url", "")), "sha": sha,
			"state": str((r as Dictionary).get("state", "")), "status": str((r as Dictionary).get("status", "")), "version": str((r as Dictionary).get("version", "")),
			"revision": (r as Dictionary).get("revision"), "fresh": (r as Dictionary).get("fresh") == true})
	return out


## Asks GitHub which files the release has (one GET, only when Install is pressed) and downloads
## its .pck: the only one, else the one named like the listing's filename.
## GitHub sends a renamed repository's address elsewhere on api.github.com: `next` is that address.
static func _resolve_release(host: Node, item: Dictionary, pck: Dictionary, shas: Array, changed: Callable, next := "", hops := 0) -> void:
	var rel: Array = pck.release
	var api := next if not next.is_empty() else "https://api.github.com/repos/%s/%s/releases/tags/%s" % [str(rel[0]).uri_encode(), str(rel[1]).uri_encode(), str(rel[2]).uri_encode()]
	var http := HTTPRequest.new(); http.timeout = 30.0; http.body_size_limit = 4 * 1024 * 1024; http.max_redirects = 0
	host.add_child(http)
	http.request_completed.connect(func(result: int, code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		var why := ""
		var pick := {}
		if code in [301, 302, 307, 308]:
			var to := _location(headers, api)
			if hops < 3 and _host_of(to) == "api.github.com":
				_resolve_release(host, item, pck, shas, changed, to, hops + 1); return
			why = "GitHub sent the release lookup elsewhere, which isn't allowed"
		elif result != HTTPRequest.RESULT_SUCCESS: why = _result_text(result)
		elif code == 403 or code == 429: why = "GitHub is limiting requests: try again later or use Open page"
		elif code != 200: why = "GitHub answered %d for that release" % code
		else:
			var data: Variant = JSON.parse_string(body.get_string_from_utf8())
			pick = _pick_asset(data, str(pck.filename))
			if pick.is_empty(): why = "no single .pck in that release: use Open page"
		if not why.is_empty():
			_fail(item, why, "GitHub release lookup %s: %s" % [_bare(api), _result_detail(result, code)], changed); return
		_log(item, "GitHub release asset: %s" % _bare(str(pick.url)))
		_fetch(host, item, str(pick.url), shas, "", 0, changed))
	var err := http.request(api, ["User-Agent: " + AGENT, "Accept: application/vnd.github+json"])
	if err != OK:
		http.queue_free(); _fail(item, "could not reach GitHub", "request() error %d %s" % [err, error_string(err)], changed)


## {name, url} of the release's .pck (a GitHub-hosted HTTPS download), or {} if none or unclear.
static func _pick_asset(data: Variant, hint: String) -> Dictionary:
	if not data is Dictionary: return {}
	var assets: Variant = (data as Dictionary).get("assets", [])
	if not assets is Array: return {}
	var found: Array = []
	for a: Variant in assets:
		if not a is Dictionary: continue
		var name := str((a as Dictionary).get("name", "")).get_file()
		var url := str((a as Dictionary).get("browser_download_url", ""))
		var host := url.trim_prefix("https://").get_slice("/", 0).to_lower()
		if name.to_lower().ends_with(".pck") and url.begins_with("https://") and host == "github.com":
			found.append({"name": name, "url": url})
	if found.size() == 1: return found[0]
	var want := hint.to_lower().get_basename() if hint.to_lower().ends_with(".pck") else hint.to_lower()
	for f: Dictionary in found:
		if str(f.name).to_lower().get_basename() == want: return f
	return {}


const MOST_HOPS := 5


## Downloads `url` into a temporary file of its own (`part`, made on the first hop), following up to
## MOST_HOPS redirects itself: every address, the first and each redirect, must pass host_ok.
static func _fetch(host: Node, item: Dictionary, url: String, shas: Array, part: String, hops: int, changed: Callable) -> void:
	var id := listing_id(item)
	if not host_ok(url):
		if not part.is_empty(): DirAccess.remove_absolute(part)
		_fail(item, "the download went to %s, which isn't allowed" % (_host_of(url) if not _host_of(url).is_empty() else "an address that isn't plain HTTPS"), "hop %d: %s" % [hops, _bare(url)], changed); return
	if part.is_empty():
		part = _mods_dir().path_join(".modmanager-%s-%d-%d.part" % [id.validate_filename(), Time.get_ticks_usec(), randi() % 100000])
	var http := HTTPRequest.new(); http.download_file = part; http.timeout = 180.0
	# 0: Godot follows no redirect itself; it stops with REDIRECT_LIMIT_REACHED (12) and passes on the
	# 3xx code and headers, and this follows the Location after checking it (host_ok).
	http.body_size_limit = MOST_BYTES; http.max_redirects = 0
	host.add_child(http)
	installing[id] = "Downloading…"; changed.call()
	_log(item, "downloading (hop %d): %s" % [hops, _bare(url)])
	http.request_completed.connect(func(result: int, code: int, headers: PackedStringArray, _b: PackedByteArray) -> void:
		http.queue_free()
		if code in [301, 302, 303, 307, 308] and result in [HTTPRequest.RESULT_SUCCESS, HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED]:
			var next := _location(headers, url)
			if hops >= MOST_HOPS or next.is_empty():
				DirAccess.remove_absolute(part)
				_fail(item, "too many redirects" if hops >= MOST_HOPS else "a redirect without an address", "hop %d %s: %s; headers sent: %s" % [hops, _bare(url), _result_detail(result, code), ", ".join(PackedStringArray(Array(headers).map(func(h: String) -> String: return h.get_slice(":", 0))))], changed); return
			_log(item, "redirect %d -> %s" % [code, _bare(next)])
			_fetch(host, item, next, shas, part, hops + 1, changed); return
		_downloaded(item, part, shas, result, code); changed.call())
	var err := http.request(url, ["User-Agent: " + AGENT])
	if err != OK:
		http.queue_free(); DirAccess.remove_absolute(part)
		_fail(item, "could not start the download", "request() error %d %s for %s" % [err, error_string(err), _bare(url)], changed)


## The Location header of a redirect as a full address ("" if none). A path-only one keeps the
## current address's origin.
static func _location(headers: PackedStringArray, from: String) -> String:
	for h: String in headers:
		if h.to_lower().begins_with("location:"):
			var loc := h.substr(9).strip_edges()
			if loc.begins_with("/") and not loc.begins_with("//"): return "https://" + _host_of(from) + loc
			return loc
	return ""


## The path of a pack in the player's mods folders that is this exact file (sha256), or "". With `only`,
## just that path is looked at (before a download); otherwise every pack of the downloaded file's size.
static func _have_file(sha: String, only := "", size := -1) -> String:
	if not only.is_empty(): return only if FileAccess.file_exists(only) and FileAccess.get_sha256(only).to_lower() == sha else ""
	for pack: Dictionary in LOADER.packs:
		var path := str(pack.path)
		if bool(pack.get("bundled", false)) or path.is_empty() or _size_of(path) != size: continue
		if FileAccess.get_sha256(path).to_lower() == sha: return path
	return ""


## Nothing to install: the player has this exact file. It now belongs to this listing, unless it was
## installed from another one: the same bytes don't say who may publish its next version.
static func _already(item: Dictionary, path: String) -> void:
	var known := str(placed.get(path.simplify_path(), source_of(path.get_file())))
	var other := not known.is_empty() and known != listing_id(item)
	if not other: _remember_source(path, item)
	installing[listing_id(item)] = "You already have this"
	_log(item, "already in the mods folder as %s, nothing changed" % path.get_file())
	Settings.message = "You already have %s: %s is the same file.%s" % [str(item.get("name", "")), path.get_file(), " Its updates still come from the listing you installed it from." if other else " Its updates now come from this listing."]


static func _downloaded(item: Dictionary, part: String, shas: Array, result: int, code: int) -> void:
	var id := listing_id(item)
	var why := ""
	var detail := _result_detail(result, code)
	if result != HTTPRequest.RESULT_SUCCESS: why = _result_text(result)
	elif code != 200: why = "the server answered %d" % code
	else:
		var f := FileAccess.open(part, FileAccess.READ)
		var magic := f.get_buffer(4).get_string_from_ascii() if f != null else ""
		var size := f.get_length() if f != null else 0
		if f != null: f.close()
		var got := FileAccess.get_sha256(part).to_lower()
		detail += ", %d bytes, sha256 %s (expected %s)" % [size, got, " or ".join(PackedStringArray(shas))]
		if magic != "GDPC": why = "the file is not a Godot mod pack"
		elif not got in shas: why = "the file isn't the one mods.pones.top checked (it may have changed since): use Open page"
	if why.is_empty():
		var have := _have_file(str(shas[0]), "", _size_of(part))
		if not have.is_empty():
			DirAccess.remove_absolute(part); _already(item, have); return
		why = _place(part, item)
		if not why.is_empty(): detail += ", saving as %s" % standard_name(item)
	if not why.is_empty():
		DirAccess.remove_absolute(part)
		_fail(item, why, detail, func() -> void: pass)
		Settings.message = "Could not install %s: %s." % [str(item.get("name", "")), why]
	else:
		_log(item, "installed as %s [%s]" % [standard_name(item), detail])
		installing[id] = "Installed: restart to load"
		Settings.message = "Installed %s as %s (the exact file mods.pones.top checked). Restart the game to load it." % [str(item.get("name", "")), standard_name(item)]


## Files this session installed (full path -> listing id): the same listing may replace its own file.
static var placed: Dictionary = {}


## The <name> part of standard_name().
static func _slug(item: Dictionary) -> String:
	var slug := ""
	for c in str(item.get("name", "")).to_lower().replace("'", "").replace("’", ""):
		slug += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "-"
	while slug.contains("--"): slug = slug.replace("--", "-")
	slug = slug.trim_prefix("-").trim_suffix("-")
	return slug if not slug.is_empty() else "mod-" + listing_id(item)


## <name>-v<version>.pck from the listing: lower case, letters and digits, - between words
## ("modChad's modManager" 1.1.1 -> modchads-modmanager-v1.1.1.pck).
static func standard_name(item: Dictionary) -> String:
	var slug := _slug(item)
	var version := ""
	for c in str(item.get("version", "")).strip_edges().trim_prefix("v").trim_prefix("V"):
		version += c if (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c in [".", "-", "_"] else "-"
	while version.contains(".."): version = version.replace("..", ".")
	version = version.trim_prefix(".").trim_suffix(".")
	if version.is_empty(): version = "0"
	return ("%s-v%s.pck" % [slug, version]).validate_filename()


## Puts the checked download in place as standard_name(). A file already there is replaced only if
## it is this same mod (_same_mod_file); it is set aside first and put back if anything fails, so no pack is ever lost.
## "" when done, else why not.
static func _place(part: String, item: Dictionary) -> String:
	var name := standard_name(item)
	var final := part.get_base_dir().path_join(name)
	if not FileAccess.file_exists(final):
		if DirAccess.rename_absolute(part, final) != OK: return "could not save it in the mods folder"
		placed[final.simplify_path()] = listing_id(item); _remember_source(final, item)
		return ""
	if not _same_mod_file(final, item):
		if _source_at(final).is_empty(): return "there is already a %s that wasn't installed from here, so it is left alone: move it out of the mods folder first" % name
		return "a different mod already uses the file name %s" % name
	var aside := part.get_base_dir().path_join(".modmanager-replaced-%d.bak" % Time.get_ticks_usec())
	if DirAccess.rename_absolute(final, aside) != OK: return "could not move the old %s aside" % name
	if DirAccess.rename_absolute(part, final) != OK:
		if DirAccess.rename_absolute(aside, final) != OK:
			return "could not save it in the mods folder, and the old file is now called %s there: rename it back to %s" % [aside.get_file(), name]
		return "could not save it in the mods folder (the old file is unchanged)"
	DirAccess.remove_absolute(aside)
	placed[final.simplify_path()] = listing_id(item); _remember_source(final, item)
	return ""


## Whether the file at `final` was installed from this listing (this session or earlier). A file of
## unknown origin never counts: names and authors on the site are only labels.
static func _same_mod_file(final: String, item: Dictionary) -> bool:
	return _source_at(final) == listing_id(item) and not listing_id(item).is_empty()


## The listing the file at this exact path was installed from, "" when that isn't known.
static func _source_at(final: String) -> String:
	var at := final.simplify_path()
	if placed.has(at): return str(placed[at])
	for pack: Dictionary in LOADER.packs:
		if not bool(pack.get("bundled", false)) and str(pack.get("path", "")).simplify_path() == at: return source_of(str(pack.file))
	return ""


func _open_website() -> void:
	_open_browser(INDEX)


static func page_url(item: Dictionary) -> String:
	if FILTER.hard_blocked(item): return ""
	var id := listing_id(item)
	if not id.is_valid_int() or int(id) < 1: return ""
	return INDEX + "/mod/" + str(int(id))


func _open_page(item: Dictionary) -> void:
	var url := page_url(item)
	if not url.is_empty(): _open_browser(url)


func _open_browser(url: String) -> void:
	Settings.message = ("Opened " if OS.shell_open(url) == OK else "Open this page in a browser: ") + url
	page.refresh(); page._redraw()


func _footer() -> void:
	_switches()
	if hidden_flag > 0:
		_card("Hidden: %d %s that the site's security check red-flagged. Red-flagged listings are never offered here." % [hidden_flag, "listing" if hidden_flag == 1 else "listings"], STYLE.CORAL)
	if hidden_filter > 0:
		_card("Always hidden: %d %s (mods about fillies, foals or colts, and blocked ones). Your installed mods are not affected." % [hidden_filter, "listing" if hidden_filter == 1 else "listings"], STYLE.FAINT)


## The player's three switches, all off by default: Allow needs two presses (ARM_SECONDS), Stop one.
func _switches() -> void:
	_switch_line("nsfw", show_nsfw, "NSFW mods", "The site doesn't rate its listings, so this goes by their text and can miss some." + (" Hidden now: %d." % hidden_nsfw if hidden_nsfw > 0 else ""),
		"NSFW mods are shown.", func(on: bool) -> void: show_nsfw = on; shown = PAGE_SIZE)
	_switch_line("pone", allow_pone, "Downloads from u.pone.rs", "Packs from there aren't checked the same way as GitHub ones.",
		"Downloads from u.pone.rs allowed. Only install packs you trust.", func(on: bool) -> void: allow_pone = on)
	_switch_line("findings", allow_findings, "Mods with security findings", "The site's check found something in these. Read a mod's page before you install it.",
		"Mods with security findings allowed. Read a mod's page before you install it.", func(on: bool) -> void: allow_findings = on)


func _switch_line(id: String, on: bool, title: String, about: String, allowed: String, change: Callable) -> void:
	var fs: int = page.font_size
	var panel := PanelContainer.new()
	var tint: Color = STYLE.CORAL if on else STYLE.LILAC
	panel.add_theme_stylebox_override("panel", STYLE.rounded(STYLE.box(Color(tint, 0.08), Color(tint, 0.3), 1, 14, 14, 10)))
	body.add_child(panel)
	var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 10); panel.add_child(line)
	var label := STYLE.label("%s: %s. %s" % [title, "on" if on else "off", about], "", fs - 4); label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; label.size_flags_vertical = Control.SIZE_SHRINK_CENTER; line.add_child(label)
	var waiting := not on and _now() - float(_switch_armed.get(id, -100.0)) < ARM_SECONDS
	var flip: Button = page._button(line, "Stop" if on else ("Press again" if waiting else "Allow"), func() -> void:
		if on:
			change.call(false); _save_settings()
			Settings.message = "%s: off again." % title
		elif _now() - float(_switch_armed.get(id, -100.0)) < ARM_SECONDS:
			_switch_armed.erase(id); change.call(true); _save_settings()
			Settings.message = allowed
		else:
			_switch_armed[id] = _now()
			Settings.message = "Press Allow again to allow this: %s." % title
		fill())
	flip.add_theme_font_size_override("font_size", fs - 4); flip.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _card(text: String, color: Color) -> void:
	var fs: int = page.font_size
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", STYLE.rounded(STYLE.box(Color(color, 0.08), Color(color, 0.3), 1, 14, 14, 10)))
	body.add_child(card)
	var label := STYLE.label(text, "", fs - 4); label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL; card.add_child(label)


func _badge(parent: Control, text: String, color: Color) -> void:
	var fs: int = page.font_size
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", STYLE.rounded(STYLE.box(Color(color, 0.14), Color(color, 0.45), 1, 99, 8, 1)))
	var label := Label.new(); label.text = text
	label.add_theme_font_size_override("font_size", maxi(11, fs - 8)); label.add_theme_color_override("font_color", color)
	chip.add_child(label); parent.add_child(chip)


static func _colour(name: String) -> Color:
	match name:
		"mint": return STYLE.MINT
		"peach": return STYLE.PEACH
		"butter": return STYLE.BUTTER
		"coral": return STYLE.CORAL
	return STYLE.FAINT


static func _bb(text: String) -> String:
	return text.replace("[", "[lb]")
