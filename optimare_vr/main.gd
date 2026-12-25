extends Node
## Optimare VR (modChad): Optimare for PC VR (the PC renders, the headset displays).
##
## Why: in VR the game forces render scale to 100% (autoload/quality.gd _apply_render_scale:
## `if xr_mode or android: scale = 1.0`), so the Render scale setting does nothing there, and it
## never turns on foveated rendering (world/game_player_rig.gd _try_start_xr only sets use_xr).
## A Quest 3 over Link asks for about 4128x2208, roughly five times the pixels of the desktop
## game on "Auto", and the game's frame time is mostly pixel cost.
##
## VR options (Settings > More > Optimare VR, saved per player; all off until chosen):
## - Headset resolution, 50-100%: OpenXRInterface.render_target_size_multiplier. The engine has
##   no project setting for it, only this script property. It is set when the mod starts, which
##   is before the game starts the headset view (game_player_rig.gd sets use_xr when the player
##   spawns). A change made while the headset view is already running is saved and applied the
##   next time the game starts, so the headset picture is never resized mid-session.
## - Foveated rendering: the headset view's Viewport.vrs_mode = VRS_XR (full detail in the middle
##   of each eye, less towards the edges). "Strong" also raises OpenXRInterface.vrs_strength and
##   lowers vrs_min_radius. Needs a graphics card with variable rate shading.
## - VR anti-aliasing: the game uses MSAA 2x in VR on every preset that has MSAA. "Off" sets the
##   headset view's msaa_3d to disabled, and again whenever the game re-applies its quality.
## When the headset view starts, one line goes to the game's log with the per-eye size, the
## options in use, the OpenXR runtime and the graphics card, for bug reports (also in player
## builds, which otherwise log only errors and warnings: see _log).
## Perf log (1.0.2): while in the headset, a performance line every 10 s (see perf_text).
##
## From Optimare 1.5.5 (skipped when Optimare itself is switched on, so nothing runs twice):
## - Lighter princess models: packed game-file replacements, no code (tools/pack.gd).
## - unfplap (only when installed): idle mares over 12 m away have unfplap's per-frame work
##   paused (awake again within 10 m), its request scan is held while no mare is within 12 m, and
##   its three player anatomy textures are swapped for compressed copies.
## - Mod pony fix: older mod ponies whose scene root is a CharacterBody3D are moved to the game's
##   PonyLocomotionCore node, in memory only.
## - Invisible pony workaround: pony_crowd.gd's static `_frame_native` is set to null so the
##   game's script view test runs instead of the native one.
## Not carried over: the performance report, stutter log, physics probe and pony inspect (all
## keyboard only), and the dormant game texture copies.
## Untested in a headset: neither author has one.

const ID := "optimare_vr"
const DEFAULTS := {"render_scale": 1.0, "foveation": "off", "msaa": "game"}
const SCALE_MIN := 0.5
const SCALE_MAX := 1.0
const FOVEATION := {"on": [20.0, 1.0], "strong": [12.0, 2.0]}   # [vrs_min_radius, vrs_strength]; "on" = Godot's defaults
const MSAA := ["game", "off"]
const SETTINGS_PAGE := "res://world/ui/settings_page.gd"
const PLAYER_VIEW := "res://world/player_view.gd"
const WATCH_S := 1.0

var config: Dictionary = DEFAULTS.duplicate()
var _ui: RefCounted
var _mods: Node
var _quality: Node
var _in_headset := false
var _applied_scale := 1.0     # what the headset view was (or will be) started with
var _vrs_ours := false
var _msaa_ours := false
var _shared := true           # false while Optimare is on: it does the carried-over parts

# ---- carried over from Optimare 1.5.5
const UNFPLAP_RUNTIME := "res://mods/unfplap/runtime.gd"
const UNFPLAP_GROUP := "unfplap_pony"           # unfplap runtime.gd RUNTIME_GROUP
const UNFPLAP_CONTROLLER := "res://mods/unfplap/anatomy/controller.gd"
const UNFPLAP_WORLD_GROUP := "unfplap_world"
const UNFPLAP_TEX := {
	"res://mods/unfplap/assets/anatomy/anon/anon_part_albedo.png": "res://mods/optimare_vr/unfplap/anon_part_albedo.res",
	"res://mods/unfplap/assets/anatomy/anon/anon_part_ao.png": "res://mods/optimare_vr/unfplap/anon_part_ao.res",
	"res://mods/unfplap/assets/anatomy/anon/anon_part_nrm.png": "res://mods/optimare_vr/unfplap/anon_part_nrm.res"}
const SLEEP_AT_M := 12.0      # an idle mare further than this sleeps
const WAKE_AT_M := 10.0       # and wakes again within this (the gap stops flip-flopping at the edge)
const SCAN_HOLD_M := SLEEP_AT_M
const SCAN_S := 0.5
const FIND_S := 10.0
const BG_PONY := "res://world/characters/background/background_pony.gd"
const PONY_CORE := "PonyLocomotionCore"
const CROWD_SCRIPT := "res://world/characters/crowd/pony_crowd.gd"
var _kept_tex: Array = []
var _textures_swapped := 0
var _paused := {}             # node instance id -> [node, had process, had physics process]
var _sleeping := {}           # runtime instance id -> true
var _ctrl_parent: Node = null
var _jiggles := {}            # pony instance id -> teat jiggle node (or null)
var _find_left := 0.0
var _initiation: Node = null
var _scan_held := false
var _pony_scenes: Array = []  # patched mod pony scenes, kept loaded so the patch stays
var _crowd_script: Script = null
var _crowd_native: Object = null
var _crowd_fix := false


func _ready() -> void:
	set_process(false)
	_mods = get_node_or_null("/root/Mods")
	_quality = get_node_or_null("/root/Quality")
	_load_config()
	var iface := _openxr()
	if iface != null and "render_target_size_multiplier" in iface: _applied_scale = float(iface.get("render_target_size_multiplier"))
	_apply_scale()
	_shared = not (_mods != null and _mods.has_method("is_active") and bool(_mods.call("is_active", "optimare")))
	if _shared:
		_fix_mod_ponies()
		_set_crowd_fix(true)
		if ResourceLoader.exists(UNFPLAP_RUNTIME):
			_take_over_unfplap_textures()
			var scan := Timer.new()
			scan.wait_time = SCAN_S
			scan.autostart = true
			scan.timeout.connect(_scan_unfplap)
			add_child(scan)
	else:
		print("[optimare_vr] Optimare is on too: it keeps the unfplap, mod pony and invisible pony parts; Optimare VR only adds the VR options")
	_ui = (load("res://mods/optimare_vr/settings_ui.gd") as GDScript).new(self)
	if _mods != null and _mods.has_method("on_node"): _mods.call("on_node", SETTINGS_PAGE, _on_settings_page)
	if _quality != null and _quality.has_signal("preset_changed"):
		_quality.connect("preset_changed", func(_preset: int) -> void: _apply_view.call_deferred())
	var watch := Timer.new()
	watch.wait_time = WATCH_S
	watch.autostart = true
	watch.timeout.connect(_watch)
	add_child(watch)


func _exit_tree() -> void:
	_perf_stop()
	if _ui != null: _ui.call("detach_all")
	var view := _xr_view()
	if view != null:
		if _vrs_ours: view.vrs_mode = Viewport.VRS_DISABLED
		if _msaa_ours: view.msaa_3d = _game_msaa()
	_vrs_ours = false; _msaa_ours = false
	if _shared:
		for id: Variant in _paused.keys():
			if is_instance_valid(_paused[id][0]): _resume(_paused[id][0])
		_hold_scan(false)
		_set_crowd_fix(false)


func _on_settings_page(page: Node) -> void:
	if _ui != null: _ui.call("attach", page)


# ---------------------------------------------------------------- settings

func defaults() -> Dictionary:
	return DEFAULTS.duplicate()


func _config_path() -> String:
	var folder := "user://mods/data/" + ID
	if _mods != null and _mods.has_method("data_folder"): folder = str(_mods.call("data_folder", ID))
	return folder.path_join("settings.cfg")


func _load_config() -> void:
	var file := ConfigFile.new()
	if file.load(_config_path()) != OK: return
	config.render_scale = _clean_scale(file.get_value(ID, "render_scale", DEFAULTS.render_scale))
	var fov := str(file.get_value(ID, "foveation", DEFAULTS.foveation))
	config.foveation = fov if fov == "off" or FOVEATION.has(fov) else "off"
	var msaa := str(file.get_value(ID, "msaa", DEFAULTS.msaa))
	config.msaa = msaa if msaa in MSAA else "game"


static func _clean_scale(value: Variant) -> float:
	if not (value is float or value is int): return 1.0
	return clampf(snappedf(float(value), 0.05), SCALE_MIN, SCALE_MAX)


## Changes one option, saves it and applies what can be applied now.
func set_setting(key: String, value: Variant) -> void:
	if not DEFAULTS.has(key): return
	if key == "render_scale": value = _clean_scale(value)
	elif key == "foveation" and not (value == "off" or FOVEATION.has(value)): return
	elif key == "msaa" and not (value in MSAA): return
	if config.get(key) == value: return
	config[key] = value
	var file := ConfigFile.new()
	for k: String in config: file.set_value(ID, k, config[k])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_config_path().get_base_dir()))
	file.save(_config_path())
	if key == "render_scale": _apply_scale()
	else: _apply_view()


# ---------------------------------------------------------------- VR options

func _openxr() -> XRInterface:
	var iface := XRServer.find_interface("OpenXR")
	return iface if iface != null and iface.is_initialized() else null


## The viewport drawn to the headset: the game window's own, or the game's separate one when it
## runs its spectator view (player/spectator_view.gd). Null on desktop and before a world starts.
func _xr_view() -> Viewport:
	if not is_inside_tree(): return null
	var root: Viewport = get_tree().root
	if root.use_xr: return root
	if ResourceLoader.exists(PLAYER_VIEW):
		var script := load(PLAYER_VIEW) as Script
		var view: Variant = script.get("xr_viewport") if script != null else null
		if view is Viewport and is_instance_valid(view) and (view as Viewport).use_xr: return view
	return null


## Headset resolution. Only while the headset view isn't running yet (see the top of this file).
func _apply_scale() -> void:
	var iface := _openxr()
	if iface == null or not ("render_target_size_multiplier" in iface): return
	if _xr_view() != null: return
	var scale := _clean_scale(config.render_scale)
	if is_equal_approx(float(iface.get("render_target_size_multiplier")), scale): _applied_scale = scale; return
	iface.set("render_target_size_multiplier", scale)
	_applied_scale = scale
	_log("headset resolution set to %d%%" % roundi(scale * 100.0))


func _game_msaa() -> int:
	if _quality != null and _quality.has_method("get_config"):
		var cfg: Variant = _quality.call("get_config")
		if cfg is Dictionary and (cfg as Dictionary).has("msaa"): return int(cfg["msaa"])
	return Viewport.MSAA_DISABLED


## Foveated rendering and VR anti-aliasing on the headset view. Only touches what an option asks
## for, and puts back what it changed when the option goes back to off / game default.
func _apply_view() -> void:
	var view := _xr_view()
	if view == null: return
	var fov := str(config.foveation)
	if FOVEATION.has(fov):
		var iface := _openxr()
		if iface != null:
			if "vrs_min_radius" in iface and not is_equal_approx(float(iface.get("vrs_min_radius")), FOVEATION[fov][0]): iface.set("vrs_min_radius", FOVEATION[fov][0])
			if "vrs_strength" in iface and not is_equal_approx(float(iface.get("vrs_strength")), FOVEATION[fov][1]): iface.set("vrs_strength", FOVEATION[fov][1])
		if view.vrs_mode != Viewport.VRS_XR: view.vrs_mode = Viewport.VRS_XR
		_vrs_ours = true
	elif _vrs_ours:
		view.vrs_mode = Viewport.VRS_DISABLED
		_vrs_ours = false
	if str(config.msaa) == "off":
		if view.msaa_3d != Viewport.MSAA_DISABLED: view.msaa_3d = Viewport.MSAA_DISABLED
		_msaa_ours = true
	elif _msaa_ours:
		view.msaa_3d = _game_msaa()
		_msaa_ours = false


func _watch() -> void:
	var view := _xr_view()
	if view == null:
		if _in_headset: _perf_stop()
		_in_headset = false
		_apply_scale()   # a change made on the title screen still lands before the headset view starts
		return
	_apply_view()
	if not _in_headset:
		_in_headset = true
		_log(status_text())
		_perf_start(view)
	elif _perf_view != view:
		_perf_start(view)   # the game swapped the headset viewport (spectator mode)


## Player builds switch print() off (world/debug/log_level.gd sets Engine.print_to_stdout false
## unless debug mode is on), so a tester's godot.log would never show these lines (1.0.1). Printing
## is switched on for the one line and put back.
func _log(text: String) -> void:
	var was := Engine.print_to_stdout
	Engine.print_to_stdout = true
	print("[optimare_vr] ", text)
	Engine.print_to_stdout = was


# ---------------------------------------------------------------- perf log (1.0.2)
## While the headset view runs, one line every PERF_EVERY_S seconds goes to godot.log (via _log,
## so player builds show it too): average fps and the headset's refresh rate, average and worst
## frame time, frames over 50 ms, the headset view's GPU and render-thread CPU time (Godot's
## viewport render timer, switched on only while in VR), Godot's script and physics timers (those
## hold the WORST step of the last second, not an average: see Optimare 1.4.0), the per-eye size,
## draw calls, preset and pony count. Desktop gets nothing. GPU time close to the frame time means
## graphics-bound (lower the headset resolution); well under it means the processor is the limit.
const PERF_EVERY_S := 10.0
const HITCH_S := 0.05
var _perf_view: Viewport = null
var _perf := {}


func _perf_start(view: Viewport) -> void:
	_perf_stop()
	_perf_view = view
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
	_perf_reset()
	set_process(true)


func _perf_stop() -> void:
	set_process(false)
	if is_instance_valid(_perf_view):
		RenderingServer.viewport_set_measure_render_time(_perf_view.get_viewport_rid(), false)
	_perf_view = null


func _perf_reset() -> void:
	_perf = {"frames": 0, "time": 0.0, "worst": 0.0, "hitches": 0, "gpu": 0.0, "cpu": 0.0, "gpu_frames": 0,
		"scripts": 0.0, "physics": 0.0}


func _process(delta: float) -> void:
	if not is_instance_valid(_perf_view) or _perf.is_empty(): set_process(false); return
	var rid := _perf_view.get_viewport_rid()
	_perf.frames += 1
	_perf.time += delta
	_perf.worst = maxf(_perf.worst, delta)
	if delta > HITCH_S: _perf.hitches += 1
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid)
	if gpu > 0.0:
		_perf.gpu += gpu
		_perf.cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		_perf.gpu_frames += 1
	_perf.scripts = maxf(_perf.scripts, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_perf.physics = maxf(_perf.physics, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	if _perf.time >= PERF_EVERY_S:
		_log(perf_text())
		_perf_reset()


## One perf line from the last PERF_EVERY_S seconds.
func perf_text() -> String:
	var frames := maxi(int(_perf.get("frames", 0)), 1)
	var time := maxf(float(_perf.get("time", 0.0)), 0.001)
	var iface := _openxr()
	var hz := 0.0
	if iface != null and iface.has_method("get_display_refresh_rate"): hz = float(iface.call("get_display_refresh_rate"))
	var size := Vector2i(iface.get_render_target_size()) if iface != null else Vector2i.ZERO
	var gpu_n := int(_perf.get("gpu_frames", 0))
	var gpu := "GPU %.1f ms, render CPU %.1f ms" % [float(_perf.gpu) / gpu_n, float(_perf.cpu) / gpu_n] if gpu_n > 0 else "GPU n/a"
	var preset := str(_quality.call("preset_name")) if _quality != null and _quality.has_method("preset_name") else "?"
	return "perf %.0fs: %.1f fps (headset %s) | frame avg %.1f ms, worst %.0f ms, %d hitches over %.0f ms | %s | worst in a second: scripts %.1f ms, physics %.1f ms | %dx%d per eye at %d%% | %d draw calls | %s | %d ponies" % [
		time, frames / time, ("%.0f Hz" % hz) if hz > 0.0 else "? Hz", time / frames * 1000.0, float(_perf.worst) * 1000.0,
		int(_perf.hitches), HITCH_S * 1000.0, gpu, float(_perf.scripts), float(_perf.physics), size.x, size.y,
		roundi(_applied_scale * 100.0), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), preset,
		get_tree().get_nodes_in_group("ai_characters").size()]


## For the settings page and the log.
func status() -> Dictionary:
	var iface := _openxr()
	var out := {"openxr": iface != null, "headset": _xr_view() != null, "applied": _applied_scale, "size": Vector2i.ZERO, "runtime": ""}
	if iface == null: return out
	out.size = Vector2i(iface.get_render_target_size())
	if iface.has_method("get_system_info"):
		var info: Variant = iface.call("get_system_info")
		if info is Dictionary: out.runtime = ("%s %s" % [info.get("XRRuntimeName", ""), info.get("XRRuntimeVersion", "")]).strip_edges()
	return out


func status_text() -> String:
	var s := status()
	if not bool(s.openxr): return "Not in VR: these options only act when the game runs in VR mode."
	var size: Vector2i = s.size
	var text := "Headset picture: %d x %d per eye at %d%%." % [size.x, size.y, roundi(float(s.applied) * 100.0)] if bool(s.headset) else "VR mode, headset view not started yet; it will start at %d%%." % roundi(float(s.applied) * 100.0)
	text += " Foveated rendering %s, VR anti-aliasing %s." % [str(config.foveation), "off" if str(config.msaa) == "off" else "game default"]
	if not str(s.runtime).is_empty(): text += " Runtime: %s." % s.runtime
	text += " Card: %s." % RenderingServer.get_video_adapter_name()
	return text


## True when the saved resolution differs from the one the running headset view started with.
func scale_pending() -> bool:
	return _openxr() != null and not is_equal_approx(_applied_scale, _clean_scale(config.render_scale))


# ---------------------------------------------------------------- unfplap (Optimare 1.3.0-1.5.0)

func _take_over_unfplap_textures() -> void:
	for src: String in UNFPLAP_TEX:
		var ours: String = UNFPLAP_TEX[src]
		if not ResourceLoader.exists(src) or not ResourceLoader.exists(ours): continue
		var tex: Resource = load(ours)
		if tex == null: continue
		tex.take_over_path(src)
		_kept_tex.append(tex)
		_textures_swapped += 1
	if _textures_swapped > 0: print("[optimare_vr] unfplap: %d anatomy textures replaced with compressed copies" % _textures_swapped)


func _scan_unfplap() -> void:
	var cam := get_viewport().get_camera_3d()
	var view := _xr_view()
	if view != null and view.get_camera_3d() != null: cam = view.get_camera_3d()
	if cam == null: return
	var at := cam.global_position
	_find_left -= SCAN_S
	var refind := _find_left <= 0.0
	if refind:
		_find_left = FIND_S
		_jiggles.clear()
		if not is_instance_valid(_ctrl_parent): _ctrl_parent = _find_controller_parent()
	var controllers := {}   # pony instance id -> controller
	if is_instance_valid(_ctrl_parent):
		for c: Node in _ctrl_parent.get_children():
			if _is_controller(c):
				var p: Variant = c.get("pony")
				if p is Node and is_instance_valid(p): controllers[(p as Node).get_instance_id()] = c
	var live := {}
	var nearest := INF
	for rt: Node in get_tree().get_nodes_in_group(UNFPLAP_GROUP):
		var pony: Variant = rt.get("pony")
		if not pony is Node3D or not is_instance_valid(pony): continue
		var id := rt.get_instance_id()
		live[id] = true
		var d := (pony as Node3D).global_position.distance_to(at)
		nearest = minf(nearest, d)
		var busy := false
		var act: Variant = rt.get("act")
		if act != null:
			busy = int(act.get("state")) != 0   # unfplap shared/act_state.gd State.IDLE == 0
			if not busy and act.has_method("suspended"): busy = bool(act.call("suspended"))
		var asleep := _sleeping.has(id)
		var sleep := not busy and d > (WAKE_AT_M if asleep else SLEEP_AT_M)
		if not sleep and not asleep: continue
		var pid := (pony as Node).get_instance_id()
		if not _jiggles.has(pid): _jiggles[pid] = (pony as Node).find_child("UnfplapAnatomyTeatJiggle", true, false)
		var nodes: Array = [rt, controllers.get(pid), _jiggles[pid], (pony as Node).get_node_or_null("UnfplapAnatomyFluid")]
		nodes.append_array(rt.find_children("*", "", true, false))   # its services (readiness, ...)
		if sleep:
			_sleeping[id] = true
			for n: Variant in nodes:
				if n is Node and is_instance_valid(n): _pause(n)
		else:
			_sleeping.erase(id)
			for n: Variant in nodes:
				if n is Node and is_instance_valid(n): _resume(n)
	_hold_scan(nearest > SCAN_HOLD_M)
	for id: Variant in _sleeping.keys():
		if not live.has(id): _sleeping.erase(id)
	for id: Variant in _paused.keys():
		if not is_instance_valid(_paused[id][0]): _paused.erase(id)


## unfplap initiation/api.gd adds delta to _scan_clock every frame and scans at 0.5 s; a large
## negative value holds it, 0 lets it run again within half a second.
func _hold_scan(hold: bool) -> void:
	if not is_inside_tree(): return
	if not is_instance_valid(_initiation):
		_initiation = null
		for n: Node in get_tree().get_nodes_in_group(UNFPLAP_WORLD_GROUP):
			if n.name == "UnfplapInitiation": _initiation = n; break
		if _initiation == null or not ("_scan_clock" in _initiation): _initiation = null; _scan_held = false; return
	if hold:
		_initiation.set("_scan_clock", -1.0e9)
	elif _scan_held or float(_initiation.get("_scan_clock")) < -1.0:
		_initiation.set("_scan_clock", 0.0)
	_scan_held = hold


func _find_controller_parent() -> Node:
	# Godot renames same-named siblings to "@UnfplapAnatomyController@N", so match loosely, then by script.
	for n: Node in get_tree().root.find_children("*UnfplapAnatomyController*", "", true, false):
		if _is_controller(n): return n.get_parent()
	return null


static func _is_controller(n: Node) -> bool:
	var sc: Script = n.get_script()
	return sc != null and sc.resource_path == UNFPLAP_CONTROLLER


func _pause(n: Node) -> void:
	var id := n.get_instance_id()
	if _paused.has(id):
		# unfplap turned it back on while paused: remember that it wants it, then pause again.
		if n.is_processing(): _paused[id][1] = true
		if n.is_physics_processing(): _paused[id][2] = true
	else:
		_paused[id] = [n, n.is_processing(), n.is_physics_processing()]
	n.set_process(false)
	n.set_physics_process(false)


func _resume(n: Node) -> void:
	var id := n.get_instance_id()
	if not _paused.has(id): return
	var rec: Array = _paused[id]
	_paused.erase(id)
	n.set_process(bool(rec[1]))
	n.set_physics_process(bool(rec[2]))


# ---------------------------------------------------------------- mod pony fix (Optimare 1.5.1)

func _fix_mod_ponies(force := false, root := "res://mods/") -> void:
	if not force and not ClassDB.class_exists(PONY_CORE): return
	var found: Array = []
	_find_pony_scenes(root, found, 0)
	for path: String in found:
		var ps := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
		if ps == null: continue
		var b: Dictionary = ps.get("_bundled")
		var names: PackedStringArray = b.get("names", PackedStringArray())
		var nodes: PackedInt32Array = b.get("nodes", PackedInt32Array())
		if nodes.size() < 3 or nodes[2] < 0 or nodes[2] >= names.size() or names[nodes[2]] != "CharacterBody3D": continue
		var idx := names.find(PONY_CORE)
		if idx < 0:
			names.append(PONY_CORE); idx = names.size() - 1
		nodes[2] = idx   # root node: parent, owner, TYPE, name, ...
		b["names"] = names; b["nodes"] = nodes
		ps.set("_bundled", b)
		if ps.get_state().get_node_type(0) == StringName(PONY_CORE):
			_pony_scenes.append(ps)
	if not _pony_scenes.is_empty():
		print("[optimare_vr] mod ponies moved to %s: %s" % [PONY_CORE, ", ".join(_pony_scenes.map(func(ps: PackedScene) -> String: return ps.resource_path))])


## Text .tscn files under res://mods/ whose root is a CharacterBody3D running background_pony.gd
## (directly, or through a script whose first line extends it). Cheap: reads headers only.
func _find_pony_scenes(dir: String, out: Array, depth: int) -> void:
	if depth > 6 or dir.begins_with("res://mods/optimare/") or dir.begins_with("res://mods/optimare_vr/"): return
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."): _find_pony_scenes(dir + sub + "/", out, depth + 1)
	for n in DirAccess.get_files_at(dir):
		if not n.ends_with(".tscn"): continue
		var f := FileAccess.open(dir + n, FileAccess.READ)
		if f == null: continue
		var scripts := {}   # ext id -> path
		var root_ok := false
		var script_id := ""
		var lines := 0
		while not f.eof_reached() and lines < 40:
			var line := f.get_line(); lines += 1
			if line.begins_with("[ext_resource") and line.contains("type=\"Script\""):
				scripts[line.get_slice("id=\"", 1).get_slice("\"", 0)] = line.get_slice("path=\"", 1).get_slice("\"", 0)
			elif line.begins_with("[node"):
				if line.contains("parent="): break
				root_ok = line.contains("type=\"CharacterBody3D\"")
			elif root_ok and line.begins_with("script = ExtResource(\""):
				script_id = line.get_slice("\"", 1)
				break
		if root_ok and scripts.has(script_id) and _is_bg_pony_script(scripts[script_id]):
			out.append(dir + n)


static func _is_bg_pony_script(path: String) -> bool:
	if path == BG_PONY: return true
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return false
	for i in 5:
		var line := f.get_line().strip_edges()
		if line.begins_with("extends"): return line.contains(BG_PONY)
	return false


# ---------------------------------------------------------------- invisible pony workaround (Optimare 1.5.5)

func _set_crowd_fix(on: bool) -> void:
	if _crowd_script == null:
		if not ResourceLoader.exists(CROWD_SCRIPT): return
		_crowd_script = load(CROWD_SCRIPT) as Script
		if _crowd_script == null: return
	var current: Variant = _crowd_script.get("_frame_native")
	if current is Object and current != null: _crowd_native = current
	if on:
		if _crowd_native == null: _crowd_fix = false; return   # no native test in this game version
		_crowd_script.set("_frame_native", null)
	elif _crowd_native != null:
		_crowd_script.set("_frame_native", _crowd_native)
	_crowd_fix = on and _crowd_script.get("_frame_native") == null
	print("[optimare_vr] crowd view test: ", "script (workaround)" if _crowd_fix else "native")
