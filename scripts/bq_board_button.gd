extends Node
class_name BQBoardButton
## TAP-TO-BOARD (owner brief 23 Dec 2026): a small door button pops up near the TOP of the screen whenever any
## vehicle is close (cars, taxis, street traffic that has stopped, parked cars, helicopters, Ella's convoy car /
## helicopter / jet / yacht, marina boats, the sky-train). Tap it once and the hero WALKS to the door by
## himself (jogs when far), the door opens and he gets in — exactly as if he had walked there and pressed ENTER.
## Moving the stick cancels the walk. If something blocks the way, the last metres are a short glide.
## Lives under CityInteract (scripts/city_interact.gd builds it). Scans 4x a second, never every frame.

const RANGE := 24.0          # how far away a vehicle makes the button appear
const SCAN_EVERY := 0.25
const STUCK_TIME := 1.6      # no progress for this long -> glide the last bit
const MAX_WALK := 22.0       # seconds; then glide

var interact: Node           # BQCityInteract
var player: CharacterBody3D
var layer: CanvasLayer
var button: BoardPill
var cand: Dictionary = {}    # nearest boardable thing: {kind, label, node, pos, act, ref}
var walking: Dictionary = {} # the thing we are walking to
var _scan_t := 0.0
var _best_d := INF
var _stuck_t := 0.0
var _walk_t := 0.0
var _gliding := false

func setup(p_interact: Node) -> void:
	interact = p_interact
	player = interact.get("player")
	layer = CanvasLayer.new()
	layer.name = "BoardButtonLayer"
	layer.layer = 42
	add_child(layer)
	button = BoardPill.new()
	button.name = "BoardButton"
	button.visible = false
	button.tapped.connect(tap)
	layer.add_child(button)

func _process(delta: float) -> void:
	if interact == null or not is_instance_valid(player):
		return
	if not walking.is_empty():
		_tick_walk(delta)
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = SCAN_EVERY
		cand = {} if _busy() else nearest()
		_show()

func _show() -> void:
	if button == null:
		return
	var vis := not cand.is_empty() and walking.is_empty()
	if vis:
		var d := _flat(player.global_position, cand["pos"])
		button.set_info(String(cand["kind"]), String(cand["label"]), d)
	if vis and not button.visible:
		button.pop()
	button.visible = vis

## Hide at once (a ride just started) instead of waiting for the next scan.
func hide_now() -> void:
	cand = {}
	if button != null:
		button.visible = false

## The hero can't board right now (already inside, sitting, in a menu, defeated ...)
func _busy() -> bool:
	if not bool(interact.get("enabled")) or bool(player.get("defeated_state")):
		return true
	if player.get("in_vehicle") == true or interact.get("in_car") != null or interact.get("in_heli") != null:
		return true
	if bool(interact.get("entering")) or not (interact.get("seated") as Dictionary).is_empty():
		return true
	var tr = interact.get_node_or_null("TransitRide")
	if tr != null and tr.has_method("is_riding") and tr.is_riding():
		return true   # waiting at the jet bridge / on the airliner / on a freight wagon
	var pr = interact.get_node_or_null("PaddleRide")
	if pr != null and pr.has_method("is_riding") and pr.is_riding():
		return true
	var hm = interact.get("homes")
	if hm != null and hm.has_method("is_inside") and hm.is_inside(player.global_position):
		return true
	var it = interact.get("interiors")
	if it != null and it.has_method("room_at") and it.room_at(player.global_position) != "":
		return true
	for n in get_tree().get_nodes_in_group("bq_boat_rides"):
		if n.has_method("is_riding") and n.is_riding():
			return true
	return false

# ------------------------------------------------------------------ finding vehicles
## Every boardable thing in range; the nearest wins. Public for tests.
func nearest() -> Dictionary:
	var p := player.global_position
	var best := {}
	var bd := RANGE
	for c in all_candidates(p):
		var d := _flat(p, c["pos"])
		if absf((c["pos"] as Vector3).y - p.y) > 6.0 and String(c["kind"]) != "train":
			continue
		if d < bd:
			bd = d
			best = c
	return best

func all_candidates(p: Vector3) -> Array:
	var out: Array = []
	var r2 := RANGE * RANGE
	# Ella's own convoy car / helicopter / jet / yacht first (her ops script knows the exact door spots)
	var ops = interact.get("_ella_ops")
	if ops == null or not is_instance_valid(ops):
		ops = get_tree().current_scene.find_child("EllaOps", true, false) if get_tree().current_scene != null else null
	if ops != null and is_instance_valid(ops):
		_ella_candidates(ops, out)
	# rental cars + taxis
	for c in interact.get("cars"):
		var car := c as BQCityCar
		if not is_instance_valid(car) or car.mode != "parked" or car.is_wrecked:
			continue
		var dp := car.door_point()
		if dp.distance_squared_to(p) < r2:
			out.append({"kind": "taxi" if car.kind == "taxi" else "car", "label": "HIRE TAXI" if car.kind == "taxi" else "ENTER CAR", "node": car, "pos": dp, "act": "city_car"})
	# street traffic that has stopped (lights, jams) — moving cars would run away from the walk
	var life = interact.call("_city_life")
	if life != null and "vehicle_pool" in life:
		for v in life.vehicle_pool:
			var n := v.get("node") as Node3D
			if not is_instance_valid(n) or not n.visible or float(v.get("speed", 0.0)) > 1.0 or BQCityInteract.street_kind(n) == "":
				continue
			if n.global_position.distance_squared_to(p) > r2:
				continue
			out.append({"kind": "car", "label": "ENTER CAR", "node": n, "pos": _side_of(n, 1.6), "act": "street", "ref": v})
	# parked scenery cars
	for n in get_tree().get_nodes_in_group("bq_parked_props"):
		var pc := n as Node3D
		if pc == null or not pc.is_inside_tree() or not pc.visible or pc.global_position.distance_squared_to(p) > r2:
			continue
		var kind := "van" if String(pc.get_meta("car_kind", "")).contains("van") or String(pc.get_meta("car_kind", "")).contains("ambulance") else "car"
		out.append({"kind": kind, "label": "ENTER CAR", "node": pc, "pos": _side_of(pc, 1.6), "act": "prop"})
	# flyable helicopters (helipads, Tier 45/48 rentals ...)
	for h in get_tree().get_nodes_in_group("flyable_helis"):
		var heli := h as BQFlyableHeli
		if heli != null and heli.is_inside_tree() and heli.is_parked() and heli.door_point().distance_squared_to(p) < r2:
			out.append({"kind": "heli", "label": "FLY HELICOPTER", "node": heli, "pos": heli.door_point(), "act": "heli"})
	# marina boats + sky-train stations (scripts/bq_boat_ride.gd, scripts/bq_monorail_ride.gd)
	for n in get_tree().get_nodes_in_group("bq_boardables"):
		if n.has_method("board_candidates"):
			for c2 in n.board_candidates(p, RANGE):
				out.append(c2)
	return out

func _ella_candidates(ops: Node, out: Array) -> void:
	var p := player.global_position
	var car = ops.get("ella_car")
	if String(ops.get("convoy_state")) == "parked" and car != null and is_instance_valid(car):
		out.append({"kind": "car", "label": "ENTER " + String(car.get("display_name")), "node": car, "pos": car.door_point(), "act": "ella"})
	var heli = ops.get("heli")
	if String(ops.get("heli_state")) == "landed" and heli != null and is_instance_valid(heli):
		var hp: Vector3 = (heli as Node3D).global_position
		var side := (p - hp)
		side.y = 0.0
		var spot := hp + (side.normalized() * 5.5 if side.length() > 0.1 else Vector3(5.5, 0, 0))
		out.append({"kind": "heli", "label": "ENTER HELICOPTER", "node": heli, "pos": Vector3(spot.x, p.y, spot.z), "act": "ella"})
	var area := String(ops.get("trip_area"))
	var jet = ops.get("jet")
	if area == "airstrip" and jet != null and is_instance_valid(jet):
		out.append({"kind": "plane", "label": "BOARD JET", "node": jet, "pos": (jet as Node3D).global_position + Vector3(-1.6, 0, 5.6), "act": "ella"})
	var yacht = ops.get("yacht")
	var areas = ops.get("_areas")
	if area == "island" and yacht != null and is_instance_valid(yacht) and areas is Dictionary and (areas as Dictionary).has("pier_end") and p.y < 1.5:
		out.append({"kind": "ship", "label": "BOARD YACHT", "node": yacht, "pos": areas["pier_end"], "act": "ella"})

static func _side_of(n: Node3D, off: float) -> Vector3:
	return n.global_position + n.global_transform.basis.x.normalized() * off

static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ------------------------------------------------------------------ tap -> walk -> enter
func tap() -> void:
	if cand.is_empty() or _busy():
		return
	walking = cand.duplicate()
	_best_d = INF
	_stuck_t = 0.0
	_walk_t = 0.0
	_gliding = false
	var aura := player.get_node_or_null("HeroAura")
	if aura != null and bool(aura.get("arriving")) and aura.has_method("finish_arrival"):
		aura.finish_arrival()
	if _flat(player.global_position, walking["pos"]) < _reach(walking):
		_arrive()
		return
	player.set_meta("auto_walk", walking["pos"])
	button.visible = false
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null and sfx.has_method("play"):
		sfx.play("ui_click", null, -8.0)

func cancel() -> void:
	walking = {}
	if is_instance_valid(player) and player.has_meta("auto_walk"):
		player.remove_meta("auto_walk")

func _reach(c: Dictionary) -> float:
	match String(c.get("act", "")):
		"ella":
			return 1.0
		"street", "prop":
			return 0.9
	return 1.2

func _tick_walk(delta: float) -> void:
	if _gliding:
		return
	if not is_instance_valid(walking.get("node")) or _busy():
		cancel()
		return
	# the stick took over (player.gd drops the meta)
	if not player.has_meta("auto_walk"):
		walking = {}
		return
	# moving targets (a street car pulling away, a boat bobbing): follow the door
	var fresh := _refresh_pos(walking)
	walking["pos"] = fresh
	player.set_meta("auto_walk", fresh)
	var d := _flat(player.global_position, fresh)
	_walk_t += delta
	if d < _reach(walking):
		_arrive()
		return
	if d < _best_d - 0.3:
		_best_d = d
		_stuck_t = 0.0
	else:
		_stuck_t += delta
	if _stuck_t > STUCK_TIME or _walk_t > MAX_WALK:
		_glide()

func _refresh_pos(c: Dictionary) -> Vector3:
	var n = c.get("node")
	match String(c.get("act", "")):
		"city_car":
			return (n as BQCityCar).door_point()
		"street", "prop":
			return _side_of(n, 1.6)
		"heli":
			return (n as BQFlyableHeli).door_point()
	var prov = c.get("provider", n)
	if prov != null and is_instance_valid(prov) and prov.has_method("board_point"):
		return prov.board_point(c)
	return c["pos"]

## Blocked (a wall, a fence, a car in the way): a short glide to the door, then in.
func _glide() -> void:
	_gliding = true
	var to: Vector3 = walking["pos"]
	to.y = maxf(player.global_position.y, to.y)
	var t := player.create_tween()
	t.tween_property(player, "global_position", to + Vector3(0, 0.1, 0), clampf(_flat(player.global_position, to) / 6.0, 0.25, 0.9))
	await t.finished
	_gliding = false
	if not walking.is_empty():
		_arrive()

func _arrive() -> void:
	var c := walking
	cancel()
	if c.is_empty() or not is_instance_valid(c.get("node")):
		return
	player.velocity = Vector3.ZERO
	board(c)

## Gets into the thing the same way the ACTION button would. Public for tests.
func board(c: Dictionary) -> void:
	var n = c.get("node")
	match String(c.get("act", "")):
		"city_car":
			if (n as BQCityCar).kind == "taxi":
				interact.offer_taxi(n)
			else:
				interact.get_in_through_door(n)
		"street":
			var sc: BQCityCar = interact.borrow_street_car(c["ref"])
			if sc != null:
				interact.get_in_through_door(sc)
		"prop":
			var pc: BQCityCar = interact.borrow_parked_prop(n)
			if pc != null:
				interact.get_in_through_door(pc)
		"heli":
			interact.board_heli(n)
		"ella":
			var ops := get_tree().current_scene.find_child("EllaOps", true, false)
			if ops != null:
				ops._update_context_button()
				var lab := String(ops.action_button.text) if ops.get("action_button") != null else ""
				if not ops.action_button.visible:
					# just outside the ops radius: step onto the exact spot and retry once
					player.global_position = Vector3(c["pos"].x, player.global_position.y, c["pos"].z)
					ops._update_context_button()
					lab = String(ops.action_button.text)
				if ops.action_button.visible and lab != "":
					ops.do_context_action()
		_:
			var prov = c.get("provider", n)
			if prov != null and is_instance_valid(prov) and prov.has_method("board"):
				prov.board(c, player, interact)
	_scan_t = 0.0

# ================================================================== the button
## A rounded pill near the top-centre of the screen: vehicle picture on the left, what it does + distance.
class BoardPill extends Control:
	signal tapped
	var kind := "car"
	var label_text := "ENTER CAR"
	var dist := 0.0
	var _press := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_anchors_preset(Control.PRESET_CENTER_TOP)
		custom_minimum_size = Vector2(250, 64)
		size = Vector2(250, 64)
		position = Vector2(-125, 118)       # a little below the top bar, clear of the minimap / wallet
		pivot_offset = size * 0.5

	func set_info(k: String, t: String, d: float) -> void:
		if k == kind and t == label_text and absf(d - dist) < 0.5:
			return
		kind = k
		label_text = t
		dist = d
		queue_redraw()

	func pop() -> void:
		scale = Vector2(0.6, 0.6)
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _gui_input(e: InputEvent) -> void:
		var down: bool = (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and e.pressed) or (e is InputEventScreenTouch and e.pressed)
		var up: bool = (e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not e.pressed) or (e is InputEventScreenTouch and not e.pressed)
		if down:
			_press = true
			queue_redraw()
			accept_event()
		elif up and _press:
			_press = false
			queue_redraw()
			accept_event()
			tapped.emit()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.07, 0.12, 0.86) if not _press else Color(0.1, 0.25, 0.4, 0.95)
		sb.border_color = Color(0.35, 0.85, 1.0)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(32)
		sb.shadow_color = Color(0, 0, 0, 0.45)
		sb.shadow_size = 6
		draw_style_box(sb, r)
		# icon disc
		var c := Vector2(32, 32)
		draw_circle(c, 25, Color(0.35, 0.85, 1.0))
		BQBoardButton.draw_vehicle(self, kind, c, 15.0, Color(0.02, 0.06, 0.1))
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(66, 30), label_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 72, 17, Color(1, 1, 1))
		var sub := "TAP — WALK & GET IN" if dist > 1.5 else "TAP TO GET IN"
		draw_string(font, Vector2(66, 50), "%s  •  %d m" % [sub, int(round(dist))], HORIZONTAL_ALIGNMENT_LEFT, size.x - 72, 12, Color(0.65, 0.9, 1.0))

## Simple vector pictures (no emoji font needed): car, van, taxi, heli, plane, ship, train.
static func draw_vehicle(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	match kind:
		"heli":
			ci.draw_rect(Rect2(c + Vector2(-s * 0.55, -s * 0.15), Vector2(s * 0.9, s * 0.55)), col)
			ci.draw_line(c + Vector2(0.35 * s, 0.05 * s), c + Vector2(s, -0.05 * s), col, 3.0)
			ci.draw_line(c + Vector2(-s, -s * 0.42), c + Vector2(s * 0.8, -s * 0.42), col, 2.5)
			ci.draw_line(c + Vector2(-0.05 * s, -s * 0.42), c + Vector2(-0.05 * s, -s * 0.15), col, 2.5)
			ci.draw_line(c + Vector2(-s * 0.6, s * 0.55), c + Vector2(s * 0.45, s * 0.55), col, 2.5)
		"plane":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(s * 0.16, -s * 0.2), c + Vector2(s, s * 0.2),
				c + Vector2(s * 0.16, s * 0.15), c + Vector2(s * 0.12, s * 0.7), c + Vector2(s * 0.4, s * 0.95), c + Vector2(-s * 0.4, s * 0.95),
				c + Vector2(-s * 0.12, s * 0.7), c + Vector2(-s * 0.16, s * 0.15), c + Vector2(-s, s * 0.2), c + Vector2(-s * 0.16, -s * 0.2)]), col)
		"ship":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s, s * 0.15), c + Vector2(s, s * 0.15), c + Vector2(s * 0.65, s * 0.65), c + Vector2(-s * 0.7, s * 0.65)]), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.05, -s), c + Vector2(s * 0.7, s * 0.05), c + Vector2(-s * 0.05, s * 0.05)]), col)
			ci.draw_line(c + Vector2(-s * 0.1, -s), c + Vector2(-s * 0.1, s * 0.15), col, 2.0)
		"train":
			var tb := Rect2(c + Vector2(-s * 0.7, -s * 0.85), Vector2(s * 1.4, s * 1.4))
			ci.draw_rect(tb, col)
			ci.draw_rect(Rect2(c + Vector2(-s * 0.5, -s * 0.65), Vector2(s * 1.0, s * 0.5)), Color(0.35, 0.85, 1.0))
			ci.draw_circle(c + Vector2(-s * 0.35, s * 0.3), s * 0.12, Color(0.35, 0.85, 1.0))
			ci.draw_circle(c + Vector2(s * 0.35, s * 0.3), s * 0.12, Color(0.35, 0.85, 1.0))
			ci.draw_line(c + Vector2(-s * 0.5, s * 0.6), c + Vector2(-s * 0.8, s * 0.95), col, 2.5)
			ci.draw_line(c + Vector2(s * 0.5, s * 0.6), c + Vector2(s * 0.8, s * 0.95), col, 2.5)
		_:
			# car / van / taxi: side view with wheels; taxi gets a roof sign
			var tall := 0.25 if kind == "van" else 0.0
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s, s * 0.35), c + Vector2(-s, -s * (0.05 + tall)), c + Vector2(-s * 0.55, -s * (0.1 + tall)),
				c + Vector2(-s * 0.3, -s * (0.55 + tall)), c + Vector2(s * 0.4, -s * (0.55 + tall)), c + Vector2(s * 0.7, -s * 0.1), c + Vector2(s, -s * 0.02), c + Vector2(s, s * 0.35)]), col)
			ci.draw_circle(c + Vector2(-s * 0.5, s * 0.4), s * 0.24, col)
			ci.draw_circle(c + Vector2(s * 0.5, s * 0.4), s * 0.24, col)
			ci.draw_circle(c + Vector2(-s * 0.5, s * 0.4), s * 0.1, Color(0.35, 0.85, 1.0))
			ci.draw_circle(c + Vector2(s * 0.5, s * 0.4), s * 0.1, Color(0.35, 0.85, 1.0))
			if kind == "taxi":
				ci.draw_rect(Rect2(c + Vector2(-s * 0.2, -s * 0.8), Vector2(s * 0.4, s * 0.2)), col)
