extends CanvasLayer
class_name BQEllaStore
## Ella's STORE: security, convoys and cars, helicopters and the private jet, the yacht, weapons and tech.
## Each item shows a rotating 3D preview, what it does, its credit price and how long a hire lasts.
## Buying goes through BQGameState.buy_store_item() and the item is active straight away
## (BQEllaOps listens to store_changed and brings cars / the helicopter / equips weapons).
## Prices live in scripts/ella_catalog.gd.
const ACCENT := Color(0.24, 1.0, 0.45)

var store_button: Button
var panel: PanelContainer
var tabs: HBoxContainer
var list_box: GridContainer
var preview_vp: SubViewport
var preview_root: Node3D
var preview_model: Node3D
var name_label: Label
var desc_label: Label
var stats_label: Label
var price_label: Label
var status_label: Label
var credits_label: Label
var buy_button: Button
var coin_button: Button   # PAY WITH BQ COINS (vehicles, helicopters, jet, yacht, guards)
var category := "security"
var selected_id := ""
var _cache := {}

func _ready() -> void:
	layer = 60
	_build()
	var state := _state()
	if state != null:
		state.credits_changed.connect(func(_c): _refresh_detail())
		state.store_changed.connect(func(_id): _refresh_detail())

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

func _button(text: String, color := ACCENT) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _style(Color(0.03, 0.09, 0.07, 0.92), color, 8))
	b.add_theme_stylebox_override("hover", _style(Color(0.05, 0.16, 0.1, 0.95), color, 8))
	b.add_theme_stylebox_override("pressed", _style(Color(0.08, 0.28, 0.15, 0.95), color, 8))
	b.add_theme_stylebox_override("disabled", _style(Color(0.05, 0.06, 0.06, 0.9), Color(0.3, 0.35, 0.35), 8))
	b.add_theme_color_override("font_color", color)
	return b

func _build() -> void:
	store_button = _button("STORE")
	store_button.name = "StoreButton"
	store_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	store_button.position = Vector2(-105, 386)
	store_button.size = Vector2(88, 40)
	store_button.pressed.connect(func(): close() if panel.visible else open(category))
	add_child(store_button)

	panel = PanelContainer.new()
	panel.name = "StorePanel"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 40; panel.offset_top = 30; panel.offset_right = -40; panel.offset_bottom = -30
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _style(Color(0.015, 0.03, 0.05, 0.97), ACCENT, 16))
	panel.visible = false
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "ELLA  //  TECH STORE"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	credits_label = Label.new()
	credits_label.name = "Credits"
	credits_label.add_theme_font_size_override("font_size", 20)
	credits_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	head.add_child(credits_label)
	var close_b := _button("CLOSE", Color(0.75, 0.82, 0.86))
	close_b.name = "Close"
	close_b.pressed.connect(close)
	head.add_child(close_b)

	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(tabs)
	for c in BQEllaCatalog.CATEGORIES:
		var t := _button(String(c["name"]))
		t.name = "Tab_" + String(c["id"])
		t.custom_minimum_size = Vector2(0, 40)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.pressed.connect(open.bind(String(c["id"])))
		tabs.add_child(t)
	BQHeroArsenalStore.add_weapons_tab(tabs, self)
	BQAgentsStore.add_agents_tab(tabs, self)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	col.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(330, 0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	list_box = BQStoreKit.grid(2)
	list_box.name = "Items"
	scroll.add_child(list_box)

	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 6)
	body.add_child(detail)
	var svc := SubViewportContainer.new()
	svc.name = "Preview"
	svc.stretch = true
	svc.custom_minimum_size = Vector2(0, 260)
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(svc)
	preview_vp = SubViewport.new()
	preview_vp.own_world_3d = true
	preview_vp.transparent_bg = false
	preview_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(preview_vp)
	_build_preview_stage()
	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 24)
	detail.add_child(name_label)
	stats_label = Label.new()
	stats_label.add_theme_color_override("font_color", ACCENT)
	detail.add_child(stats_label)
	desc_label = Label.new()
	desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	desc_label.add_theme_color_override("font_color", Color(0.8, 0.86, 0.9))
	detail.add_child(desc_label)
	var buy_row := HBoxContainer.new()
	buy_row.add_theme_constant_override("separation", 12)
	detail.add_child(buy_row)
	price_label = Label.new()
	price_label.add_theme_font_size_override("font_size", 22)
	price_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	price_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_row.add_child(price_label)
	status_label = Label.new()
	status_label.add_theme_color_override("font_color", Color(0.7, 0.95, 1.0))
	buy_row.add_child(status_label)
	buy_button = _button("HIRE")
	buy_button.name = "Buy"
	buy_button.custom_minimum_size = Vector2(170, 50)
	buy_button.add_theme_font_size_override("font_size", 20)
	buy_button.pressed.connect(buy_selected)
	buy_row.add_child(buy_button)
	coin_button = _button("◎ COINS", Color(1.0, 0.78, 0.2))
	coin_button.name = "BuyCoins"
	coin_button.custom_minimum_size = Vector2(170, 50)
	coin_button.add_theme_font_size_override("font_size", 18)
	coin_button.pressed.connect(buy_selected_coins)
	buy_row.add_child(coin_button)

func _build_preview_stage() -> void:
	preview_root = Node3D.new()
	preview_vp.add_child(preview_root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.06, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.7, 0.75)
	e.ambient_light_energy = 0.7
	env.environment = e
	preview_root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 1.4
	preview_root.add_child(sun)
	var rim := OmniLight3D.new()
	rim.light_color = ACCENT
	rim.light_energy = 2.0
	rim.omni_range = 30.0
	rim.position = Vector3(-4, 3, -5)
	preview_root.add_child(rim)
	var floor_mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0; cyl.bottom_radius = 1.0; cyl.height = 0.05
	floor_mi.mesh = cyl
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.05, 0.12, 0.1)
	fm.emission_enabled = true
	fm.emission = Color(0.05, 0.35, 0.15)
	floor_mi.material_override = fm
	floor_mi.name = "Plinth"
	preview_root.add_child(floor_mi)
	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.current = true
	preview_root.add_child(cam)

func open(cat: String) -> void:
	category = cat
	panel.visible = true
	for t in tabs.get_children():
		(t as Button).modulate = Color.WHITE if t.name == "Tab_" + cat else Color(0.6, 0.6, 0.6)
	for c in list_box.get_children():
		c.queue_free()
	var items := BQEllaCatalog.items_in(cat)
	for it in items:
		# ONE STORE LAYOUT (scripts/bq_store_kit.gd): same tile as every hero store
		var iid := String(it["id"])
		var b := BQStoreKit.tile(iid, String(it["name"]), "%d credits  •  %s" % [it["price"], ("%d min" % it["minutes"]) if int(it["minutes"]) > 0 else "keep"],
			it.get("color", ACCENT), BQZikingIcon.new(it), {"node_name": "Item_" + iid, "badge": cat.to_upper()})
		b.pressed.connect(select.bind(iid))
		list_box.add_child(b)
	if not items.is_empty():
		select(String(items[0]["id"]))

func close() -> void:
	if panel != null:
		panel.visible = false

func select(id: String) -> void:
	selected_id = id
	var it := BQEllaCatalog.get_item(id)
	if it.is_empty():
		return
	BQStoreKit.select_in(list_box, id)
	_show_preview(it)
	_refresh_detail()

func _show_preview(it: Dictionary) -> void:
	if is_instance_valid(preview_model):
		preview_model.queue_free()
	preview_model = null
	var path := String(it.get("model", ""))
	if path != "" and ResourceLoader.exists(path):
		if not _cache.has(path):
			_cache[path] = load(path)
		var packed := _cache[path] as PackedScene
		if packed != null:
			preview_model = packed.instantiate() as Node3D
	if preview_model == null:
		preview_model = _gadget_model(it)
	preview_root.add_child(preview_model)
	if it.has("tint") and String(it["kind"]) == "heli":
		for m in preview_model.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var mat := mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D and String(mat.resource_name).begins_with("heli_body"):
					var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = it["tint"]
					mi.set_surface_override_material(s, dup)
	# guards: show them in their armed idle
	for ap in preview_model.find_children("*", "AnimationPlayer", true, false):
		var a := ap as AnimationPlayer
		var want := "idle_armed" if a.has_animation("idle_armed") else ""
		if want != "":
			a.get_animation(want).loop_mode = Animation.LOOP_LINEAR
			a.play(want)
	_frame(preview_model)

## Weapons and tech have no model files: a stylised glowing emitter in the item's colour.
func _gadget_model(it: Dictionary) -> Node3D:
	var root := Node3D.new()
	var col: Color = it.get("color", ACCENT)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	var weapon := String(it["kind"]) == "weapon"
	bm.size = Vector3(0.12, 0.16, 0.7) if weapon else Vector3(0.35, 0.35, 0.35)
	body.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.08, 0.09, 0.1)
	m.metallic = 0.8
	m.roughness = 0.25
	body.material_override = m
	root.add_child(body)
	var glow := MeshInstance3D.new()
	var gm := StandardMaterial3D.new()
	gm.albedo_color = col
	gm.emission_enabled = true
	gm.emission = col
	gm.emission_energy_multiplier = 2.5
	if weapon:
		var barrel := CylinderMesh.new()
		barrel.top_radius = 0.025; barrel.bottom_radius = 0.035; barrel.height = 0.5
		glow.mesh = barrel
		glow.rotation_degrees = Vector3(90, 0, 0)
		glow.position = Vector3(0, 0.04, 0.55)
		var grip := MeshInstance3D.new()
		var gb := BoxMesh.new(); gb.size = Vector3(0.08, 0.2, 0.1)
		grip.mesh = gb; grip.material_override = m
		grip.position = Vector3(0, -0.15, -0.1); grip.rotation_degrees = Vector3(-15, 0, 0)
		root.add_child(grip)
	else:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.28; ring.outer_radius = 0.34
		glow.mesh = ring
		glow.rotation_degrees = Vector3(90, 0, 0)
	glow.material_override = gm
	root.add_child(glow)
	root.position.y = 0.5
	return root

func _frame(model: Node3D) -> void:
	var box := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb() if mi.is_inside_tree() else mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var radius := maxf(0.4, box.size.length() * 0.5)
	var center := box.get_center()
	var plinth := preview_root.get_node("Plinth") as MeshInstance3D
	plinth.scale = Vector3(radius, 1, radius)
	plinth.position = Vector3(center.x, box.position.y - 0.03, center.z)
	var cam := preview_root.get_node("Cam") as Camera3D
	cam.position = center + Vector3(0, radius * 0.55, radius * 2.3)
	cam.look_at(center, Vector3.UP)
	cam.far = radius * 20.0 + 50.0

var _tick := 0.0

func _process(delta: float) -> void:
	if panel != null and panel.visible:
		if is_instance_valid(preview_model):
			preview_model.rotate_y(delta * 0.6)
		_tick += delta
		if _tick > 1.0:
			_tick = 0.0
			_refresh_detail()

func _refresh_detail() -> void:
	var state := _state()
	if credits_label != null:
		credits_label.text = "%d CREDITS   " % (int(state.credits) if state != null else 0)
	var it := BQEllaCatalog.get_item(selected_id)
	if it.is_empty() or name_label == null:
		return
	name_label.text = String(it["name"])
	stats_label.text = String(it.get("stats", ""))
	desc_label.text = String(it.get("desc", ""))
	var rental := int(it["minutes"]) > 0
	var coin_price := _coin_price(it)
	price_label.text = "%d credits%s%s" % [it["price"], ("  or  %d BQ Coins" % coin_price) if coin_price > 0 else "", ("  /  %d min" % it["minutes"]) if rental else ""]
	var active: bool = state != null and state.is_item_active(selected_id)
	var owned := not rental and active
	if active and rental:
		var s := int(state.item_seconds_left(selected_id))
		status_label.text = "ACTIVE  %d:%02d left" % [s / 60, s % 60]
	elif owned:
		status_label.text = "OWNED"
	else:
		status_label.text = ""
	buy_button.text = "OWNED" if owned else ("ADD TIME" if active else ("HIRE" if rental else "BUY"))
	buy_button.disabled = owned or state == null or int(state.credits) < int(it["price"])
	if coin_button != null:
		coin_button.visible = coin_price > 0
		coin_button.text = "◎ %d COINS" % coin_price
		coin_button.disabled = owned or state == null or int(state.bq_coins) < coin_price

func _coin_price(it: Dictionary) -> int:
	if it.has("price_coins"):
		return int(it["price_coins"])
	return BQPriceList.coins(String(it.get("tier", ""))) if String(it.get("kind", "")) == "guards" else -1

func buy_selected_coins() -> Dictionary:
	var state := _state()
	if state == null or selected_id == "":
		return {"ok": false, "reason": "no_state"}
	var r: Dictionary = state.buy_store_item(selected_id, "coins")
	_refresh_detail()
	return r

func buy_selected() -> Dictionary:
	var state := _state()
	if state == null or selected_id == "":
		return {"ok": false, "reason": "no_state"}
	var r: Dictionary = state.buy_store_item(selected_id)
	_refresh_detail()
	return r
