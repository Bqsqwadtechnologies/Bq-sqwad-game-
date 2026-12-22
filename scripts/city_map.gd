extends CanvasLayer
class_name BQCityMap
## Landly City navigation: clean minimap, full city map, live direction arrow.
##  * Real positions: every place comes from BQLandlyPlaces (the same coordinates the city is built at).
##  * ONE target only: the current mission objective. No enemy squares, no pile of mission pins.
##  * Live direction: a big arrow under the top of the screen turns with your camera and points the
##    way to go along the roads (TURN LEFT IN 40 m, GO STRAIGHT...), plus a glowing arrow on the
##    ground in front of the hero. The route is drawn on both maps.

const WORLD_HALF := BQLandlyPlaces.WORLD_HALF      # 430 m since batch 3 (Dec 2026): the whole playable city
const MINI_SIZE := 190.0
const MINI_RANGE := 75.0                            # metres from the hero to the minimap edge
const TARGET_COLOR := Color(1.0, 0.82, 0.22)
const ROUTE_COLOR := Color(0.25, 0.85, 1.0)
const ROAD_COLOR := Color(0.30, 0.34, 0.40)

var map_panel: PanelContainer
var mini: MiniMapView
var map_button: Button
var full_map: Control
var full_view: FullMapView
var full_info: Label
var expanded := false
var nav_panel: Control
var nav_arrow: NavArrow
var nav_text: Label
var nav_dist: Label
var ground_arrow: Node3D
var city_tex: Texture2D          # top-down picture of the real city (baked once)
const BAKE_HALF := BQLandlyPlaces.WORLD_HALF + 20.0
var enemies: Array = []          # nearby enemy positions (blinking red)
## Mission markers: any Node3D in group "map_markers" with meta map_color (Color) and map_glyph (String),
## e.g. Tier 48 gold trucks, loose gold crates and your team's getaway van. [{pos, color, glyph}]
var markers: Array = []
var full_zoom := 1.0
var full_center := Vector2.ZERO  # world x,z at the centre of the full map
var selected_place: Dictionary = {}
var zoom_label: Label

## What every view draws, refreshed each frame.
var player_pos := Vector3.ZERO
var player_heading := Vector3(0, 0, 1)
var view_yaw := 0.0          # camera yaw: minimap "up" is where the camera looks
var target: Dictionary = {}
var route: Array = []

func _ready() -> void:
	layer = 40
	_build_minimap()
	_build_nav_arrow()
	set_process(true)
	get_tree().create_timer(2.5).timeout.connect(_bake_city)

func _process(_delta: float) -> void:
	var player := get_node_or_null("../Player") as Node3D
	if player == null:
		return
	player_pos = player.global_position
	var visual := player.get_node_or_null("CharacterPresentation") as Node3D
	var yaw_src: float = visual.global_rotation.y if visual != null else player.global_rotation.y
	player_heading = Vector3(sin(yaw_src), 0, cos(yaw_src))
	view_yaw = float(player.get("camera_yaw")) if "camera_yaw" in player else 0.0
	target = BQNavigator.current_target(get_tree())
	route = BQNavigator.route(player_pos, target["pos"]) if not target.is_empty() else []
	enemies.clear()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e is Node3D and e.is_inside_tree() and e.visible and not bool(e.get("is_dead") if "is_dead" in e else false):
			var ep := (e as Node3D).global_position
			if ep.distance_to(player_pos) < 90.0:
				enemies.append(ep)
	markers.clear()
	for m in get_tree().get_nodes_in_group("map_markers"):
		if m is Node3D and m.is_inside_tree() and (m as Node3D).is_visible_in_tree():
			markers.append({"pos": (m as Node3D).global_position, "color": m.get_meta("map_color", Color(1, 0.8, 0.2)), "glyph": String(m.get_meta("map_glyph", "◆"))})
	_update_nav()
	if mini != null:
		mini.queue_redraw()
	if expanded and full_view != null:
		full_view.queue_redraw()
		_update_full_info()

## Camera forward on the ground (the direction "up" on screen means).
func camera_forward() -> Vector3:
	return -Vector3(sin(view_yaw), 0.0, cos(view_yaw))

# ---------------------------------------------------------------- minimap
func _build_minimap() -> void:
	map_panel = PanelContainer.new()
	map_panel.name = "MiniMap"
	map_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	map_panel.position = Vector2(-MINI_SIZE - 24, 16)
	map_panel.size = Vector2(MINI_SIZE + 8, MINI_SIZE + 30)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.09, 0.0)
	map_panel.add_theme_stylebox_override("panel", sb)
	add_child(map_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	map_panel.add_child(col)
	mini = MiniMapView.new()
	mini.name = "MiniView"
	mini.map = self
	mini.custom_minimum_size = Vector2(MINI_SIZE, MINI_SIZE)
	mini.mouse_filter = Control.MOUSE_FILTER_STOP
	mini.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			_toggle_full_map())
	col.add_child(mini)
	map_button = Button.new()
	map_button.name = "MapButton"
	map_button.text = "CITY MAP"
	map_button.custom_minimum_size = Vector2(MINI_SIZE, 26)
	map_button.add_theme_font_size_override("font_size", 13)
	map_button.focus_mode = Control.FOCUS_NONE
	map_button.pressed.connect(_toggle_full_map)
	col.add_child(map_button)

## World -> minimap pixel. Hero in the centre, camera direction up.
func mini_point(world: Vector3) -> Vector2:
	var rel := Vector2(world.x - player_pos.x, world.z - player_pos.z)
	var f := Vector2(camera_forward().x, camera_forward().z)
	var r := Vector2(-f.y, f.x)
	var px := rel.dot(r) / MINI_RANGE * (MINI_SIZE * 0.5)
	var py := -rel.dot(f) / MINI_RANGE * (MINI_SIZE * 0.5)
	return Vector2(MINI_SIZE * 0.5, MINI_SIZE * 0.5) + Vector2(px, py)

# ---------------------------------------------------------------- direction arrow (screen + ground)
func _build_nav_arrow() -> void:
	nav_panel = PanelContainer.new()
	nav_panel.name = "NavGuide"
	nav_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	nav_panel.position = Vector2(-120, 10)
	nav_panel.size = Vector2(240, 0)
	nav_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.06, 0.11, 0.78)
	sb.border_color = Color(TARGET_COLOR, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 6
	nav_panel.add_theme_stylebox_override("panel", sb)
	add_child(nav_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nav_panel.add_child(row)
	nav_arrow = NavArrow.new()
	nav_arrow.name = "Arrow"
	nav_arrow.custom_minimum_size = Vector2(58, 58)
	nav_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(nav_arrow)
	var txt := VBoxContainer.new()
	txt.add_theme_constant_override("separation", 0)
	txt.alignment = BoxContainer.ALIGNMENT_CENTER
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(txt)
	nav_text = Label.new()
	nav_text.name = "Instruction"
	nav_text.add_theme_font_size_override("font_size", 17)
	nav_text.add_theme_color_override("font_color", Color(1, 1, 1))
	txt.add_child(nav_text)
	nav_dist = Label.new()
	nav_dist.name = "Distance"
	nav_dist.add_theme_font_size_override("font_size", 13)
	nav_dist.add_theme_color_override("font_color", TARGET_COLOR)
	txt.add_child(nav_dist)
	nav_panel.visible = false

func _update_nav() -> void:
	if target.is_empty() or route.size() < 2:
		nav_panel.visible = false
		_show_ground_arrow(false)
		return
	nav_panel.visible = true
	var nxt := BQNavigator.next_point(route)
	nav_arrow.angle = BQNavigator.relative_angle(camera_forward(), nxt - player_pos)
	var total := BQNavigator.route_length(route)
	nav_arrow.arrived = total < BQNavigator.REACHED
	nav_arrow.queue_redraw()
	nav_text.text = BQNavigator.instruction(route, camera_forward())
	nav_dist.text = "%s  •  %s" % [BQLandlyPlaces.distance_text(total), String(target.get("place", "Target")).to_upper()]
	_update_ground_arrow(nxt, total)

func _update_ground_arrow(nxt: Vector3, total: float) -> void:
	if ground_arrow == null or not is_instance_valid(ground_arrow) or not ground_arrow.is_inside_tree():
		# (re)made when the city scene changed and freed the old one; never kept outside the tree
		var scene := get_tree().current_scene
		if scene == null:
			return
		if ground_arrow != null and is_instance_valid(ground_arrow):
			ground_arrow.queue_free()
		ground_arrow = _make_ground_arrow()
		scene.add_child(ground_arrow)
	var show := total > 8.0
	_show_ground_arrow(show)
	if not show:
		return
	var dir := Vector3(nxt.x - player_pos.x, 0, nxt.z - player_pos.z).normalized()
	if dir.length() < 0.1:
		return
	ground_arrow.global_position = Vector3(player_pos.x, player_pos.y + 0.07, player_pos.z) + dir * 3.2
	ground_arrow.global_rotation = Vector3(0, atan2(dir.x, dir.z), 0)
	ground_arrow.scale = Vector3.ONE * (0.6 + 0.04 * sin(Time.get_ticks_msec() * 0.006))   # slim, not shouting

func _show_ground_arrow(on: bool) -> void:
	if ground_arrow != null and is_instance_valid(ground_arrow) and ground_arrow.visible != on:
		ground_arrow.visible = on

func _make_ground_arrow() -> Node3D:
	var root := Node3D.new()
	root.name = "NavGroundArrow"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(TARGET_COLOR, 0.6)
	mat.no_depth_test = false
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# chevron "^" pointing to +z, three in a row so it reads as moving
	for i in 3:
		for side in [-1.0, 1.0]:
			var m := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.16, 0.03, 0.75)
			m.mesh = b
			m.material_override = mat
			m.position = Vector3(side * 0.24, 0, float(i) * 0.55)
			m.rotation.y = side * deg_to_rad(-40.0)
			root.add_child(m)
	return root

# ---------------------------------------------------------------- full map
func _toggle_full_map() -> void:
	if full_map == null:
		_create_full_map()
	expanded = not expanded
	full_map.visible = expanded
	layer = 120 if expanded else 40   # above buttons and coin counters while open
	if mini != null:
		map_panel.visible = not expanded
	if expanded:
		full_zoom = 1.0
		full_center = Vector2.ZERO
		selected_place = {}
		full_view.queue_redraw()
		_update_full_info()

func _create_full_map() -> void:
	full_map = ColorRect.new()
	full_map.name = "FullMap"
	(full_map as ColorRect).color = Color(0.01, 0.025, 0.045, 0.97)
	full_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	full_map.add_to_group("bq_modal")
	add_child(full_map)
	var title := Label.new()
	title.text = "LANDLY CITY"
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.position = Vector2(0, 14)
	title.size = Vector2(0, 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	full_map.add_child(title)
	full_view = FullMapView.new()
	full_view.name = "FullView"
	full_view.map = self
	full_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	full_view.offset_top = 56
	full_view.offset_bottom = -70
	full_view.offset_left = 20
	full_view.offset_right = -20
	full_view.mouse_filter = Control.MOUSE_FILTER_STOP
	full_view.clip_contents = true
	full_map.add_child(full_view)
	full_view.gui_input.connect(_full_input)
	var zb := VBoxContainer.new()
	zb.name = "Zoom"
	zb.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	zb.position = Vector2(-90, -150)
	zb.add_theme_constant_override("separation", 8)
	full_map.add_child(zb)
	for spec in [["+", 1.5], ["−", 1.0 / 1.5], ["ME", 0.0]]:
		var b := Button.new()
		b.name = "Zoom" + ("In" if spec[0] == "+" else ("Out" if spec[1] < 1.0 and spec[1] > 0.0 else "Me"))
		b.text = spec[0]
		b.custom_minimum_size = Vector2(64, 56)
		b.add_theme_font_size_override("font_size", 24 if spec[0] != "ME" else 16)
		b.focus_mode = Control.FOCUS_NONE
		var f: float = spec[1]
		b.pressed.connect(func(): _zoom_by(f))
		zb.add_child(b)
	zoom_label = Label.new()
	zoom_label.add_theme_font_size_override("font_size", 12)
	zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zb.add_child(zoom_label)
	full_info = Label.new()
	full_info.name = "TargetInfo"
	full_info.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	full_info.position = Vector2(24, -56)
	full_info.add_theme_font_size_override("font_size", 16)
	full_info.add_theme_color_override("font_color", TARGET_COLOR)
	full_map.add_child(full_info)
	var close := Button.new()
	close.name = "Close"
	close.text = "CLOSE MAP"
	close.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	close.position = Vector2(-160, -58)
	close.size = Vector2(140, 44)
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_toggle_full_map)
	full_map.add_child(close)
	full_map.visible = false

func _update_full_info() -> void:
	if full_info == null:
		return
	if zoom_label != null:
		zoom_label.text = "x%.1f" % full_zoom
	if not selected_place.is_empty():
		full_info.text = "%s  —  %s  (%s away)" % [String(selected_place["name"]).to_upper(), String(selected_place.get("info", "")),
			BQLandlyPlaces.distance_text(Vector2(player_pos.x, player_pos.z).distance_to(Vector2(selected_place["pos"].x, selected_place["pos"].z)))]
		return
	if target.is_empty():
		full_info.text = "No target right now — explore Landly City."
		return
	var t := String(target.get("title", ""))
	full_info.text = "★ TARGET: %s%s  —  %s by road" % [String(target.get("place", "")).to_upper(),
		("  (" + t + ")") if not t.is_empty() else "", BQLandlyPlaces.distance_text(BQNavigator.route_length(route))]


# ---------------------------------------------------------------- full map zoom / drag / tap
## Zoom the full map: factor > 0 multiplies, 0 = centre on the hero at street zoom.
func _zoom_by(f: float) -> void:
	if f <= 0.0:
		full_zoom = 3.0
		full_center = Vector2(player_pos.x, player_pos.z)
	else:
		full_zoom = clampf(full_zoom * f, 1.0, 8.0)
		if full_zoom <= 1.0:
			full_center = Vector2.ZERO
	if full_view != null:
		full_view.queue_redraw()
	_update_full_info()

var _drag_moved := 0.0
func _full_input(e: InputEvent) -> void:
	if full_view == null:
		return
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom_by(1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8)
		return
	if e is InputEventMagnifyGesture:
		_zoom_by(e.factor)
		return
	if (e is InputEventScreenDrag) or (e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT)):
		var rel: Vector2 = e.relative
		_drag_moved += rel.length()
		var s := full_view.scale_px()
		full_center += Vector2(rel.x / s, rel.y / s)   # screen right = world -x, screen down = world -z
		var lim := BQLandlyPlaces.WORLD_HALF
		full_center = full_center.clamp(Vector2(-lim, -lim), Vector2(lim, lim))
		full_view.queue_redraw()
		return
	var pressed: bool = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch)
	if pressed and e.pressed:
		_drag_moved = 0.0
	elif pressed and not e.pressed and _drag_moved < 10.0:
		select_place_at(e.position)

## Tap on the full map: pick the nearest place icon (within 26 px).
func select_place_at(p: Vector2) -> void:
	var best := {}
	var bd := 26.0
	for pl in BQLandlyPlaces.PLACES:
		if pl["id"] == "spawn":
			continue
		var d := full_view.w2m(pl["pos"]).distance_to(p)
		if d < bd:
			bd = d
			best = pl
	selected_place = best
	_update_full_info()

# ---------------------------------------------------------------- top-down city picture
## Renders the real city once from straight above (orthographic), so both maps show real
## buildings, parks, water and roads exactly where they are.
func _bake_city() -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.transparent_bg = false
	add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = BAKE_HALF * 2.0
	cam.near = 1.0
	cam.far = 600.0
	cam.cull_mask = 1   # world layer only
	# looking straight down, north (+z) up, -x on the right (same as the full map)
	cam.transform = Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0, 300, 0))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.09, 0.13)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.88, 0.95)
	env.ambient_light_energy = 0.9
	env.fog_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	cam.environment = env
	vp.add_child(cam)
	cam.current = true
	# no long shadows on the map picture
	var lights: Array = []
	for l in get_tree().get_nodes_in_group("_bq_sun"):
		lights.append(l)
	if lights.is_empty():
		var scene := get_tree().current_scene
		if scene != null:
			for l in scene.find_children("*", "DirectionalLight3D", true, false):
				lights.append(l)
	var had: Array = []
	for l in lights:
		had.append((l as DirectionalLight3D).shadow_enabled)
		(l as DirectionalLight3D).shadow_enabled = false
	var player := get_node_or_null("../Player") as Node3D
	var pvis := player.visible if player != null else true
	if player != null:
		player.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for i in lights.size():
		if is_instance_valid(lights[i]):
			(lights[i] as DirectionalLight3D).shadow_enabled = had[i]
	if player != null and is_instance_valid(player):
		player.visible = pvis
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return
	img.adjust_bcs(0.62, 1.45, 1.2)
	city_tex = ImageTexture.create_from_image(img)
	if mini != null:
		mini.queue_redraw()

## World x,z -> UV on the baked city picture.
static func world_uv(x: float, z: float) -> Vector2:
	return Vector2((BAKE_HALF - x) / (BAKE_HALF * 2.0), (BAKE_HALF - z) / (BAKE_HALF * 2.0))

# ---------------------------------------------------------------- building icons
## Icon kind for a place: house, school, hospital, police, fire, shop, food, park, plane, heli,
## train, port, stadium, hotel, club, hall, tower, hq, danger, door.
static func icon_kind(p: Dictionary) -> String:
	var id := String(p.get("id", ""))
	var by_id := {"police": "police", "hospital": "hospital", "fire_station": "fire", "college": "school",
		"library": "school", "atrium": "door", "airport": "plane", "intl_airport": "plane", "airfield": "plane",
		"heliport": "heli", "harbour": "port", "cargo_port": "port", "beachfront": "port", "station_west": "train",
		"station_east": "train", "transit_square": "train", "rail_yard": "train", "boulevard": "train",
		"stadium": "stadium", "casino": "hotel", "nightlife": "club", "club": "club", "city_hall": "hall",
		"heritage_hall": "hall", "landly_tower": "tower", "financial": "tower", "district_one": "tower",
		"hq": "hq", "landly_auto": "car", "training": "hq", "defence": "police", "arena": "danger", "gate": "hall",
		"grand_arch": "hall", "hill_sign": "hall"}
	if by_id.has(id):
		return by_id[id]
	match String(p.get("kind", "")):
		"home": return "house"
		"shop": return "shop"
		"food": return "food"
		"park": return "park"
		"transit": return "train"
		"fun": return "club"
		"danger": return "danger"
		"door": return "door"
	return "hall"

## Draws a round badge with a small building glyph. `s` = badge radius in px.
static func draw_icon(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	ci.draw_circle(c, s + 1.5, Color(0, 0, 0, 0.75))
	ci.draw_circle(c, s, col.darkened(0.15))
	var w := Color(1, 1, 1)
	var k := s / 10.0
	var P := func(pts: Array) -> PackedVector2Array:
		var o := PackedVector2Array()
		for v in pts:
			o.append(c + (v as Vector2) * k)
		return o
	match kind:
		"house":
			ci.draw_colored_polygon(P.call([Vector2(0, -6), Vector2(6, -1), Vector2(-6, -1)]), w)
			ci.draw_rect(Rect2(c + Vector2(-4.5, -1) * k, Vector2(9, 6.5) * k), w)
			ci.draw_rect(Rect2(c + Vector2(-1.2, 1.8) * k, Vector2(2.4, 3.7) * k), col.darkened(0.3))
		"school":
			ci.draw_rect(Rect2(c + Vector2(-6, -1) * k, Vector2(12, 6.5) * k), w)
			ci.draw_colored_polygon(P.call([Vector2(0, -5), Vector2(7, -1), Vector2(-7, -1)]), w)
			ci.draw_line(c + Vector2(0, -5) * k, c + Vector2(0, -8.5) * k, w, 1.2)
			ci.draw_rect(Rect2(c + Vector2(0, -8.5) * k, Vector2(3, 1.8) * k), Color(1, 0.3, 0.3))
			for xx in [-4.0, -1.0, 2.0]:
				ci.draw_rect(Rect2(c + Vector2(xx, 1) * k, Vector2(1.6, 2.4) * k), col.darkened(0.3))
		"hospital":
			ci.draw_rect(Rect2(c + Vector2(-1.8, -6) * k, Vector2(3.6, 12) * k), w)
			ci.draw_rect(Rect2(c + Vector2(-6, -1.8) * k, Vector2(12, 3.6) * k), w)
		"police":
			ci.draw_colored_polygon(P.call([Vector2(0, -6.5), Vector2(5.5, -4), Vector2(4.5, 2.5), Vector2(0, 6.5), Vector2(-4.5, 2.5), Vector2(-5.5, -4)]), w)
			ci.draw_circle(c + Vector2(0, -0.5) * k, 2.0 * k, col.darkened(0.3))
		"fire":
			ci.draw_colored_polygon(P.call([Vector2(0, -7), Vector2(4.5, 0), Vector2(3.5, 4.5), Vector2(0, 6), Vector2(-3.5, 4.5), Vector2(-4.5, 0), Vector2(-1.5, -2)]), w)
		"shop":
			ci.draw_rect(Rect2(c + Vector2(-5, -2.5) * k, Vector2(10, 8) * k), w)
			ci.draw_arc(c + Vector2(0, -2.5) * k, 3.0 * k, PI, TAU, 10, w, 1.6)
		"food":
			ci.draw_rect(Rect2(c + Vector2(-4.5, -3) * k, Vector2(7, 7.5) * k), w)
			ci.draw_arc(c + Vector2(3.5, 0.5) * k, 2.2 * k, -PI * 0.5, PI * 0.5, 8, w, 1.4)
			ci.draw_line(c + Vector2(-6, 5.5) * k, c + Vector2(5, 5.5) * k, w, 1.3)
		"park":
			ci.draw_circle(c + Vector2(0, -2) * k, 4.8 * k, w)
			ci.draw_rect(Rect2(c + Vector2(-1, 2) * k, Vector2(2, 4.5) * k), w)
		"plane":
			ci.draw_colored_polygon(P.call([Vector2(0, -7), Vector2(1.2, -2), Vector2(7, 1.5), Vector2(7, 3), Vector2(1.2, 1.5), Vector2(1, 5), Vector2(3, 6.5), Vector2(-3, 6.5), Vector2(-1, 5), Vector2(-1.2, 1.5), Vector2(-7, 3), Vector2(-7, 1.5), Vector2(-1.2, -2)]), w)
		"heli":
			ci.draw_string(ThemeDB.fallback_font, c + Vector2(-4.2, 4.8) * k, "H", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), w)
		"train":
			ci.draw_rect(Rect2(c + Vector2(-4.5, -6) * k, Vector2(9, 10) * k), w)
			ci.draw_rect(Rect2(c + Vector2(-3, -4.5) * k, Vector2(6, 3) * k), col.darkened(0.3))
			ci.draw_line(c + Vector2(-3, 4) * k, c + Vector2(-5, 7) * k, w, 1.4)
			ci.draw_line(c + Vector2(3, 4) * k, c + Vector2(5, 7) * k, w, 1.4)
		"port":
			ci.draw_line(c + Vector2(0, -6) * k, c + Vector2(0, 5.5) * k, w, 1.8)
			ci.draw_line(c + Vector2(-3, -3.5) * k, c + Vector2(3, -3.5) * k, w, 1.6)
			ci.draw_arc(c + Vector2(0, 0.5) * k, 5.0 * k, 0.15, PI - 0.15, 10, w, 1.8)
		"stadium":
			ci.draw_arc(c, 6.0 * k, 0, TAU, 20, w, 1.8)
			ci.draw_rect(Rect2(c + Vector2(-3, -2) * k, Vector2(6, 4) * k), w)
		"hotel":
			ci.draw_rect(Rect2(c + Vector2(-3.5, -7) * k, Vector2(7, 13) * k), w)
			for yy in [-5.0, -2.0, 1.0]:
				ci.draw_rect(Rect2(c + Vector2(-2, yy) * k, Vector2(4, 1.4) * k), col.darkened(0.3))
		"club":
			ci.draw_line(c + Vector2(2, -6) * k, c + Vector2(2, 3) * k, w, 1.6)
			ci.draw_line(c + Vector2(2, -6) * k, c + Vector2(5.5, -4.5) * k, w, 1.6)
			ci.draw_circle(c + Vector2(-0.5, 3.5) * k, 2.8 * k, w)
		"hall":
			ci.draw_colored_polygon(P.call([Vector2(0, -6.5), Vector2(7, -3), Vector2(-7, -3)]), w)
			for xx in [-5.0, -2.0, 1.0, 4.0]:
				ci.draw_rect(Rect2(c + Vector2(xx, -2.5) * k, Vector2(1.4, 6.5) * k), w)
			ci.draw_rect(Rect2(c + Vector2(-6.5, 4.2) * k, Vector2(13, 1.6) * k), w)
		"tower":
			ci.draw_rect(Rect2(c + Vector2(-5.5, -2) * k, Vector2(4, 8) * k), w)
			ci.draw_rect(Rect2(c + Vector2(-1, -7) * k, Vector2(4, 13) * k), w)
			ci.draw_rect(Rect2(c + Vector2(3.5, -4) * k, Vector2(2.5, 10) * k), w)
		"hq":
			ci.draw_string(ThemeDB.fallback_font, c + Vector2(-6.8, 4.5) * k, "BQ", HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * k), w)
		"car":
			ci.draw_rect(Rect2(c + Vector2(-6, -1) * k, Vector2(12, 4.5) * k), w)
			ci.draw_colored_polygon(P.call([Vector2(-3.5, -1), Vector2(-2, -4.5), Vector2(2.5, -4.5), Vector2(4, -1)]), w)
			ci.draw_circle(c + Vector2(-3.5, 4) * k, 1.8 * k, Color(0.1, 0.1, 0.1))
			ci.draw_circle(c + Vector2(3.5, 4) * k, 1.8 * k, Color(0.1, 0.1, 0.1))
		"danger":
			ci.draw_colored_polygon(P.call([Vector2(0, -6.5), Vector2(6.5, 5), Vector2(-6.5, 5)]), w)
			ci.draw_rect(Rect2(c + Vector2(-0.8, -2.5) * k, Vector2(1.6, 4.5) * k), col.darkened(0.3))
		"door":
			ci.draw_rect(Rect2(c + Vector2(-3.5, -6) * k, Vector2(7, 12) * k), w)
			ci.draw_circle(c + Vector2(1.8, 0.5) * k, 1.0 * k, col.darkened(0.3))

## Blinking marker: a dot plus an expanding ring every second.
static func draw_blink(ci: CanvasItem, c: Vector2, r: float, col: Color, phase := 0.0) -> void:
	var t := fmod(Time.get_ticks_msec() / 1000.0 + phase, 1.0)
	ci.draw_arc(c, r + t * r * 1.8, 0, TAU, 28, Color(col, 0.85 * (1.0 - t)), 2.5)
	var on := 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.008 + phase * TAU))
	ci.draw_circle(c, r, Color(col, on))

# ================================================================ drawing
class MiniMapView extends Control:
	var map: BQCityMap

	## Minimap pixel -> world point (inverse of map.mini_point).
	func _to_world(q: Vector2) -> Vector2:
		var c := Vector2(BQCityMap.MINI_SIZE * 0.5, BQCityMap.MINI_SIZE * 0.5)
		var d := q - c
		var k := BQCityMap.MINI_RANGE / (BQCityMap.MINI_SIZE * 0.5)
		var fw := map.camera_forward()
		var f := Vector2(fw.x, fw.z)
		var r := Vector2(-f.y, f.x)
		return Vector2(map.player_pos.x, map.player_pos.z) + r * (d.x * k) - f * (d.y * k)

	func _draw() -> void:
		if map == null:
			return
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.5
		draw_circle(c, rad, Color(0.02, 0.05, 0.09, 0.95))
		if map.city_tex != null:
			# the real city picture, turned with the camera and cut to the circle
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			for i in 48:
				var a := TAU * float(i) / 48.0
				var q := c + Vector2(cos(a), sin(a)) * (rad - 2.0)
				pts.append(q)
				var w := _to_world(q)
				uvs.append(BQCityMap.world_uv(w.x, w.y))
			draw_colored_polygon(pts, Color(0.85, 0.9, 1.0), uvs, map.city_tex)
		else:
			for seg in BQEllaRoads.SEGMENTS:
				_line_clipped(map.mini_point(seg[0]), map.mini_point(seg[1]), ROAD_COLOR, 7.0, c, rad)
		# building icons nearby (small, no names)
		for p in BQLandlyPlaces.PLACES:
			if p["id"] == "spawn":
				continue
			var q := map.mini_point(p["pos"])
			if q.distance_to(c) < rad - 10.0:
				BQCityMap.draw_icon(self, BQCityMap.icon_kind(p), q, 7.0, p["color"])
		# route: only from the hero forward to the target
		var r: Array = map.route
		for i in range(r.size() - 1):
			_line_clipped(map.mini_point(r[i]), map.mini_point(r[i + 1]), Color(0, 0, 0, 0.6), 6.5, c, rad)
			_line_clipped(map.mini_point(r[i]), map.mini_point(r[i + 1]), ROUTE_COLOR, 4.0, c, rad)
		# enemies close by: blinking red
		var n_e := 0
		for e in map.enemies:
			var q := map.mini_point(e)
			if q.distance_to(c) < rad - 6.0:
				BQCityMap.draw_blink(self, q, 4.0, Color(1, 0.18, 0.15), float(n_e) * 0.17)
				n_e += 1
		# mission markers (clamped to the rim when far away)
		for mk in map.markers:
			var mq := map.mini_point(mk["pos"])
			var mo := mq - c
			if mo.length() > rad - 10.0:
				mq = c + mo.normalized() * (rad - 10.0)
			draw_circle(mq, 6.0, Color(0, 0, 0, 0.7))
			draw_circle(mq, 4.5, mk["color"])
			draw_string(ThemeDB.fallback_font, mq + Vector2(-4, 4), String(mk["glyph"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.05, 0.05, 0.05))
		# the ONE target (clamped to the rim when far away), blinking
		if not map.target.is_empty():
			var t := map.mini_point(map.target["pos"])
			var off := t - c
			if off.length() > rad - 10.0:
				t = c + off.normalized() * (rad - 10.0)
			BQCityMap.draw_blink(self, t, 7.0, TARGET_COLOR)
			draw_string(ThemeDB.fallback_font, t + Vector2(-4, 5), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.1, 0.07, 0.0))
		# north tick on the rim
		var n := map.mini_point(map.player_pos + Vector3(0, 0, 1000))
		var nd := (n - c).normalized() * (rad - 9.0) + c
		draw_string_outline(ThemeDB.fallback_font, nd + Vector2(-5, 5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0))
		draw_string(ThemeDB.fallback_font, nd + Vector2(-5, 5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.4, 0.35))
		# hero: blinking ring + arrow the way the hero faces
		var hf := map.mini_point(map.player_pos + map.player_heading) - c
		var ang := atan2(hf.x, -hf.y)
		BQCityMap.draw_blink(self, c, 7.0, Color(0.35, 0.95, 1.0, 0.35))
		_arrow(c, ang, 11.0, Color(0.35, 0.95, 1.0))
		draw_arc(c, rad - 1.0, 0, TAU, 64, Color(0.35, 0.8, 1.0, 0.8), 2.0)

	func _line_clipped(a: Vector2, b: Vector2, col: Color, w: float, c: Vector2, rad: float) -> void:
		var steps := int(clampf(a.distance_to(b) / 6.0, 1.0, 120.0))
		var prev := a
		var prev_in := a.distance_to(c) < rad - 2.0
		for i in range(1, steps + 1):
			var p := a.lerp(b, float(i) / float(steps))
			var inside := p.distance_to(c) < rad - 2.0
			if inside and prev_in:
				draw_line(prev, p, col, w, true)
			prev = p
			prev_in = inside

	func _arrow(p: Vector2, ang: float, s: float, col: Color) -> void:
		var tip := p + Vector2(sin(ang), -cos(ang)) * s
		var l := p + Vector2(sin(ang - 2.5), -cos(ang - 2.5)) * s * 0.85
		var r := p + Vector2(sin(ang + 2.5), -cos(ang + 2.5)) * s * 0.85
		var back := p + Vector2(sin(ang + PI), -cos(ang + PI)) * s * 0.35
		draw_colored_polygon(PackedVector2Array([tip, r, back, l]), col)
		draw_polyline(PackedVector2Array([tip, r, back, l, tip]), Color(0, 0, 0, 0.7), 1.5, true)

class FullMapView extends Control:
	var map: BQCityMap

	## Pixels per metre at the current zoom.
	func scale_px() -> float:
		return minf(size.x, size.y) / (BQLandlyPlaces.WORLD_HALF * 2.0) * map.full_zoom

	## North (+z) up, -x on the right (seen from above, matches what the hero sees facing north).
	func w2m(world: Vector3) -> Vector2:
		var s := scale_px()
		return size * 0.5 + Vector2(-(world.x - map.full_center.x) * s, -(world.z - map.full_center.y) * s)

	func _draw() -> void:
		if map == null:
			return
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.06, 0.1))
		var h := BQCityMap.BAKE_HALF
		var a := w2m(Vector3(h, 0, h))
		var b := w2m(Vector3(-h, 0, -h))
		if map.city_tex != null:
			draw_texture_rect(map.city_tex, Rect2(a, b - a), false, Color(0.85, 0.9, 1.0))
		else:
			for wr in [[Vector3(-400, 0, 400), Vector3(BQLandlyPlaces.SHORE_X, 0, -400)],
					[Vector3(BQLandlyPlaces.SHORE_X, 0, BQLandlyPlaces.HARBOUR), Vector3(BQLandlyPlaces.HARBOUR, 0, -400)]]:
				var p0 := w2m(wr[0])
				var p1 := w2m(wr[1])
				draw_rect(Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), (p1 - p0).abs()), Color(0.06, 0.2, 0.35))
			for seg in BQEllaRoads.SEGMENTS:
				draw_line(w2m(seg[0]), w2m(seg[1]), ROAD_COLOR, 9.0, true)
		# route (hero -> target only)
		var r: Array = map.route
		for i in range(r.size() - 1):
			draw_line(w2m(r[i]), w2m(r[i + 1]), Color(0, 0, 0, 0.6), 8.0, true)
			draw_line(w2m(r[i]), w2m(r[i + 1]), ROUTE_COLOR, 5.0, true)
		# building icons; names only where they fit (never on top of each other)
		var icon_r := clampf(7.0 + map.full_zoom * 1.5, 8.0, 14.0)
		var taken: Array = []
		var pend: Array = []
		for p in BQLandlyPlaces.PLACES:
			if p["id"] == "spawn" or p["id"] == "hill_sign":
				continue
			var q := w2m(p["pos"])
			if not Rect2(Vector2(-20, -20), size + Vector2(40, 40)).has_point(q):
				continue
			var sel: bool = not map.selected_place.is_empty() and map.selected_place["id"] == p["id"]
			BQCityMap.draw_icon(self, BQCityMap.icon_kind(p), q, icon_r * (1.3 if sel else 1.0), p["color"])
			taken.append(Rect2(q - Vector2(icon_r, icon_r), Vector2(icon_r, icon_r) * 2.0))
			pend.append([q, String(p["name"]), sel])
		var fs := 12 if map.full_zoom < 2.0 else 14
		# selected first so its name always shows
		pend.sort_custom(func(x, y): return x[2] and not y[2])
		for it in pend:
			var q: Vector2 = it[0]
			var txt: String = it[1]
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var placed := false
			for off in [Vector2(icon_r + 3, 4), Vector2(-icon_r - 3 - tw, 4), Vector2(-tw * 0.5, icon_r + fs + 1), Vector2(-tw * 0.5, -icon_r - 4)]:
				var rect := Rect2(q + off - Vector2(0, fs - 2), Vector2(tw, fs + 2))
				var clash := false
				for t in taken:
					if (t as Rect2).intersects(rect) and not (t as Rect2).has_point(q):
						clash = true
						break
				if not clash:
					draw_string_outline(font, q + off, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.9))
					draw_string(font, q + off, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.9, 0.5) if it[2] else Color(0.9, 0.95, 1.0))
					taken.append(rect)
					placed = true
					break
			if not placed and it[2]:
				draw_string(font, q + Vector2(icon_r + 3, 4), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.9, 0.5))
		# enemies nearby
		var i_e := 0
		for e in map.enemies:
			BQCityMap.draw_blink(self, w2m(e), 4.5, Color(1, 0.18, 0.15), float(i_e) * 0.17)
			i_e += 1
		# mission markers
		for mk in map.markers:
			var mq := w2m(mk["pos"])
			draw_circle(mq, 8.0, Color(0, 0, 0, 0.7))
			draw_circle(mq, 6.5, mk["color"])
			draw_string(font, mq + Vector2(-5, 5), String(mk["glyph"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.05, 0.05, 0.05))
		# the one target, blinking
		if not map.target.is_empty():
			var t := w2m(map.target["pos"])
			BQCityMap.draw_blink(self, t, 10.0, TARGET_COLOR)
			draw_string(font, t + Vector2(-6, 6), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.1, 0.07, 0))
		# the hero, blinking
		var hp := w2m(map.player_pos)
		var hd := map.player_heading
		var ang := atan2(-hd.x, hd.z)   # x is mirrored on the north-up map
		BQCityMap.draw_blink(self, hp, 9.0, Color(0.35, 0.95, 1.0, 0.4))
		var tip := hp + Vector2(sin(ang), -cos(ang)) * 13.0
		var l := hp + Vector2(sin(ang - 2.5), -cos(ang - 2.5)) * 11.0
		var rr := hp + Vector2(sin(ang + 2.5), -cos(ang + 2.5)) * 11.0
		draw_colored_polygon(PackedVector2Array([tip, rr, hp, l]), Color(0.35, 0.95, 1.0))
		draw_polyline(PackedVector2Array([tip, rr, hp, l, tip]), Color(0, 0, 0, 0.8), 1.5, true)
		# compass
		draw_circle(Vector2(30, 30), 18, Color(0, 0, 0, 0.6))
		draw_string(font, Vector2(24, 36), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.4, 0.35))
		draw_line(Vector2(30, 14), Vector2(30, 19), Color(1, 0.4, 0.35), 2.0)

class NavArrow extends Control:
	var angle := 0.0
	var arrived := false

	func _draw() -> void:
		var c := size * 0.5
		var s := minf(size.x, size.y) * 0.46
		draw_circle(c, s, Color(0.04, 0.1, 0.16, 0.9))
		draw_arc(c, s, 0, TAU, 40, Color(TARGET_COLOR, 0.8), 2.0)
		if arrived:
			draw_circle(c, s * 0.45, TARGET_COLOR)
			return
		var pts := PackedVector2Array()
		for v in [Vector2(0, -0.85), Vector2(0.55, -0.05), Vector2(0.2, -0.05), Vector2(0.2, 0.7), Vector2(-0.2, 0.7), Vector2(-0.2, -0.05), Vector2(-0.55, -0.05)]:
			pts.append(c + (v * s).rotated(angle))
		draw_colored_polygon(pts, TARGET_COLOR)
		pts.append(pts[0])
		draw_polyline(pts, Color(0.1, 0.06, 0.0), 2.0, true)
