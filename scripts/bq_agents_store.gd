extends CanvasLayer
class_name BQAgentsStore
## AGENTS store page, the same for every hero: sniper, bomber, convoy and guard contracts.
## Each agent has a rotating 3D preview of the person who comes, what they do, games left and the price.
## Opened from the ★ AGENTS tab in every hero store (BQAgentsStore.add_agents_tab) — BACK returns to that store.
## Hiring goes through BQGameState.hire_agent(); BQAgentSquad / BQEllaEntourage bring the agents in.

const ACCENT := Color(0.35, 0.75, 1.0)
const GOLD := Color(1.0, 0.82, 0.3)
const PANEL_BG := Color(0.02, 0.04, 0.08, 0.97)
const AGENTS := [
	{"id": "hire_agent_sniper", "key": "sniper", "role": "OVERWATCH", "model": "res://assets/world/landly_city/models/people/bodyguard_03.glb",
		"does": "Takes a rooftop spot with a sniper rifle and picks off anyone who comes for you from long range."},
	{"id": "hire_agent_bomber", "key": "bomber", "role": "DEMOLITION", "model": "res://assets/world/landly_city/models/people/bodyguard_02.glb",
		"does": "Lays proximity bombs on the path ahead; enemies who walk over them are blown back."},
	{"id": "hire_convoy_5games", "key": "convoy", "role": "CONVOY", "model": "res://assets/world/landly_city/models/ella_fleet/convoy_suv.glb",
		"does": "Black escort cars with AK-armed guards follow you through the city."},
	{"id": "hire_guard_2games", "key": "guards", "role": "BODYGUARD", "model": "res://assets/world/landly_city/models/people/bodyguard_01.glb",
		"does": "An armed bodyguard walks with you and shoots anyone who attacks you."},
	{"id": "hire_guard_perm", "key": "", "role": "BODYGUARD • FOREVER", "model": "res://assets/world/landly_city/models/people/bodyguard_04.glb",
		"does": "A bodyguard who stays with you for every game. Buy more to grow your detail — there is no limit."},
]

var panel: PanelContainer
var credits_label: Label
var list_box: VBoxContainer
var rows := {}
var detail_name: Label
var detail_role: Label
var detail_does: Label
var detail_left: Label
var hire_button: Button
var preview_vp: SubViewport
var preview_root: Node3D
var preview_model: Node3D
var selected_id := ""
var return_to: Node = null

static func instance(tree: SceneTree) -> BQAgentsStore:
	var s := tree.get_first_node_in_group("bq_agents_store") as BQAgentsStore
	if s == null:
		s = BQAgentsStore.new()
		s.name = "AgentsStore"
		tree.root.add_child(s)
	return s

## Adds the ★ AGENTS tab next to the hero's other tabs. Pressing it swaps the hero store for this page.
static func add_agents_tab(tabs: Container, owner_store: Node) -> Button:
	var b := Button.new()
	b.name = "Tab_AGENTS"
	b.text = "★ AGENTS"
	b.custom_minimum_size = Vector2(120, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.9, 0.97, 1.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.25, 0.5, 0.95)
	sb.set_corner_radius_all(8)
	sb.border_color = ACCENT
	sb.set_border_width_all(2)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(func(): BQAgentsStore.instance(owner_store.get_tree()).open_from(owner_store))
	tabs.add_child(b)
	return b

func _ready() -> void:
	layer = 76
	add_to_group("bq_agents_store")
	_build()
	panel.visible = false
	var s := _state()
	if s != null and s.has_signal("credits_changed"):
		s.credits_changed.connect(func(_c): refresh())

func _state() -> Node:
	return get_node_or_null("/root/BQGameState")

func _style(bg: Color, border: Color, radius := 10, width := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12; sb.content_margin_right = 12
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	return sb

func _button(text: String, accent: Color, min_size := Vector2(0, 44)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_stylebox_override("normal", _style(Color(0.05, 0.08, 0.14, 0.95), accent))
	b.add_theme_stylebox_override("hover", _style(Color(0.08, 0.12, 0.2, 0.95), accent))
	b.add_theme_stylebox_override("pressed", _style(Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.35, 0.95), accent))
	b.add_theme_color_override("font_color", accent.lightened(0.35))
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
	panel.name = "AgentsStorePanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", _style(PANEL_BG, ACCENT, 0, 0))
	panel.add_to_group("bq_modal")
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22 if side in ["left", "right"] else 14)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var back := _button("◀ BACK", Color(0.7, 0.8, 0.95), Vector2(110, 44))
	back.name = "BackButton"
	back.pressed.connect(close)
	head.add_child(back)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(_label("★ HIRE AGENTS", 28, ACCENT))
	titles.add_child(_label("For every hero  •  agents join you at once  •  a contract counts down one game at a time", 13, Color(0.72, 0.8, 0.9)))
	credits_label = _label("", 18, GOLD)
	head.add_child(credits_label)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	col.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(list_box)
	for a in AGENTS:
		var e: Dictionary = BQPriceList.entry(String(a["id"]))
		if e.is_empty() or not bool(e.get("enabled", true)):
			continue
		var b := _button("", ACCENT, Vector2(0, 64))
		b.name = "Agent_" + String(a["id"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(select.bind(String(a["id"])))
		list_box.add_child(b)
		rows[String(a["id"])] = {"button": b, "entry": e, "agent": a}

	var detail := PanelContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_stylebox_override("panel", _style(Color(0.04, 0.07, 0.12, 0.95), Color(0.25, 0.4, 0.6)))
	body.add_child(detail)
	var dcol := VBoxContainer.new()
	dcol.add_theme_constant_override("separation", 6)
	detail.add_child(dcol)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(0, 190)
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dcol.add_child(svc)
	preview_vp = SubViewport.new()
	preview_vp.own_world_3d = true
	preview_vp.size = Vector2i(420, 260)
	svc.add_child(preview_vp)
	_build_stage()
	detail_name = _label("", 22, Color.WHITE)
	dcol.add_child(detail_name)
	detail_role = _label("", 14, ACCENT)
	dcol.add_child(detail_role)
	detail_does = _label("", 14, Color(0.84, 0.87, 0.93))
	detail_does.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dcol.add_child(detail_does)
	detail_left = _label("", 14, GOLD)
	dcol.add_child(detail_left)
	hire_button = _button("", GOLD, Vector2(0, 54))
	hire_button.name = "HireButton"
	hire_button.pressed.connect(func(): hire(selected_id))
	dcol.add_child(hire_button)
	coin_button = _button("", Color(1.0, 0.78, 0.2), Vector2(0, 48))
	coin_button.name = "HireCoinsButton"
	coin_button.pressed.connect(func(): hire(selected_id, "coins"))
	dcol.add_child(coin_button)

func _build_stage() -> void:
	preview_root = Node3D.new()
	preview_vp.add_child(preview_root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.05, 0.09)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.68, 0.8)
	e.ambient_light_energy = 0.7
	env.environment = e
	preview_root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	sun.light_energy = 1.4
	preview_root.add_child(sun)
	var rim := OmniLight3D.new()
	rim.light_color = ACCENT
	rim.light_energy = 2.2
	rim.omni_range = 30.0
	rim.position = Vector3(-3, 3, -4)
	preview_root.add_child(rim)
	var plinth := MeshInstance3D.new()
	plinth.name = "Plinth"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0; cyl.bottom_radius = 1.0; cyl.height = 0.05
	plinth.mesh = cyl
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.04, 0.08, 0.14)
	pm.emission_enabled = true
	pm.emission = Color(0.05, 0.2, 0.4)
	plinth.material_override = pm
	preview_root.add_child(plinth)
	var cam := Camera3D.new()
	cam.name = "Cam"
	cam.current = true
	preview_root.add_child(cam)

func _frame(model: Node3D) -> void:
	var box := AABB()
	var first := true
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var b: AABB = mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		box = AABB(Vector3(-0.5, 0, -0.5), Vector3(1, 1.8, 1))
	var radius := maxf(0.5, box.size.length() * 0.5)
	var c := box.get_center()
	var plinth := preview_root.get_node("Plinth") as MeshInstance3D
	plinth.scale = Vector3(radius, 1, radius)
	plinth.position = Vector3(c.x, box.position.y - 0.03, c.z)
	var cam := preview_root.get_node("Cam") as Camera3D
	cam.position = c + Vector3(0, radius * 0.45, radius * 2.2)
	cam.look_at(c, Vector3.UP)
	cam.far = radius * 20.0 + 50.0

func _show_model(path: String) -> void:
	if is_instance_valid(preview_model):
		preview_model.queue_free()
	preview_model = null
	if not ResourceLoader.exists(path):
		return
	var ps := load(path) as PackedScene
	if ps == null:
		return
	preview_model = ps.instantiate() as Node3D
	preview_model.name = "PreviewModel"
	preview_root.add_child(preview_model)
	_frame(preview_model)

func is_open() -> bool:
	return panel != null and panel.visible

func open_from(owner_store: Node) -> void:
	return_to = owner_store
	if owner_store != null and owner_store.has_method("close"):
		owner_store.close()
	open()

func open() -> void:
	panel.visible = true
	refresh()
	if selected_id == "" or not rows.has(selected_id):
		if not rows.is_empty():
			select(String(rows.keys()[0]))
	else:
		select(selected_id)

func close() -> void:
	panel.visible = false
	if is_instance_valid(preview_model):
		preview_model.queue_free()
	preview_model = null
	var back := return_to
	return_to = null
	if is_instance_valid(back) and back.has_method("open"):
		if "category" in back and back.get_method_argument_count("open") > 0:
			back.open(back.category)
		else:
			back.open()

func select(id: String) -> void:
	if not rows.has(id):
		return
	selected_id = id
	var r: Dictionary = rows[id]
	for k in rows:
		(rows[k]["button"] as Button).modulate = Color.WHITE if k == id else Color(0.72, 0.75, 0.82)
	_show_model(String(r["agent"]["model"]))
	refresh()

func _left_text(id: String) -> String:
	var st := _state()
	if st == null:
		return ""
	var key := ""
	for a in AGENTS:
		if a["id"] == id:
			key = String(a["key"])
	if id == "hire_guard_perm":
		var p := int(st.permanent_guards)
		return "%d permanent guard%s" % [p, "" if p == 1 else "s"] if p > 0 else "none hired yet"
	var n := int(st.hired_agents.get(key, 0))
	return "%d game%s left" % [n, "" if n == 1 else "s"] if n > 0 else "none hired yet"

var coin_button: Button   # HIRE WITH BQ COINS (agents with a price_coins)

func _price_text(e: Dictionary) -> String:
	var price := int(e.get("price_credits", 0))
	if price > 0:
		return "%d credits" % price
	var usd := float(e.get("price_usd", 0.0))
	return "$%.2f" % usd if usd > 0.0 else "FREE (test)"

func refresh() -> void:
	var st := _state()
	if credits_label != null and st != null:
		credits_label.text = "BQ CREDITS  %d" % int(st.credits)
	for id in rows:
		var r: Dictionary = rows[id]
		var e: Dictionary = r["entry"]
		var games := int(e.get("games", 0))
		(r["button"] as Button).text = "%s   •   %s\n%s%s" % [e.get("name", id), _price_text(e), String(r["agent"]["role"]),
			("   •   lasts %d game%s" % [games, "" if games == 1 else "s"]) if games > 0 else ""]
	if selected_id != "" and rows.has(selected_id):
		var r2: Dictionary = rows[selected_id]
		var e2: Dictionary = r2["entry"]
		detail_name.text = String(e2.get("name", selected_id))
		detail_role.text = String(r2["agent"]["role"])
		detail_does.text = String(r2["agent"]["does"]) + ("\n" + String(e2.get("desc", "")) if String(e2.get("desc", "")) != "" else "")
		detail_left.text = _left_text(selected_id)
		hire_button.text = "HIRE  •  " + _price_text(e2)
		var price := int(e2.get("price_credits", 0))
		hire_button.modulate = Color.WHITE if st == null or price <= 0 or int(st.credits) >= price else Color(0.6, 0.6, 0.6)
		var coins := int(e2.get("price_coins", -1))
		if coin_button != null:
			coin_button.visible = coins > 0
			coin_button.text = "HIRE  •  ◎ %d BQ COINS" % coins
			coin_button.modulate = Color.WHITE if st == null or int(st.bq_coins) >= coins else Color(0.6, 0.6, 0.6)

func hire(id: String, currency := "credits") -> Dictionary:
	var st := _state()
	if st == null or not rows.has(id):
		return {"ok": false}
	var r: Dictionary = st.hire_agent(id, currency)
	refresh()
	return r

func _process(delta: float) -> void:
	if is_open() and is_instance_valid(preview_model):
		preview_model.rotate_y(delta * 0.7)
