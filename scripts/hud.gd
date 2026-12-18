class_name Hud
extends CanvasLayer
## Host/Join menu plus the in-game HUD, built in code.

signal host_pressed
signal join_pressed(ip: String)

var game: Game
var menu: Control
var ip_edit: LineEdit
var status_lbl: Label
var game_ui: Control
var top_lbl: Label
var toast_lbl: Label
var toast_t := 0.0
var cross_lbl: Label
var zap_t := 0.0
var target_lbl: Label
var bottom_lbl: Label
var flash_rect: ColorRect
var hurt_rect: ColorRect
var death_lbl: Label
var dim_rect: ColorRect
var banner_lbl: Label
var shop_root: Control
var shop_list: VBoxContainer
var shop_bank_lbl: Label
var shop_open := false
var elevator_root: Control
var elevator_list: VBoxContainer
var elevator_title: Label
var elevator_open := false
var menu_root: Control
var credits_root: Control
var credits_open := false
var menu_open := false
var menu_note: Label
var menu_btns := {}
var table_menu_root: Control
var table_menu_open := false
var bc_root: Control
var bc_text: RichTextLabel
var bc_count := -1
var bc_title: Label
var tv_root: Control
var tv_open := false
var tv_list: VBoxContainer
var tv_detail: Label
var tv_sel := "skitter"


func _ready() -> void:
	menu = _build_menu()
	add_child(menu)
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(1.0, 0.92, 0.75, 0.0)
	add_child(flash_rect)
	hurt_rect = ColorRect.new()
	hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hurt_rect.color = Color(0.8, 0.0, 0.0, 0.0)
	add_child(hurt_rect)
	game_ui = Control.new()
	game_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	game_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_ui.visible = false
	add_child(game_ui)
	dim_rect = ColorRect.new()   # darkens the world on the win / lose screens
	dim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim_rect.color = Color(0, 0, 0, 0.0)
	game_ui.add_child(dim_rect)
	death_lbl = _label(44, true)
	death_lbl.anchor_top = 0.5
	death_lbl.anchor_bottom = 0.5
	death_lbl.offset_top = -80
	death_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	death_lbl.modulate = Color(1.0, 0.4, 0.4)
	banner_lbl = _label(40, true)
	banner_lbl.anchor_top = 0.0
	banner_lbl.offset_top = 150
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top_lbl = _label(22)
	top_lbl.position = Vector2(16, 12)
	toast_lbl = _label(26, true)
	toast_lbl.anchor_top = 0.0
	toast_lbl.offset_top = 70
	cross_lbl = _label(28, true)
	cross_lbl.text = "+"
	cross_lbl.anchor_top = 0.5
	cross_lbl.anchor_bottom = 0.5
	cross_lbl.offset_top = -20
	target_lbl = _label(20, true)
	target_lbl.anchor_top = 0.5
	target_lbl.anchor_bottom = 0.5
	target_lbl.offset_top = 28
	bottom_lbl = _label(20)
	bottom_lbl.anchor_top = 1.0
	bottom_lbl.anchor_bottom = 1.0
	bottom_lbl.offset_left = 16
	bottom_lbl.offset_top = -150
	var help := _label(16)
	help.anchor_left = 1.0
	help.anchor_right = 1.0
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_left = -330
	help.offset_top = -120
	help.text = "WASD move  ·  Shift sprint  ·  Space jump\nLeft click: stun prod\nHold right click: grab / carry\nB at the military TV: aliens and store\nE: elevator, stairwell or zipline post\nF: flashlight (freezes a Glimmer)\nG: drop Food Bait (lures a Burrower up)\nM: music on or off\nEsc: menu (main menu, quit)"
	help.offset_top = -175
	_build_shop()
	_build_elevator()
	_build_pause()
	_build_credits()
	_build_table_menu()
	_build_broadcast()
	_build_tv()


func _panel(parent: Control) -> VBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)
	return v


func _button(text: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(f)
	return b


## The restaurant menu you look down at once you sit with your wife.
func _build_table_menu() -> void:
	table_menu_root = CenterContainer.new()
	table_menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	table_menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table_menu_root.visible = false
	add_child(table_menu_root)
	var v := _panel(table_menu_root)
	v.custom_minimum_size.x = 420
	var title := Label.new()
	title.text = "TONIGHT'S MENU"
	title.add_theme_font_size_override("font_size", 34)
	v.add_child(title)
	var sub := Label.new()
	sub.text = "You sit down across from your wife."
	sub.modulate = Color(1, 1, 1, 0.7)
	v.add_child(sub)
	v.add_child(_button("Start the game", func(): game.start_evening_from_menu()))
	v.add_child(_button("Change outfit / skin  (coming soon)", func(): game.hud.toast("Outfits and skins aren't in yet. This is a placeholder.")))
	v.add_child(_button("Stand up", func(): game.stand_up()))
	var foot := Label.new()
	foot.text = "Esc also stands you up."
	foot.add_theme_font_size_override("font_size", 14)
	foot.modulate = Color(1, 1, 1, 0.7)
	v.add_child(foot)


func open_table_menu() -> void:
	table_menu_open = true
	table_menu_root.visible = true


func close_table_menu() -> void:
	table_menu_open = false
	table_menu_root.visible = false


## The phone on the table: lines of the emergency broadcast appear as they are "said".
func _build_broadcast() -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -310
	panel.offset_right = 310
	panel.offset_top = -71
	panel.offset_bottom = -70
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.04, 0.08, 0.92)
	sb.border_color = Color(1.0, 0.25, 0.2)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(18)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	bc_root = panel
	var v := VBoxContainer.new()
	panel.add_child(v)
	bc_title = Label.new()
	bc_title.text = "EMERGENCY BROADCAST   ·   LIVE"
	bc_title.add_theme_font_size_override("font_size", 22)
	bc_title.modulate = Color(1.0, 0.35, 0.3)
	v.add_child(bc_title)
	bc_text = RichTextLabel.new()
	bc_text.bbcode_enabled = true
	bc_text.fit_content = true
	bc_text.scroll_active = false
	bc_text.custom_minimum_size = Vector2(580, 0)
	bc_text.add_theme_font_size_override("normal_font_size", 20)
	bc_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bc_text)
	var foot := Label.new()
	foot.text = "Space: skip"
	foot.add_theme_font_size_override("font_size", 13)
	foot.modulate = Color(1, 1, 1, 0.5)
	v.add_child(foot)


func _refresh_broadcast() -> void:
	var r := Level.restaurant
	var on := r != null and r.broadcast_active()
	bc_root.visible = on
	if not on:
		bc_count = -1
		return
	bc_title.modulate.a = 0.6 + 0.4 * sin(r.clock * 5.0) if r.broadcast_t < Restaurant.RING_LEN else 1.0
	var lines := r.broadcast_shown()
	if lines.size() == bc_count:
		return
	bc_count = lines.size()
	var text := "[i]Please stand by...[/i]" if lines.is_empty() else ""
	for k in range(maxi(0, lines.size() - 8), lines.size()):
		var ln: Array = lines[k]
		text += "%s[color=#%s]%s[/color]" % ["\n" if text != "" else "", (ln[2] as Color).to_html(false), ln[1]]
	bc_text.text = text


## The military TV: the alien list (details unlock on contact) and a way into the store.
func _build_tv() -> void:
	tv_root = CenterContainer.new()
	tv_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	tv_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv_root.visible = false
	add_child(tv_root)
	var v := _panel(tv_root)
	var title := Label.new()
	title.text = "ALIEN BOUNTY NETWORK"
	title.add_theme_font_size_override("font_size", 34)
	v.add_child(title)
	var sub := Label.new()
	sub.text = "Bounties are paid when a specimen is delivered to the pen. Files unlock when you make contact."
	sub.modulate = Color(1, 1, 1, 0.7)
	v.add_child(sub)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	v.add_child(row)
	tv_list = VBoxContainer.new()
	tv_list.add_theme_constant_override("separation", 6)
	tv_list.custom_minimum_size.x = 300
	row.add_child(tv_list)
	tv_detail = Label.new()
	tv_detail.autowrap_mode = TextServer.AUTOWRAP_WORD
	tv_detail.custom_minimum_size = Vector2(420, 200)
	tv_detail.add_theme_font_size_override("font_size", 18)
	row.add_child(tv_detail)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	btns.add_child(_button("Military store", func(): game.open_store_from_tv()))
	btns.add_child(_button("Close", func(): game.close_tv()))
	v.add_child(btns)


func open_tv() -> void:
	tv_open = true
	tv_root.visible = true
	refresh_tv()


func close_tv() -> void:
	tv_open = false
	tv_root.visible = false


func refresh_tv() -> void:
	for c in tv_list.get_children():
		tv_list.remove_child(c)
		c.queue_free()
	for sp in ["skitter", "brute", "glimmer", "sparker", "bloater", "copycat", "burrower", "stalker"]:
		var d: Dictionary = Specimen.SPECIES[sp]
		var bounty := "no bounty" if int(d.value) == 0 else "$%d" % int(d.value)
		var b := Button.new()
		b.text = "%s    %s    %s" % [String(d.label).to_upper(), bounty, "" if game.seen.has(sp) else "(file locked)"]
		b.custom_minimum_size = Vector2(0, 42)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		b.button_pressed = sp == tv_sel
		b.pressed.connect(func():
			tv_sel = sp
			refresh_tv())
		tv_list.add_child(b)
	tv_detail.text = tv_details(tv_sel, game.seen.has(tv_sel))


## What the TV says about a species. Locked until the crew has made contact with one.
static func tv_details(sp: String, unlocked: bool) -> String:
	var d: Dictionary = Specimen.SPECIES[sp]
	var name := String(d.label).to_upper()
	if not unlocked:
		return "%s: FILE LOCKED\n\nYou have to come into contact with one first: stun it, grab it, or get hit by it." % name
	var temper: Dictionary = Specimen.TEMPERS[d.temper]
	var out := "%s   %s\n%s\n\nTemper: %s. %s\nSpeed %.1f m/s   Weight %d kg   Stun lasts %.0f s" % [
		name, "no bounty" if int(d.value) == 0 else "bounty $%d" % int(d.value), Specimen.INFO[sp].blurb, temper.name, temper.hint,
		float(d.speed), int(d.mass), float(d.stun)]
	if not bool(d.get("hostile", false)):
		out += "\nHolders needed while it is awake: %d" % ceili(float(d.struggle) / Specimen.HOLD_FORCE)
	return out


func _build_shop() -> void:
	shop_root = CenterContainer.new()
	shop_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	shop_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shop_root.visible = false
	add_child(shop_root)
	var panel := PanelContainer.new()
	shop_root.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)
	var title := Label.new()
	title.text = "MILITARY STORE"
	title.add_theme_font_size_override("font_size", 34)
	v.add_child(title)
	shop_bank_lbl = Label.new()
	shop_bank_lbl.add_theme_font_size_override("font_size", 22)
	v.add_child(shop_bank_lbl)
	shop_list = VBoxContainer.new()
	shop_list.add_theme_constant_override("separation", 8)
	v.add_child(shop_list)
	var foot := Label.new()
	foot.text = "Upgrades are shared by the whole crew and last the whole run.   B or Esc to close."
	foot.add_theme_font_size_override("font_size", 14)
	foot.modulate = Color(1, 1, 1, 0.7)
	v.add_child(foot)


func _build_elevator() -> void:
	elevator_root = CenterContainer.new()
	elevator_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	elevator_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	elevator_root.visible = false
	add_child(elevator_root)
	var panel := PanelContainer.new()
	elevator_root.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	margin.add_child(v)
	elevator_title = Label.new()
	elevator_title.add_theme_font_size_override("font_size", 34)
	v.add_child(elevator_title)
	elevator_list = VBoxContainer.new()
	elevator_list.add_theme_constant_override("separation", 8)
	v.add_child(elevator_list)
	var foot := Label.new()
	foot.text = "Everyone standing inside rides together, and so does any loot in there with them.   E or Esc to close."
	foot.add_theme_font_size_override("font_size", 14)
	foot.modulate = Color(1, 1, 1, 0.7)
	v.add_child(foot)


func _build_pause() -> void:
	menu_root = CenterContainer.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.visible = false
	add_child(menu_root)
	var panel := PanelContainer.new()
	menu_root.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size.x = 380
	margin.add_child(v)
	var title := Label.new()
	title.text = "MENU"
	title.add_theme_font_size_override("font_size", 34)
	v.add_child(title)
	menu_note = Label.new()
	menu_note.add_theme_font_size_override("font_size", 14)
	menu_note.modulate = Color(1, 1, 1, 0.7)
	menu_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(menu_note)
	var defs := [
		["resume", "Resume", func(): game.close_menu()],
		["credits", "Credits", func(): open_credits()],
		["title", "Main menu", func(): game.return_to_title()],
		["quit", "Quit game", func(): get_tree().quit()],
	]
	for d in defs:
		var b := Button.new()
		b.text = d[1]
		b.custom_minimum_size = Vector2(0, 44)
		b.pressed.connect(d[2])
		v.add_child(b)
		menu_btns[d[0]] = b
	var foot := Label.new()
	foot.text = "The game doesn't pause. Your crew keeps playing.   Esc to close."
	foot.add_theme_font_size_override("font_size", 14)
	foot.modulate = Color(1, 1, 1, 0.7)
	v.add_child(foot)


## The credits: who made what, where it came from, and its license. Reached from the title
## screen and the Esc menu.
func _build_credits() -> void:
	credits_root = ColorRect.new()
	(credits_root as ColorRect).color = Color(0, 0, 0, 0.75)
	credits_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_root.visible = false
	credits_root.z_index = 10
	add_child(credits_root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	credits_root.add_child(center)
	var v := _panel(center)
	var title := Label.new()
	title.text = "CREDITS"
	title.add_theme_font_size_override("font_size", 34)
	v.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := Label.new()
	body.name = "Body"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD
	body.custom_minimum_size.x = 610
	body.add_theme_font_size_override("font_size", 15)
	body.text = Credits.text()
	scroll.add_child(body)
	v.add_child(_button("Close", func(): close_credits()))


func open_credits() -> void:
	credits_open = true
	credits_root.visible = true


func close_credits() -> void:
	credits_open = false
	credits_root.visible = false


func open_menu() -> void:
	menu_open = true
	menu_root.visible = true
	var host: bool = game.multiplayer.is_server()
	menu_note.text = "Day %d  ·  bank $%d.\nMain menu ends this run%s. The whole opening plays again the next time you host." % [
		game.day, game.credits, " for everyone" if host else " for you (the crew keeps playing)"]


func close_menu() -> void:
	menu_open = false
	menu_root.visible = false


func open_elevator() -> void:
	elevator_open = true
	elevator_root.visible = true
	refresh_elevator()


func close_elevator() -> void:
	elevator_open = false
	elevator_root.visible = false


func refresh_elevator() -> void:
	var p := game.local_player()
	if p == null:
		return
	var where := game.cab_of(p.global_position)
	for c in elevator_list.get_children():
		elevator_list.remove_child(c)
		c.queue_free()
	if where >= 0 and where != 1:
		var site := Level.site_of_slot(where)
		var pay: float = Level.SITES[site].pay
		elevator_title.text = "ELEVATOR  ·  %s" % ("roof" if site == 0 else Level.SITES[site].name)
		for f in Floors.site_floors(site):
			var d: Dictionary = Floors.LIST[f]
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 18)
			var info := VBoxContainer.new()
			info.custom_minimum_size.x = 520
			var name_lbl := Label.new()
			name_lbl.text = "Floor %d   ·   %d specimens   ·   avg $%d each" % [d.number, d.count, roundi(Floors.average_value(f) * pay)]
			name_lbl.add_theme_font_size_override("font_size", 20)
			info.add_child(name_lbl)
			var mix := Label.new()
			mix.text = Floors.mix_text(f)
			mix.add_theme_font_size_override("font_size", 14)
			mix.modulate = Color(1, 1, 1, 0.7)
			info.add_child(mix)
			row.add_child(info)
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(130, 40)
			btn.text = "Descend"
			var problem := game.travel_problem(p, f)
			btn.disabled = problem != ""
			btn.tooltip_text = problem
			btn.pressed.connect(func(): game.request_travel.rpc_id(1, f))
			row.add_child(btn)
			elevator_list.add_child(row)
	elif where == 1:
		elevator_title.text = "ELEVATOR  ·  floor %d" % int(Floors.LIST[game.active_floor].number) \
			+ ("" if game.active_site() == 0 else "  ·  " + Level.SITES[game.active_site()].name)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(260, 44)
		btn.text = "Ride up to the roof"
		var problem := game.travel_problem(p, -1)
		btn.disabled = problem != ""
		btn.tooltip_text = problem
		btn.pressed.connect(func(): game.request_travel.rpc_id(1, -1))
		elevator_list.add_child(btn)
	elif game.in_stairwell(p.global_position):
		elevator_title.text = "STAIRWELL  ·  floor %d" % int(Floors.LIST[game.active_floor].number)
		for dir in [-1, 1]:
			var target := Floors.stair_target(game.active_floor, dir)
			if target == Floors.NO_FLOOR:
				continue
			var sbtn := Button.new()
			sbtn.custom_minimum_size = Vector2(320, 44)
			if target == Floors.ROOF:
				sbtn.text = "Climb up to the roof"
			else:
				sbtn.text = "%s to floor %d" % ["Go down" if dir > 0 else "Go up", int(Floors.LIST[target].number)]
			var problem := game.stairs_problem(p, dir)
			sbtn.disabled = problem != ""
			sbtn.tooltip_text = problem
			sbtn.pressed.connect(func(): game.request_stairs.rpc_id(1, dir))
			elevator_list.add_child(sbtn)
		var note := Label.new()
		note.text = "Changing floors takes everyone on this floor: they all need to be in the stairwell."
		note.add_theme_font_size_override("font_size", 14)
		note.modulate = Color(1, 1, 1, 0.7)
		elevator_list.add_child(note)
	if where >= 0:
		var closed: bool = game.doors[where]
		var dbtn := Button.new()
		dbtn.custom_minimum_size = Vector2(260, 44)
		dbtn.text = "Open the doors" if closed else "Close the doors"
		dbtn.pressed.connect(func(): game.request_doors.rpc_id(1, not closed))
		elevator_list.add_child(dbtn)


func open_shop() -> void:
	shop_open = true
	shop_root.visible = true
	refresh_shop()


func close_shop() -> void:
	shop_open = false
	shop_root.visible = false


## Rebuilds the rows. The buttons use the same rule the host uses to accept a purchase.
func refresh_shop() -> void:
	shop_bank_lbl.text = "Bank: $%d" % game.credits
	for c in shop_list.get_children():
		shop_list.remove_child(c)
		c.queue_free()
	for id in Shop.ORDER:
		var item: Dictionary = Shop.ITEMS[id]
		var lvl := game.level_of(id)
		var maxed := lvl >= Shop.max_level(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		var info := VBoxContainer.new()
		info.custom_minimum_size.x = 420
		var name_lbl := Label.new()
		var tag := "  (bought today: %d / %d)" % [lvl, Shop.max_level(id)] if id in Shop.DAILY \
			else "  Lv %d / %d" % [lvl, Shop.max_level(id)]
		name_lbl.text = item.title + tag
		name_lbl.add_theme_font_size_override("font_size", 20)
		info.add_child(name_lbl)
		var desc := Label.new()
		desc.text = item.desc
		desc.add_theme_font_size_override("font_size", 14)
		desc.modulate = Color(1, 1, 1, 0.7)
		info.add_child(desc)
		row.add_child(info)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(130, 40)
		if maxed:
			btn.text = "MAX"
			btn.disabled = true
		else:
			btn.text = "Buy  $%d" % Shop.cost(id, lvl)
			var problem := game.buy_problem(id)
			btn.disabled = problem != ""
			btn.tooltip_text = problem
			btn.pressed.connect(func(): game.request_buy.rpc_id(1, id))
		row.add_child(btn)
		shop_list.add_child(row)


func _label(size: int, centered := false) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		l.anchor_left = 0.0
		l.anchor_right = 1.0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_ui.add_child(l)
	return l


func _build_menu() -> Control:
	var root := ColorRect.new()
	root.color = Color(0, 0, 0, 0.55)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	margin.add_child(v)
	var title := Label.new()
	title.text = "ROOFTOP"
	title.add_theme_font_size_override("font_size", 48)
	v.add_child(title)
	var sub := Label.new()
	sub.text = "Prototype 1: capture & haul  ·  build 39"
	v.add_child(sub)
	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc.custom_minimum_size.x = 480
	desc.text = "Stun aliens with your prod, grab them, and haul them up to the pen on the roof. " \
		+ "Deeper floors hold rarer specimens. An awake specimen breaks free from one person; it takes two to hold it."
	v.add_child(desc)
	var row := HBoxContainer.new()
	var ip_lbl := Label.new()
	ip_lbl.text = "Host IP"
	row.add_child(ip_lbl)
	ip_edit = LineEdit.new()
	ip_edit.text = "127.0.0.1"
	ip_edit.custom_minimum_size.x = 220
	row.add_child(ip_edit)
	v.add_child(row)
	var buttons := HBoxContainer.new()
	var host_btn := Button.new()
	host_btn.text = "  Host  "
	host_btn.pressed.connect(func(): host_pressed.emit())
	buttons.add_child(host_btn)
	var join_btn := Button.new()
	join_btn.text = "  Join  "
	join_btn.pressed.connect(func(): join_pressed.emit(ip_edit.text.strip_edges()))
	buttons.add_child(join_btn)
	var credits_btn := Button.new()
	credits_btn.text = "  Credits  "
	credits_btn.pressed.connect(func(): open_credits())
	buttons.add_child(credits_btn)
	v.add_child(buttons)
	status_lbl = Label.new()
	v.add_child(status_lbl)
	var tip := Label.new()
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD
	tip.custom_minimum_size.x = 480
	tip.add_theme_font_size_override("font_size", 13)
	tip.modulate = Color(1, 1, 1, 0.7)
	tip.text = "Testing alone? In the editor: Debug > Customize Run Instances > Enable Multiple Instances, set 2. " \
		+ "Host in one window, Join in the other. Friends on another network need port 7777 forwarded for now (Steam lobbies come later)."
	v.add_child(tip)
	return root


func status(text: String) -> void:
	status_lbl.text = text


func show_game() -> void:
	menu.visible = false
	game_ui.visible = true


func toast(text: String) -> void:
	if text == "":
		return
	toast_lbl.text = text
	toast_t = 4.0


## The white-out when the asteroid hits. Fades over about 1.5 seconds.
func flash_screen() -> void:
	flash_rect.color.a = 0.85


## The red flash when you take damage (or die).
func hurt() -> void:
	hurt_rect.color.a = 0.5


func zap() -> void:
	zap_t = 0.15


## Called whenever the server sends a new run state. The numbers themselves are drawn every frame.
func run_changed(msg: String) -> void:
	toast(msg)
	if shop_open:
		if game.phase == Game.Phase.LOST:
			game.close_shop()
		else:
			refresh_shop()
	if elevator_open:
		refresh_elevator()
	if tv_open:
		refresh_tv()


func _top_text() -> String:
	var g := game
	if g.phase == Game.Phase.DINNER:
		if Level.restaurant.broadcast_active():
			return "EMERGENCY BROADCAST"
		return "DINNER ON THE ROOF\nThe day hasn't started yet."
	var clock := ""
	match g.phase:
		Game.Phase.BRIEFING: clock = "starts in %d" % ceili(g.phase_t)
		Game.Phase.PLAYING: clock = "%s  (%s left)" % [Game.clock_text(g.day_progress()), Game.fmt_clock(g.time_left)]
		Game.Phase.SUMMARY: clock = "day over"
		_: clock = "run over"
	var met := "   QUOTA MET" if g.earned_today >= g.quota() else ""
	var crew := g.players_root.get_child_count()
	var alive := g.alive_players().size()
	var bait := "   ·   Bait: %d (G)" % g.bait_left if g.bait_left > 0 else ""
	return "DAY %d   ·   %s\nQuota today: $%d / $%d%s\nBank: $%d   ·   Delivered: %d   ·   Crew alive: %d/%d%s" % [
		g.day, clock, g.earned_today, g.quota(), met, g.credits, g.delivered, alive, crew, bait]


func _banner_text() -> String:
	var g := game
	var host_hint := "Press Esc, then Main menu, to start over"
	match g.phase:
		Game.Phase.BRIEFING:
			if g.phase_t > Game.BRIEFING_SECONDS:
				return ""   # day 1's long wait is for the opening cinematic: keep the view clear
			return "DAY %d  ·  QUOTA $%d\nThe clock starts in %d" % [g.day, g.quota(), ceili(g.phase_t)]
		Game.Phase.SUMMARY:
			return "DAY %d SURVIVED\nEarned $%d of $%d  ·  Bank $%d\nDay %d quota: $%d, starts in %d" % [
				g.day, g.earned_today, g.quota(), g.credits, g.day + 1, Game.quota_for(g.day + 1), ceili(g.phase_t)] \
				+ ("\n" + g.day_note if g.day_note != "" else "")
		Game.Phase.LOST:
			var n := g.days_survived()
			var best := "NEW RECORD for this computer!" if g.new_record else "Best on this computer: %d day%s" % [g.best_days, "" if g.best_days == 1 else "s"]
			return "RUN OVER\nYour crew survived %d day%s\n%s\n%s\n%s" % [
				n, "" if n == 1 else "s", g.lost_reason, best, host_hint]
	return ""


func _process(delta: float) -> void:
	toast_t = maxf(0.0, toast_t - delta)
	toast_lbl.modulate.a = clampf(toast_t, 0.0, 1.0)
	zap_t = maxf(0.0, zap_t - delta)
	flash_rect.color.a = maxf(0.0, flash_rect.color.a - delta * 0.6)
	hurt_rect.color.a = maxf(0.0, hurt_rect.color.a - delta * 1.2)
	cross_lbl.modulate = Color(0.5, 0.8, 1.0) if zap_t > 0.0 else Color.WHITE
	if not game_ui.visible or game == null:
		return
	_refresh_broadcast()
	top_lbl.text = _top_text()
	var low_clock: bool = game.phase == Game.Phase.PLAYING and game.time_left < 30.0
	top_lbl.modulate = Color(1.0, 0.55, 0.5) if low_clock else Color.WHITE
	banner_lbl.text = _banner_text()
	var run_over: bool = game.phase == Game.Phase.LOST
	dim_rect.color.a = 0.5 if run_over else 0.0
	cross_lbl.visible = not run_over
	var p := game.local_player()
	if p == null:
		return
	var is_dead := game.is_dead(p.peer_id)
	death_lbl.text = "YOU DIED\nIf anyone gets back to the roof by midnight the day still counts.\nYou're back tomorrow." if is_dead and game.phase == Game.Phase.PLAYING else ""
	var hp_now := game.hp_of(p.peer_id)
	var hp_bar := "#".repeat(ceili(hp_now / 10.0)) + "-".repeat(10 - ceili(hp_now / 10.0))
	var bar := "#".repeat(p.charges) + "-".repeat(maxi(0, p.max_charges() - p.charges))
	var where := Level.floor_of(p.global_position.y)
	var recharge := "  (recharging)" if where == 0 and p.charges < p.max_charges() else ""
	var store_hint := "\nPress B or E to use the TV (alien list and store)" if where == 0 and not shop_open and not tv_open and Level.restaurant.tv_near(p.global_position) else ""
	if game.phase == Game.Phase.DINNER and not game.cutscene and not game.sitting and not Level.restaurant.broadcast_active():
		store_hint = "\nPress E to sit down with your wife" if Level.restaurant.near_wife(p.global_position) \
			else "\nYour wife is waiting at the table with the white tablecloth"
	elif game.sitting:
		store_hint = ""
	if game.cab_of(p.global_position) >= 0 and not elevator_open:
		store_hint += "\nPress E to use the elevator"
	elif not game.in_stairwell(p.global_position) and game.active_floor >= 0:
		if game.near_breaker(p.global_position):
			store_hint += "\nPress E to %s" % ("cut the power (Stalkers can't see far in the dark)" if game.power else "turn the power back on")
		else:
			var rd: int = game.room_door_near(p.global_position)
			if rd >= 0:
				store_hint += "\nPress E to %s the door" % ("open" if game.room_door_closed(rd) else "close")
	var zdest := Level.zip_dest(p.global_position)
	if zdest >= 0 and game.cab_of(p.global_position) < 0 and not p.zipping:
		var z: Dictionary = Level.SITES[zdest]
		store_hint += "\nPress E to zipline to %s" % z.name
		if zdest > 0:
			store_hint += "  (difficulty %d/4, pays x%s, more Stalkers)" % [int(z.level), str(z.pay)]
	var lit := roundi(10.0 * p.torch / Player.TORCH_SECONDS)
	var torch_line := "\nFlashlight [%s%s] %s" % ["#".repeat(lit), ".".repeat(10 - lit), "ON" if p.torch_on else "F to switch on"]
	bottom_lbl.text = "%s\nHealth [%s] %d\nProd charges [%s]%s%s%s" % [game.location_name(p), hp_bar, ceili(hp_now), bar, recharge, torch_line, store_hint]
	var held := game.held_spec_of(p.peer_id)
	if held and held.is_cart:
		target_lbl.text = "Pushing the %s (%s). Wheel it into the elevator, then into the pen on the roof." % [
			held.spec.label, "empty" if held.load_n == 0 else "%d strapped on" % held.load_n]
		return
	if held:
		var n := held.held_by.size()
		var state := ""
		if held.is_stunned():
			state = "stunned %.1fs" % held.stun_left
		elif n >= 2:
			state = "STRUGGLING. Hold on together!"
		else:
			state = "STRUGGLING. It will break free! Re-stun it or get help."
		target_lbl.text = "Carrying %s ($%d), %d holding: %s\nBring it up to the pen on the roof." % [
			held.spec.label, held.spec.value, n, state]
		return
	var t := p.look_target(Player.GRAB_RANGE + 1.0)
	if t == null or t.hidden():   # a hidden Copycat looks like any other crate
		target_lbl.text = ""
	elif t.is_cart:
		target_lbl.text = "%s  %s\n%s" % [t.spec.label.to_upper(), "empty" if t.load_n == 0 else "%d of %d strapped on" % [t.load_n, Specimen.CART_MAX],
			Specimen.TEMPERS.cart.hint]
	elif bool(t.spec.get("hostile", false)):
		if t.is_stunned():
			target_lbl.text = "STALKER  STUNNED %.1fs. Get away or get to the elevator!" % t.stun_left
		else:
			target_lbl.text = "STALKER  hunts you, hits hard\nLeft click to stun it for a few seconds. It can't be captured."
	elif t.is_stunned():
		target_lbl.text = "%s  $%d  STUNNED %.1fs. Hold right click to grab" % [t.spec.label, t.spec.value, t.stun_left]
	elif t.fuse_t > 0.0:
		target_lbl.text = "%s  UNSTABLE! Explodes in %.1fs. Left click to stun it again!" % [t.spec.label, t.fuse_t]
	else:
		var temper: Dictionary = Specimen.TEMPERS[t.spec.temper]
		target_lbl.text = "%s  $%d  [%s] awake. Left click to stun\n%s" % [t.spec.label, t.spec.value, temper.name, temper.hint]
