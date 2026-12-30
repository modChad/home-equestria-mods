extends RefCounted
## Browse online's two filters. They apply only to remote listings, update suggestions included, never
## to the installed mods. The site has no content rating, so both read the listing's own words and
## some hand-kept ids.
##
## 1. HARD BLOCK (hard_blocked): mods about fillies, foals or colts, except the harmless ones cleared by
##    hand (CLEARED), and any adult listing that mentions a child character at all, cleared or not.
##    No setting, argument or config key turns this off: it reads nothing but the listing.
## 2. NSFW (is_nsfw): other adult listings, shown only while the player's "NSFW mods" switch is on.

## Blocked on their own.
const ALWAYS := ["foalcon", "lolicon", "loli", "shotacon", "shota", "cunny", "pedo", "paedo", "pedophile",
	"paedophile", "underage", "child porn", "cp"]
## What makes a listing's subject (title, tags, search aliases, summary, filenames) a filly mod.
## Incidental mentions in a long changelog, a cast list or an author's handle alone don't.
const SUBJECTS := ["cmc", "crusaders", "apple bloom", "applebloom", "squeaky belle", "squeakybelle", "skataloo",
	"diamond tiara", "silver spoon", "babs seed", "pipsqueak", "flurry heart", "cozy glow", "skyla", "featherweight",
	"schoolgirl", "schoolboy"]
const YOUNG_INSIDE := ["filly", "fillies", "foal", "colt", "skataloo", "squeakybelle", "applebloom"]
const YOUNG_DESCRIPTION := ["play as a filly", "play as a colt", "adds a filly", "adds fillies",
	"adds a foal", "adds a colt", "for fillies", "for foals", "for colts", "filly only", "fillypatch",
	"anonfilly", "filly version", "filly addon", "filly mod", "filly support", "filly characters"]
## In an adult listing any of these anywhere (YOUNG_INSIDE and SUBJECTS too) blocks it for good.
const YOUNG_ANY := ["child", "children", "kid", "kids", "minors", "young", "younger", "teen", "teens", "teenage",
	"teenager", "cub", "cubs", "baby", "babies", "toddler", "school", "crusader", "spike", "sweetie belle", "sweetiebelle", "scootaloo"]
## Sexual words (whole words or phrases).
const NSFW := ["nsfw", "sex", "sexy", "sexual", "sexually", "lewd", "porn", "porno", "plap", "plapping",
	"unfplap", "fuck", "fucking", "cum", "cumming", "nude", "nudity", "naked", "breed", "breeding", "rape",
	"hentai", "erotic", "erotica", "horny", "aroused", "arousal", "genital", "genitals", "penis", "vagina",
	"pussy", "dick", "cock", "fetish", "orgasm", "milking", "lactation", "lactating", "nipple", "nipples",
	"teat", "teats", "mating", "xxx", "r34", "rule 34", "clop", "clopfic", "panties", "pantyhose", "crotch",
	"lingerie", "panty", "fetishes", "nsfl", "r18", "18 only", "adults only", "kinks", "brap", "strip", "stripping", "grope", "groping", "bdsm", "bondage", "spank", "spanking", "kink",
	"kinky", "18+", "adult", "explicit", "intimate", "seduce", "seduction", "thrust", "thrusting", "hump",
	"humping", "knot", "knotting", "condom", "creampie", "blowjob", "lick", "licking"]
## Also inside longer words (plapping, unfplap, lewdness).
const NSFW_INSIDE := ["plap", "lewd", "porn", "hentai", "nsfw", "fuck", "xxxmod", "rule34", "erotic", "fetish", "ponypussy"]


## Always blocked, by site id and (for re-uploads) by name. 147 is a copy of Milky Way posted without
## modChad's permission; his own listing is 204.
const BLOCKED_IDS := ["12", "13", "64", "71", "81", "84", "90", "111", "134", "138", "139", "147", "151", "156"]
const BLOCKED_NAMES := ["smallest of dates", "filly dating mod", "filly dating", "fillypatch", "marry that filly",
	"we normally wear clothes"]
## Harmless mods with fillies, cleared by modChad (2026-12-30): site id -> [name, author], and all three
## must match. They skip only the "about fillies" check: with any adult word they are blocked again.
const CLEARED := {"85": ["watch and join fillies go to school", "mitty"], "105": ["scootaloo scooter ride", "mitty"],
	"120": ["filly apogee and delta vee mod", "anon"]}
## Adult whatever their own words say (vague titles and summaries).
const NSFW_IDS := ["2", "23", "51", "60", "65", "91", "164", "165", "166", "168", "173"]
const NSFW_NAMES := ["stallion parts", "this pisses me off", "pony piss mod", "fart mod", "the piss mod"]
const FLAGS := ["nsfw", "is_nsfw", "adult", "adult_only", "mature", "explicit"]


## True when the listing must never be shown or installed, whatever any setting says. A listing that
## can't be read properly counts as blocked.
static func hard_blocked(item: Variant) -> bool:
	if not item is Dictionary: return true
	var listing: Dictionary = item
	var parts := _parts(listing)
	if parts.is_empty(): return true
	var id := _id(listing)
	if id in BLOCKED_IDS or (id.is_valid_int() and str(int(id)) in BLOCKED_IDS): return true
	var name := _words(str(listing.name).to_lower())
	if name in BLOCKED_NAMES: return true
	var subject: String = parts[0]; var about: String = parts[1]
	var subject_words := " " + _words(subject) + " "; var about_words := " " + _words(about) + " "
	if _any_word(subject_words, ALWAYS) or _any_word(about_words, ALWAYS) or _any_word(" " + _words(str(listing.get("author", "")).to_lower()) + " ", ALWAYS): return true
	var fillies := _any_inside(subject, YOUNG_INSIDE) or _any_word(subject_words, SUBJECTS) or _any_word(about_words, YOUNG_DESCRIPTION)
	var cleared: bool = CLEARED.has(id) and CLEARED[id] == [name, _words(str(listing.get("author", "")).to_lower())]
	if fillies and not cleared: return true
	if not is_nsfw(listing): return false
	for words: String in [subject_words, about_words]:
		if _any_word(words, YOUNG_ANY) or _any_word(words, SUBJECTS): return true
	return _any_inside(subject, YOUNG_INSIDE) or _any_inside(about, YOUNG_INSIDE)


## True for an adult listing (shown only when the player asks for them).
static func is_nsfw(item: Variant) -> bool:
	if not item is Dictionary: return true
	var listing: Dictionary = item
	var parts := _parts(listing)
	if parts.is_empty(): return true
	var id := _id(listing)
	if id in NSFW_IDS or _words(str(listing.name).to_lower()) in NSFW_NAMES: return true
	for key: String in FLAGS:
		if str(listing.get(key, false)).to_lower() in ["true", "yes", "1", "1.0"]: return true
	var about := str(parts[1]) + " " + str(listing.get("author", "")).to_lower()
	# Text parsing isn't a content rating.
	return _adult(parts[0], " " + _words(parts[0]) + " ") or _adult(about, (" " + _words(about) + " ").replace(" stage direction stripping ", " "))


static func _id(listing: Dictionary) -> String:
	if listing.get("id") is float: return str(int(listing.id))
	return str(listing.get("id", "")).strip_edges()


## [subject, description] in lower case; [] when the listing isn't shaped as the site's are.
static func _parts(listing: Dictionary) -> Array:
	var title: Variant = listing.get("name")
	if not title is String or title.strip_edges().is_empty(): return []
	if listing.get("id") is float and (not is_finite(listing.id) or listing.id != floor(listing.id)): return []
	var subject := PackedStringArray([title])
	for key: String in ["short_description", "category", "content_rating", "age_rating", "tags", "search_aliases", "categories"]:
		var field: Variant = listing.get(key)
		if field == null: continue
		if field is String: subject.append(field)
		elif field is Array:
			for alias: Variant in field:
				if not alias is String: return []
				subject.append(alias)
		else: return []
	var downloads: Variant = listing.get("downloads", [])
	if not downloads is Array: return []
	for download: Variant in downloads:
		if not download is Dictionary: return []
		subject.append(str(download.get("filename", "")))
		subject.append(str(download.get("url", "")).uri_decode().get_slice("?", 0).get_file())
	subject.append(str(listing.get("download_url", "")).uri_decode().get_slice("?", 0).get_file())
	if listing.get("rating") is String: subject.append(listing.rating)
	var description: Variant = listing.get("description", "")
	if not description is String: return []
	return [" ".join(subject).to_lower(), (description as String).to_lower()]


## Kept for older callers.
static func blocked(item: Variant) -> bool:
	return hard_blocked(item)


static func _adult(raw: String, words: String) -> bool:
	if _any_inside(raw, NSFW_INSIDE): return true
	if not _any_inside(raw, YOUNG_INSIDE):
		words = words.replace(" adult mare ", " ").replace(" adult mares ", " ")
	return _any_word(words, NSFW) or " n s f w " in words or " r 18 " in words


static var _gaps := RegEx.create_from_string("[^a-z0-9+]+")


## Letters, digits and "+" kept; everything else becomes one space.
static func _words(text: String) -> String:
	return _gaps.sub(text, " ", true).strip_edges()


static func _any_word(padded: String, list: Array) -> bool:
	for w: String in list:
		if padded.contains(" " + w + " "): return true
	return false


static func _any_inside(raw: String, list: Array) -> bool:
	for w: String in list:
		if raw.contains(w): return true
	return false
