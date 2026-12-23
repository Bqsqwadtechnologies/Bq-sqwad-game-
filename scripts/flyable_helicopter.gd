extends Node3D
class_name BQFlyableHeli
## A helicopter ANY hero can fly, anywhere in Landly City.
## Walk up to it -> ACTION "FLY HELICOPTER". The rotor spins up (about 1.5 s), then:
##   move stick / WASD .... fly (camera-relative, the nose follows where you go, the body banks)
##   JUMP (UP) ............ climb            DOWN (Z) ...... descend           SPRINT ...... full speed
##   ACTION "LAND" ........ in the air: sets down straight below (roofs count)
##   ACTION "GET OUT" ..... on the ground / a roof
## It bumps off buildings instead of flying through them, can't go below the ground or above 180 m,
## and turns back at the edge of the map. Parked helicopters sit on a pad with a FLY sign.

const MODEL := "res://assets/world/landly_city/models/vehicles/bq_helicopter.glb"
const ROTOR_SOUND := "res://assets/audio/vehicles/heli_rotor_loop.ogg"
const CRUISE := 22.0
const FULL := 38.0
const CLIMB := 9.0
const CEILING := 180.0
const SPIN_UP := 1.5
const BOUND := 900.0
const SKID := 0.15

var mode := "parked"          # parked | flying | landing
var pilot: CharacterBody3D
var interact: Node
var rotor_speed := 0.0         # 0..1
var velocity := Vector3.ZERO
var height_above_ground := 0.0
var flights := 0
var _model: Node3D
var _main_rotor: Node3D
var _tail_rotor: Node3D
var _body: StaticBody3D
var _audio: AudioStreamPlayer3D
var _sign: Label3D
var _yaw := 0.0
var _bank := Vector2.ZERO
var _spin_t := 0.0
var _size := Vector3(3, 3, 10)

func _ready() -> void:
	add_to_group("flyable_helis")
	var packed := load(MODEL) as PackedScene
	if packed != null:
		_model = packed.instantiate() as Node3D
		add_child(_model)
		_main_rotor = _model.find_child("MainRotor", true, false) as Node3D
		_tail_rotor = _model.find_child("TailRotor", true, false) as Node3D
		var ab := _aabb(_model)
		if ab.size.length() > 0.1:
			_size = ab.size
	_body = StaticBody3D.new()
	_body.name = "HeliBody"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(minf(_size.x, 3.0), _size.y * 0.7, _size.z * 0.8)
	cs.shape = bs
	cs.position = Vector3(0, _size.y * 0.35, 0)
	_body.add_child(cs)
	add_child(_body)
	_audio = AudioStreamPlayer3D.new()
	var st := load(ROTOR_SOUND)
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	_audio.stream = st
	_audio.max_distance = 220.0
	_audio.unit_size = 14.0
	_audio.bus = "Master"
	add_child(_audio)
	_sign = Label3D.new()
	_sign.text = "🚁 FLY"
	_sign.font_size = 64
	_sign.outline_size = 12
	_sign.modulate = Color(1.0, 0.85, 0.3)
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.position = Vector3(0, _size.y + 1.0, 0)
	_sign.pixel_size = 0.01
	add_child(_sign)
	_yaw = rotation.y
	_build_door()

# ---------------------------------------------------------------- cabin door (swings open to board / get out)
var _door: Node3D
func _build_door() -> void:
	_door = Node3D.new()
	_door.name = "CabinDoor"
	_door.position = Vector3(_size.x * 0.5 + 0.03, _size.y * 0.18, 1.15)   # hinge at the door's front edge
	add_child(_door)
	var panel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, minf(_size.y * 0.5, 1.3), 1.15)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.12, 0.14, 0.17)
	m.metallic = 0.5
	m.roughness = 0.35
	bm.material = m
	panel.mesh = bm
	panel.position = Vector3(0, bm.size.y * 0.5, -bm.size.z * 0.5)
	_door.add_child(panel)
	var win := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.07, bm.size.y * 0.4, bm.size.z * 0.7)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.4, 0.55, 0.7)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.metallic = 0.6
	gm.roughness = 0.1
	wm.material = gm
	win.mesh = wm
	win.position = panel.position + Vector3(0, bm.size.y * 0.2, 0)
	_door.add_child(win)

## Opens (swings out ~80 deg) or closes the cabin door; returns the tween.
func swing_door(open: bool) -> Tween:
	if _door == null:
		return null
	var t := create_tween()
	t.tween_property(_door, "rotation:y", deg_to_rad(80.0) if open else 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	return t

func door_open_close() -> void:
	var t := swing_door(true)
	if t != null:
		t.tween_interval(0.5)
		t.tween_property(_door, "rotation:y", 0.0, 0.35).set_trans(Tween.TRANS_SINE)

static func _aabb(root: Node) -> AABB:
	var out := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var b := (root as Node3D).global_transform.affine_inverse() * mi.global_transform * mi.get_aabb() if root.is_inside_tree() else mi.transform * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## Builds a landing pad with the helicopter on it.
static func spawn(parent: Node, at: Vector3, yaw := 0.0) -> BQFlyableHeli:
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 5.0; cyl.bottom_radius = 5.0; cyl.height = 0.08; cyl.radial_segments = 32
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.22, 0.24, 0.27)
	m.roughness = 0.85
	cyl.material = m
	pad.mesh = cyl
	parent.add_child(pad)
	pad.global_position = at + Vector3(0, 0.04, 0)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 4.1; tor.outer_radius = 4.4; tor.rings = 40
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(1.0, 0.8, 0.2)
	rm.emission_enabled = true
	rm.emission = Color(1.0, 0.75, 0.15)
	rm.emission_energy_multiplier = 0.6
	tor.material = rm
	ring.mesh = tor
	ring.scale = Vector3(1, 0.08, 1)
	parent.add_child(ring)
	ring.global_position = at + Vector3(0, 0.09, 0)
	var h := Label3D.new()
	h.text = "H"
	h.font_size = 420
	h.pixel_size = 0.01
	h.modulate = Color(1, 1, 1, 0.92)
	h.rotation_degrees.x = -90.0
	parent.add_child(h)
	h.global_position = at + Vector3(0, 0.1, 0)
	var heli := BQFlyableHeli.new()
	heli.name = "FlyableHelicopter"
	parent.add_child(heli)
	heli.global_position = at + Vector3(0, SKID, 0)
	heli.rotation.y = yaw
	heli._yaw = yaw
	return heli

func door_point() -> Vector3:
	return to_global(Vector3(_size.x * 0.5 + 1.2, 0, 0.6))

func is_parked() -> bool:
	return mode == "parked"

## What the ACTION button says while you're inside.
func action_text() -> String:
	if mode == "landing":
		return ""
	return "GET OUT" if height_above_ground < 1.2 and Vector2(velocity.x, velocity.z).length() < 4.0 else "LAND"

func board(hero: CharacterBody3D, by: Node) -> void:
	pilot = hero
	interact = by
	door_open_close()
	mode = "flying"
	flights += 1
	_spin_t = 0.0
	velocity = Vector3.ZERO
	_body.process_mode = Node.PROCESS_MODE_DISABLED   # our own body would block the ground rays
	_sign.visible = false
	if not _audio.playing:
		_audio.play()
	var rig := pilot.get("camera_rig") as SpringArm3D
	if rig != null:
		rig.add_excluded_object(_body.get_rid())
	pilot.set("camera_yaw", _yaw + PI)

func land() -> void:
	if mode == "flying":
		mode = "landing"

func leave() -> Vector3:
	door_open_close()
	mode = "parked"
	velocity = Vector3.ZERO
	_body.process_mode = Node.PROCESS_MODE_INHERIT
	_sign.visible = true
	var rig := pilot.get("camera_rig") as SpringArm3D if is_instance_valid(pilot) else null
	if rig != null:
		rig.remove_excluded_object(_body.get_rid())
		rig.spring_length = 4.0
	pilot = null
	interact = null
	return door_point()

func _physics_process(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var ground := _ground_y(space, global_position)
	height_above_ground = global_position.y - SKID - ground
	if mode == "parked":
		rotor_speed = move_toward(rotor_speed, 0.0, delta * 0.35)
		_spin_rotors(delta)
		if rotor_speed <= 0.01 and _audio.playing:
			_audio.stop()
		_audio.pitch_scale = lerpf(0.5, 1.0, rotor_speed)
		_audio.volume_db = linear_to_db(maxf(rotor_speed, 0.001))
		if height_above_ground > 0.05:   # left in the air somehow: settle down
			global_position.y = move_toward(global_position.y, ground + SKID, delta * 6.0)
		return
	_spin_t += delta
	rotor_speed = move_toward(rotor_speed, 1.0, delta / SPIN_UP)
	var lift_ok := rotor_speed >= 0.98
	var want := Vector3.ZERO
	var vertical := 0.0
	if mode == "flying" and lift_ok and is_instance_valid(pilot):
		var dir: Vector3 = pilot.get_move_direction() if pilot.has_method("get_move_direction") else Vector3.ZERO
		var fast := Input.is_action_pressed("sprint")
		if height_above_ground > 2.0:
			want = dir * (FULL if fast else CRUISE)
		elif dir != Vector3.ZERO:
			want = dir * 4.0   # taxi-hover close to the ground; climb to fly properly
		if Input.is_action_pressed("jump"):
			vertical += CLIMB
		if Input.is_action_pressed("descend"):
			vertical -= CLIMB
	elif mode == "landing":
		vertical = -clampf(height_above_ground * 0.8, 1.5, CLIMB)
		if height_above_ground < 0.05:
			vertical = 0.0
	velocity.x = lerpf(velocity.x, want.x, minf(1.0, delta * 1.4))
	velocity.z = lerpf(velocity.z, want.z, minf(1.0, delta * 1.4))
	velocity.y = lerpf(velocity.y, vertical, minf(1.0, delta * 2.5))
	# don't fly through buildings: stop the part of the move that goes into a wall
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() > 0.5:
		var reach := flat.normalized() * (flat.length() * delta + _size.z * 0.5 + 0.8)
		for h in [0.6, _size.y * 0.6]:
			var from: Vector3 = global_position + Vector3.UP * float(h)
			var q := PhysicsRayQueryParameters3D.create(from, from + reach)
			q.exclude = _excl()
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var nrm: Vector3 = hit.normal
				nrm.y = 0.0
				if nrm.length() > 0.1:
					nrm = nrm.normalized()
					var into := flat.dot(-nrm)
					if into > 0.0:
						velocity += nrm * into * 1.15
				break
	var p := global_position + velocity * delta
	# ceiling, map edge
	p.y = minf(p.y, CEILING)
	if absf(p.x) > BOUND or absf(p.z) > BOUND:
		p.x = clampf(p.x, -BOUND, BOUND)
		p.z = clampf(p.z, -BOUND, BOUND)
		velocity.x *= -0.3
		velocity.z *= -0.3
	var g2 := _ground_y(space, p)
	if p.y < g2 + SKID:
		p.y = g2 + SKID
		velocity.y = maxf(velocity.y, 0.0)
	global_position = p
	if mode == "landing" and height_above_ground < 0.08:
		velocity = Vector3.ZERO
		mode = "flying"   # stays running; ACTION now says GET OUT
	# nose follows the travel direction; bank and pitch with acceleration
	var hv := Vector2(velocity.x, velocity.z)
	if hv.length() > 2.0:
		_yaw = lerp_angle(_yaw, atan2(velocity.x, velocity.z), minf(1.0, delta * 1.6))
	var local_v := Basis(Vector3.UP, _yaw).inverse() * velocity
	var want_bank := Vector2(clampf(local_v.z / FULL, -1, 1) * 0.28, clampf(-local_v.x / FULL, -1, 1) * 0.35)
	_bank = _bank.lerp(want_bank, minf(1.0, delta * 2.5))
	rotation = Vector3(_bank.x, _yaw, _bank.y)
	_spin_rotors(delta)
	_audio.pitch_scale = lerpf(0.5, 1.0 + clampf(hv.length() / FULL, 0, 1) * 0.12, rotor_speed)
	_audio.volume_db = linear_to_db(maxf(rotor_speed, 0.001)) + 2.0
	_carry_pilot(delta)

## Chase camera; called by CityInteract._process (after the player's own camera code has run).
func update_camera() -> void:
	if mode == "parked" or not is_instance_valid(pilot):
		return
	var rig := pilot.get("camera_rig") as SpringArm3D
	if rig == null:
		return
	# chase camera: behind and above, swinging round behind the nose while flying forward
	if Vector2(velocity.x, velocity.z).length() > 6.0:
		pilot.set("camera_yaw", lerp_angle(float(pilot.get("camera_yaw")), _yaw + PI, 0.025))
	pilot.set("camera_pitch", lerpf(float(pilot.get("camera_pitch")), -0.32, 0.04))
	rig.global_position = global_position + Vector3(0, _size.y * 0.8 + 1.2, 0)
	rig.rotation = Vector3(float(pilot.get("camera_pitch")), float(pilot.get("camera_yaw")), 0.0)
	rig.spring_length = 17.0

func _carry_pilot(_delta: float) -> void:
	if not is_instance_valid(pilot):
		return
	pilot.global_position = to_global(Vector3(0.35, 0.6, 1.0))
	pilot.rotation.y = _yaw
	pilot.velocity = Vector3.ZERO

func _spin_rotors(delta: float) -> void:
	if _main_rotor != null:
		_main_rotor.rotate_y(delta * 38.0 * rotor_speed)
	if _tail_rotor != null:
		_tail_rotor.rotate_x(delta * 60.0 * rotor_speed)

func _excl() -> Array[RID]:
	var out: Array[RID] = [_body.get_rid()]
	if is_instance_valid(pilot):
		out.append(pilot.get_rid())
	return out

## Highest surface under p (ground, a roof, the sea floor ... the sea surface counts as ground).
func _ground_y(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 400.0)
	q.exclude = _excl()
	var hit := space.intersect_ray(q)
	var gy := -400.0 if hit.is_empty() else (hit.position as Vector3).y
	if BQSwimming.is_water(p):
		gy = maxf(gy, BQSwimming.SEA_Y)
	return gy
