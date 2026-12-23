extends Node
class_name BQBoatRide
## MARINA BOATS YOU CAN SAIL (owner brief 23 Dec): the 12 boats bobbing at the harbour pontoons (landly_batch3
## "bob" movers) show the tap-to-board button (ship picture, BOARD BOAT). Tap -> the hero walks down the pontoon,
## steps on deck and takes the wheel. Stick: up = full ahead, down = astern, sideways = steer. The boat stays on
## the water (harbour x < QUAY_X and z < HARB, or the open sea west of SHORE_X). GO ASHORE (same pill, top of the
## screen) puts the hero on the quay next to the boat; the boat stays where you left it.
## Group "bq_boardables" -> scripts/bq_board_button.gd asks board_candidates().

const MAX_SPEED := 11.0
const TURN := 1.1
const DECK := Vector3(0, 1.05, -1.2)

var interact: Node
var player: CharacterBody3D
var batch3: Node
var boats: Array = []          # [{node, mover}]
var riding: Dictionary = {}
var speed := 0.0
var pill: Control
var _t := 0.0

func setup(p_interact: Node) -> void:
	interact = p_interact
	player = interact.get("player")
	add_to_group("bq_boardables")
	add_to_group("bq_boat_rides")
	_collect.call_deferred()
	var layer := CanvasLayer.new()
	layer.layer = 42
	add_child(layer)
	pill = BQBoardButton.BoardPill.new()
	pill.name = "AshoreButton"
	pill.visible = false
	pill.tapped.connect(go_ashore)
	layer.add_child(pill)

func _collect() -> void:
	var sc := get_tree().current_scene
	batch3 = sc.find_child("LandlyBatch3", true, false) if sc != null else null
	if batch3 == null or not ("movers" in batch3) or not boats.is_empty():
		return
	for m in batch3.movers:
		if String(m.get("fn", "")) == "bob" and is_instance_valid(m.get("node")):
			boats.append({"node": m["node"], "mover": m})
			(m["node"] as Node3D).set_meta("boat", true)

func is_riding() -> bool:
	return not riding.is_empty()

static func is_water(x: float, z: float, margin := 2.0) -> bool:
	var quay := BQLandlyBatch3.QUAY_X
	if x < BQLandlyPlaces.SHORE_X - margin:
		return true
	return x < quay - margin and z < BQLandlyBatch3.HARB - margin

# ---------------------------------------------------------------- tap-to-board hooks
func board_candidates(p: Vector3, rng: float) -> Array:
	var out: Array = []
	if is_riding():
		return out
	if boats.is_empty() and Engine.get_process_frames() % 20 == 0:
		_collect()   # the harbour is built after the hero (main.gd); pick the boats up once it exists
	for b in boats:
		var n := b["node"] as Node3D
		if is_instance_valid(n) and n.global_position.distance_to(p) < rng + 4.0:
			out.append({"kind": "ship", "label": "BOARD BOAT", "node": n, "pos": board_point({"node": n}), "act": "custom", "boat": b, "provider": self})
	return out

## The pontoon edge beside the boat (pontoons run along x; boats sit 3 m north / south of them).
func board_point(c: Dictionary) -> Vector3:
	var n := c["node"] as Node3D
	var p := n.global_position
	for b in boats:
		if b["node"] == n:
			var base: Vector3 = b["mover"].get("base", p)
			var pz := -395.0
			for k in 3:
				var cand := -395.0 - k * 11.0
				if absf(base.z - cand) < absf(base.z - pz):
					pz = cand
			return Vector3(p.x, BQLandlyBatch3.GROUND_Y + 0.2, pz + signf(base.z - pz) * 0.6)
	return p

func board(c: Dictionary, _player: Node, _interact: Node) -> void:
	var b: Dictionary = c.get("boat", {})
	if b.is_empty() or is_riding():
		return
	riding = b
	b["mover"]["fn"] = "sailed"          # batch3 stops bobbing it; we drive it now
	speed = 0.0
	player.set("in_vehicle", true)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null and sfx.has_method("play"):
		sfx.play("door_close", null, -6.0)
	_place()

func go_ashore() -> void:
	if not is_riding():
		return
	var n := riding["node"] as Node3D
	var p := n.global_position
	var quay := BQLandlyBatch3.QUAY_X
	var at: Vector3
	if absf(p.x - quay) < 40.0 and p.z > -430.0:
		at = Vector3(quay + 2.5, BQLandlyBatch3.GROUND_Y + 0.6, clampf(p.z, -420.0, -175.0))
	else:
		var base: Vector3 = riding["mover"].get("base", p)   # far out at sea: back to its pontoon
		n.global_position = base
		riding["mover"]["fn"] = "bob"
		at = board_point({"node": n}) + Vector3(0, 0.4, 0)
	riding = {}
	speed = 0.0
	player.global_position = at
	player.set("in_vehicle", false)
	player.set_physics_process(true)
	pill.visible = false

func _process(delta: float) -> void:
	if not is_riding():
		return
	var n := riding["node"] as Node3D
	if not is_instance_valid(n) or bool(player.get("defeated_state")):
		riding = {}
		player.set("in_vehicle", false)
		player.set_physics_process(true)
		pill.visible = false
		return
	var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	drive(delta, -iv.y, -iv.x)
	_t += delta
	n.rotation.z = sin(_t * 0.9) * 0.03 + clampf(-iv.x, -1, 1) * 0.05 * (speed / MAX_SPEED)
	_place()
	pill.visible = true
	pill.set_info("ship", "GO ASHORE", absf(n.global_position.x - BQLandlyBatch3.QUAY_X))

## throttle -1..1, steer -1..1 (left positive). Public for tests.
func drive(delta: float, throttle: float, steer: float) -> void:
	var n := riding["node"] as Node3D
	speed = move_toward(speed, throttle * MAX_SPEED, (6.0 if absf(throttle) > 0.05 else 2.5) * delta)
	if absf(speed) > 0.3:
		n.rotation.y += steer * TURN * delta * signf(speed)
	var fwd := n.global_transform.basis.z.normalized()
	var nxt := n.global_position + fwd * speed * delta
	if is_water(nxt.x, nxt.z):
		n.global_position = Vector3(nxt.x, sin(_t * 1.3) * 0.08, nxt.z)
	else:
		speed = 0.0   # bumped the quay / beach

func _place() -> void:
	var n := riding["node"] as Node3D
	player.global_position = n.global_transform * DECK
	player.rotation.y = n.rotation.y
