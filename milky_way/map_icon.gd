extends RefCounted
## Milky Way's flank mark on the map and in the Journal (modChad).
## The game draws each pony's map marker from one baked picture sheet (world/ui/pony_map_icons.png,
## 96 px cells, listed in pony_map_icons.json) that only holds its own ponies, so a mod's pony gets
## a bare coat-coloured dot. This adds her a cell at runtime: a new row under the game's sheet (no
## game cell is touched, nothing is written to disk), with her mark turned upright as the game's
## are (the mark files lie on their side, as they sit on a flank).

const DATA := "res://world/ui/pony_map_data.gd"
const PICTURES := "res://world/ui/population/pictures.gd"
const IDENTITY := "res://mods/milky_way/milky_way.tres"
const ID := "milky_way"
const CELL := 96
const ART := 88        # the mark's longest side in its cell, as the game's own


static func add() -> String:
	if not ResourceLoader.exists(DATA) or not ResourceLoader.exists(IDENTITY): return "no map data"
	var data: GDScript = load(DATA)
	if not data.has_method("load_icons"): return "map data changed"
	data.call("load_icons")
	var icons: Variant = data.get("icons")
	var sheet: Variant = data.get("atlas")
	if not icons is Dictionary or not sheet is Texture2D: return "no icon sheet"
	if (icons as Dictionary).has(ID): return "already there"
	var identity: Resource = load(IDENTITY)
	var mark_texture: Variant = identity.get("flank_mark") if identity != null else null
	if not mark_texture is Texture2D: return "no mark"
	var mark: Image = (mark_texture as Texture2D).get_image()
	if mark == null: return "no mark image"
	if mark.is_compressed(): mark.decompress()
	mark.convert(Image.FORMAT_RGBA8)
	var used := mark.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0: return "blank mark"
	mark = mark.get_region(used)
	mark.rotate_90(CLOCKWISE)
	var longest := maxi(mark.get_width(), mark.get_height())
	mark.resize(maxi(1, roundi(mark.get_width() * float(ART) / longest)), maxi(1, roundi(mark.get_height() * float(ART) / longest)), Image.INTERPOLATE_LANCZOS)
	var image: Image = (sheet as Texture2D).get_image()
	if image == null: return "no sheet image"
	if image.is_compressed(): image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var top := image.get_height()
	image.crop(image.get_width(), top + CELL)
	image.fill_rect(Rect2i(0, top, image.get_width(), CELL), Color(0, 0, 0, 0))
	image.blit_rect(mark, Rect2i(Vector2i.ZERO, mark.get_size()), Vector2i((CELL - mark.get_width()) / 2, top + (CELL - mark.get_height()) / 2))
	data.set("atlas", ImageTexture.create_from_image(image))
	# The "Who lives where" cards cut marks from their own copy of the sheet (pictures.gd _atlas):
	# hand it the same sheet, or her cell would lie outside it.
	if ResourceLoader.exists(PICTURES):
		var pictures: GDScript = load(PICTURES)
		if "_atlas" in pictures: pictures.set("_atlas", image)
	var coat: Variant = identity.get("coat_fill")
	var c: Color = coat if coat is Color else Color(0.6, 0.7, 0.8)
	(icons as Dictionary)[ID] = {"name": str(identity.get("display_name")), "coat": [c.r, c.g, c.b, 1.0], "rect": [0, top, CELL, CELL], "blank": false}
	return "added"
