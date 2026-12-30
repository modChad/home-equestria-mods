extends RefCounted
## Applies only to remote listings, including update suggestions. The site doesn't
## supply uniform content ratings. Check explicit flags, known ids, subject fields
## and the longer description. Never use this to filter the local mod inventory.

## Blocked on their own.
const ALWAYS := ["foalcon", "lolicon", "loli", "shotacon", "shota", "cunny", "pedo", "paedo", "pedophile",
	"paedophile", "underage", "child porn", "cp"]
## The listing's subject (title, tags, search aliases, summary, filenames).
## Incidental mentions in a long changelog, a cast list or an author's handle
## alone don't make a general utility a filly mod.
const SUBJECTS := ["cmc", "crusaders", "apple bloom", "applebloom", "squeaky belle", "squeakybelle",
	"squeaky belle", "skataloo", "skataloo", "diamond tiara", "silver spoon", "babs seed", "pipsqueak",
	"flurry heart", "cozy glow", "skyla", "featherweight", "schoolgirl", "schoolboy"]
const YOUNG_INSIDE := ["filly", "fillies", "foal", "colt", "skataloo", "squeakybelle", "applebloom"]
const YOUNG_DESCRIPTION := ["play as a filly", "play as a colt", "adds a filly", "adds fillies",
	"adds a foal", "adds a colt", "for fillies", "for foals", "for colts", "filly only", "fillypatch",
	"anonfilly", "filly version", "filly addon", "filly mod", "filly support", "filly characters"]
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


## Known restricted catalogue entries, including ambiguous titles. Retain the
## name checks for re-uploads. The API uses integer ids, parsed by Godot as floats.
const BLOCKED_IDS := ["2", "12", "13", "23", "51", "60", "64", "65", "71", "81", "84", "85", "90",
	"91", "105", "111", "120", "134", "138", "139", "151", "156", "164", "165", "166", "168", "173"]
const BLOCKED_NAMES := ["smallest of dates", "we normally wear clothes", "stallion parts",
	"this pisses me off", "pony piss mod", "fart mod"]

## Listings about adult mares only that stay visible though their words trip the adult list
## ("teats", "milking"): site id -> [name, author], and all three must match, so a re-upload or a
## renamed listing gets no pass. The always-blocked terms, the young-character checks and the
## listing's own adult flags still apply.
const ALLOWED := {"147": ["milky way", "modchad"]}


static func hard_blocked(item: Variant) -> bool:
	if not item is Dictionary: return true
	var listing: Dictionary = item
	var title: Variant = listing.get("name")
	if not title is String or title.strip_edges().is_empty(): return true
	if listing.get("id") is float and (not is_finite(listing.id) or listing.id != floor(listing.id)): return true
	var id := str(listing.get("id", "")).strip_edges()
	if listing.get("id") is float: id = str(int(listing.id))
	if id in BLOCKED_IDS or (id.is_valid_int() and str(int(id)) in BLOCKED_IDS): return true
	if _words(title.to_lower()) in BLOCKED_NAMES: return true
	var allowed: bool = ALLOWED.has(id) and ALLOWED[id] == [_words(title.to_lower()), _words(str(listing.get("author", "")).to_lower())]
	for key: String in ["nsfw", "is_nsfw", "adult", "adult_only", "mature", "explicit"]:
		if str(listing.get(key, false)).to_lower() in ["true", "yes", "1", "1.0"]: return true
	var subject := PackedStringArray([title])
	for key: String in ["short_description", "category", "content_rating", "age_rating", "tags", "search_aliases", "categories"]:
		var field: Variant = listing.get(key)
		if field == null: continue
		if field is String: subject.append(field)
		elif field is Array:
			for alias: Variant in field:
				if not alias is String: return true
				subject.append(alias)
		else: return true
	var downloads: Variant = listing.get("downloads", [])
	if not downloads is Array: return true
	for download: Variant in downloads:
		if not download is Dictionary: return true
		subject.append(str(download.get("filename", "")))
		subject.append(str(download.get("url", "")).uri_decode().get_slice("?", 0).get_file())
	subject.append(str(listing.get("download_url", "")).uri_decode().get_slice("?", 0).get_file())
	if listing.get("rating") is String: subject.append(listing.rating)
	if blocked_text(" ".join(subject), allowed): return true
	var description: Variant = listing.get("description", "")
	if not description is String: return true
	var more := (str(description) + " " + str(listing.get("author", ""))).to_lower()
	var words := " " + _words(more) + " "
	# Text parsing and ordinary age requirements aren't content ratings.
	words = words.replace(" stage direction stripping ", " ")
	return _adult(more, words, allowed) or _any_word(words, YOUNG_DESCRIPTION)


## Kept for older callers.
static func blocked(item: Variant) -> bool:
	return hard_blocked(item)


static func blocked_text(text: String, allowed := false) -> bool:
	var raw := text.to_lower()
	var words := " " + _words(raw) + " "
	return _adult(raw, words, allowed) or _any_inside(raw, YOUNG_INSIDE) or _any_word(words, SUBJECTS)


static func _adult(raw: String, words: String, allowed := false) -> bool:
	if allowed: return _any_word(words, ALWAYS)
	if _any_inside(raw, NSFW_INSIDE) or _any_word(words, ALWAYS): return true
	if not _any_inside(raw, YOUNG_INSIDE):
		words = words.replace(" adult mare ", " ").replace(" adult mares ", " ")
	return _any_word(words, NSFW) or " n s f w " in words or " r 18 " in words


## Letters, digits and "+" kept; everything else becomes one space.
static func _words(text: String) -> String:
	var out := ""
	var gap := false
	for c in text:
		var keep := (c >= "a" and c <= "z") or (c >= "0" and c <= "9") or c == "+"
		if keep: out += c; gap = false
		elif not gap: out += " "; gap = true
	return out.strip_edges()


static func _any_word(padded: String, list: Array) -> bool:
	for w: String in list:
		if padded.contains(" " + w + " "): return true
	return false


static func _any_inside(raw: String, list: Array) -> bool:
	for w: String in list:
		if raw.contains(w): return true
	return false
