extends Node3D
class_name BQCityCar
## A car in Landly City any hero can use.
##   kind "rental" — parked, its owner stands beside it and names a price per minute; while the hero
##                   is inside and driving, the meter runs; stepping out stops it.
##   kind "taxi"   — a driver sits inside; the hero rides in the back to a chosen place, paying per
##                   second of the ride; "STOP" or arriving ends the ride and the meter.
## The body is solid (heroes can't walk through it) and the car stops at walls, buildings and people.
signal arrived(car: Node3D)

const MAX_SPEED := 30.0      # ~108 km/h
const REVERSE_SPEED := 8.0
const AUTO_SPEED := 13.0
const WORLD_MIN := -266.0   # west coast / north edge of the old city
const WORLD_MAX := 426.0    # batch 3: east strip to x = 430, south strip to z = -430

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
var hud: Node                 # BQDriveHUD while a hero drives (steer / gas / brake / handbrake)
var steer_angle := 0.0        # front-wheel angle (visual + turning)
var engine: AudioStreamPlayer3D
var horn: AudioStreamPlayer3D
var _front_wheels: Array = []
## CAR BODY DAMAGE (one damage table, BQDamage life "car" / "armoured_car"): 100 % body. Shots, blades,
## powers and blasts dent it; under 60 % it smokes, under 25 % it burns, at 0 it is a WRECK — the people
## inside are thrown out (city_interact listens to `wrecked`) and it can't be driven until it is towed and
## repaired (REPAIR_TIME). Tier 50: hunters' guns really damage escort cars (and the other way round).
signal body_damaged(life: float)
signal wrecked(car: Node3D)
const REPAIR_TIME := 75.0
var body_life := 100.0
var armoured := false
var is_wrecked := false
var auto_top := AUTO_SPEED      # top speed in "auto" (escort cars keep up with the car they follow)
var _smoke: CPUParticles3D
var _fire: CPUParticles3D
var _fire_light: OmniLight3D
var _scorch: StandardMaterial3D
var _repair_t := 0.0
## SHARED ONLINE CARS: a team mate's car drawn on this phone (kind/mode "remote"). It follows their phone;
## shots on it go to them (remote_player.take_body_damage), it never wrecks or drives here.
var remote_owner: Node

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
		var mi := m as Node3D
		if _local_xform(model, mi).origin.z > 0.0:
			_front_wheels.append(mi)
	_build_audio()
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
		hl.visible = false
		hl.shadow_enabled = false
		hl.position = Vector3(sx * width * 0.32, height * 0.38, length * 0.5)
		hl.rotation = Vector3(-0.08, PI, 0)
		add_child(hl)
		_lights.append(hl)
		var lens := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.3, 0.1, 0.04)
		lens.mesh = lm
		lens.position = Vector3(sx * width * 0.34, height * 0.4, length * 0.5 + 0.01)
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.9, 0.92, 0.95)
		lmat.emission_enabled = true
		lmat.emission = Color(1.0, 0.96, 0.85)
		lmat.emission_energy_multiplier = 0.15
		lens.material_override = lmat
		add_child(lens)
		_lens.append(lmat)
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
	_build_door()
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

## DOOR THAT OPENS: a door panel hinged at its front edge on the driver's side. Hidden while closed (the
## car model's own door shows); while a hero gets in or out it swings open and shut.
var door_hinge: Node3D
func _build_door() -> void:
	door_hinge = Node3D.new()
	door_hinge.name = "DoorHinge"
	var zf := 0.25 + 0.55 if kind == "rental" else -0.6 + 0.55
	door_hinge.position = Vector3(-width * 0.5 - 0.02, 0, zf)
	add_child(door_hinge)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = body_color()
	paint.metallic = 0.6
	paint.roughness = 0.3
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.12, 0.16, 0.75)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.8
	glass.roughness = 0.08
	for part in [[Vector3(0, height * 0.32, -0.55), Vector3(0.06, height * 0.42, 1.1), paint],
			[Vector3(0, height * 0.66, -0.58), Vector3(0.04, height * 0.26, 0.95), glass],
			[Vector3(-0.04, height * 0.47, -0.95), Vector3(0.04, 0.05, 0.2), paint]]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = part[1]
		m.mesh = b
		m.position = part[0]
		m.material_override = part[2]
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		door_hinge.add_child(m)
	door_hinge.visible = false

## The car's paint colour, read from its biggest material (falls back to silver).
func body_color() -> Color:
	var best := Color(0.62, 0.64, 0.68)
	var area := 0.0
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.get_parent() == door_hinge:
			continue
		var a := m.get_aabb().size
		var sz := a.x * a.z
		var mat := m.get_active_material(0) as BaseMaterial3D
		if mat != null and sz > area and mat.albedo_color.a > 0.9:
			area = sz
			best = mat.albedo_color
	return best

## Swings the door open (or shut). Returns the tween so a caller can wait for it.
func swing_door(open: bool, seconds := 0.35) -> Tween:
	if door_hinge == null:
		return null
	door_hinge.visible = true
	var t := door_hinge.create_tween()
	t.tween_property(door_hinge, "rotation:y", deg_to_rad(-68.0) if open else 0.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)
	if not open:
		t.tween_callback(func(): door_hinge.visible = false)
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null:
		sfx.play("door_close", global_position, -6.0)
	return t

func show_door(on: bool, text := "ENTER") -> void:
	door_marker.visible = on
	(door_marker.get_node("Label") as Label3D).text = text

## Where a hero stands to get in (driver's side for rentals, rear door for taxis).
func door_point() -> Vector3:
	return to_global(Vector3(-width * 0.5 - 0.9, 0, 0.25 if kind == "rental" else -0.6))

## Seat position (feet level) for the driver or the back-seat passenger.
func seat_point(passenger := false) -> Vector3:
	return seat_point_i(3 if passenger else 0)

## FOUR SEATS (like Free Fire / COD squads): 0 driver (front left), 1 front passenger, 2 rear left, 3 rear right.
## `occupants` = seat -> Node3D (the local hero, a bodyguard, or an online teammate's avatar).
const SEAT_COUNT := 4
const SEAT_NAMES := ["DRIVER", "FRONT SEAT", "BACK LEFT", "BACK RIGHT"]
var occupants := {}

func seat_local(i: int) -> Vector3:
	var sx := -0.36 if i % 2 == 0 else 0.36
	var sz := 0.15 if i < 2 else -0.75
	if kind == "taxi" and i == 3:
		sz = -0.75
	return Vector3(sx, 0.05, sz)

func seat_point_i(i: int) -> Vector3:
	return to_global(seat_local(clampi(i, 0, SEAT_COUNT - 1)))

## Where a hero stands to open the door of seat i (left doors for 0/2, right doors for 1/3).
func door_point_i(i: int) -> Vector3:
	var side := -1.0 if i % 2 == 0 else 1.0
	var z := 0.25 if i < 2 else -0.6
	return to_global(Vector3(side * (width * 0.5 + 0.9), 0, z))

func seat_taken(i: int) -> bool:
	return occupants.has(i) and is_instance_valid(occupants[i])

## First free seat, trying `prefer` first. -1 = the car is full.
func free_seat(prefer := 0) -> int:
	if not seat_taken(prefer):
		return prefer
	for i in SEAT_COUNT:
		if not seat_taken(i):
			return i
	return -1

func take_seat(i: int, who: Node3D) -> void:
	occupants[i] = who

func leave_seat(who: Node3D) -> void:
	for k in occupants.keys():
		if occupants[k] == who or not is_instance_valid(occupants[k]):
			occupants.erase(k)

func seat_of(who: Node3D) -> int:
	for k in occupants.keys():
		if occupants[k] == who:
			return int(k)
	return -1

func forward() -> Vector3:
	var f := global_transform.basis.z
	f.y = 0
	return f.normalized()

## Engine hum (pitch follows speed) and a horn, both generated (no audio files).
func _build_audio() -> void:
	engine = AudioStreamPlayer3D.new()
	engine.name = "Engine"
	engine.stream = _tone_loop(true)
	engine.volume_db = -80.0
	engine.max_distance = 40.0
	engine.unit_size = 6.0
	add_child(engine)
	horn = AudioStreamPlayer3D.new()
	horn.name = "Horn"
	horn.stream = _tone_loop(false)
	horn.volume_db = -2.0
	horn.max_distance = 60.0
	horn.unit_size = 10.0
	add_child(horn)

static func _tone_loop(is_engine: bool) -> AudioStreamWAV:
	var rate := 22050
	var n := rate if is_engine else int(rate * 0.6)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var v := 0.0
		if is_engine:
			lp += (rng.randf_range(-1, 1) - lp) * 0.05
			v = 0.35 * sin(TAU * 55.0 * t) + 0.2 * sin(TAU * 110.0 * t) + 0.08 * sin(TAU * 165.0 * t) + lp * 0.5
		else:
			var env := clampf(t * 40.0, 0.0, 1.0) * clampf((0.6 - t) * 20.0, 0.0, 1.0)
			v = env * 0.45 * (signf(sin(TAU * 415.0 * t)) * 0.4 + signf(sin(TAU * 523.0 * t)) * 0.4)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	if is_engine:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w

func honk() -> void:
	if horn != null and horn.is_inside_tree():
		horn.play()

func set_lights(on: bool) -> void:
	for l in _lights:
		(l as SpotLight3D).light_energy = 2.2 if on else 0.0
		(l as SpotLight3D).visible = on   # switched-off lights cost nothing (phones were slowed by dozens of them)
	for g in _lens:
		(g as StandardMaterial3D).emission_energy_multiplier = 3.5 if on else 0.15

## Headlights come on by themselves at night on every moving car (and on the car you drive).
var _lens: Array = []
var _night_t := 0.0
static var _day_night: Node
func _update_night_lights() -> void:
	if _day_night == null or not is_instance_valid(_day_night):
		var sc := get_tree().current_scene if is_inside_tree() else null
		_day_night = sc.get("day_night") if sc != null and "day_night" in sc else null
	var night: bool = _day_night != null and _day_night.has_method("is_night") and _day_night.is_night()
	set_lights(night and mode != "parked")

func drive_route(points: Array) -> void:
	path = points.duplicate()
	mode = "auto"
	_update_night_lights()

func park() -> void:
	mode = "parked"
	speed = 0.0
	path.clear()
	set_lights(false)

func _physics_process(delta: float) -> void:
	if is_wrecked:
		_repair_t -= delta
		if _repair_t <= 0.0:
			repair()
		return
	_night_t -= delta
	if _night_t <= 0.0:
		_night_t = 2.0 + randf()
		_update_night_lights()
	match mode:
		"drive":
			_player_drive(delta)
		"auto":
			_auto(delta)
	for w in _wheels:
		if is_instance_valid(w):
			(w as Node3D).rotate_object_local(Vector3.RIGHT, speed * delta / 0.36)
	if engine != null and engine.is_inside_tree():
		if mode != "parked" and not engine.playing:
			engine.play()
		elif mode == "parked" and engine.playing:
			engine.stop()
		engine.volume_db = -14.0 + 10.0 * clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)
		engine.pitch_scale = 0.7 + 1.5 * clampf(absf(speed) / MAX_SPEED, 0.0, 1.0)
	for fw in _front_wheels:
		if is_instance_valid(fw):
			var r := (fw as Node3D).rotation
			(fw as Node3D).rotation = Vector3(r.x, steer_angle, r.z)
	var pedal_brake := mode == "drive" and hud != null and float(hud.get("brake")) > 0.0 and speed > 0.5
	var braking := pedal_brake or (mode != "parked" and absf(speed) < 0.5)
	for mat in _brake:
		(mat as StandardMaterial3D).emission_energy_multiplier = 2.5 if braking else (0.8 if mode != "parked" else 0.2)
	if is_instance_valid(person) and kind == "taxi":
		person.global_transform = Transform3D(global_transform.basis.orthonormalized(), seat_point(false) + Vector3(0, -0.05, 0))

## Steering wheel + GAS + BRAKE from the drive HUD (or the keyboard / joystick when there is no HUD).
## BRAKE slows the car; held at a stop it reverses. SPACE is the handbrake.
func _player_drive(delta: float) -> void:
	var steer := 0.0
	var gas := 0.0
	var brk := 0.0
	var hand := false
	if hud != null and is_instance_valid(hud):
		steer = float(hud.get("steer"))
		gas = float(hud.get("gas"))
		brk = float(hud.get("brake"))
		hand = bool(hud.get("handbrake"))
	else:
		var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		steer = v.x
		gas = maxf(0.0, -v.y)
		brk = maxf(0.0, v.y)
	if hand:
		speed = move_toward(speed, 0.0, 30.0 * delta)
	elif gas > 0.05:
		# accelerate (faster at low speed, like a real car); pressing GAS while rolling back brakes first
		var accel := 9.0 if speed >= 0.0 else 22.0
		accel *= lerpf(1.3, 0.6, clampf(speed / MAX_SPEED, 0.0, 1.0))
		speed = move_toward(speed, MAX_SPEED * gas, accel * delta)
	elif brk > 0.05:
		if speed > 0.3:
			speed = move_toward(speed, 0.0, 26.0 * delta)
		else:
			speed = move_toward(speed, -REVERSE_SPEED, 6.0 * delta)
	else:
		speed = move_toward(speed, 0.0, 3.5 * delta)    # rolling resistance
	steer_angle = lerpf(steer_angle, -steer * 0.55, minf(1.0, delta * 8.0))
	if absf(speed) > 0.3:
		# bicycle model: turn rate = v / wheelbase * tan(angle), less grip at speed
		var wheelbase := maxf(2.4, length * 0.6)
		var turn := speed / wheelbase * tan(steer_angle) * lerpf(1.0, 0.55, clampf(absf(speed) / MAX_SPEED, 0.0, 1.0))
		rotation.y += turn * delta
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
	var top := auto_top if path.size() > 1 or to.length() > 14.0 else maxf(4.0, to.length())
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
	np.x = clampf(np.x, WORLD_MIN, WORLD_MAX)
	np.z = clampf(np.z, -WORLD_MAX, -WORLD_MIN)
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

# ------------------------------------------------------------------ body damage
func take_body_damage(amount: int, kind := "ballistic") -> void:
	if remote_owner != null:
		if is_instance_valid(remote_owner) and remote_owner.has_method("take_body_damage"):
			remote_owner.take_body_damage(amount, kind)
		return
	if is_wrecked or amount <= 0:
		return
	var pct := BQDamage.bomb_percent("car") if kind == "bomb" else BQDamage.percent(float(amount), "armoured_car" if armoured else "car", kind)
	apply_body_percent(pct)

func apply_body_percent(pct: float) -> void:
	if is_wrecked or pct <= 0.0:
		return
	body_life = maxf(0.0, body_life - pct)
	_hit_sparks()
	_show_damage()
	body_damaged.emit(body_life)
	if body_life <= 0.0:
		_wreck()

func _show_damage() -> void:
	if _scorch == null and model != null:
		_scorch = StandardMaterial3D.new()
		_scorch.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_scorch.albedo_color = Color(0.05, 0.04, 0.03, 0.0)
		_scorch.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for m in model.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_overlay = _scorch
	if _scorch != null:
		_scorch.albedo_color.a = clampf((100.0 - body_life) / 100.0, 0.0, 1.0) * 0.65
	if body_life < 60.0 and _smoke == null:
		_smoke = _particles(Color(0.35, 0.35, 0.37, 0.55), 1.4, 18)
	if body_life < 25.0 and _fire == null:
		_fire = _particles(Color(1.0, 0.45, 0.08, 0.9), 0.7, 26)
		_fire_light = OmniLight3D.new()
		_fire_light.light_color = Color(1.0, 0.5, 0.15)
		_fire_light.light_energy = 2.2
		_fire_light.omni_range = 5.0
		_fire_light.position = Vector3(0, height + 0.3, length * 0.32)
		add_child(_fire_light)

func _particles(col: Color, life: float, amount: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.position = Vector3(0, height * 0.85, length * 0.34)    # out of the bonnet
	p.direction = Vector3.UP
	p.spread = 18.0
	p.gravity = Vector3(0, 1.6, 0)
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = col
	mat.vertex_color_use_as_albedo = true
	q.material = mat
	p.mesh = q
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = g
	add_child(p)
	return p

func _hit_sparks() -> void:
	if not is_inside_tree():
		return
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null:
		sfx.call("play", "hit_metal", global_position + Vector3.UP * height * 0.6, -8.0)

func _wreck() -> void:
	is_wrecked = true
	_repair_t = REPAIR_TIME
	speed = 0.0
	mode = "parked"
	path.clear()
	set_lights(false)
	if engine != null:
		engine.stop()
	if _scorch != null:
		_scorch.albedo_color.a = 0.82
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null:
		sfx.call("play", "explosion", global_position, 0.0)
	if _fire == null:
		_show_damage()
	if _fire != null:
		_fire.amount = 40
	show_door(false)
	wrecked.emit(self)

## Towed and fixed: back to 100 % and drivable.
func repair() -> void:
	is_wrecked = false
	body_life = 100.0
	for n in [_smoke, _fire, _fire_light]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_smoke = null
	_fire = null
	_fire_light = null
	if _scorch != null:
		_scorch.albedo_color.a = 0.0
	body_damaged.emit(body_life)
