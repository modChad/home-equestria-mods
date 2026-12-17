extends RefCounted
## Settings > More > "Lively Manes and Tails": the mod's own page in the settings sidebar, just under Updates,
## built with the settings page's own pieces (tab button, row cards, pill segments, sliders, notes)
## so it looks like the game's. Every change applies at once and is saved per player
## (main.gd set_setting). Same approach as Flowing Manes' page (adapted from its settings_ui.gd):
## the page lives inside the Updates tab's list; showing it shows the Updates tab with only these
## rows visible and the title changed. If a game update changes the page's internals the page is
## simply not added and the mod keeps its saved settings.
## Shares the Updates tab with other mods' pages (Flowing Manes): its rows hide whenever its own
## page isn't the one showing, whoever showed them.

const STYLE := preload("res://world/ui/menu_style.gd")
const ICON := preload("res://world/ui/menu_icon.gd")
const HOST_TAB := "Updates"
const TITLE := "Lively Manes and Tails"
const HID := "lt_hid"
const ON_OFF := [[false, "Off"], [true, "On"]]
const SEATED := [["off", "Off"], ["lay", "Laid out"], ["curl", "Curled"]]
const PONIES := [["twilight_sparkle", "Twilight Sparkle"], ["rainbow_dash", "Rainbow Dash"], ["rarity", "Rarity"],
	["pinkie_pie", "Pinkie Pie"], ["fluttershy", "Fluttershy"], ["applejack", "Applejack"]]
## key, label, caption, min, max, step, shown as ("percent" or "count")
const SLIDERS := [
	["strength", "Strength", "How far the tails move", 0.0, 1.5, 0.05, "percent"],
	["mane_cap", "Moving hair", "How many ponies' manes and tails move at once (the nearest ones). Fewer is faster", 1, 24, 1, "count"],
]

var host: Node
## page -> {root, button, showing, pills: {key: HBoxContainer}, sliders: {key: [HSlider, Label]}}
var _built: Dictionary = {}


func _init(owner: Node) -> void:
	host = owner


## Mods.on_node: a settings page appeared. It is often set up after it enters the tree, so the
## page is added once its sidebar and tab lists exist (and again if the page rebuilds them).
func attach(page: Node) -> void:
	if not page is Control: return
	var patch := _patch.bind(page)
	if not (page as Control).visibility_changed.is_connected(patch): (page as Control).visibility_changed.connect(patch)
	if not (page as Control).resized.is_connected(patch): (page as Control).resized.connect(patch)
	page.tree_exiting.connect(func() -> void: _built.erase(page), CONNECT_ONE_SHOT)
	patch.call_deferred()


func detach_all() -> void:
	for page: Variant in _built.keys():
		if is_instance_valid(page) and bool(_built[page].get("showing")): _leave(page)
		var row: Dictionary = _built[page]
		for key: String in ["root", "button"]:
			if is_instance_valid(row.get(key)): (row[key] as Node).queue_free()
		if is_instance_valid(page):
			var order: Variant = page.get("_tab_order")
			if order is Array and row.get("button") in order: (order as Array).erase(row.button)
	_built.clear()


func _host_index(page: Node) -> int:
	if not is_instance_valid(page) or not page.has_method("_tab_index") or not page.has_method("_show_tab"): return -1
	if page.get("_lists") == null or page.get("_tabs") == null or page.get("_tab_title") == null: return -1
	var index: int = page.call("_tab_index", HOST_TAB)
	var lists: Array = page.get("_lists"); var tabs: Array = page.get("_tabs")
	if index < 0 or index >= lists.size() or index >= tabs.size() or not tabs[index] is Button: return -1
	return index


func _patch(page: Node) -> void:
	var index := _host_index(page)
	if index < 0: return
	if not (page.has_method("_button") and page.get("_row_idle") != null and page.get("font_size") != null): return
	var list: VBoxContainer = (page.get("_lists") as Array)[index]
	var row: Dictionary = _built.get(page, {})
	# A relayout empties the tab lists: the rows are built again, the sidebar button stays.
	if is_instance_valid(row.get("root")) and (row.root as Node).get_parent() == list: return
	var showing := bool(row.get("showing", false))
	var built := _build(page, list)
	built.button = row.get("button") if is_instance_valid(row.get("button")) else _add_button(page, index)
	built.showing = false
	_built[page] = built
	(built.root as Control).visible = false
	if showing: _enter(page)
	_refresh(page)
	_redraw(page)


## The sidebar button, right under Updates.
func _add_button(page: Node, index: int) -> Button:
	var updates: Button = (page.get("_tabs") as Array)[index]
	var side := updates.get_parent()
	var button: Button = page.call("_button", side, TITLE, _enter.bind(page))
	button.theme_type_variation = updates.theme_type_variation; button.toggle_mode = true
	button.alignment = updates.alignment; button.clip_text = true
	button.custom_minimum_size = updates.custom_minimum_size
	button.add_theme_font_size_override("font_size", int(page.get("font_size")) - 2)
	if page.has_method("_icon_texture"): button.icon = page.call("_icon_texture", "sparkle")
	button.expand_icon = false
	button.set_meta("icon_kind", "sparkle"); button.set_meta("no_sparkle", true)
	side.move_child(button, updates.get_index() + 1)
	var order: Variant = page.get("_tab_order")
	if order is Array:
		var at := (order as Array).find(updates)
		(order as Array).insert(at + 1 if at >= 0 else (order as Array).size(), button)
	# Any of the game's tabs leaves this page.
	for tab: Variant in page.get("_tabs"):
		if tab is Button: (tab as Button).pressed.connect(func() -> void: if bool(_built.get(page, {}).get("showing")): _leave(page))
	return button


## Shows the page: the Updates tab, with only these rows and its own title and lit button.
func _enter(page: Node) -> void:
	var row: Dictionary = _built.get(page, {})
	var index := _host_index(page)
	if row.is_empty() or index < 0: return
	page.call("_show_tab", index)
	var list: VBoxContainer = (page.get("_lists") as Array)[index]
	for child: Node in list.get_children():
		if child == row.root or not child is CanvasItem: continue
		if (child as CanvasItem).visible: child.set_meta(HID, true); (child as CanvasItem).visible = false
	row.showing = true
	(row.root as Control).visible = true
	# Any other button in the sidebar (another mod's page too) leaves this page.
	var side := (row.button as Node).get_parent()
	for other: Node in side.get_children():
		if other is Button and other != row.button and not other.has_meta("lt_leaves"):
			other.set_meta("lt_leaves", true)
			(other as Button).pressed.connect(func() -> void: if bool(_built.get(page, {}).get("showing")): _leave(page))
	((page.get("_tabs") as Array)[index] as Button).set_pressed_no_signal(false)
	(row.button as Button).set_pressed_no_signal(true)
	(page.get("_tab_title") as Label).text = TITLE
	var icon: Variant = page.get("_tab_icon")
	if icon != null: icon.set("kind", "sparkle")
	_refresh(page)
	_redraw(page)


## Back to the game's own tabs: the Updates rows return, these hide.
func _leave(page: Node) -> void:
	var row: Dictionary = _built.get(page, {})
	if row.is_empty(): return
	row.showing = false
	if is_instance_valid(row.get("button")): (row.button as Button).set_pressed_no_signal(false)
	if not is_instance_valid(row.get("root")): return
	(row.root as Control).visible = false
	for child: Node in (row.root as Node).get_parent().get_children():
		if not child.has_meta(HID): continue
		child.remove_meta(HID)
		# Another mod's page (Flowing Manes) stays hidden: its own button shows it.
		if child is VBoxContainer and str(child.name).ends_with("Settings"): continue
		(child as CanvasItem).visible = true
	_redraw(page)


func _build(page: Node, list: VBoxContainer) -> Dictionary:
	var fs: int = page.get("font_size")
	var root := VBoxContainer.new()
	root.name = "LivelyManesAndTailsSettings"
	root.add_theme_constant_override("separation", 6)
	list.add_child(root)
	# Another mod's page on the same tab may show (or restore) these rows: hide them again unless
	# this page is the one showing.
	root.visibility_changed.connect(func() -> void:
		if root.visible and not bool(_built.get(page, {}).get("showing", false)): root.set_deferred("visible", false))
	var built := {"root": root, "pills": {}, "sliders": {}}
	for slider: Array in SLIDERS: _slider(page, root, built, slider)
	_pills(page, root, built, "seated", "Sitting and lying", "Keeps her tail on top of the floor, bed or table: laid out behind her, or curled round to one side", SEATED)
	_pills(page, root, built, "manes", "Manes and tail tips", "Manes that sway with her stride and turns (every pony; inspired by Anon's Queen Chrysalis mod)", ON_OFF)
	_pills(page, root, built, "moods", "Feelings", "Wag when happy, lash when cross, tuck when shy or sad, jolt when surprised", ON_OFF)
	_pills(page, root, built, "excitement", "Excitement", "Tail raised with a fast wag while she's excited", ON_OFF)
	_pills(page, root, built, "movement", "Walking and trotting", "The tail bobs with her stride, and streams out behind her at a gallop", ON_OFF)
	_pills(page, root, built, "idle", "Idle sway", "A lazy swing now and then while she stands about or rests, and a small twitch now and then while she sleeps", ON_OFF)
	_pills(page, root, built, "flicks", "Tip flicks", "Now and then the tip twitches aside", ON_OFF)
	for pony: Array in PONIES: _pills(page, root, built, str(pony[0]), str(pony[1]), "", ON_OFF)
	var reset: Button = page.call("_button", root, "Reset Lively Manes and Tails to defaults", _reset.bind(page))
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.alignment = HORIZONTAL_ALIGNMENT_LEFT
	reset.icon = ICON.texture("sparkle", fs)
	if page.has_method("_note"): page.call("_note", root, "Changes show at once. Saved for you on this computer, for every world. Every pony's mane and tail. Celestia and Luna are Flowing Manes'.")
	return built


## A row card like the game's: name (and a faint caption) on the left, the control on the right.
func _card(page: Node, parent: Control, title: String, caption: String) -> HBoxContainer:
	var fs: int = page.get("font_size")
	var idle: StyleBox = page.get("_row_idle")
	var hover: StyleBox = page.get("_row_hover")
	var card := PanelContainer.new(); card.add_theme_stylebox_override("panel", idle)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", hover if hover != null else idle); _redraw(page))
	card.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", idle); _redraw(page))
	parent.add_child(card)
	var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 12); card.add_child(line)
	var texts := VBoxContainer.new(); texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER; texts.add_theme_constant_override("separation", 1); line.add_child(texts)
	var name_label := STYLE.label(title, "", fs); name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; texts.add_child(name_label)
	if not caption.is_empty(): texts.add_child(STYLE.label(caption, "Faint", fs - 5))
	return line


func _pills(page: Node, parent: Control, built: Dictionary, key: String, title: String, caption: String, options: Array) -> void:
	var fs: int = page.get("font_size")
	var line := _card(page, parent, title, caption)
	var track := PanelContainer.new(); track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.add_theme_stylebox_override("panel", STYLE.rounded(STYLE.box(Color(0.05, 0.02, 0.09, 0.4), Color(1, 1, 1, 0.1), 1, 99, 4, 4)))
	line.add_child(track)
	var pills := HBoxContainer.new(); pills.add_theme_constant_override("separation", 4); track.add_child(pills)
	for option: Array in options:
		var pill: Button = page.call("_button", pills, str(option[1]), _choose.bind(page, key, option[0]))
		pill.theme_type_variation = "Segment"; pill.toggle_mode = true
		pill.custom_minimum_size = Vector2(0, fs * 1.75)
		pill.add_theme_font_size_override("font_size", fs - 3)
		pill.set_meta("value", option[0])
	built.pills[key] = pills


func _slider(page: Node, parent: Control, built: Dictionary, spec: Array) -> void:
	var fs: int = page.get("font_size")
	var key := str(spec[0])
	var line := _card(page, parent, str(spec[1]), str(spec[2]))
	var box := HBoxContainer.new(); box.add_theme_constant_override("separation", 14)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER; line.add_child(box)
	var slider := HSlider.new(); slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.scrollable = false; slider.focus_mode = Control.FOCUS_ALL
	slider.min_value = float(spec[3]); slider.max_value = float(spec[4]); slider.step = float(spec[5])
	var room: float = float(page.get("_room")) if page.get("_room") != null else fs * 14.0
	var value := Label.new(); value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.add_theme_font_override("font", STYLE.BOLD); value.add_theme_font_size_override("font_size", fs - 1)
	var widest := STYLE.BOLD.get_string_size("200%", HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 1).x
	value.custom_minimum_size.x = widest + 4.0
	slider.custom_minimum_size = Vector2(clampf(room - widest - 14.0, fs * 7.0, fs * 14.0), fs * 1.6)
	var count := spec.size() > 6 and str(spec[6]) == "count"
	slider.set_meta(&"count", count)
	slider.value_changed.connect(func(at: float) -> void:
		value.text = str(roundi(at)) if count else "%d%%" % roundi(at * 100.0)
		host.set_setting(key, roundi(at) if count else snappedf(at, 0.01)))
	slider.mouse_entered.connect(_redraw.bind(page)); slider.mouse_exited.connect(_redraw.bind(page))
	slider.focus_entered.connect(_redraw.bind(page))
	box.add_child(slider); box.add_child(value)
	built.sliders[key] = [slider, value]


func _choose(page: Node, key: String, value: Variant) -> void:
	host.set_setting(key, value)
	_refresh(page)
	_redraw(page)


func _reset(page: Node) -> void:
	var defaults: Dictionary = host.call("defaults")
	for key: String in defaults: host.set_setting(key, defaults[key])
	_refresh(page)
	_redraw(page)


## Shows the saved values: the lit pill, each slider's position and percent.
func _refresh(page: Node) -> void:
	var built: Dictionary = _built.get(page, {})
	if built.is_empty(): return
	for key: String in built.pills:
		for pill: Node in (built.pills[key] as Node).get_children():
			(pill as Button).set_pressed_no_signal(pill.get_meta("value") == host.config.get(key))
	for key: String in built.sliders:
		var pair: Array = built.sliders[key]
		(pair[0] as HSlider).set_value_no_signal(float(host.config.get(key, 1.0)))
		if bool((pair[0] as HSlider).get_meta(&"count", false)): (pair[1] as Label).text = str(int(host.config.get(key, 1)))
		else: (pair[1] as Label).text = "%d%%" % roundi(float(host.config.get(key, 1.0)) * 100.0)
	var strength: Array = built.sliders.get("strength", [])
	if not strength.is_empty(): (strength[1] as Label).text = "%d%%" % roundi(float(host.config.get("strength", 1.0)) * 100.0)


func _redraw(page: Node) -> void:
	if is_instance_valid(page) and page.has_method("_redraw"): page.call("_redraw")
