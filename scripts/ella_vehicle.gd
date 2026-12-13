extends Node3D
class_name BQEllaVehicle
## A hired car in Ella's convoy (models in assets/world/landly_city/models/ella_fleet, facing +Z).
## Modes:
##   "path"   — drives in along a list of points and parks (arrival after a call)
##   "parked" — waiting; the rear-left door can swing open for boarding
##   "drive"  — the player drives (move stick / WASD: forward = throttle, sideways = steer)
##   "auto"   — autopilot to a destination ("Take me to HQ"); the convoy follows
##   "follow" — keeps station behind a leader car, replaying the leader's track
signal arrived(vehicle: Node3D)

const MAX_SPEED := 21.0
const AUTO_SPEED := 15.0
const WORLD_MIN := -266.0
const WORLD_MAX := 426.0   # same playable area as BQCityCar (batch 3)

var model_id := ""
var item_id := ""
var display_name := "CAR"
var speed_mult := 1.0
var mode := "parked"
var speed := 0.0
var path: Array = []
var destination := Vector3.ZERO
var leader: Node3D
var gap := 8.0
var trail: Array = []          # recent positions of this car (followers read their leader's trail)
var length := 4.8
var width := 2.0
var door_pivot: Node3D
var door_open := false
var passengers: Array = []
var ella_car := false
var _beacon: OmniLight3D
var _t := 0.0

func setup(id: String, packed: PackedScene, name_text: String, mult := 1.0) -> void:
	model_id = id
	display_name = name_text
	speed_mult = mult
	var model := packed.instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	var aabb := _aabb(model)
	if aabb.size.length() > 0.1:
		length = aabb.size.z
		width = aabb.size.x
	_build_door(aabb)
	# emerald / blue beacon glow so the convoy reads at night and from the air
	_beacon = OmniLight3D.new()
	_beacon.light_color = Color(0.2, 0.5, 1.0) if id == "armored_suv" else Color(0.15, 1.0, 0.45)
	_beacon.omni_range = 5.0
	_beacon.light_energy = 0.0
	_beacon.position = Vector3(0, aabb.end.y + 0.3, 0.3)
	add_child(_beacon)
	add_to_group("ella_vehicles")

func _aabb(root: Node) -> AABB:
	var box := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var b: AABB = mi.transform * mi.mesh.get_aabb()
		var p := mi.get_parent()
		while p != null and p != root and p is Node3D:
			b = (p as Node3D).transform * b
			p = p.get_parent()
		box = b if first else box.merge(b)
		first = false
	return box

## A painted door panel hinged at its front edge on the car's left side (+X when facing +Z).
func _build_door(aabb: AABB) -> void:
	door_pivot = Node3D.new()
	door_pivot.name = "DoorPivot"
	var x := aabb.end.x if aabb.size.x > 0.1 else 1.0
	door_pivot.position = Vector3(x + 0.01, 0, 0.15)
	add_child(door_pivot)
	var panel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.05, 0.75, 1.0)
	panel.mesh = bm
	panel.position = Vector3(0, 0.95, -0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = _paint_color()
	mat.metallic = 0.7
	mat.roughness = 0.2
	panel.material_override = mat
	panel.visible = false        # only shown while open (the body already has a closed door drawn)
	panel.name = "DoorPanel"
	door_pivot.add_child(panel)

func _paint_color() -> Color:
	match model_id:
		"executive_sedan": return Color(0.9, 0.9, 0.92)
		"emerald_coupe": return Color(0.02, 0.42, 0.2)
		"armored_suv", "tactical_pickup": return Color(0.1, 0.11, 0.12)
	return Color(0.015, 0.016, 0.02)

func set_door(open: bool) -> void:
	if door_open == open or door_pivot == null:
		return
	door_open = open
	var panel := door_pivot.get_node("DoorPanel") as MeshInstance3D
	panel.visible = true
	var tw := create_tween()
	tw.tween_property(door_pivot, "rotation:y", deg_to_rad(70.0) if open else 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	if not open:
		tw.tween_callback(func(): panel.visible = false)

## Where someone stands to get in (beside the rear-left door).
func door_point() -> Vector3:
	return global_transform * Vector3(width * 0.5 + 0.9, 0, -0.3)

func drive_path(points: Array) -> void:
	path = points.duplicate()
	mode = "path"

func drive_auto(to: Vector3) -> void:
	destination = to
	mode = "auto"

func follow(target: Node3D, distance: float) -> void:
	leader = target
	gap = distance
	mode = "follow"

func park() -> void:
	mode = "parked"
	speed = 0.0

func _physics_process(delta: float) -> void:
	_t += delta
	if _beacon != null:
		_beacon.light_energy = (1.6 if int(_t * 4.0) % 2 == 0 else 0.2) if mode != "parked" else 0.4
	match mode:
		"path":
			if path.is_empty():
				park()
				arrived.emit(self)
			else:
				var p: Vector3 = path[0]
				var to_p := p - global_position
				to_p.y = 0.0
				var slow := 1.0 if path.size() > 1 else clampf(to_p.length() / 10.0, 0.25, 1.0)
				_steer_to(p, AUTO_SPEED * speed_mult * slow, delta)
				if to_p.length() < 1.2:
					path.pop_front()
		"auto":
			var to_d := destination - global_position
			to_d.y = 0.0
			if to_d.length() < 7.0:
				speed = move_toward(speed, 0.0, 30.0 * delta)
				if speed <= 0.1:
					park()
					arrived.emit(self)
			else:
				_steer_to(destination, AUTO_SPEED * speed_mult * clampf(to_d.length() / 14.0, 0.35, 1.0), delta)
		"drive":
			_player_drive(delta)
		"follow":
			_follow(delta)
	_record_trail()

func _steer_to(p: Vector3, max_speed: float, delta: float) -> void:
	var to := p - global_position
	to.y = 0.0
	if to.length() < 0.05:
		return
	var want := atan2(to.x, to.z)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 2.6))
	var facing := absf(wrapf(want - rotation.y, -PI, PI)) < 1.0
	speed = move_toward(speed, max_speed if facing else max_speed * 0.4, 12.0 * delta)
	_move(delta)

func _player_drive(delta: float) -> void:
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var throttle := -v.y
	var steer := -v.x
	var top := MAX_SPEED * speed_mult
	if throttle > 0.05:
		speed = move_toward(speed, top * throttle, 14.0 * delta)
	elif throttle < -0.05:
		speed = move_toward(speed, -6.0, 20.0 * delta)
	else:
		speed = move_toward(speed, 0.0, 8.0 * delta)
	if absf(speed) > 0.3:
		rotation.y += steer * delta * 1.9 * clampf(absf(speed) / 6.0, 0.3, 1.0) * signf(speed)
	_move(delta)

func _follow(delta: float) -> void:
	if not is_instance_valid(leader):
		park()
		return
	var lt: Array = leader.get("trail")
	var target := leader.global_position - leader.global_transform.basis.z * gap
	# replay the leader's own track so followers take the same corners
	var acc := 0.0
	for i in range(lt.size() - 1, 0, -1):
		acc += (lt[i] as Vector3).distance_to(lt[i - 1])
		if acc >= gap:
			target = lt[i - 1]
			break
	var to := target - global_position
	to.y = 0.0
	var d := to.length()
	if d < 0.6:
		speed = move_toward(speed, 0.0, 18.0 * delta)
		_move(delta)
		return
	var ls := absf(float(leader.get("speed")))
	_steer_to(target, clampf(ls + d * 0.8, 3.0, MAX_SPEED * 1.4), delta)

func _move(delta: float) -> void:
	if absf(speed) < 0.01:
		return
	var fwd := global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var step := fwd * speed * delta
	if mode == "drive" and _blocked(fwd * signf(speed), absf(speed) * delta + length * 0.5):
		speed = 0.0
		return
	var np := global_position + step
	np.x = clampf(np.x, WORLD_MIN, WORLD_MAX)
	np.z = clampf(np.z, -WORLD_MAX, -WORLD_MIN)
	global_position = np

func _blocked(dir: Vector3, dist: float) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	var from := global_position + Vector3.UP * 0.9
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * dist)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	var c = hit.get("collider")
	return not (c is Node and ((c as Node).is_in_group("player") or (c as Node).is_in_group("enemies")))

func _record_trail() -> void:
	if trail.is_empty() or (trail[-1] as Vector3).distance_to(global_position) > 0.7:
		trail.append(global_position)
		if trail.size() > 160:
			trail.pop_front()
