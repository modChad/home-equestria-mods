extends SceneTree
## Packs Optimare VR (modChad): mod.json + a mod.built.json marker + main.gd + settings_ui.gd +
## the unfplap texture copies + every reduced princess file staged under
## res://build/optimare_vr/stage/ (a copy of Optimare's stage, made by its tools/reduce.gd), each
## at the game path it replaces.
##   godot --headless --xr-mode off --path <project> --script res://mods/optimare_vr/tools/pack.gd -- <out.pck>
const STAGE := "res://build/optimare_vr/stage/"
const MOD := "res://mods/optimare_vr/"

func _init() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MOD + "mod.json"))
	var stamp := ProjectSettings.globalize_path("user://mod_build_optimare_vr.json")
	var f := FileAccess.open(stamp, FileAccess.WRITE)
	f.store_string(JSON.stringify({"id": "optimare_vr", "version": str(manifest.version), "game_version": str(manifest.game_version), "godot": Engine.get_version_info().string}, "\t"))
	f.close()
	var files := {MOD + "mod.built.json": stamp}
	for name: String in ["mod.json", "main.gd", "settings_ui.gd"]:
		files[MOD + name] = ProjectSettings.globalize_path(MOD + name)
	for name in DirAccess.get_files_at(MOD + "unfplap/"):
		if name.ends_with(".res"): files[MOD + "unfplap/" + name] = ProjectSettings.globalize_path(MOD + "unfplap/" + name)
	var before := files.size()
	_walk(STAGE, files)
	if files.size() == before: printerr("MOD_BUILD_FAILED nothing staged in ", STAGE); quit(1); return
	var packer := PCKPacker.new()
	if packer.pck_start(out) != OK: printerr("MOD_BUILD_FAILED cannot write ", out); quit(1); return
	var paths := files.keys(); paths.sort()
	for p: String in paths:
		if packer.add_file(p, files[p]) != OK: printerr("MOD_BUILD_FAILED ", p); quit(1); return
	packer.flush()
	print("MOD_BUILT ", out, " (", paths.size(), " files)")
	quit()

func _walk(dir: String, files: Dictionary) -> void:
	# include_hidden: the imported scenes live under .godot/imported/
	var d := DirAccess.open(dir)
	if d == null: return
	d.include_hidden = true
	for sub in d.get_directories(): _walk(dir + sub + "/", files)
	for name in d.get_files():
		files["res://" + (dir + name).trim_prefix(STAGE)] = ProjectSettings.globalize_path(dir + name)
