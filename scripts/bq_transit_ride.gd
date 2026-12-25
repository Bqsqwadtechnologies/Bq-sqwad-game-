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

func setup(p_interact: Node) -> void:
	interact = p_interact
	player = interact.get("player")
	add_to_group("bq_boardables")
	add_to_group("bq_boat_rides")      # the board button hides while we ride (is_riding)
	var layer := CanvasLayer.new()
	layer.layer = 42
	add_child(layer)
	pill = BQBoardButton.BoardPill.new()
	pill.name = "TransitButton"
	pill.visible = false
	pill.tapped.connect(_pill_tap)
	layer.add_child(pill)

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
				state = "flying"
				_hold(true)
				player.visible = false        # seated inside the cabin
			else:
				pill.set_info("plane", "LEAVE GATE  •  BOARDING IN %ds" % int(AIR_CYCLE - air_phase(t)), 0.0)
		"flying":
			var plane := _batch3().get("airliner") as Node3D if _batch3() != null else null
			if plane == null or not is_instance_valid(plane):
				leave()
				return
			player.global_position = plane.global_position + Vector3.UP * 2.0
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
	_hold(false)
	player.visible = true
	if was == "freight" and train != null and is_instance_valid(train):
		var r := train.global_position + offset
		player.global_position = Vector3(r.x, BQLandlyBatch3.GROUND_Y + 0.6, r.z + 3.0)
	else:
		player.global_position = gate_point(gate) + Vector3(-1.5, 0.6, 0.0)
	train = null
	pill.visible = false
