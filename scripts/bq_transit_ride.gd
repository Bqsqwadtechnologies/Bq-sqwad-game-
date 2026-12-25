extends Node
class_name BQTransitRide
## FLY THE AIRLINER + HOP A FREIGHT TRAIN (owner: "everything in the city working and active").
## Both used to be moving scenery (scripts/landly_batch3.gd). Same pattern as the sky-train (bq_monorail_ride.gd):
##  - AIRPORT GATES 1-4: tap-to-board shows BOARD FLIGHT (plane picture). Tap -> the hero walks to the gate, goes
##    down the jet bridge and waits; when the LandlyAirliner is at its holding point (first 18 s of its 200 s shared
##    cycle) he is aboard and flies the whole loop over the city and sea. GET OFF AT GATE shows once the plane is
##    back on the ground (landing roll / taxi / holding) and puts him back at the gate he left from.
##  - FREIGHT RAIL YARD: next to one of the 3 moving freight trains the button says HOP ON FREIGHT; the hero rides
##    on the middle wagon's roof (stand-up ride, like the films) and JUMP OFF puts him beside the track.
## No physics while riding (player physics off, position follows the mover) -> nothing to slow phones down.
## CABIN SEAT VIEW (25 Dec): aboard the airliner you sit at a left WINDOW SEAT over the wing — a camera on the
## plane looks out of an oval cabin window (one shader ColorRect frame, no extra meshes or lights). The round
## VIEW button swaps between WINDOW SEAT and OUTSIDE (the normal hero camera following the plane).

const AIR_CYCLE := 200.0
const GATES := 4

var interact: Node
var player: CharacterBody3D
var batch3: Node
var state := ""          # "" | gate_wait | flying | freight
var gate := 0
var train: Node3D
var offset := Vector3.ZERO
var pill: Control
var seat_cam: Camera3D
var window_frame: ColorRect
var view_button: Button
var window_view := false
const SEAT_EYE := Vector3(-2.15, 3.95, 4.5)       # just outside the hull at a left window, ahead of the wing
const SEAT_LOOK := Vector3(-14.0, 1.2, -3.0)      # out over the wing tip and the city below
const WINDOW_SHADER := """
shader_type canvas_item;
uniform vec2 px = vec2(1280.0, 720.0);
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + vec2(r); return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	vec2 p = (UV - 0.5) * px / px.y;          // y in -0.5..0.5, x scaled by aspect
	float d = rbox(p, vec2(0.25, 0.36), 0.2);
	vec3 wall = vec3(0.86, 0.86, 0.83) * (1.0 - 0.18 * length(p));
	vec3 rim = vec3(0.62, 0.63, 0.64);
	if (d < 0.0) {
		COLOR = vec4(0.75, 0.86, 1.0, 0.06 + 0.25 * smoothstep(-0.05, 0.0, d));   // glass, a little haze at the edge
	} else if (d < 0.035) {
		COLOR = vec4(rim * (0.8 + 4.0 * d), 1.0);
	} else {
		COLOR = vec4(wall, 1.0);
	}
}
"""

func setup(p_interact: Node) -> void:
	interact = p_interact
	player = interact.get("player")
	process_priority = 50             # after LandlyBatch3 moved the plane / trains: no one-frame lag
	add_to_group("bq_boardables")
	add_to_group("bq_boat_rides")      # the board button hides while we ride (is_riding)
	var layer := CanvasLayer.new()
	layer.layer = 42
	add_child(layer)
	pill = BQBoardButton.BoardPill.new()
	pill.name = "TransitButton"
	pill.visible = false
	pill.tapped.connect(_pill_tap)
	window_frame = ColorRect.new()
	window_frame.name = "CabinWindow"
	window_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	window_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WINDOW_SHADER
	sm.shader = sh
	window_frame.material = sm
	window_frame.visible = false
	layer.add_child(window_frame)
	layer.add_child(pill)          # pill above the window frame
	view_button = Button.new()
	view_button.name = "SeatViewButton"
	view_button.text = "VIEW"
	view_button.custom_minimum_size = Vector2(72, 72)
	view_button.set_anchors_preset(Control.PRESET_CENTER_TOP)
	view_button.position = Vector2(140, 114)
	view_button.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.32, 0.62, 0.92) if st != "pressed" else Color(0.2, 0.55, 0.95, 0.95)
		sb.set_corner_radius_all(36)
		sb.set_border_width_all(3)
		sb.border_color = Color(0.75, 0.9, 1.0)
		view_button.add_theme_stylebox_override(st, sb)
	view_button.add_theme_font_size_override("font_size", 15)
	view_button.visible = false
	view_button.pressed.connect(toggle_view)
	layer.add_child(view_button)

func _batch3() -> Node:
	if batch3 == null or not is_instance_valid(batch3):
		var sc := get_tree().current_scene
		batch3 = sc.find_child("LandlyBatch3", true, false) if sc != null else null
	return batch3

func is_riding() -> bool:
	return state != ""

## Standing spot at the foot of gate g's jet bridge (terminal airside).
static func gate_point(g: int) -> Vector3:
	var t := BQLandlyBatch3.AP_TERM
	return Vector3(t.x + 15.5, BQLandlyBatch3.GROUND_Y, t.z - 45.0 + g * 30.0)

static func air_phase(t: float) -> float:
	return fmod(t, AIR_CYCLE)

## The airliner is standing at its holding point, doors open (board now).
static func plane_boarding(t: float) -> bool:
	return air_phase(t) < 18.0

## The airliner is on the ground again (landing roll, taxi, line-up, holding): you may get off.
static func plane_on_ground(t: float) -> bool:
	var c := air_phase(t)
	return c < 18.0 or c >= 168.0

func _trains() -> Array:
	var out: Array = []
	var b := _batch3()
	if b == null:
		return out
	var yard := b.find_child("FreightRailYard", true, false)
	if yard == null:
		return out
	for k in 3:
		var tr := yard.get_node_or_null("FreightTrain_%d" % k) as Node3D
		if tr != null:
			out.append(tr)
	return out

## Middle-wagon roof in the train's local space (loco at 0, wagons every 13.6 m behind it).
const FREIGHT_ROOF := Vector3(-43.2, 4.15, 0.0)

func board_candidates(p: Vector3, rng: float) -> Array:
	var out: Array = []
	var b := _batch3()
	if b == null or is_riding() or p.y > 4.0:
		return out
	if b.get("airliner") != null:
		for g in GATES:
			var gp := gate_point(g)
			if Vector2(gp.x - p.x, gp.z - p.z).length() < rng:
				out.append({"kind": "plane", "label": "BOARD FLIGHT", "node": self, "pos": gp, "act": "custom", "provider": self, "ride": "air", "gate": g})
	for tr in _trains():
		var roof: Vector3 = (tr as Node3D).global_position + FREIGHT_ROOF
		var side := Vector3(roof.x, BQLandlyBatch3.GROUND_Y, roof.z + 2.6)
		if Vector2(side.x - p.x, side.z - p.z).length() < minf(rng, 16.0):
			out.append({"kind": "train", "label": "HOP ON FREIGHT", "node": tr, "pos": side, "act": "custom", "provider": self, "ride": "freight"})
	return out

func board_point(c: Dictionary) -> Vector3:
	if String(c.get("ride", "")) == "freight" and c.get("node") is Node3D and is_instance_valid(c["node"]):
		var r: Vector3 = (c["node"] as Node3D).global_position + FREIGHT_ROOF
		return Vector3(r.x, BQLandlyBatch3.GROUND_Y, r.z + 2.6)   # the train keeps moving: aim at where it is now
	return c["pos"]

func board(c: Dictionary, _player: Node, _interact: Node) -> void:
	player.velocity = Vector3.ZERO
	var bb = _interact.get("board_button") if _interact != null else null
	if bb != null and bb.has_method("hide_now"):
		bb.hide_now()
	if String(c.get("ride", "")) == "freight":
		train = c["node"] as Node3D
		offset = FREIGHT_ROOF
		state = "freight"
		_hold(true)
	else:
		gate = int(c.get("gate", 0))
		state = "gate_wait"
		player.global_position = gate_point(gate) + Vector3(7.0, 4.0, 0.0)   # inside the jet bridge

func _hold(on: bool) -> void:
	player.set("in_vehicle", on)
	player.set_physics_process(not on)
	player.velocity = Vector3.ZERO

func _process(_delta: float) -> void:
	if state == "":
		pill.visible = false
		return
	if bool(player.get("defeated_state")):
		leave()
		return
	var t := BQLandlyBatch3.shared_time()
	pill.visible = true
	match state:
		"gate_wait":
			if plane_boarding(t):
				take_seat()
			else:
				pill.set_info("plane", "LEAVE GATE  •  BOARDING IN %ds" % int(AIR_CYCLE - air_phase(t)), 0.0)
		"flying":
			var plane := _batch3().get("airliner") as Node3D if _batch3() != null else null
			if plane == null or not is_instance_valid(plane):
				leave()
				return
			player.global_position = plane.global_position + Vector3.UP * 2.0
			if window_frame.visible:
				(window_frame.material as ShaderMaterial).set_shader_parameter("px", window_frame.size)
			if plane_on_ground(t) and air_phase(t) >= 168.0:
				pill.set_info("plane", "GET OFF AT GATE %d" % (gate + 1), 0.0)
			elif plane_boarding(t):
				pill.set_info("plane", "GET OFF  •  TAKE-OFF IN %ds" % int(18.0 - air_phase(t)), 0.0)
			else:
				pill.set_info("plane", "FLYING OVER LANDLY", 0.0)
		"freight":
			if train == null or not is_instance_valid(train):
				leave()
				return
			player.global_position = train.global_position + offset
			pill.set_info("train", "JUMP OFF", 0.0)

## Aboard: hero hidden in the cabin, window-seat camera on.
func take_seat() -> void:
	state = "flying"
	_hold(true)
	player.visible = false
	view_button.visible = true
	set_window_view(true)

func toggle_view() -> void:
	set_window_view(not window_view)

func set_window_view(on: bool) -> void:
	var plane := _batch3().get("airliner") as Node3D if _batch3() != null else null
	if on and (plane == null or not is_instance_valid(plane)):
		on = false
	window_view = on
	if on:
		if seat_cam == null or not is_instance_valid(seat_cam):
			seat_cam = Camera3D.new()
			seat_cam.name = "CabinSeatCamera"
			seat_cam.fov = 62.0
			seat_cam.near = 0.1
			plane.add_child(seat_cam)
			seat_cam.position = SEAT_EYE
			seat_cam.transform = Transform3D(Basis.looking_at(SEAT_LOOK - SEAT_EYE, Vector3.UP), SEAT_EYE)
		seat_cam.make_current()
	else:
		var pc = player.get("camera_3d")
		if pc is Camera3D and is_instance_valid(pc):
			(pc as Camera3D).make_current()
	window_frame.visible = on
	view_button.text = "OUTSIDE" if on else "WINDOW"

func _pill_tap() -> void:
	match state:
		"gate_wait", "freight":
			leave()
		"flying":
			if plane_on_ground(BQLandlyBatch3.shared_time()):
				leave()

## Off the plane (back at the gate) / out of the jet bridge / off the freight wagon (beside the track).
func leave() -> void:
	var was := state
	state = ""
	if window_view or (seat_cam != null and is_instance_valid(seat_cam)):
		set_window_view(false)
	if seat_cam != null and is_instance_valid(seat_cam):
		seat_cam.queue_free()
	seat_cam = null
	view_button.visible = false
	_hold(false)
	player.visible = true
	if was == "freight" and train != null and is_instance_valid(train):
		var r := train.global_position + offset
		player.global_position = Vector3(r.x, BQLandlyBatch3.GROUND_Y + 0.6, r.z + 3.0)
	else:
		player.global_position = gate_point(gate) + Vector3(-1.5, 0.6, 0.0)
	train = null
	pill.visible = false
