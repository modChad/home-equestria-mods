extends SceneTree
## Makes Optimare's compressed copies of unfplap's three player anatomy textures (2048x2048,
## shipped uncompressed RGB8/RGBA8 = 64 MB in video memory). Reads them from unfplap's own pack,
## adds mipmaps, compresses to S3TC (DXT1 / DXT5) and saves ImageTexture .res files that main.gd
## puts in place with take_over_path() before unfplap loads them.
##   godot --headless --xr-mode off --path . --script res://mods/optimare/tools/unfplap_textures.gd -- <unfplap.pck>
const NAMES := ["anon_part_albedo", "anon_part_ao", "anon_part_nrm"]
const SRC := "res://mods/unfplap/assets/anatomy/anon/%s.png"
const OUT := "res://mods/optimare/unfplap/%s.res"

func _init() -> void:
	var pck: String = OS.get_cmdline_user_args()[0]
	if not ProjectSettings.load_resource_pack(pck, true): printerr("TEX_FAILED cannot mount ", pck); quit(1); return
	for n: String in NAMES:
		var tex: Texture2D = load(SRC % n)
		if tex == null: printerr("TEX_FAILED ", n); quit(1); return
		var img := tex.get_image()
		if img.is_compressed(): img.decompress()
		var before := img.get_format()
		if not img.has_mipmaps(): img.generate_mipmaps()
		var err := img.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB if n.ends_with("albedo") else Image.COMPRESS_SOURCE_GENERIC)
		if err != OK: printerr("TEX_FAILED compress ", n, " ", err); quit(1); return
		var out := ImageTexture.create_from_image(img)
		err = ResourceSaver.save(out, OUT % n, ResourceSaver.FLAG_COMPRESS)
		print("TEX ", n, " ", img.get_width(), "x", img.get_height(), " fmt ", before, " -> ", img.get_format(), " mips ", img.has_mipmaps(), " save ", err)
	quit()
