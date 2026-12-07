extends RefCounted
## Settings > "Marry that Mare": the mod's own page in the settings sidebar, just under Updates,
## built with the settings page's own pieces (same approach as Lively Manes and Tails / Flowing
## Manes / Milky Way: the page lives inside the Updates tab's list; showing it shows the Updates tab
## with only these rows visible and the title changed). If a game update changes the page's
## internals the page is simply not added.
## For now it holds the WIP test tools (main.gd DEBUG): a switch that bypasses every relationship
## check (resets each launch), item gifts, a dig reset and trips to the dig zones, plus a status card.
const C := preload("res://mods/marry_that_mare/common.gd")
const STYLE := preload("res://world/ui/menu_style.gd")
const ICON := preload("res://world/ui/menu_icon.gd")
const HOST_TAB := "Updates"
const TITLE := "Marry that Mare"
const HID := "mtm_hid"
const ON_OFF := [[false, "Off"], [true, "On"]]

var host: Node
## page -> {root, button, showing, pills: {key: HBoxContainer}, status: Label}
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
	if page.has_method("_icon_texture"): button.icon = page.call("_icon_texture", "heart")
	button.expand_icon = false
	button.set_meta("icon_kind", "heart"); button.set_meta("no_sparkle", true)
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
		if other is Button and other != row.button and not other.has_meta("mtm_leaves"):
			other.set_meta("mtm_leaves", true)
			(other as Button).pressed.connect(func() -> void: if bool(_built.get(page, {}).get("showing")): _leave(page))
	((page.get("_tabs") as Array)[index] as Button).set_pressed_no_signal(false)
	(row.button as Button).set_pressed_no_signal(true)
	(page.get("_tab_title") as Label).text = TITLE
	var icon: Variant = page.get("_tab_icon")
	if icon != null: icon.set("kind", "heart")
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
		# Another mod's page (Flowing Manes, Lively Manes and Tails) stays hidden: its own button shows it.
		if child is VBoxContainer and str(child.name).ends_with("Settings"): continue
		(child as CanvasItem).visible = true
	_redraw(page)


func _build(page: Node, list: VBoxContainer) -> Dictionary:
	var fs: int = page.get("font_size")
	var root := VBoxContainer.new()
	root.name = "MarryThatMareSettings"
	root.add_theme_constant_override("separation", 6)
	list.add_child(root)
	root.visibility_changed.connect(func() -> void:
		if root.visible and not bool(_built.get(page, {}).get("showing", false)): root.set_deferred("visible", false))
	var built := {"root": root, "pills": {}}
	if page.has_method("_note"): page.call("_note", root, "Test tools for the work-in-progress build. They go away in the release.")
	_pills(page, root, built, "bypass", "Bypass relationship checks", "Rarity hands over her shovel (and later steps let you through) whatever your bond. Off again next launch.", ON_OFF)
	_action(page, root, "Give shovel + gem map", "Straight into your briefcase", _give_shovel)
	_action(page, root, "Give one of each gem + a rock", "Sapphire, ruby, emerald, amethyst, topaz, diamond", _give_gems)
	_action(page, root, "Reset today's digs", "Every zone can be dug again today", _reset_digs)
	_action(page, root, "Let Rarity give the shovel again", "Forgets that she already handed it over", _forget_shovel)
	_action(page, root, "Give the plain silver chain", "Step 2's chain, straight into your briefcase", _give_chain)
	_action(page, root, "Send the chain friend now", "A friend within 70 m walks over and hands you the chain (any pony with the bypass on)", _send_chain)
	_action(page, root, "Reset the chain", "Forgets the chain was given; due 1-2 days after your next gem", _reset_chain)
	_action(page, root, "Make Rarity's necklace ready now", "Skips the wait (a sapphire if she had no gem yet); she hands it over or brings it as chosen", _order_ready)
	_action(page, root, "Give a sapphire heart necklace", "Step 3's result, straight into your briefcase", _give_necklace)
	_action(page, root, "Reset the necklace order", "Rarity forgets the order (anything you gave her stays given)", _order_reset)
	_action(page, root, "Propose to the nearest mare now", "Same as kneeling with the necklace, for the closest mare within 6 m (uses a sapphire if you hold no necklace)", _propose_now)
	_action(page, root, "Clear proposal waits", "Lets you ask again right away after a 'not now' or 'no'", _clear_waits)
	_action(page, root, "Forget the engagement (mod only)", "The mod forgets your fiancée and takes her necklace off; the game's own engagement stays", _forget_fiancee)
	_action(page, root, "Book the wedding now", "An hour from now at the Town Hall, with an officiant allowed for your fiancée", _book_now)
	_action(page, root, "Send the reminder letter now", "Moves the wedding to tomorrow and has the officiant's letter sent", _letter_now)
	_action(page, root, "Cancel the wedding", "Forgets the booking (no upset)", _cancel_wedding)
	_action(page, root, "Start the wedding now", "Books one if needed; everyone appears outside the Town Hall and walks in. Be within 60 m of the hall", _wedding_now)
	_action(page, root, "Skip to the kiss", "During the speech or vows", _skip_to_kiss)
	_action(page, root, "Skip the kiss", "When it's time to kiss: flourish, photo, certificate, married", _skip_kiss)
	# guest list override (to test whether the guests or the hall cost the frame rate)
	_pills(page, root, built, "guest_pick_on", "Use my guest list", "On: the wedding invites only the ponies picked below (none is fine), replacing the top-8 friends; it also changes a wedding already booked. Takes effect the next time the ceremony starts", ON_OFF)
	_action(page, root, "Clear my guest list", "No guests picked", _clear_picks)
	var picks := _card(page, root, "My guests (up to 8)", "Click a pony to add or remove her")
	# names wrap onto as many rows as the panel needs (a fixed grid made the page wider than the panel)
	var grid := HFlowContainer.new(); grid.add_theme_constant_override("h_separation", 4); grid.add_theme_constant_override("v_separation", 4)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL; grid.custom_minimum_size = Vector2(0, 0)
	(picks.get_child(0) as VBoxContainer).add_child(grid)
	built.guest_grid = grid
	for z: Dictionary in C.ZONES:
		_action(page, root, "Go to the " + str(z.name), "Puts you just outside the zone", _go.bind(z))
	var status_line := _card(page, root, "Status", "")
	var status := STYLE.label("", "Faint", fs - 4); status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(status_line.get_child(0) as VBoxContainer).add_child(status)
	built.status = status
	var timer := Timer.new(); timer.wait_time = 1.0; timer.autostart = true; root.add_child(timer)
	timer.timeout.connect(func() -> void: if root.visible: _refresh(page))
	return built


## A row with a button on the right.
func _action(page: Node, parent: Control, title: String, caption: String, cb: Callable) -> void:
	var line := _card(page, parent, title, caption)
	var b: Button = page.call("_button", line, "Do it", func() -> void:
		cb.call()
		_refresh(page)
		_redraw(page))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER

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


func _choose(page: Node, key: String, value: Variant) -> void:
	if key == "bypass":
		C.bypass = bool(value)
		_say("Relationship checks %s" % ("bypassed" if C.bypass else "back on"))
	elif key == "guest_pick_on":
		C.set_guest_pick(bool(value), _picks())
		_apply_picks()
		_say("Wedding guests: %s" % ("your list (%d)" % _picks().size() if bool(value) else "your top friends"))
	_refresh(page)
	_redraw(page)


func _refresh(page: Node) -> void:
	var built: Dictionary = _built.get(page, {})
	if built.is_empty(): return
	for key: String in built.pills:
		var current: Variant = C.bypass if key == "bypass" else (bool(C.guest_pick().on) if key == "guest_pick_on" else null)
		for pill: Node in (built.pills[key] as Node).get_children():
			(pill as Button).set_pressed_no_signal(pill.get_meta("value") == current)
	_fill_guest_grid(page, built)
	var tree := host.get_tree()
	var at := C.player_position(tree)
	var lines: Array = ["Today: %s" % C.day_label(C.today())]
	var rarity := C.pony(tree, "rarity")
	var rb := C.bond(rarity)
	lines.append("Rarity: %s, trust %.0f, best friends (necklace free): %s · her letter: %s" % [rb.get("stage", "not nearby"), float(rb.get("trust", 0.0)), "yes" if C.best_friends(rarity) else "no", "sent" if bool(C.state().get("rarity_letter", false)) else "not yet"] if rarity else "Rarity: not loaded nearby")
	var st := C.state()
	lines.append("Shovel from Rarity: %s · rumour going round: %s" % [("on loan" + (" (deposit %d)" % int(st.get("deposit", 0)) if int(st.get("deposit", 0)) > 0 else "")) if bool(st.get("has_shovel", false)) else "not lent", "yes" if bool(st.get("rumour", false)) else "no"])
	if bool(st.get("chain_given", false)): lines.append("Chain: given by %s" % str(st.get("chain_from", "?")))
	elif st.has("chain_due"): lines.append("Chain: due on %s (first gem on %s)%s" % [C.day_label(int(st.chain_due)), C.day_label(int(st.get("first_gem_day", 0)), false), " · a friend is on her way" if host.chain._courier != null else ""])
	else: lines.append("Chain: waiting for your first gem")
	var f: Variant = st.get("fiancee")
	if f is Dictionary and not (f as Dictionary).is_empty(): lines.append("Engaged to %s (%s necklace)" % [str(f.id).replace("_", " ").capitalize(), str(f.gem)])
	else:
		var mare: Node3D = host.proposal._mare_in_front()
		if mare != null:
			var why: String = host.proposal.not_ready(mare)
			lines.append("Mare in front: %s, %s" % [host.proposal._id_of(mare).replace("_", " ").capitalize(), "ready to be asked" if why == "" else why])
		else: lines.append("Proposal: stand facing a mare to see if she's ready")
	var w: Dictionary = st.get("wedding", {})
	if not w.is_empty(): lines.append("Wedding: %s · %s at %s · officiant %s · reminder %s · guests: %s" % [str(w.get("status", "")), C.day_label(int(w.get("day", 0))), host.booking.clock_text(float(w.get("hour", 0.0))), str(w.get("officiant", "")).replace("_", " ").capitalize(), "sent" if bool(w.get("letter_sent", false)) else "not yet", ", ".join(PackedStringArray((w.get("guests", []) as Array).map(func(g: Variant) -> String: return str(g).replace("_", " ").capitalize())))])
	if host.ceremony.stage != "": lines.append("Wedding in progress: %s" % host.ceremony.stage)
	elif bool(st.get("wed", false)): lines.append("Married to %s" % str(st.get("wife", "")).replace("_", " ").capitalize())
	var o: Dictionary = st.get("order", {})
	if o.is_empty(): lines.append("Necklace: not ordered (ask Rarity to make one)")
	else: lines.append("Necklace: %s · gem %s · chain %s · %s%s" % [str(o.get("stage", "")), str(o.get("gem", "")) if str(o.get("gem", "")) != "" else "not yet", "yes" if bool(o.get("chain", false)) else "not yet", "she brings it" if str(o.get("way", "")) == "deliver" else "you collect it", (" · paid %d bits" % int(o.price)) if int(o.get("price", 0)) > 0 else ""])
	for z: Dictionary in C.ZONES:
		var d := Vector2(at.x, at.z).distance_to(z.at) if at != Vector3.INF else -1.0
		lines.append("%s: %s, %s" % [z.name, ("%.0f m away" % d) if d >= 0.0 else "?", "dug today" if host.dig.dug_today(z.id) else "open"])
	(built.status as Label).text = "\n".join(lines)


func _redraw(page: Node) -> void:
	if is_instance_valid(page) and page.has_method("_redraw"): page.call("_redraw")


## --- guest list override ----------------------------------------------------------------------
func _picks() -> Array:
	return C.guest_pick().ids

## One toggle per pony the AI knows, sorted by name; rebuilt when that list changes.
func _fill_guest_grid(page: Node, built: Dictionary) -> void:
	var grid: HFlowContainer = built.get("guest_grid")
	if not is_instance_valid(grid): return
	var game: Variant = Mods.get("game")
	var director: Variant = game.get("director") if is_instance_valid(game) else null
	# every pony: the game's catalogue (pony_population_config.gd), plus characters the AI knows
	# (character mods' ponies are only there)
	var ids: Array = []
	for id: Variant in (load("res://world/population/pony_population_config.gd") as Script).call("catalogue").keys():
		if not str(id) in ids: ids.append(str(id))
	if director != null and director.get("characters") is Dictionary:
		for id: Variant in (director.characters as Dictionary).keys():
			if not str(id) in ids: ids.append(str(id))
	ids = ids.filter(func(i: Variant) -> bool: return str(i) != "player")
	ids.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
	if grid.get_child_count() != ids.size():
		for c: Node in grid.get_children(): c.queue_free()
		var fs: int = page.get("font_size")
		for id: Variant in ids:
			var b: Button = page.call("_button", grid, str(id).replace("_", " ").capitalize(), _toggle_pick.bind(page, str(id)))
			b.theme_type_variation = "Segment"; b.toggle_mode = true
			b.add_theme_font_size_override("font_size", fs - 5); b.set_meta("pony", str(id))
	var picked := _picks()
	for b: Node in grid.get_children():
		if b is Button and b.has_meta("pony"): (b as Button).set_pressed_no_signal(str(b.get_meta("pony")) in picked)

func _toggle_pick(page: Node, id: String) -> void:
	var picked := _picks()
	if id in picked: picked.erase(id)
	elif picked.size() >= 8: _say("Up to 8 guests: remove one first")
	else: picked.append(id)
	C.set_guest_pick(bool(C.guest_pick().on), picked)
	_apply_picks(); _refresh(page); _redraw(page)

func _clear_picks() -> void:
	C.set_guest_pick(bool(C.guest_pick().on), []); _apply_picks(); _say("Your guest list is empty")

## With the list on, a booked wedding takes it at once (the ceremony reads it when it starts).
func _apply_picks() -> void:
	var st := C.state()
	var w: Variant = st.get("wedding")
	if not bool(C.guest_pick().on) or not w is Dictionary or str((w as Dictionary).get("status", "")) != "booked": return
	var bride := str((w as Dictionary).get("bride", "")); var off := str((w as Dictionary).get("officiant", ""))
	(w as Dictionary)["guests"] = _picks().filter(func(g: Variant) -> bool: return str(g) != bride and str(g) != off)
	C.save()

## --- test actions ------------------------------------------------------------------------------
func _say(text: String) -> void:
	if is_instance_valid(host.dig): host.dig.say(text)

func _give_shovel() -> void:
	var t := host.get_tree()
	C.grant(t, C.SHOVEL); C.grant(t, C.GEM_MAP); C.state()["has_shovel"] = true; C.save(); _say("Test: shovel and gem map given")

func _give_gems() -> void:
	var t := host.get_tree()
	for g: String in C.GEMS: C.grant(t, C.gem_id(g))
	C.grant(t, C.ROCK); _say("Test: one of each gem and a rock given")

func _reset_digs() -> void:
	C.state()["dug"] = {}; C.save(); host.dig._clear_glints(); _say("Test: today's digs reset")

func _forget_shovel() -> void:
	C.state()["has_shovel"] = false; C.state()["deposit"] = 0; C.state()["returned"] = {}; C.save(); _say("Test: Rarity can lend the shovel again")

func _give_chain() -> void:
	C.grant(host.get_tree(), host.chain.CHAIN); _say("Test: chain given")

func _send_chain() -> void:
	C.state()["chain_given"] = false; host.chain.force = true; host.chain._clock = 0.0
	_say("Test: looking for a friend nearby to bring the chain (drop any chain you hold first)")

func _reset_chain() -> void:
	var st := C.state()
	for k: String in ["chain_given", "chain_from", "chain_due", "first_gem_day"]: st.erase(k)
	C.save(); _say("Test: chain reset")

func _order_ready() -> void:
	host.order.make_ready(); _say("Test: Rarity's necklace is ready")

func _give_necklace() -> void:
	C.grant(host.get_tree(), host.order.necklace_id("sapphire")); _say("Test: sapphire necklace given")

func _order_reset() -> void:
	host.order.reset(); _say("Test: necklace order reset")

func _propose_now() -> void:
	host.proposal.propose_nearest()

func _clear_waits() -> void:
	host.proposal.clear_waits(); _say("Test: proposal waits cleared")

func _forget_fiancee() -> void:
	host.proposal.forget_fiancee(); _say("Test: the mod forgot the engagement")

func _book_now() -> void:
	host.booking.book_now()

func _letter_now() -> void:
	host.booking.send_letter_now(); _say("Test: the reminder letter is on its way")

func _cancel_wedding() -> void:
	host.booking.cancel(); _say("Test: wedding cancelled")

func _wedding_now() -> void:
	host.ceremony.start_now(); _say("Test: the wedding starts as soon as the bride and officiant are loaded nearby")

func _skip_to_kiss() -> void:
	host.ceremony.skip_to_kiss()

func _skip_kiss() -> void:
	host.ceremony.skip_kiss()

func _go(z: Dictionary) -> void:
	var b := C.briefcase(host.get_tree())
	var body: Variant = b.get("player_body") if b != null else null
	if not body is Node3D: _say("Test: load a world first"); return
	var xz: Vector2 = z.at + Vector2(float(z.radius) + 6.0, 0)
	var y := 50.0
	if is_instance_valid(WorldTerrain.instance): y = WorldTerrain.instance.height_at(Vector3(xz.x, 0, xz.y)) + 1.5
	(body as Node3D).global_position = Vector3(xz.x, y, xz.y)
	if body is CharacterBody3D: (body as CharacterBody3D).velocity = Vector3.ZERO
	_say("Test: at the %s. Close the menu and hold the shovel." % z.name)
