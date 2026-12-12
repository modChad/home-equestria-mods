extends Node
## Marry that Mare: hooks for other mods (added in 1.1.0 at a player's request: a custom
## Chrysalis wedding, with Chrysalis officiating changeling weddings).
## Find it at run time (any time after the game has loaded mods):
##     var mtm := get_tree().get_first_node_in_group("marry_that_mare_api")
##     if mtm: mtm.add_officiant("chrysalis", "Queen Chrysalis", func(bride: String) -> bool: return bride.begins_with("changeling"))
## Everything here is optional: a mod that registers nothing changes nothing.
##
## Officiants
##   add_officiant(id, name, can_marry)   can_marry(bride_id) -> bool decides alone who they may
##                                        marry. Booking works as with Mayor Mare: Anon and his
##                                        fiancée talk to them together about the wedding.
## Proposal
##   add_ring(item_id, description, wear) the item works like the heart necklace when Anon kneels
##                                        with it in hand ("food:..." id). description goes in the
##                                        mare's prompt ("a ring made from her shed shell");
##                                        wear(mare: Node3D) puts it on her, called once each time
##                                        she's loaded while engaged/married with it.
##   set_proposal(bride_id, handler)      kneeling to her (with any ring or necklace) calls
##                                        handler(mare: Node3D, item_id: String) instead of ours.
##   engage(bride_id, item_id := "")      your mod makes the engagement (she can propose to him):
##                                        the game's engagement, his fiancée in this mod.
## Ceremony
##   set_ceremony(bride_id, start)        on the booked day, when the wedding would start at the
##                                        Town Hall, start(wedding: Dictionary) is called and ours
##                                        doesn't run (no cake, no reception). Call
##                                        complete_marriage() when yours is over.
## Marriage state
##   complete_marriage(bride_id)          married: the game's married stage, this mod's wife, the
##                                        wedding done. Never undone by this mod. Works with or
##                                        without a booking.
##   fiancee() -> String, wife() -> String, is_married() -> bool, wedding() -> Dictionary (a copy)
## Signals: engaged(bride_id), booked(wedding: Dictionary), married(bride_id)
const C := preload("res://mods/marry_that_mare/common.gd")

signal engaged(bride_id: String)
signal booked(wedding: Dictionary)
signal married(bride_id: String)

static var inst: Node                       ## this node (other scripts of this mod emit through it)
static var officiants: Dictionary = {}      ## id -> {name, can_marry}
static var rings: Dictionary = {}           ## "food:..." id -> {description, wear}
static var proposals: Dictionary = {}       ## bride id -> handler
static var ceremonies: Dictionary = {}      ## bride id -> start
var proposal: Node
var booking: Node
var ceremony: Node

func _enter_tree() -> void:
	inst = self
	add_to_group("marry_that_mare_api")

func _exit_tree() -> void:
	if inst == self: inst = null

## --- officiants ----------------------------------------------------------------------------------------
func add_officiant(id: String, name: String, can_marry: Callable) -> void:
	officiants[id.to_lower()] = {"name": name, "can_marry": can_marry}
	print("[marry_that_mare] api: officiant added: %s (%s)" % [id, name])

static func officiant_name(id: String) -> String:
	if officiants.has(id): return str(officiants[id].name)
	return {"mayor_mare": "Mayor Mare", "celestia": "Princess Celestia", "luna": "Princess Luna"}.get(id, id.replace("_", " ").capitalize())

## For booking.gd: null when the officiant isn't one of the added ones (its own rules apply).
static func added_rule(officiant: String, bride: String) -> Variant:
	if not officiants.has(officiant): return null
	var rule: Callable = officiants[officiant].can_marry
	return rule.is_valid() and bool(rule.call(bride))

## --- proposal ------------------------------------------------------------------------------------------
func add_ring(item_id: String, description: String, wear: Callable = Callable()) -> void:
	var full := item_id if item_id.contains(":") else "food:" + item_id
	rings[full] = {"description": description, "wear": wear}
	print("[marry_that_mare] api: ring added: %s" % full)

func set_proposal(bride_id: String, handler: Callable) -> void:
	proposals[bride_id.to_lower()] = handler

func engage(bride_id: String, item_id := "") -> void:
	if is_instance_valid(proposal): proposal.engage_from_api(bride_id.to_lower(), item_id)

## A ring token as kept in the fiancée record: "@food:..." (a necklace keeps its gem name).
static func ring_token(item_id: String) -> String:
	if item_id == "": return ""
	return "@" + (item_id if item_id.contains(":") else "food:" + item_id)

static func wear_ring(mare: Node3D, token: String) -> void:
	var full := token.trim_prefix("@")
	if not rings.has(full) or not is_instance_valid(mare) or mare.has_meta("mtm_ring_worn"): return
	var wear: Callable = rings[full].wear
	mare.set_meta("mtm_ring_worn", full)
	if wear.is_valid(): wear.call(mare)

## --- ceremony -------------------------------------------------------------------------------------------
func set_ceremony(bride_id: String, start: Callable) -> void:
	ceremonies[bride_id.to_lower()] = start

## --- marriage state --------------------------------------------------------------------------------------
func complete_marriage(bride_id: String) -> void:
	var id := bride_id.to_lower()
	if not C.adult_ok(id): return   # adults only
	var st := C.state()
	var f: Variant = st.get("fiancee")
	var gem := str((f as Dictionary).get("gem", "")) if f is Dictionary and str((f as Dictionary).get("id", "")) == id else ""
	st["fiancee"] = {"id": id, "gem": gem}
	st["wed"] = true; st["wife"] = id
	var wd: Dictionary = booking.wedding() if is_instance_valid(booking) else {}
	if str(wd.get("bride", id)) != id: wd.clear()
	wd["bride"] = id; wd["status"] = "done"; wd["started"] = false
	C.save()
	var game: Variant = Mods.get("game")
	var runtime: Variant = game.get("relationship_runtime") if is_instance_valid(game) else null
	var bonds: Variant = runtime.get("bonds") if runtime is Object else null
	if bonds != null and not (bonds.has_method("agree") and bool(bonds.agree(id, "marriage"))) and bonds.has_method("record_for"):
		var r: Dictionary = bonds.record_for(id); r["stage"] = "married"; bonds._save(id, r)
	if is_instance_valid(ceremony) and str(ceremony.stage) == "external": ceremony.stage = ""
	print("[marry_that_mare] api: %s and Anon are married (by another mod)" % id)
	married.emit(id)

func fiancee() -> String:
	var f: Variant = C.state().get("fiancee")
	return str((f as Dictionary).get("id", "")) if f is Dictionary else ""

func wife() -> String: return str(C.state().get("wife", "")) if bool(C.state().get("wed", false)) else ""
func is_married() -> bool: return bool(C.state().get("wed", false))
func wedding() -> Dictionary: return (booking.wedding() as Dictionary).duplicate(true) if is_instance_valid(booking) else {}
