extends RefCounted
## Settings > More > "Milky Way": the mod's own page in the settings sidebar, just under
## Updates (same approach as modChad's Flowing Manes), built with the settings page's own pieces (tab button, row cards, pill segments,
## sliders, notes) so it looks like the game's. Every change applies at once and is saved per
## player (main.gd set_setting).
## The game's tabs are a fixed list, so the page lives inside the Updates tab's list: showing it
## shows the Updates tab with only these rows visible and the title changed. Stick/VR focus then
## walks these rows like any tab's. The page's internals are read with get()/has_method(); if a
## game update changes them the page is simply not added and the mod keeps its saved settings.

const STYLE := preload("res://world/ui/menu_style.gd")
const ICON := preload("res://world/ui/menu_icon.gd")
const HOST_TAB := "Updates"
const TITLE := "Milky Way"
const ANATOMY := [["a", "On"], ["off", "Off"]]
const ON_OFF := [[false, "Off"], [true, "On"]]
## Supported mods for the Integrations tab: name, author, the version checked against, and its
## switches (setting key, label, caption).
const INTEGRATIONS := [
	{"name": "Unfplap", "author": "Anon", "version": "0.7.0", "rows": [
		["unfplap_teats", "Unfplap's teats on her", "unfplap 0.7.0 grows its own teats on every mare; Off keeps them hidden on Milky Way so they don't sit inside hers"],
	]},
]
## key, label, caption, min, max, step (shown as percent of the tuned default)
const SLIDERS := [
	["swing", "Swing", "How fully they follow her movement", 0.0, 2.0, 0.05],
	["stiffness", "Stiffness", "How quickly they swing back", 0.4, 2.0, 0.05],
	["damping", "Damping", "How soon the swinging settles", 0.3, 2.5, 0.05],
	["bounce", "Bounce", "How much they stretch with each step", 0.0, 2.5, 0.05],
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
		if (child as CanvasItem).visible: child.set_meta("mw_hid", true); (child as CanvasItem).visible = false
	(row.root as Control).visible = true
	row.showing = true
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
		if child.has_meta("mw_hid"): child.remove_meta("mw_hid"); (child as CanvasItem).visible = true
	_redraw(page)


func _build(page: Node, list: VBoxContainer) -> Dictionary:
	var fs: int = page.get("font_size")
	var root := VBoxContainer.new()
	root.name = "MilkyWaySettings"
	root.add_theme_constant_override("separation", 10)
	list.add_child(root)
	var built := {"root": root, "pills": {}, "sliders": {}}
	# Sub-tabs laid out like unfplap's settings: General, Integrations, Debug.
	var tabs := TabContainer.new()
	tabs.name = "MilkyWayTabs"
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(tabs)
	var general := _tab_list(tabs, "General")
	_pills(page, general, built, "anatomy", "Her anatomy", "Her teats. Off hides them (unfplap's own anatomy shows instead, if installed)", ANATOMY)
	for slider: Array in SLIDERS: _slider(page, general, built, slider)
	_pills(page, general, built, "milking", "Milking", "Milk her into empty milk bottles, if she agrees", ON_OFF)
	var reset: Button = page.call("_button", general, "Reset Milky Way to defaults", _reset.bind(page))
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.alignment = HORIZONTAL_ALIGNMENT_LEFT
	reset.icon = ICON.texture("sparkle", fs)
	if page.has_method("_note"): page.call("_note", general, "Changes show at once. Saved for you on this computer, for every world.")
	# Integrations: an Experimental banner, then one open section per supported mod: "<mod> by
	# <author>", the version it was checked with, and its switches.
	var integrations := _tab_list(tabs, "Integrations")
	_banner(integrations, "Experimental", fs)
	for provider: Dictionary in INTEGRATIONS:
		if integrations.get_child_count() > 1: integrations.add_child(HSeparator.new())
		var header := _heading("%s by %s" % [provider.name, provider.author], fs)
		integrations.add_child(header)
		var body := VBoxContainer.new()
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("separation", 6)
		integrations.add_child(body)
		header.toggled.connect(func(on: bool) -> void: body.visible = on; _redraw(page))
		var hint := STYLE.label("Verified with version: %s" % provider.version, "Faint", fs - 5)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(hint)
		for row: Array in provider.rows:
			_pills(page, body, built, str(row[0]), str(row[1]), str(row[2]), ON_OFF)
	# Debug: testing switches and tools (all removed before release).
	var debug := _tab_list(tabs, "Debug")
	_banner(debug, "For testing and feedback", fs)
	_pills(page, debug, built, "ignore_trust", "Ignore trust", "She may agree to milking at any bond level", ON_OFF)
	var tools := _card(page, debug, "Milking", "Refill her bottles for today, or put an empty milk bottle in your briefcase")
	var refill: Button = page.call("_button", tools, "Reset milking", _debug.bind(page, "reset"))
	var bottle: Button = page.call("_button", tools, "Empty bottle", _debug.bind(page, "bottle"))
	var errand := _card(page, debug, "Delivery", "Starts a milk round now, near you: a bottle each for up to 6 random adult ponies. On any other day this also brings her into town until 11 pm")
	var summon: Button = page.call("_button", errand, "Summon delivery", _debug.bind(page, "deliver"))
	built["debug"] = {"reset": refill, "bottle": bottle, "deliver": summon}
	# The container re-applies its theme to its TabBar whenever it (re)enters or shows, which wiped
	# the pill styling: style it again then.
	_style_tabs(tabs, fs)
	tabs.visibility_changed.connect(func() -> void: _style_tabs(tabs, fs))
	tabs.tree_entered.connect(func() -> void: _style_tabs.call_deferred(tabs, fs))
	_style_tabs.call_deferred(tabs, fs)
	tabs.clip_contents = true
	tabs.tab_changed.connect(func(_i: int) -> void: _refresh(page); _redraw(page))
	return built


## One sub-tab: a padded list (the page's own scroll holds it).
func _tab_list(tabs: TabContainer, title: String) -> VBoxContainer:
	var holder := MarginContainer.new()
	holder.name = title
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.add_theme_constant_override("margin_left", 6)
	holder.add_theme_constant_override("margin_top", 6)
	holder.add_theme_constant_override("margin_bottom", 4)
	holder.add_theme_constant_override("margin_right", 14)
	tabs.add_child(holder)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	holder.add_child(list)
	return list


## The blue status banner at the top of a tab (unfplap's Integrations "Experimental").
func _banner(list: VBoxContainer, text: String, fs: int) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", STYLE.rounded(STYLE.box(Color(STYLE.SKY, 0.16), Color(STYLE.SKY, 0.8), 1)))
	var label := STYLE.label(text, "", fs - 4)
	label.add_theme_color_override("font_color", STYLE.SKY)
	panel.add_child(label)
	list.add_child(panel)


## A collapsible section heading, open by default.
func _heading(text: String, fs: int) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.button_pressed = true
	button.theme_type_variation = "Tab"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.add_theme_font_size_override("font_size", maxi(12, fs - 2))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button


## The sub-tab bar wears the page's Segment look: the chosen tab a lit pill, the others quiet.
func _style_tabs(tabs: TabContainer, fs: int) -> void:
	if not is_instance_valid(tabs): return
	var empty := STYLE.rounded(StyleBoxEmpty.new())
	var quiet := STYLE.rounded(STYLE.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 99, 14, 5))
	var hover := STYLE.rounded(STYLE.box(Color(1, 1, 1, 0.1), Color(STYLE.PINK, 0.5), 1, 99, 14, 5))
	var lit := STYLE.box(STYLE.ROSE, Color(1, 1, 1, 0.55), 1, 99, 14, 5)
	lit.shadow_color = Color(STYLE.ROSE, 0.35); lit.shadow_size = 10; lit.shadow_offset = Vector2(0, 2)
	var ring := STYLE.box(Color.TRANSPARENT, Color(STYLE.PINK, 0.8), 2, 101)
	ring.set_expand_margin_all(2)
	# The TabContainer hands its own theme items down to its TabBar (and re-applies them), so set
	# them on both.
	for node: Control in [tabs, tabs.get_tab_bar()]:
		node.add_theme_stylebox_override("panel", empty)
		node.add_theme_stylebox_override("tabbar_background", empty)
		node.add_theme_stylebox_override("tab_unselected", quiet)
		node.add_theme_stylebox_override("tab_disabled", quiet)
		node.add_theme_stylebox_override("tab_hovered", hover)
		node.add_theme_stylebox_override("tab_selected", STYLE.rounded(lit))
		node.add_theme_stylebox_override("tab_focus", STYLE.rounded(ring))
		node.add_theme_font_override("font", STYLE.BOLD)
		node.add_theme_font_size_override("font_size", fs - 3)
		node.add_theme_color_override("font_selected_color", Color.WHITE)
		node.add_theme_color_override("font_unselected_color", STYLE.MUTED)
		node.add_theme_color_override("font_hovered_color", STYLE.CREAM)
	tabs.add_theme_constant_override("side_margin", 0)
	tabs.get_tab_bar().add_theme_constant_override("tab_separation", 4)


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
	var name_label := STYLE.label(title, "", fs); name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.custom_minimum_size.x = fs * 6; texts.add_child(name_label)
	if not caption.is_empty():
		# Wrapped: an unwrapped caption's full width became the sub-tabs' minimum width and pushed
		# the rows past the panel's edge.
		var cap := STYLE.label(caption, "Faint", fs - 5)
		cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cap.custom_minimum_size.x = fs * 8
		texts.add_child(cap)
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
	slider.value_changed.connect(func(at: float) -> void:
		value.text = "%d%%" % roundi(at * 100.0)
		host.set_setting(key, snappedf(at, 0.01)))
	slider.mouse_entered.connect(_redraw.bind(page)); slider.mouse_exited.connect(_redraw.bind(page))
	slider.focus_entered.connect(_redraw.bind(page))
	box.add_child(slider); box.add_child(value)
	built.sliders[key] = [slider, value]


func _choose(page: Node, key: String, value: Variant) -> void:
	host.set_setting(key, value)
	_refresh(page)
	_redraw(page)


## A testing button: run it and show the result on the button for a moment.
func _debug(page: Node, what: String) -> void:
	var calls := {"reset": "debug_reset_milking", "bottle": "debug_spawn_bottle", "deliver": "debug_summon_delivery"}
	var said := str(host.call(calls[what]))
	var row: Dictionary = _built.get(page, {})
	var button: Button = (row.get("debug", {}) as Dictionary).get(what) as Button
	if button == null: return
	var label: String = {"reset": "Reset milking", "bottle": "Empty bottle", "deliver": "Summon delivery"}[what]
	button.text = said
	page.get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if is_instance_valid(button): button.text = label)


func _reset(page: Node) -> void:
	var defaults: Dictionary = host.call("defaults")
	for key: String in defaults: host.set_setting(key, defaults[key])
	_refresh(page)
	_redraw(page)


## Shows the saved values: the lit pill, each slider's position and percent; Luna's glow row
## greys out while Luna is off.
func _refresh(page: Node) -> void:
	var built: Dictionary = _built.get(page, {})
	if built.is_empty(): return
	for key: String in built.pills:
		for pill: Node in (built.pills[key] as Node).get_children():
			(pill as Button).set_pressed_no_signal(pill.get_meta("value") == host.config.get(key))
	for key: String in built.sliders:
		var pair: Array = built.sliders[key]
		(pair[0] as HSlider).set_value_no_signal(float(host.config.get(key, 1.0)))
		(pair[1] as Label).text = "%d%%" % roundi(float(host.config.get(key, 1.0)) * 100.0)
	# The motion sliders grey out while her anatomy is off; the trust switch while milking is off.
	var off := str(host.config.get("anatomy", "a")) == "off"
	for key: String in built.sliders:
		var card := ((built.sliders[key] as Array)[0] as Node).get_parent().get_parent().get_parent() as Control
		if card != null: card.modulate.a = 0.45 if off else 1.0
	var trust: Node = built.pills.get("ignore_trust")
	if trust != null:
		var row := trust.get_parent().get_parent().get_parent() as Control
		if row != null: row.modulate.a = 1.0 if bool(host.config.get("milking", true)) else 0.45


func _redraw(page: Node) -> void:
	if is_instance_valid(page) and page.has_method("_redraw"): page.call("_redraw")
