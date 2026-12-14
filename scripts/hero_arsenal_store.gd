extends CanvasLayer
class_name BQHeroArsenalStore
## A hero's 20 WEAPONS store page: every weapon from the owner's catalogue photo for that hero, with the
## photo's own picture, its grade, what it does, a spinning 3D model, and BUY / PUT ON W1 / PUT ON W2.
## Opened from the hero's store (WEAPONS button), the GOODSHINA STORE button, or BQHeroArsenal.open_store().

var hero := "ziking"
var selected := ""
var panel: PanelContainer
var title_label: Label
var coins_label: Label
var grid: GridContainer
var detail_photo: TextureRect
var detail_name: Label
var detail_grade: Label
var detail_job: Label
var detail_stats: Label
var detail_status: Label
var buy_button: Button
var w1_button: Button
var w2_button: Button
var preview_vp: SubViewport
var preview_pivot: Node3D
var _cards := {}

func _ready() -> void:
	layer = 85
	add_to_group("bq_modal")
	visible = false
	_build()
	var s := _state()
	if s != null:
		if s.has_signal("ar_inventory_changed"):
			s.ar_inventory_changed.connect(refresh)
		if s.has_signal("credits_changed"):
			s.credits_changed.connect(func(_c): refresh())

func _state() -> Node:
	return get_node_or_null("/root/BQGameState")

func _pal() -> Dictionary:
	return BQArsenalCatalog.PALETTES.get(hero, BQArsenalCatalog.PALETTES["ziking"])

func _style(bg: Color, border: Color, radius := 10, width := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb

func _button(text: String, accent: Color, min_size := Vector2(0, 52)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", accent.lightened(0.4))
	b.add_theme_stylebox_override("normal", _style(Color(0.05, 0.05, 0.08, 0.95), accent))
	b.add_theme_stylebox_override("hover", _style(Color(0.1, 0.1, 0.14, 0.95), accent.lightened(0.2)))
	b.add_theme_stylebox_override("pressed", _style(accent.darkened(0.55), accent, 10, 3))
	b.add_theme_stylebox_override("disabled", _style(Color(0.05, 0.05, 0.06, 0.8), Color(0.3, 0.3, 0.32)))
	return b

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _build() -> void:
	panel = PanelContainer.new()
	panel.name = "ArsenalStorePanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20 if side in ["left", "right"] else 12)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	margin.add_child(col)
	var header := HBoxContainer.new()
	col.add_child(header)
	title_label = _label("", 26, Color.WHITE)
	header.add_child(title_label)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	coins_label = _label("", 20, Color(1, 0.88, 0.35))
	header.add_child(coins_label)
	var close := _button("CLOSE", Color(1, 0.4, 0.4), Vector2(110, 48))
	close.name = "CloseButton"
	close.pressed.connect(close_store)
	header.add_child(close)
	if BQArsenalCatalog.TEST_MODE:
		col.add_child(_label("TEST MODE — prices are not set yet, so every weapon is free to take.", 13, Color(0.7, 0.75, 0.85)))
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	col.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.name = "WeaponScroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.7
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 8
	body.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	var detail := PanelContainer.new()
	detail.name = "Detail"
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(detail)
	var dscroll := ScrollContainer.new()
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail.add_child(dscroll)
	var dcol := VBoxContainer.new()
	dcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dcol.add_theme_constant_override("separation", 6)
	dscroll.add_child(dcol)
	var pics := HBoxContainer.new()
	pics.add_theme_constant_override("separation", 6)
	dcol.add_child(pics)
	detail_photo = TextureRect.new()
	detail_photo.custom_minimum_size = Vector2(190, 120)
	detail_photo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pics.add_child(detail_photo)
	var svc := SubViewportContainer.new()
	svc.name = "Preview3D"
	svc.custom_minimum_size = Vector2(150, 120)
	svc.stretch = true
	pics.add_child(svc)
	preview_vp = SubViewport.new()
	preview_vp.own_world_3d = true
	preview_vp.transparent_bg = true
	preview_vp.size = Vector2i(220, 176)
	preview_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(preview_vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.45, 1.9)
	cam.fov = 40
	preview_vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.6, 0)
	sun.light_energy = 1.6
	preview_vp.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.72, 0.8)
	env.environment.ambient_light_energy = 0.8
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	preview_vp.add_child(env)
	preview_pivot = Node3D.new()
	preview_vp.add_child(preview_pivot)
	detail_name = _label("", 22, Color.WHITE)
	dcol.add_child(detail_name)
	detail_grade = _label("", 15, Color.WHITE)
	dcol.add_child(detail_grade)
	detail_job = _label("", 16, Color(0.85, 0.9, 1.0))
	detail_job.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dcol.add_child(detail_job)
	detail_stats = _label("", 14, Color(0.7, 0.8, 0.9))
	dcol.add_child(detail_stats)
	detail_status = _label("", 14, Color(0.6, 1.0, 0.7))
	detail_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dcol.add_child(detail_status)
	buy_button = _button("BUY", Color(1, 0.8, 0.3))
	buy_button.name = "BuyButton"
	buy_button.pressed.connect(func(): buy(selected))
	dcol.add_child(buy_button)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	dcol.add_child(row)
	w1_button = _button("PUT ON W1", Color(0.4, 0.85, 1.0))
	w1_button.name = "W1Button"
	w1_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w1_button.pressed.connect(func(): equip(selected, 0))
	row.add_child(w1_button)
	w2_button = _button("PUT ON W2", Color(0.4, 0.85, 1.0))
	w2_button.name = "W2Button"
	w2_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w2_button.pressed.connect(func(): equip(selected, 1))
	row.add_child(w2_button)

func _process(delta: float) -> void:
	if visible and preview_pivot != null:
		preview_pivot.rotate_y(delta * 0.9)

func is_open() -> bool:
	return visible

func open(hero_id := "", item_id := "") -> void:
	if hero_id != "":
		hero = hero_id
	_rebuild_cards()
	visible = true
	select_item(item_id if item_id != "" else (selected if selected.begins_with("ar_%s_" % hero) else BQArsenalCatalog.starter_id(hero)))

func close() -> void:
	visible = false

func close_store() -> void:
	close()

func _rebuild_cards() -> void:
	var pal := _pal()
	panel.add_theme_stylebox_override("panel", _style(Color(pal["bg"].r, pal["bg"].g, pal["bg"].b, 0.98), pal["ui"], 0, 0))
	var detail := panel.find_child("Detail", true, false) as PanelContainer
	if detail != null:
		detail.add_theme_stylebox_override("panel", _style(Color(0.03, 0.03, 0.05, 0.92), (pal["ui"] as Color).darkened(0.3)))
	title_label.text = "%s STORE — 20 WEAPONS" % String(BQArsenalCatalog.HERO_NAMES.get(hero, hero)).to_upper()
	title_label.add_theme_color_override("font_color", pal["ui"])
	for c in grid.get_children():
		c.free()
	_cards.clear()
	for it in BQArsenalCatalog.for_hero(hero):
		var card := _card(it)
		grid.add_child(card)
		_cards[String(it["id"])] = card
	refresh()

func _card(item: Dictionary) -> Control:
	var pal := _pal()
	var b := Button.new()
	b.name = "Card_" + String(item["id"])
	b.custom_minimum_size = Vector2(150, 132)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _style(Color(0.05, 0.05, 0.07, 0.95), BQArsenalCatalog.grade_color(item).darkened(0.25)))
	b.add_theme_stylebox_override("hover", _style(Color(0.08, 0.08, 0.1, 0.95), BQArsenalCatalog.grade_color(item)))
	b.add_theme_stylebox_override("pressed", _style(Color(0.12, 0.12, 0.16, 0.95), pal["ui"], 10, 3))
	b.pressed.connect(select_item.bind(String(item["id"])))
	var pic := TextureRect.new()
	pic.texture = BQArsenalCatalog.icon(item)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = 4; pic.offset_top = 4; pic.offset_right = -4; pic.offset_bottom = -40
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pic)
	var num := _label("%d" % int(item["n"]), 14, Color.WHITE)
	num.position = Vector2(8, 4)
	num.add_theme_color_override("font_outline_color", Color.BLACK)
	num.add_theme_constant_override("outline_size", 4)
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(num)
	var grade := _label(String(item["grade"]), 13, BQArsenalCatalog.grade_color(item))
	grade.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	grade.position = Vector2(-34, 4)
	grade.add_theme_color_override("font_outline_color", Color.BLACK)
	grade.add_theme_constant_override("outline_size", 4)
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(grade)
	var name_l := _label(String(item["name"]).to_upper(), 12, Color.WHITE)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	name_l.offset_top = -38; name_l.offset_bottom = -20
	name_l.clip_text = true
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(name_l)
	var st := _label("", 11, Color(1, 0.85, 0.4))
	st.name = "Status"
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	st.offset_top = -20; st.offset_bottom = -4
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(st)
	return b

func _owns(id: String) -> bool:
	var s := _state()
	return s != null and s.has_method("ar_owns") and s.ar_owns(id)

func _slot(id: String) -> int:
	var s := _state()
	return s.ar_slot_of(id) if s != null and s.has_method("ar_slot_of") else -1

func status_text(item: Dictionary) -> String:
	var id := String(item["id"])
	var sl := _slot(id)
	if sl >= 0:
		return "ON W%d" % (sl + 1)
	if _owns(id):
		return "OWNED"
	return BQArsenalCatalog.price_text(item)

func refresh() -> void:
	var s := _state()
	coins_label.text = "◉ %d COINS" % (int(s.credits) if s != null else 0)
	for id in _cards:
		var st := (_cards[id] as Control).get_node_or_null("Status") as Label
		if st != null:
			st.text = status_text(BQArsenalCatalog.find(id))
	_update_detail()

func select_item(item_id: String) -> void:
	var it := BQArsenalCatalog.find(item_id)
	if it.is_empty():
		return
	selected = item_id
	for c in preview_pivot.get_children():
		c.queue_free()
	var model := BQArsenalModels.build(it)
	# fit the model into the preview: long weapons are scaled down
	var model_name := String(it["model"])
	var sc := 1.0
	if model_name in ["spear", "staff_rock", "staff_orb", "greatsword", "greatsword_gold", "greatsword_galaxy", "bow"]:
		sc = 0.62
	elif model_name in ["dagger", "dagger_pair", "dagger_shadow", "dagger_sun", "grenade", "shuriken", "pistol", "pistol_ghost"]:
		sc = 2.2
	elif model_name.begins_with("gauntlet") or model_name == "claws":
		sc = 2.0
	model.scale = Vector3.ONE * sc
	model.rotation = Vector3(0, 0, -0.5)
	model.position = Vector3(0, -0.15, 0)
	preview_pivot.add_child(model)
	_update_detail()

func _update_detail() -> void:
	var it := BQArsenalCatalog.find(selected)
	if it.is_empty():
		return
	var id := String(it["id"])
	detail_photo.texture = BQArsenalCatalog.icon(it)
	detail_name.text = "%d. %s" % [int(it["n"]), String(it["name"]).to_upper()]
	detail_grade.text = "%s  •  %s" % [String(it["grade"]), String(BQArsenalCatalog.GRADE_NAMES.get(String(it["grade"]), ""))]
	detail_grade.add_theme_color_override("font_color", BQArsenalCatalog.grade_color(it))
	detail_job.text = String(it["job"])
	detail_stats.text = BQArsenalCatalog.stat_line(it)
	var owned := _owns(id)
	var sl := _slot(id)
	detail_status.text = ("On button W%d — tap it in the city to use it." % (sl + 1)) if sl >= 0 else ("Yours. Put it on W1 or W2 to use it." if owned else "Price: " + BQArsenalCatalog.price_text(it))
	buy_button.visible = not owned
	buy_button.text = "GET IT  (%s)" % BQArsenalCatalog.price_text(it) if BQArsenalCatalog.cost(it) <= 0 else "BUY  %d COINS" % BQArsenalCatalog.cost(it)
	w1_button.visible = owned
	w2_button.visible = owned
	w1_button.disabled = sl == 0
	w2_button.disabled = sl == 1

func buy(item_id: String) -> bool:
	var s := _state()
	if s == null or not s.has_method("ar_get_item"):
		return false
	var r: Dictionary = s.ar_get_item(item_id)
	refresh()
	return bool(r.get("ok", false))

func equip(item_id: String, slot: int) -> bool:
	var s := _state()
	var ok: bool = s != null and s.has_method("ar_equip") and s.ar_equip(item_id, slot)
	refresh()
	return ok

## Adds the "20 WEAPONS" button to a hero's own store (Ziking, Star, EP, Ella stores call this).
static func add_weapons_tab(tabs: Container, owner_store: Node) -> Button:
	var b := Button.new()
	b.name = "Tab_WEAPONS20"
	b.text = "⚔ 20 WEAPONS"
	b.custom_minimum_size = Vector2(150, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.1, 0.07, 0.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.8, 0.25)
	sb.set_corner_radius_all(8)
	sb.border_color = Color(1, 0.95, 0.7)
	sb.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.pressed.connect(func():
		if owner_store.has_method("close"):
			owner_store.close()
		owner_store.get_tree().call_group("bq_arsenal", "open_store"))
	tabs.add_child(b)
	return b
