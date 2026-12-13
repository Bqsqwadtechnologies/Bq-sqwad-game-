extends CanvasLayer
class_name BQCityMap
## Landly City navigation: clean minimap, full city map, live direction arrow.
##  * Real positions: every place comes from BQLandlyPlaces (the same coordinates the city is built at).
##  * ONE target only: the current mission objective. No enemy squares, no pile of mission pins.
##  * Live direction: a big arrow under the top of the screen turns with your camera and points the
##    way to go along the roads (TURN LEFT IN 40 m, GO STRAIGHT...), plus a glowing arrow on the
##    ground in front of the hero. The route is drawn on both maps.

const WORLD_HALF := BQLandlyPlaces.WORLD_HALF      # 270 m since the Dec 2026 expansion: the whole playable city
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
	if ground_arrow == null:
		ground_arrow = _make_ground_arrow()
		var scene := get_tree().current_scene
		if scene == null:
			return
		scene.add_child(ground_arrow)
	var show := total > 8.0
	_show_ground_arrow(show)
	if not show:
		return
	var dir := Vector3(nxt.x - player_pos.x, 0, nxt.z - player_pos.z).normalized()
	if dir.length() < 0.1:
		return
	ground_arrow.global_position = Vector3(player_pos.x, player_pos.y + 0.12, player_pos.z) + dir * 2.6
	ground_arrow.global_rotation = Vector3(0, atan2(dir.x, dir.z), 0)
	ground_arrow.scale = Vector3.ONE * (1.0 + 0.08 * sin(Time.get_ticks_msec() * 0.006))

func _show_ground_arrow(on: bool) -> void:
	if ground_arrow != null and ground_arrow.visible != on:
		ground_arrow.visible = on

func _make_ground_arrow() -> Node3D:
	var root := Node3D.new()
	root.name = "NavGroundArrow"
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(TARGET_COLOR, 0.85)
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
	if expanded:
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
	full_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full_map.add_child(full_view)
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
	if target.is_empty():
		full_info.text = "No target right now — explore Landly City."
		return
	var t := String(target.get("title", ""))
	full_info.text = "★ TARGET: %s%s  —  %s by road" % [String(target.get("place", "")).to_upper(),
		("  (" + t + ")") if not t.is_empty() else "", BQLandlyPlaces.distance_text(BQNavigator.route_length(route))]

# ================================================================ drawing
class MiniMapView extends Control:
	var map: BQCityMap

	func _draw() -> void:
		if map == null:
			return
		var c := size * 0.5
		var rad := minf(size.x, size.y) * 0.5
		draw_circle(c, rad, Color(0.02, 0.05, 0.09, 0.93))
		# roads
		for seg in BQEllaRoads.SEGMENTS:
			_line_clipped(map.mini_point(seg[0]), map.mini_point(seg[1]), ROAD_COLOR, 7.0, c, rad)
		# places: small quiet dots, no letters
		for p in BQLandlyPlaces.PLACES:
			var q := map.mini_point(p["pos"])
			if q.distance_to(c) < rad - 6.0:
				draw_circle(q, 2.6, Color(p["color"], 0.55))
		# route
		var r: Array = map.route
		for i in range(r.size() - 1):
			_line_clipped(map.mini_point(r[i]), map.mini_point(r[i + 1]), ROUTE_COLOR, 3.5, c, rad)
		# the ONE target (clamped to the rim when far away)
		if not map.target.is_empty():
			var t := map.mini_point(map.target["pos"])
			var off := t - c
			if off.length() > rad - 10.0:
				t = c + off.normalized() * (rad - 10.0)
			_pin(t)
		# north tick on the rim
		var n := map.mini_point(map.player_pos + Vector3(0, 0, 1000))
		var nd := (n - c).normalized() * (rad - 9.0) + c
		draw_string(ThemeDB.fallback_font, nd + Vector2(-5, 5), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.4, 0.35))
		# hero arrow in the centre, pointing the way the hero faces
		var hf := map.mini_point(map.player_pos + map.player_heading) - c
		var ang := atan2(hf.x, -hf.y)
		_arrow(c, ang, 11.0, Color(0.35, 0.95, 1.0))
		draw_arc(c, rad - 1.0, 0, TAU, 64, Color(0.35, 0.8, 1.0, 0.8), 2.0)

	func _line_clipped(a: Vector2, b: Vector2, col: Color, w: float, c: Vector2, rad: float) -> void:
		# sample the segment and only draw parts inside the circle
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

	func _pin(p: Vector2) -> void:
		draw_circle(p, 9.0, Color(0.05, 0.05, 0.05, 0.8))
		draw_circle(p, 7.0, TARGET_COLOR)
		draw_string(ThemeDB.fallback_font, p + Vector2(-4, 5), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.1, 0.07, 0.0))

	func _arrow(p: Vector2, ang: float, s: float, col: Color) -> void:
		var tip := p + Vector2(sin(ang), -cos(ang)) * s
		var l := p + Vector2(sin(ang - 2.5), -cos(ang - 2.5)) * s * 0.85
		var r := p + Vector2(sin(ang + 2.5), -cos(ang + 2.5)) * s * 0.85
		var back := p + Vector2(sin(ang + PI), -cos(ang + PI)) * s * 0.35
		draw_colored_polygon(PackedVector2Array([tip, r, back, l]), col)
		draw_polyline(PackedVector2Array([tip, r, back, l, tip]), Color(0, 0, 0, 0.7), 1.5, true)

class FullMapView extends Control:
	var map: BQCityMap

	func _scale() -> float:
		return minf(size.x, size.y) / (BQLandlyPlaces.WORLD_HALF * 2.0)

	## North (+z) up. Seen from above, -x is on the right when +z is up (Godot is right-handed),
	## so the map matches what the hero sees when facing north.
	func w2m(world: Vector3) -> Vector2:
		var s := _scale()
		var x := clampf(world.x, -BQLandlyPlaces.WORLD_HALF, BQLandlyPlaces.WORLD_HALF)
		var z := clampf(world.z, -BQLandlyPlaces.WORLD_HALF, BQLandlyPlaces.WORLD_HALF)
		return size * 0.5 + Vector2(-x * s, -z * s)

	func _draw() -> void:
		if map == null:
			return
		var font := ThemeDB.fallback_font
		var hw := BQLandlyPlaces.WORLD_HALF + 40.0
		var a := w2m(Vector3(hw, 0, hw))
		var b := w2m(Vector3(-hw, 0, -hw))
		draw_rect(Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), (b - a).abs()), Color(0.04, 0.08, 0.12))
		# sea along the west coast, the south-west harbour and the old waterfront basin
		for wr in [[Vector3(-400, 0, 400), Vector3(BQLandlyPlaces.SHORE_X, 0, -400)],
				[Vector3(BQLandlyPlaces.SHORE_X, 0, BQLandlyPlaces.HARBOUR), Vector3(BQLandlyPlaces.HARBOUR, 0, -400)],
				[Vector3(-90, 0, -128), Vector3(-150, 0, -150)]]:
			var p0 := w2m(wr[0])
			var p1 := w2m(wr[1])
			draw_rect(Rect2(Vector2(minf(p0.x, p1.x), minf(p0.y, p1.y)), (p1 - p0).abs()), Color(0.06, 0.2, 0.35))
		for seg in BQEllaRoads.SEGMENTS:
			draw_line(w2m(seg[0]), w2m(seg[1]), ROAD_COLOR, 9.0, true)
			draw_line(w2m(seg[0]), w2m(seg[1]), Color(0.5, 0.52, 0.55, 0.5), 1.0, true)
		# route
		var r: Array = map.route
		for i in range(r.size() - 1):
			draw_line(w2m(r[i]), w2m(r[i + 1]), ROUTE_COLOR, 5.0, true)
		# every real place, small and tidy
		for p in BQLandlyPlaces.PLACES:
			if p["id"] == "spawn":
				continue
			var q := w2m(p["pos"])
			draw_circle(q, 4.0, p["color"])
			draw_string_outline(font, q + Vector2(7, 4), String(p["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.85))
			draw_string(font, q + Vector2(7, 4), String(p["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.85, 0.92, 1.0))
		# the one target
		if not map.target.is_empty():
			var t := w2m(map.target["pos"])
			var pulse := 1.0 + 0.15 * sin(Time.get_ticks_msec() * 0.006)
			draw_circle(t, 16.0 * pulse, Color(TARGET_COLOR, 0.25))
			draw_circle(t, 10.0, TARGET_COLOR)
			draw_string(font, t + Vector2(-6, 6), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.1, 0.07, 0))
		# the hero
		var hp := w2m(map.player_pos)
		var h := map.player_heading
		var ang := atan2(-h.x, h.z)   # x is mirrored on the north-up map
		var tip := hp + Vector2(sin(ang), -cos(ang)) * 13.0
		var l := hp + Vector2(sin(ang - 2.5), -cos(ang - 2.5)) * 11.0
		var rr := hp + Vector2(sin(ang + 2.5), -cos(ang + 2.5)) * 11.0
		draw_colored_polygon(PackedVector2Array([tip, rr, hp, l]), Color(0.35, 0.95, 1.0))
		draw_string(font, w2m(Vector3(0, 0, BQLandlyPlaces.WORLD_HALF - 2.0)) + Vector2(-6, 14), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.4, 0.35))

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
