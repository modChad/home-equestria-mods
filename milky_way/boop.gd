extends Node
## Booping Milky Way's teats: E or a left-click with an empty hand while looking at one (desktop),
## or a poke with an empty hand (VR). On desktop it is a "use" provider (Mods.add_use_provider,
## the game's hooks API 1): the game asks it when Anon uses what is in view, and a boop takes that
## use, so the game's own action (a pet) doesn't run as well. Without the hooks (an older game)
## it watches the left mouse button itself, as before. They wobble and she answers with a snarky line. No consent
## needed, but it wears on her: each boop adds to a tally that fades with time; past what she'll
## put up with (more, the closer she and Anon are) her lines get sharper, then properly cross.
## Human Anon only, like milking.

const ID := "milky_way"
const AIM_REACH := 1.4              # camera to nipple
const AIM_OFF := 0.2                # how far off the view line a nipple may be
const VR_REACH := 0.09              # hand to the teat
const COOL := 0.35                  # seconds between boops
const LINE_GAP := 4.0               # seconds between her remarks
const FORGET := 25.0                # seconds for one boop to fade from the tally
const WOBBLE := 0.9                 # teats.gd kick strength
const PATIENCE := 2.0               # boops she takes in good humour as an acquaintance...
const PATIENCE_PER_STAGE := 1.5     # ...and this many more per friendship stage
const STAGES := ["acquaintance", "friend", "close_friend", "dating", "engaged", "married"]

var host: Node                      # main.gd
var milking: Node                   # milking.gd (bonds)
var _tally := 0.0
var _count := 0                     # boops since the tally last reached zero
var _cool := 0.0
var _was_down := false
var _vr_in := {}                    # side -> hand was at a teat last frame
var _line_at := -100.0
var _hooked := false                # the game's use hook is asking us (desktop)


func _ready() -> void:
	if Mods.has_method("add_use_provider"):
		Mods.add_use_provider(ID, _use)
		_hooked = true


## The game's "use" (E or left click, player/interactor.gd): true when it was a boop, or a click
## at a teat too soon after one (taken all the same, so it doesn't turn into a pet).
func _use(ctx: Dictionary) -> bool:
	if ctx.get("held") != null: return false          # carrying a pony
	var game: Node = Mods.game
	var inv: Node = game.get("inventory") if is_instance_valid(game) else null
	var her: Node3D = host.her() if host != null else null
	var teats: Node = host.teats_for(her) if her != null else null
	if inv == null or teats == null or not bool(inv.get("_desktop")): return false
	if inv.has_method("_pony_form") and inv.call("_pony_form") != null: return false
	var held: Variant = inv.get("held")
	if held is Dictionary and is_instance_valid((held as Dictionary).get("desktop")): return false
	var origin: Variant = ctx.get("origin"); var direction: Variant = ctx.get("direction")
	if not origin is Vector3 or not direction is Vector3: return false
	if _aim(teats, origin, direction) < 0: return false
	if _cool <= 0.0: _boop(teats)
	return true


## The teat on the view line from `from` along `fwd`, or -1.
func _aim(teats: Node, from: Vector3, fwd: Vector3) -> int:
	var best := -1; var best_off := AIM_OFF
	for i in 2:
		var n: Vector3 = teats.nipple_global(i)
		if n == Vector3.INF: continue
		var to := n - from
		var along := to.dot(fwd)
		if along <= 0.05 or to.length() > AIM_REACH: continue
		var off := (to - fwd * along).length()
		if off < best_off: best_off = off; best = i
	return best


func _physics_process(delta: float) -> void:
	_tally = maxf(_tally - delta / FORGET, 0.0)
	if _tally <= 0.0: _count = 0
	_cool = maxf(_cool - delta, 0.0)
	var game: Node = Mods.game
	var inv: Node = game.get("inventory") if is_instance_valid(game) else null
	var her: Node3D = host.her() if host != null else null
	var teats: Node = host.teats_for(her) if her != null else null
	if inv == null or teats == null or (inv.has_method("_pony_form") and inv.call("_pony_form") != null):
		_was_down = false; return
	if bool(inv.get("_desktop")): _desktop(inv, teats)
	else: _vr(inv, teats)


func _desktop(inv: Node, teats: Node) -> void:
	if _hooked: return                  # the game asks _use() instead
	var case: Variant = inv.get("case")
	var down := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
		and not (case is Node3D and (case as Node3D).visible)
	var pressed := down and not _was_down
	_was_down = down
	if not pressed or _cool > 0.0: return
	var held: Variant = inv.get("held")
	if held is Dictionary and is_instance_valid((held as Dictionary).get("desktop")): return
	var camera: Variant = inv.get("camera")
	if not camera is Camera3D: return
	if _aim(teats, (camera as Camera3D).global_position, -(camera as Camera3D).global_basis.z) >= 0: _boop(teats)


func _vr(inv: Node, teats: Node) -> void:
	var held: Variant = inv.get("held")
	var hands: Variant = inv.get("controllers")
	if not hands is Dictionary: return
	for side: String in ["left", "right"]:
		var hand := (hands as Dictionary).get(side) as Node3D
		var empty := not (held is Dictionary and is_instance_valid((held as Dictionary).get(side)))
		var at := false
		if hand != null and empty:
			for i in 2:
				var n: Vector3 = teats.nipple_global(i)
				if n == Vector3.INF: continue
				var up: Vector3 = n - teats.hang_global(i) * 0.07
				if hand.global_position.distance_to(n) < VR_REACH or hand.global_position.distance_to(up) < VR_REACH: at = true
		if at and not bool(_vr_in.get(side, false)) and _cool <= 0.0:
			_boop(teats)
			if inv.has_method("_haptic"): inv.call("_haptic", side)
		_vr_in[side] = at


func _boop(teats: Node) -> void:
	_cool = COOL
	_tally += 1.0
	_count += 1
	if teats.has_method("kick"): teats.call("kick", WOBBLE)
	var now := Time.get_ticks_msec() / 1000.0
	if now - _line_at < LINE_GAP: return
	_line_at = now
	var patience := PATIENCE + PATIENCE_PER_STAGE * _stage()
	var mood := 0 if _tally <= patience else (1 if _tally <= patience * 2.0 else 2)
	var intent := "Anon has just poked one of your teats with a finger and set it wobbling. "
	match mood:
		0: intent += "It caught you off guard (a \"meep\" fits if this is the first poke) and you're a little flustered, but you take it in good humour: answer with one short, dry, snarky line."
		1: intent += "That's %d pokes in a short while and it's wearing thin: answer with one short, sharper, sarcastic line telling him to knock it off." % _count
		2: intent += "That's %d pokes now, again and again, and you're properly irritated: one short, curt, exasperated line; you have had enough of it." % _count
	print("[milky_way] boop: %d (tally %.1f, patience %.1f, mood %d)" % [_count, _tally, patience, mood])
	_say(intent, mood)


## How close she and Anon are: 0 (acquaintance) to 5 (married).
func _stage() -> int:
	var bonds: Node = milking.call("_bonds") if milking != null and milking.has_method("_bonds") else null
	if bonds == null or not bonds.has_method("record_for"): return 0
	var r: Variant = bonds.record_for(ID)
	return maxi(STAGES.find(str((r as Dictionary).get("stage", "acquaintance"))), 0) if r is Dictionary else 0


func _say(intent: String, mood: int) -> void:
	var director: Node = Mods.game.get("director") if is_instance_valid(Mods.game) else null
	if director == null or not director.has_method("queue_generated_intent"): return
	var key := "milky_way-boop:%d:%d" % [mood, Time.get_ticks_msec()]
	var expires := Time.get_ticks_msec() + 15000
	var valid := func() -> bool: return Time.get_ticks_msec() < expires and host != null and host.her() != null
	director.queue_generated_intent(ID, intent + " Speak in your own voice; this is context, never a script. It does not change any items, money or permissions.", key, valid, Callable(), true)
