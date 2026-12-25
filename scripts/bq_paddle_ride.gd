extends Node
class_name BQPaddleRide
## PADDLE BOATS ON THE CENTRAL PARK LAKE (handover idea, 25 Dec). The 4 paddle boats that circle the lake
## (landly_batch3 "paddle" movers) show the tap-to-board button (ship picture, PADDLE BOAT) when the hero is
## on the shore next to one. Tap -> the boat glides to the bank, the hero takes the left seat (that rider gets
## off) and pedals. Stick: up = ahead, down = back, sideways = steer. The boat stays inside the lake ovals.
## GET OUT (pill at the top) puts the hero on the bank nearest the boat; the boat carries on circling.
## Group "bq_boardables" -> scripts/bq_board_button.gd asks board_candidates().

const MAX_SPEED := 4.5
const TURN := 1.4
const SEAT := Vector3(-0.35, 0.45, 0.1)
const EDGE := 1.6               # keep the hull this far inside the rim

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
	_collect.call_deferred()
	var layer := CanvasLayer.new()
	layer.layer = 42
	add_child(layer)
	pill = BQBoardButton.BoardPill.new()
	pill.name = "PaddleButton"
	pill.visible = false
	pill.tapped.connect(get_out)
	layer.add_child(pill)

func _collect() -> void:
	var sc := get_tree().current_scene
	batch3 = sc.find_child("LandlyBatch3", true, false) if sc != null else null
	if batch3 == null or not ("movers" in batch3) or not boats.is_empty():
		return
	for m in batch3.movers:
		if String(m.get("fn", "")) == "paddle" and is_instance_valid(m.get("node")):
			boats.append({"node": m["node"], "mover": m})

func is_riding() -> bool:
	return not riding.is_empty()

## Lake test in world x/z; margin > 0 shrinks the lake (keeps the hull off the rim).
static func on_lake(x: float, z: float, margin := 0.0) -> bool:
	for lp in BQLandlyBatch3.LAKE_PARTS:
		var c: Vector3 = BQLandlyBatch3.PARK_C + (lp[0] as Vector3)
		var r: float = float(lp[1]) - margin
		if r > 0.0 and Vector2((x - c.x) / float(lp[2]), z - c.z).length() < r:
			return true
	return false

## The bank point nearest p (on the grass ~1.8 m outside the rim), at walking height: walk out from p in
## 24 directions until past the water (works where the three ovals overlap too).
static func shore_point(p: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := INF
	for k in 24:
		var a := TAU * float(k) / 24.0
		var dir := Vector3(cos(a), 0.0, sin(a))
		var d := 0.0
		while d < 90.0 and on_lake(p.x + dir.x * d, p.z + dir.z * d, -1.8):
			d += 0.5
		if d < bd:
			bd = d
			best = Vector3(p.x + dir.x * d, BQLandlyBatch3.GROUND_Y, p.z + dir.z * d)
	return best

static func _nearest_mid(p: Vector3) -> Vector3:
	var best := BQLandlyBatch3.PARK_C
	var bd := INF
	for lp in BQLandlyBatch3.LAKE_PARTS:
		var c: Vector3 = BQLandlyBatch3.PARK_C + (lp[0] as Vector3)
		var d := Vector2(c.x - p.x, c.z - p.z).length() / float(lp[1])
		if d < bd:
			bd = d
			best = c
	return best

# ---------------------------------------------------------------- tap-to-board hooks
func board_candidates(p: Vector3, rng: float) -> Array:
	var out: Array = []
	if is_riding() or on_lake(p.x, p.z):
		return out
	if boats.is_empty() and Engine.get_process_frames() % 20 == 0:
		_collect()
	for b in boats:
		var n := b["node"] as Node3D
		if is_instance_valid(n) and Vector2(n.global_position.x - p.x, n.global_position.z - p.z).length() < rng + 10.0:
			out.append({"kind": "ship", "label": "PADDLE BOAT", "node": n, "pos": board_point({"node": n}), "act": "custom", "boat": b, "provider": self})
	return out

func board_point(c: Dictionary) -> Vector3:
	return shore_point((c["node"] as Node3D).global_position) + Vector3.UP * 0.2

func board(c: Dictionary, _player: Node, _interact: Node) -> void:
	var b: Dictionary = c.get("boat", {})
	if b.is_empty() or is_riding():
		return
	var bb = _interact.get("board_button") if _interact != null else null
	if bb != null and bb.has_method("hide_now"):
		bb.hide_now()
	riding = b
	b["mover"]["fn"] = "pedalled"        # batch3 stops circling it; we steer it now
	var n := b["node"] as Node3D
	# glide to the bank where the hero stands
	var sp := shore_point(n.global_position)
	var c3: Vector3 = sp.move_toward(n.global_position, 0.0)
	for k in 30:
		if on_lake(c3.x, c3.z, EDGE):
			break
		c3 = c3.move_toward(n.global_position, 1.0)
	n.global_position = Vector3(c3.x, n.global_position.y, c3.z)
	# nose out onto the open water (towards the middle of the nearest oval)
	var mid := _nearest_mid(n.global_position)
	var to := Vector3(mid.x - c3.x, 0.0, mid.z - c3.z)
	if to.length() > 0.5:
		n.rotation.y = atan2(to.x, to.z)
	_rider(n, false)
	speed = 0.0
	player.set("in_vehicle", true)
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	_place()

## The left rider (body + head, children 2 and 3 of the boat) steps off while the hero pedals.
func _rider(n: Node3D, on: bool) -> void:
	for i in [2, 3]:
		if i < n.get_child_count() and n.get_child(i) is Node3D:
			(n.get_child(i) as Node3D).visible = on

func get_out() -> void:
	if not is_riding():
		return
	var n := riding["node"] as Node3D
	var at := shore_point(n.global_position) + Vector3.UP * 0.6
	_rider(n, true)
	riding["mover"]["fn"] = "paddle"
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
		if is_instance_valid(n):
			_rider(n, true)
		riding["mover"]["fn"] = "paddle"
		riding = {}
		player.set("in_vehicle", false)
		player.set_physics_process(true)
		pill.visible = false
		return
	var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	drive(delta, -iv.y, -iv.x)
	_t += delta
	_place()
	pill.visible = true
	pill.set_info("ship", "GET OUT", 0.0)

## throttle -1..1, steer -1..1 (left positive). Public for tests.
func drive(delta: float, throttle: float, steer: float) -> void:
	var n := riding["node"] as Node3D
	speed = move_toward(speed, throttle * MAX_SPEED, (3.0 if absf(throttle) > 0.05 else 1.5) * delta)
	if absf(speed) > 0.2:
		n.rotation.y += steer * TURN * delta * signf(speed)
	var fwd := n.global_transform.basis.z.normalized()
	var nxt := n.global_position + fwd * speed * delta
	if on_lake(nxt.x, nxt.z, EDGE):
		n.global_position = Vector3(nxt.x, BQLandlyBatch3.GROUND_Y - 0.05 + sin(_t * 1.6) * 0.03, nxt.z)
	else:
		speed = 0.0   # bumped the rim
	n.rotation.z = sin(_t * 1.1) * 0.02

func _place() -> void:
	var n := riding["node"] as Node3D
	player.global_position = n.global_transform * SEAT
	player.rotation.y = n.rotation.y
