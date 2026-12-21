extends CanvasLayer
class_name BQStarStore
## STAR STORE: Star's swords (lined up by grade), her auras and her lasers.
## Prices come from data/price_list.json; items marked PRICE SOON are free to take while testing.

const GOLD := Color(1.0, 0.45, 0.78)
const PANEL_BG := Color(0.03, 0.03, 0.05, 0.97)

var panel: Control
var coins_label: Label
var tab_buttons := {}
var grid: GridContainer
var detail_icon: BQZikingIcon
var detail_name: Label
var detail_grade: Label
var detail_stats: VBoxContainer
var detail_skill: Label
var detail_blurb: Label
var action_button: Button
var current_tab := "SWORDS"
var selected_id := ""

func _ready() -> void:
	layer = 75
	_build()
	panel.visible = false
	var s := _state()
	if s != null:
		if s.has_signal("st_inventory_changed"):
			s.st_inventory_changed.connect(refresh)
		if s.has_signal("credits_changed"):
			s.credits_changed.connect(func(_c): refresh())

func _state() -> Node:
	return get_node_or_null("/root/BQGameState")

func _style(bg: Color, border: Color, radius := 10, width := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10; sb.content_margin_right = 10
	sb.content_margin_top = 6; sb.content_margin_bottom = 6
	return sb

func _button(text: String, accent: Color, min_size := Vector2(0, 44)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_stylebox_override("normal", _style(Color(0.06, 0.06, 0.09, 0.95), accent))
	b.add_theme_stylebox_override("hover", _style(Color(0.1, 0.1, 0.14, 0.95), accent))
	b.add_theme_stylebox_override("pressed", _style(Color(accent.r * 0.4, accent.g * 0.4, accent.b * 0.4, 0.95), accent))
	b.add_theme_stylebox_override("disabled", _style(Color(0.05, 0.05, 0.06, 0.9), Color(0.3, 0.3, 0.34)))
	b.add_theme_color_override("font_color", accent.lightened(0.3))
	b.add_theme_font_size_override("font_size", 16)
	return b

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _build() -> void:
	panel = PanelContainer.new()
	panel.name = "StarStorePanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", _style(PANEL_BG, GOLD, 0, 0))
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22 if side in ["left", "right"] else 14)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)

	var header := HBoxContainer.new()
	col.add_child(header)
	header.add_child(_label("STAR STORE", 28, GOLD))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	coins_label = _label("", 18, Color(1, 0.92, 0.6))
	header.add_child(coins_label)
	var close := _button("CLOSE", Color(1, 0.4, 0.4), Vector2(96, 40))
	close.name = "CloseButton"
	close.pressed.connect(close_store)
	header.add_child(close)
	if BQStarCatalog.TEST_MODE:
		col.add_child(_label("TEST MODE — prices are not set yet, so every item is free to take.", 13, Color(0.7, 0.75, 0.85)))

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(tabs)
	for t in BQStarCatalog.TABS:
		var b := _button(t, GOLD, Vector2(110, 40))
		b.toggle_mode = true
		b.pressed.connect(show_tab.bind(t))
		tabs.add_child(b)
		tab_buttons[t] = b
	BQHeroArsenalStore.add_weapons_tab(tabs, self)
	BQAgentsStore.add_agents_tab(tabs, self)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	col.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.6
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)

	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_stylebox_override("panel", _style(Color(0.06, 0.06, 0.09, 0.95), Color(0.3, 0.3, 0.36)))
	body.add_child(detail)
	var dcol := VBoxContainer.new()
	dcol.add_theme_constant_override("separation", 6)
	detail.add_child(dcol)
	detail_icon = BQZikingIcon.new()
	detail_icon.custom_minimum_size = Vector2(0, 120)
	dcol.add_child(detail_icon)
	detail_name = _label("", 22, Color.WHITE)
	dcol.add_child(detail_name)
	detail_grade = _label("", 15, GOLD)
	dcol.add_child(detail_grade)
	detail_stats = VBoxContainer.new()
	dcol.add_child(detail_stats)
	detail_skill = _label("", 15, Color(0.6, 0.85, 1.0))
	detail_skill.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dcol.add_child(detail_skill)
	detail_blurb = _label("", 14, Color(0.82, 0.84, 0.9))
	detail_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_blurb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dcol.add_child(detail_blurb)
	action_button = _button("", GOLD, Vector2(0, 52))
	action_button.name = "ActionButton"
	action_button.pressed.connect(_on_action)
	dcol.add_child(action_button)

func is_open() -> bool:
	return panel != null and panel.visible

func open(tab := "", item_id := "") -> void:
	panel.visible = true
	show_tab(tab if tab in BQStarCatalog.TABS else current_tab)
	if item_id != "":
		select_item(item_id)

func close() -> void:
	if panel != null:
		panel.visible = false

func close_store() -> void:
	close()

func toggle() -> void:
	if is_open(): close()
	else: open()

func show_tab(tab: String) -> void:
	current_tab = tab
	for t in tab_buttons:
		(tab_buttons[t] as Button).button_pressed = t == tab
	var list := BQStarCatalog.list_for_tab(tab)
	if selected_id == "" or BQStarCatalog.find(selected_id).is_empty() or not list.any(func(x): return String(x["id"]) == selected_id):
		selected_id = String(list[0]["id"]) if not list.is_empty() else ""
	refresh()

func select_item(item_id: String) -> void:
	var item := BQStarCatalog.find(item_id)
	if item.is_empty():
		return
	for t in BQStarCatalog.TABS:
		if BQStarCatalog.list_for_tab(t).any(func(x): return String(x["id"]) == item_id) and t != current_tab:
			current_tab = t
	selected_id = item_id
	show_tab(current_tab)

func _owns(id: String) -> bool:
	var s := _state()
	return s != null and s.has_method("st_owns") and s.st_owns(id)

func _is_equipped(id: String) -> bool:
	var s := _state()
	var slot := BQStarCatalog.slot_of(id)
	return slot != "" and s != null and s.st_equipped_id(slot) == id

func status_text(item: Dictionary) -> String:
	var id := String(item["id"])
	if _is_equipped(id): return "EQUIPPED"
	if _owns(id):
				return "OWNED"
	return BQStarCatalog.price_text(item)

func refresh() -> void:
	if grid == null:
		return
	var s := _state()
	coins_label.text = "COINS  %d" % (int(s.credits) if s != null else 0)
	for c in grid.get_children():
		c.queue_free()
	for item in BQStarCatalog.list_for_tab(current_tab):
		grid.add_child(_card(item))
	_update_detail()

func _grade_color(item: Dictionary) -> Color:
	return BQStarCatalog.GRADE_COLORS.get(String(item.get("grade", "")), Color(0.5, 0.55, 0.65))

func _card(item: Dictionary) -> Control:
	var id := String(item["id"])
	var gc := _grade_color(item)
	var b := Button.new()
	b.name = "Card_" + id
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 150)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sel := id == selected_id
	b.add_theme_stylebox_override("normal", _style(Color(0.07, 0.07, 0.1, 0.95), gc if sel else gc.darkened(0.55), 10, 3 if sel else 2))
	b.add_theme_stylebox_override("hover", _style(Color(0.1, 0.1, 0.14, 0.95), gc, 10, 2))
	b.add_theme_stylebox_override("pressed", _style(Color(0.12, 0.12, 0.16, 0.95), gc, 10, 3))
	b.pressed.connect(func(): selected_id = id; refresh())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 6; v.offset_right = -6; v.offset_top = 4; v.offset_bottom = -4
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	if item.has("grade"):
		var g := _label("%s  %s" % [item["grade"], BQStarCatalog.GRADE_NAMES.get(String(item["grade"]), "")], 12, gc)
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(g)
	var icon := BQZikingIcon.new(item)
	icon.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(icon)
	var n := _label(String(item["name"]).to_upper(), 13, Color.WHITE)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(n)
	var st := _label(status_text(item), 12, GOLD if _is_equipped(id) else Color(0.7, 0.75, 0.85))
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(st)
	return b

func _stat_bar(label: String, value: float, max_value: float, color: Color) -> Control:
	var h := HBoxContainer.new()
	var l := _label(label, 13, Color(0.75, 0.78, 0.85))
	l.custom_minimum_size = Vector2(90, 0)
	h.add_child(l)
	var bar := ProgressBar.new()
	bar.max_value = max_value
	bar.value = value
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new(); fill.bg_color = color; fill.set_corner_radius_all(4)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(0.15, 0.15, 0.18); bg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", bg)
	h.add_child(bar)
	return h

func _update_detail() -> void:
	var item := BQStarCatalog.find(selected_id)
	for c in detail_stats.get_children():
		c.queue_free()
	if item.is_empty():
		action_button.visible = false
		return
	action_button.visible = true
	detail_icon.set_item(item)
	detail_name.text = String(item["name"]).to_upper()
	var gc := _grade_color(item)
	detail_grade.text = ("GRADE %s — %s" % [item["grade"], BQStarCatalog.GRADE_NAMES.get(String(item["grade"]), "")]) if item.has("grade") else ""
	detail_grade.add_theme_color_override("font_color", gc)
	detail_skill.text = ""
	var id := String(item["id"])
	if id.begins_with("star_sword_"):
		detail_stats.add_child(_stat_bar("DAMAGE", float(item["damage"]), 140.0, gc))
		detail_stats.add_child(_stat_bar("SPEED", 1.0 / float(item["cooldown"]), 4.0, gc))
		detail_stats.add_child(_stat_bar("REACH", float(item["range"]), 5.0, gc))
		detail_stats.add_child(_stat_bar("SKILL POWER", float(item["skill_damage"]), 170.0, gc))
		detail_skill.text = "SKILL: %s  (cooldown %ds)" % [item["skill"], int(item["skill_cooldown"])]
	elif id.begins_with("star_laser_"):
		var lc: Color = item["color"]
		detail_stats.add_child(_stat_bar("BURN", float(item["dps"]), 140.0, lc))
		detail_stats.add_child(_stat_bar("RANGE", float(item["range"]), 60.0, lc))
		detail_stats.add_child(_stat_bar("TARGETS", float(item["split"]), 4.0, lc))
		detail_skill.text = "BUTTON: LASER (L)  —  also fires by itself when Star dives down from the sky"
	elif id.begins_with("star_aura_"):
		var bonus := String(item.get("bonus", "none"))
		detail_skill.text = "ALWAYS ON" + ("" if bonus == "none" else "  —  bonus: +%d%% %s" % [int(round(float(item["amount"]) * 100.0)), bonus.to_upper()])
	detail_blurb.text = String(item["blurb"])
	var own := _owns(id)
	var slot := BQStarCatalog.slot_of(id)
	action_button.disabled = false
	if own and slot == "":
		action_button.text = status_text(item)
		action_button.disabled = true
	elif own and _is_equipped(id):
		action_button.text = "EQUIPPED"
		action_button.disabled = slot != "sword"
		if slot == "sword":
			action_button.text = "EQUIPPED — TAP TO REMOVE"
	elif own:
		action_button.text = "EQUIP"
	else:
		var c := int(item.get("cost", -1))
		if not bool(item.get("enabled", true)):
			action_button.text = "NOT ON SALE"
			action_button.disabled = true
			return
		action_button.text = ("TAKE FREE (PRICE SOON)" if BQStarCatalog.TEST_MODE else "COMING SOON") if c < 0 else ("GET FREE" if c == 0 else "BUY  %d COINS" % c)
		action_button.disabled = c < 0 and not BQStarCatalog.TEST_MODE

func _on_action() -> void:
	buy_or_equip(selected_id)

## Gets the item if not owned (equips it), equips it if owned. Returns true when something changed.
func buy_or_equip(item_id: String) -> bool:
	var s := _state()
	if s == null:
		return false
	if not s.st_owns(item_id):
		return bool(s.st_get_item(item_id).get("ok", false))
	if BQStarCatalog.slot_of(item_id) == "sword" and s.st_equipped_id("sword") == item_id:
		s.st_unequip_sword()
		return true
	return s.st_equip(item_id)
