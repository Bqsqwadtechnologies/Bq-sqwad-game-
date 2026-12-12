extends Node3D
class_name BQCityCar
## A car in Landly City any hero can use.
##   kind "rental" — parked, its owner stands beside it and names a price per minute; while the hero
##                   is inside and driving, the meter runs; stepping out stops it.
##   kind "taxi"   — a driver sits inside; the hero rides in the back to a chosen place, paying per
##                   second of the ride; "STOP" or arriving ends the ride and the meter.
## The body is solid (heroes can't walk through it) and the car stops at walls, buildings and people.
signal arrived(car: Node3D)

const MAX_SPEED := 20.0
const AUTO_SPEED := 13.0
const WORLD_LIMIT := 146.0

var kind := "rental"
var display_name := "SEDAN"
var price_per_min := 6
var mode := "parked"          # parked | drive | auto
var speed := 0.0
var path: Array = []
var length := 4.75
var width := 2.06
var height := 1.45
var person: Node3D            # owner (rental) or driver (taxi)
var person_seed := 0
var model: Node3D
var body: StaticBody3D
var door_marker: Node3D
var _wheels: Array = []
var _lights: Array = []
var _brake: Array = []

func setup(packed: PackedScene, name_text: String, car_kind: String, price: int) -> void:
	display_name = name_text
	kind = car_kind
	price_per_min = price
	model = packed.instantiate() as Node3D
	model.name = "Model"
	add_child(model)
	var box := _aabb(model)
	if box.size.length() > 0.5:
		length = box.size.z
		width = box.size.x
		height = box.end.y - box.position.y
		model.position.y = -box.position.y      # wheels on the road
		model.position.x = -(box.position.x + box.size.x * 0.5)
		model.position.z = -(box.position.z + box.size.z * 0.5)
	for m in model.find_children("wheel*", "MeshInstance3D", true, false):
		_wheels.append(m)
	# solid body
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width * 0.96, height * 0.92, length * 0.97)
	cs.shape = shape
	cs.position = Vector3(0, height * 0.48, 0)
	body.add_child(cs)
	add_child(body)
	# head / tail lights
	for sx in [-1.0, 1.0]:
		var hl := SpotLight3D.new()
		hl.light_color = Color(1.0, 0.95, 0.82)
		hl.spot_range = 22.0
		hl.spot_angle = 32.0
		hl.light_energy = 0.0
		hl.position = Vector3(sx * width * 0.32, height * 0.38, length * 0.5)
		hl.rotation = Vector3(-0.08, PI, 0)
		add_child(hl)
		_lights.append(hl)
		var tl := MeshInstance3D.new()
		var q := BoxMesh.new()
		q.size = Vector3(0.32, 0.1, 0.04)
		tl.mesh = q
		tl.position = Vector3(sx * width * 0.36, height * 0.42, -length * 0.5 - 0.01)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.5, 0.02, 0.02)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.05, 0.05)
		mat.emission_energy_multiplier = 0.4
		tl.material_override = mat
		add_child(tl)
		_brake.append(mat)
	# glowing car-door sign on the side you get in (shown when a hero is close)
	door_marker = _make_door_marker()
	add_child(door_marker)
	door_marker.visible = false
	add_to_group("bq_city_cars")

func _aabb(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var a: AABB = (root.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb() if root.is_inside_tree() else _local_xform(root, mi) * mi.get_aabb()
		box = a if first else box.merge(a)
		first = false
	return box

func _local_xform(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

func _make_door_marker() -> Node3D:
	var root := Node3D.new()
	root.name = "DoorSign"
	root.position = Vector3(-width * 0.5 - 0.05, height * 0.55, 0.25)
	# door outline: a glowing frame the shape of a car door
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.3, 1.0, 0.6, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for seg in [[Vector3(0, 0.42, 0), Vector3(0.04, 0.05, 1.1)], [Vector3(0, -0.42, 0), Vector3(0.04, 0.05, 1.1)],
			[Vector3(0, 0, 0.55), Vector3(0.04, 0.86, 0.05)], [Vector3(0, 0, -0.55), Vector3(0.04, 0.86, 0.05)]]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = seg[1]
		m.mesh = b
		m.position = seg[0]
		m.material_override = mat
		root.add_child(m)
	var handle := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.05, 0.06, 0.22)
	handle.mesh = hb
	handle.position = Vector3(-0.02, 0.1, 0.3)
	handle.material_override = mat
	root.add_child(handle)
	var lbl := Label3D.new()
	lbl.text = "ENTER"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 44
	lbl.outline_size = 10
	lbl.modulate = Color(0.55, 1.0, 0.7)
	lbl.position = Vector3(0, 0.8, 0)
	lbl.name = "Label"
	root.add_child(lbl)
	return root

func show_door(on: bool, text := "ENTER") -> void:
	door_marker.visible = on
	(door_marker.get_node("Label") as Label3D).text = text

## Where a hero stands to get in (driver's side for rentals, rear door for taxis).
func door_point() -> Vector3:
	return to_global(Vector3(-width * 0.5 - 0.9, 0, 0.25 if kind == "rental" else -0.6))

## Seat position (feet level) for the driver or the back-seat passenger.
func seat_point(passenger := false) -> Vector3:
	return to_global(Vector3(-0.36 if not passenger else 0.36, 0.05, 0.15 if not passenger else -0.75))

func forward() -> Vector3:
	var f := global_transform.basis.z
	f.y = 0
	return f.normalized()

func set_lights(on: bool) -> void:
	for l in _lights:
		(l as SpotLight3D).light_energy = 2.2 if on else 0.0

func drive_route(points: Array) -> void:
	path = points.duplicate()
	mode = "auto"
	set_lights(true)

func park() -> void:
	mode = "parked"
	speed = 0.0
	path.clear()
	set_lights(false)

func _physics_process(delta: float) -> void:
	match mode:
		"drive":
			_player_drive(delta)
		"auto":
			_auto(delta)
	for w in _wheels:
		if is_instance_valid(w):
			(w as Node3D).rotate_object_local(Vector3.RIGHT, speed * delta / 0.36)
	var braking := mode != "parked" and absf(speed) < 0.5
	for mat in _brake:
		(mat as StandardMaterial3D).emission_energy_multiplier = 2.5 if braking else (0.8 if mode != "parked" else 0.2)
	if is_instance_valid(person) and kind == "taxi":
		person.global_transform = Transform3D(global_transform.basis.orthonormalized(), seat_point(false) + Vector3(0, -0.05, 0))

func _player_drive(delta: float) -> void:
	var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var throttle := -v.y
	var steer := -v.x
	if throttle > 0.05:
		speed = move_toward(speed, MAX_SPEED * throttle, 13.0 * delta)
	elif throttle < -0.05:
		speed = move_toward(speed, -7.0, 18.0 * delta)
	else:
		speed = move_toward(speed, 0.0, 7.0 * delta)
	if absf(speed) > 0.3:
		rotation.y += steer * delta * 1.9 * clampf(absf(speed) / 6.0, 0.3, 1.0) * signf(speed)
	_move(delta)

func _auto(delta: float) -> void:
	if path.is_empty():
		speed = move_toward(speed, 0.0, 14.0 * delta)
		_move(delta)
		if absf(speed) < 0.1:
			park()
			arrived.emit(self)
		return
	var goal: Vector3 = path[0]
	var to := goal - global_position
	to.y = 0.0
	if to.length() < 2.2:
		path.pop_front()
		return
	var want := atan2(to.x, to.z)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, delta * 2.4))
	var facing := absf(wrapf(want - rotation.y, -PI, PI)) < 0.8
	var top := AUTO_SPEED if path.size() > 1 or to.length() > 14.0 else maxf(4.0, to.length())
	speed = move_toward(speed, top if facing else 4.0, 9.0 * delta)
	_move(delta)

func _move(delta: float) -> void:
	if absf(speed) < 0.01:
		return
	var fwd := forward()
	if _blocked(fwd * signf(speed), absf(speed) * delta + length * 0.5 + 0.4):
		speed = 0.0
		return
	var np := global_position + fwd * speed * delta
	np.x = clampf(np.x, -WORLD_LIMIT, WORLD_LIMIT)
	np.z = clampf(np.z, -WORLD_LIMIT, WORLD_LIMIT)
	global_position = np

func _blocked(dir: Vector3, dist: float) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	for side in [-0.35, 0.35]:
		var from: Vector3 = global_position + Vector3.UP * 0.8 + dir.cross(Vector3.UP) * width * float(side)
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * dist)
		q.exclude = [body.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var c = hit.get("collider")
		if c is Node and ((c as Node).is_in_group("player")):
			continue
		return true
	return false
