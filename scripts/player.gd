extends CharacterBody3D
class_name BQPlayer

signal movement_state_changed(moving: bool)
signal health_changed(current: int, maximum: int)
signal defeated
signal respawned
signal dashed

@export var move_speed := 7.0
@export var sprint_multiplier := 1.45
@export var acceleration := 26.0   # builds up speed like a person, not shoved
@export var deceleration := 30.0
@export var gravity := 20.0
@export var jump_velocity := 7.5
@export var turn_speed := 12.0
@export var max_health := 100
@export var respawn_delay := 2.5
@export var mouse_sensitivity := 0.003
var invert_look_y := false   # Settings > CONTROLS: INVERT CAMERA UP / DOWN
@export var dash_speed := 16.0
@export var dash_duration := 0.22
@export var dash_cooldown := 1.2
## Camera heading at spawn (degrees). 180 looks along +Z: from the spawn on Landly Avenue towards BQ Sqwad HQ.
@export var start_camera_yaw_deg := 180.0

var is_moving := false
var health := 100
var defeated_state := false
var spawn_position := Vector3.ZERO
## True while Ella rides in a hired car/helicopter/jet (scripts/ella_ops.gd): no damage, no control.
var in_vehicle := false
var spawn_rotation := Vector3.ZERO

# Camera: a side-on view from behind the hero (over the right shoulder). Players can rotate it any time; while
# moving it slowly swings back behind the hero. The only zoom is FACE ZOOM: while the hero is moving, the camera
# can swing round and close in on their face; it returns to the normal view as soon as they stop.
const CAMERA_DISTANCE := 4.4      # closer over-the-shoulder view: hero, street and buildings read bigger
const CAMERA_SIDE_ANGLE := 0.0   # the side view comes from the shoulder offset, so steering never drifts
const CAMERA_SHOULDER := 0.85
const FACE_DISTANCE := 1.15
var face_zoom := 0.0          # 0 normal view .. 1 full face close-up (eased)
var face_zoom_target := 0.0
var _look_idle := 10.0
var _move_yaw := 0.0          # steering stays relative to the normal view while the camera looks at the face
var _still_time := 0.0
var camera_pitch := -0.18
var camera_yaw := 0.0
var is_dragging_mouse := false

# Movement Polish (Coyote Time & Jump Buffer & Dash)
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var dash_timer := 0.0
var dash_cooldown_timer := 0.0
var dash_direction := Vector3.ZERO
var dash_speed_override := 0.0

@onready var ability_system: BQAbilitySystem = get_node_or_null("AbilitySystem")
@onready var camera_rig: SpringArm3D = get_node_or_null("CameraRig")
@onready var camera_3d: Camera3D = get_node_or_null("CameraRig/Camera3D")

func _ready() -> void:
	spawn_position = global_position
	spawn_rotation = rotation
	health = max_health

	floor_snap_length = 0.35
	if get_node_or_null("Swimming") == null:
		pass  # swimming removed with Landly City (no sea / lake / pools any more)
	if get_node_or_null("LifeRules") == null:
		var lr := BQLifeRules.new()   # one life + one hidden extra life; no refill (bq_life_rules.gd)
		lr.name = "LifeRules"
		add_child(lr)

	# Decouple camera rig from character mesh rotation for smooth third-person orbit
	if camera_rig != null:
		camera_rig.top_level = true
		camera_rig.add_excluded_object(get_rid())
		camera_rig.global_position = global_position + Vector3(0, 1.8, 0)
		camera_yaw = deg_to_rad(start_camera_yaw_deg)
		camera_pitch = -0.18
		camera_rig.rotation = Vector3(camera_pitch, camera_yaw, 0.0)

	var character_system := get_node_or_null("CharacterSystem") as BQCharacterSystem
	if character_system != null:
		character_system.character_changed.connect(_on_character_changed)
		_on_character_changed(character_system.get_active_character())
	health_changed.emit(health, max_health)

func _unhandled_input(event: InputEvent) -> void:
	if defeated_state:
		return

	# Mouse Look Controls (Right-click drag or captured mouse)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			is_dragging_mouse = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom_face(0.25)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom_face(-0.25)
	elif event is InputEventMagnifyGesture:
		zoom_face((event.factor - 1.0) * 1.5)
	elif event is InputEventMouseMotion and (is_dragging_mouse or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		_rotate_camera(event.relative)
	elif event is InputEventScreenDrag:
		_rotate_camera(event.relative)


## FACE ZOOM in (positive) or out (negative). Only works while the hero is moving.
## FIRE is held on foot with a gun (not a sword / fists): the hero aims along the camera.
func is_aiming_fire() -> bool:
	if in_vehicle or defeated_state or not InputMap.has_action("fire") or not Input.is_action_pressed("fire"):
		return false
	if ability_system != null and ability_system.has_method("aiming_weapon") and not ability_system.aiming_weapon():
		return false
	return true

func zoom_face(amount: float) -> void:
	if amount > 0.0 and not is_face_zoom_allowed():
		return
	face_zoom_target = clampf(face_zoom_target + amount, 0.0, 1.0)

func is_face_zoom_allowed() -> bool:
	return Vector2(velocity.x, velocity.z).length() > 0.6 and not defeated_state

func _rotate_camera(relative: Vector2) -> void:
	_look_idle = 0.0
	var sc := get_node_or_null("SniperScope")
	if sc != null and sc.has_method("look_multiplier"):
		relative *= sc.look_multiplier()
	camera_yaw -= relative.x * mouse_sensitivity
	camera_pitch = clampf(camera_pitch - relative.y * mouse_sensitivity * (-1.0 if invert_look_y else 1.0), deg_to_rad(-65.0), deg_to_rad(12.0))   # never low enough to film from under the ground
	if camera_rig != null:
		camera_rig.rotation = Vector3(camera_pitch, camera_yaw, 0.0)

func _process(delta: float) -> void:
	if camera_rig == null:
		return
	_look_idle += delta
	var moving := is_face_zoom_allowed()
	if Input.is_action_just_pressed("face_zoom"):
		zoom_face(-1.0 if face_zoom_target > 0.5 else 1.0)
	# face zoom only while moving: once the hero has stood still briefly, go back to the normal view
	_still_time = 0.0 if moving else _still_time + delta
	if _still_time > 0.3:
		face_zoom_target = 0.0
	if face_zoom <= 0.01 and face_zoom_target <= 0.0:
		_move_yaw = camera_yaw
	face_zoom = move_toward(face_zoom, face_zoom_target, delta * 2.2)
	var f := face_zoom * face_zoom * (3.0 - 2.0 * face_zoom)   # smoothstep
	# swing back behind the hero (slightly to the side) while moving, unless the player is turning the camera
	if face_zoom > 0.01:
		var front_yaw := rotation.y + deg_to_rad(20.0)
		camera_yaw = lerp_angle(camera_yaw, front_yaw, minf(1.0, delta * 6.0 * f))
		camera_pitch = lerpf(camera_pitch, -0.04, minf(1.0, delta * 5.0))
	elif is_aiming_fire():
		_look_idle = 0.0   # aiming: the player owns the camera
	elif moving and _look_idle > 1.5 and absf(Input.get_axis("move_left", "move_right")) < 0.5:
		var back_yaw := rotation.y + PI - CAMERA_SIDE_ANGLE
		camera_yaw = lerp_angle(camera_yaw, back_yaw, minf(1.0, delta * 1.8))
		camera_pitch = lerpf(camera_pitch, -0.2, minf(1.0, delta * 1.2))
	elif not moving and _look_idle > 3.0:
		# BEHIND THE HERO BY DEFAULT: standing still and not touching the camera, it settles behind again
		var rest_yaw := rotation.y + PI - CAMERA_SIDE_ANGLE
		camera_yaw = lerp_angle(camera_yaw, rest_yaw, minf(1.0, delta * 1.1))
		camera_pitch = lerpf(camera_pitch, -0.2, minf(1.0, delta * 0.9))
	camera_rig.rotation = Vector3(camera_pitch, camera_yaw, 0.0)
	var head := _head_height()
	camera_rig.global_position = global_position + Vector3(0, lerpf(1.8, head, f), 0)
	camera_rig.spring_length = lerpf(CAMERA_DISTANCE, FACE_DISTANCE, f)
	_camera_guard()
	if camera_3d != null:
		camera_3d.h_offset = lerpf(CAMERA_SHOULDER, 0.0, f)
		camera_3d.rotation.x = lerpf(deg_to_rad(-10.0), 0.0, f)
		_update_face_focus(f)
	# SNIPER SCOPE: camera moves to the hero's eye, the hero faces where the scope looks
	var scope := get_node_or_null("SniperScope")
	if scope != null and float(scope.zoom) > 0.0:
		var z: float = scope.zoom
		camera_rig.global_position = camera_rig.global_position.lerp(global_position + Vector3(0, head, 0), z)
		camera_rig.spring_length = lerpf(camera_rig.spring_length, 0.05, z)
		if camera_3d != null:
			camera_3d.h_offset = lerpf(camera_3d.h_offset, 0.0, z)
			camera_3d.rotation.x = lerpf(camera_3d.rotation.x, 0.0, z)
		if scope.scoped:
			rotation.y = lerp_angle(rotation.y, camera_yaw + PI, minf(1.0, delta * 12.0))

## CAMERA GUARD: the camera stops in front of walls and buildings and never goes under the ground.
## People and cars walking past don't make it jump in (only solid scenery counts).
func _camera_guard() -> void:
	if not is_inside_tree() or camera_rig == null:
		return
	camera_rig.collision_mask = 0   # this guard replaces the spring arm's own check
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var from := camera_rig.global_position
	var dir := camera_rig.global_transform.basis.z.normalized()
	var want := camera_rig.spring_length
	var excl: Array[RID] = [get_rid()]
	for i in 4:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * (want + 0.3), 1, excl)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		var col: Object = hit.get("collider")
		if col is CharacterBody3D or col is RigidBody3D or col is Area3D:
			excl.append(hit["rid"])
			continue
		want = maxf(0.35, from.distance_to(hit["position"]) - 0.3)
		break
	# 24 Dec: a thin ray slipped past wall edges and the shoulder offset put the lens inside walls. Sweep a
	# 0.25 m ball along the arm, from the centre AND from the shoulder side, and keep the shorter length.
	if _cam_ball == null:
		_cam_ball = SphereShape3D.new()
		_cam_ball.radius = 0.25
	var side := camera_rig.global_transform.basis.x.normalized() * (camera_3d.h_offset if camera_3d != null else 0.0)
	for start in [from, from + side]:
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = _cam_ball
		sq.transform = Transform3D(Basis(), start)
		sq.motion = dir * want
		sq.collision_mask = 1
		sq.exclude = excl
		for tries in 3:
			var frac := space.cast_motion(sq)
			if frac.size() == 0 or frac[0] >= 1.0:
				break
			sq.transform = Transform3D(Basis(), start + dir * want * frac[1])
			var info := space.get_rest_info(sq)
			var who := instance_from_id(int(info.get("collider_id", 0))) if not info.is_empty() else null
			sq.transform = Transform3D(Basis(), start)
			if who is CharacterBody3D or who is RigidBody3D or who is Area3D:
				excl.append(info["rid"])   # people / cars passing by: look through them
				sq.exclude = excl
				continue
			want = maxf(0.35, want * frac[0] - 0.05)
			break
	# ease back out after an obstacle (snapping out made the view jump); snap in at once
	if want < _cam_len:
		_cam_len = want
	else:
		_cam_len = lerpf(_cam_len, want, 0.12)
	want = _cam_len
	# floor: keep the lens at least 0.4 m above whatever ground is under it
	var cam := from + dir * want
	var dq := PhysicsRayQueryParameters3D.create(Vector3(cam.x, from.y, cam.z), Vector3(cam.x, cam.y - 1.0, cam.z), 1, excl)
	var dh := space.intersect_ray(dq)
	if not dh.is_empty() and dir.y < -0.01:
		var floor_y: float = (dh["position"] as Vector3).y + 0.4
		if cam.y < floor_y:
			want = clampf((from.y - floor_y) / -dir.y, 0.35, want)
	camera_rig.spring_length = want

var _head_cache := 1.55
var _cam_ball: SphereShape3D
var _cam_len := 5.0
var _head_cache_at := -1.0

## Eye level of the current hero's model (falls back to 1.55 m). Measured twice a second, not every
## frame (going through every mesh each frame was slowing phones down).
func _head_height() -> float:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _head_cache_at < 0.5:
		return _head_cache
	_head_cache_at = now
	_head_cache = _measure_head()
	return _head_cache

func _measure_head() -> float:
	var pres := get_node_or_null("CharacterPresentation")
	if pres != null and pres.get("imported_model") != null and is_instance_valid(pres.imported_model):
		var top := -INF
		for mi in pres.imported_model.find_children("*", "MeshInstance3D", true, false):
			top = maxf(top, (mi.global_transform * mi.get_aabb()).end.y)
		if top > -INF:
			return top - global_position.y - 0.13
	return 1.55

func _physics_process(delta: float) -> void:
	if defeated_state:
		velocity = Vector3.ZERO
		return

	# Button presses are read here (not in _unhandled_input) so on-screen buttons, which the GUI consumes, work too.
	if Input.is_action_just_pressed("jump"):
		jump_buffer_timer = 0.15
	if Input.is_action_just_pressed("dash"):
		_trigger_dash()

	# Update timers
	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer -= delta
	if jump_buffer_timer > 0.0:
		jump_buffer_timer -= delta

	# Ground check & Coyote Timer
	if is_on_floor():
		coyote_timer = 0.15
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)

	# ROOFTOP RUNNING: climbing, hanging on ledges, pulling up, long jumps and safety rolls
	var parkour := get_node_or_null("Parkour")
	if parkour != null and dash_timer <= 0.0 and parkour.handles(delta):
		jump_buffer_timer = 0.0
		return

	# SWIMMING: in the sea / harbour the hero swims (BQSwimming) instead of sinking
	var swimming := get_node_or_null("Swimming")
	if swimming != null and swimming.handles(delta):
		jump_buffer_timer = 0.0
		dash_timer = 0.0
		return

	# Handle Active Dash Burst
	if dash_timer > 0.0:
		dash_timer -= delta
		var burst_speed := dash_speed_override if dash_speed_override > 0.0 else dash_speed
		velocity.x = dash_direction.x * burst_speed
		velocity.z = dash_direction.z * burst_speed
		if dash_timer <= 0.0:
			dash_speed_override = 0.0
		move_and_slide()
		return

	# Camera-Relative Movement Direction
	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3.ZERO

	if input_vector.length_squared() > 0.01:
		# Calculate heading based on current camera rotation
		var cam_yaw := _control_yaw()
		var forward := -Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
		var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
		direction = (right * input_vector.x - forward * input_vector.y).normalized()
		if has_meta("auto_walk"):
			remove_meta("auto_walk")   # the stick takes over from a tap-to-board walk
	elif has_meta("auto_walk"):
		# TAP-TO-BOARD (scripts/bq_board_button.gd): walk by itself to a vehicle door
		var aw: Vector3 = get_meta("auto_walk")
		var to_aw := Vector3(aw.x - global_position.x, 0.0, aw.z - global_position.z)
		if to_aw.length() > 0.35:
			direction = to_aw.normalized()

	var character_system := get_node_or_null("CharacterSystem") as BQCharacterSystem
	var character := character_system.get_active_character() if character_system != null else {}
	var character_speed := float(character.get("speed", move_speed))

	# Sprint check (Shift key or sprint action)
	var sprinting := Input.is_action_pressed("sprint")
	var target_speed := character_speed * (sprint_multiplier if sprinting else 1.0)
	if ability_system != null:
		target_speed *= ability_system.speed_multiplier()
		if ability_system.flying:
			target_speed *= 1.5
	var star_kit := get_node_or_null("StarKit")
	if star_kit != null and star_kit.has_method("speed_multiplier"):
		target_speed *= star_kit.speed_multiplier()
	if has_meta("carry_speed"):
		target_speed *= float(get_meta("carry_speed"))   # Tier 48: carrying a gold crate
	if String(character.get("id", "")) == "goodshina" and ability_system != null and ability_system.has_method("gs_level"):
		target_speed *= BQGoodshinaCatalog.speed_multiplier(ability_system.gs_level("gs_up_agility"))
	if has_meta("auto_walk") and input_vector.length_squared() <= 0.01:
		var aw2: Vector3 = get_meta("auto_walk")
		if Vector2(aw2.x - global_position.x, aw2.z - global_position.z).length() > 6.0:
			target_speed *= sprint_multiplier   # jog when the vehicle is still far away
	var target_velocity := direction * target_speed

	# Smooth Acceleration and Inertial Deceleration
	var current_accel := acceleration if direction.length_squared() > 0.01 else deceleration
	velocity.x = move_toward(velocity.x, target_velocity.x, current_accel * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, current_accel * delta)

	# Flying Ability Override or Gravity
	if ability_system != null and ability_system.flying:
		# JUMP climbs, DOWN (Z) descends; touching the ground while descending lands Star.
		if Input.is_action_pressed("jump"):
			velocity.y = move_toward(velocity.y, 7.5, 30.0 * delta)
		elif Input.is_action_pressed("descend"):
			velocity.y = move_toward(velocity.y, -7.5, 30.0 * delta)
			if is_on_floor():
				ability_system.land()
		else:
			velocity.y = move_toward(velocity.y, 0.0, 14.0 * delta)
		if global_position.y > 120.0 and velocity.y > 0.0:
			velocity.y = 0.0
	elif not is_on_floor():
		# falls faster than it rises: a real jump arc with a firm landing, not floating down like paper
		velocity.y -= gravity * (1.7 if velocity.y < 0.0 else 1.0) * delta
		# Variable Jump Height (cutting jump height on release)
		if Input.is_action_just_released("jump") and velocity.y > 2.0:
			velocity.y *= 0.55
	elif jump_buffer_timer > 0.0 or (coyote_timer > 0.0 and Input.is_action_just_pressed("jump")):
		velocity.y = jump_velocity
		coyote_timer = 0.0
		jump_buffer_timer = 0.0
	else:
		velocity.y = 0.0

	# Facing Orientation
	var moving_now := direction.length_squared() > 0.01
	if moving_now != is_moving:
		is_moving = moving_now
		movement_state_changed.emit(is_moving)

	if is_aiming_fire():
		# HOLD FIRE = AIM: the hero turns to where the camera looks (drag the screen while holding FIRE to
		# turn the aim) and strafes instead of turning to the move direction.
		rotation.y = lerp_angle(rotation.y, camera_yaw + PI, minf(1.0, delta * 14.0))
	elif moving_now:
		var target_rotation := atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, target_rotation, min(1.0, turn_speed * delta))

	move_and_slide()

func _trigger_dash() -> void:
	if dash_cooldown_timer > 0.0 or defeated_state:
		return
	# Goodshina's dash is Teleportation: she blinks instead of rolling.
	var abilities := get_node_or_null("AbilitySystem")
	var system := get_node_or_null("CharacterSystem")
	if abilities != null and system != null and String(system.get_active_character().get("id", "")) == "goodshina":
		abilities.teleport_blink()  # it has its own 1.2 s recharge
		return
	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input_vector.length_squared() > 0.01:
		var cam_yaw := _control_yaw()
		var forward := -Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
		var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
		dash_direction = (right * input_vector.x - forward * input_vector.y).normalized()
	else:
		dash_direction = transform.basis.z.normalized()  # hero model faces +Z

	dash_speed_override = 0.0
	dash_timer = dash_duration
	dash_cooldown_timer = dash_cooldown
	dashed.emit()

## Short forward burst used by super speed (keeps the hero's facing).
func burst_forward(speed: float, duration: float) -> void:
	dash_direction = transform.basis.z.normalized()
	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input_vector.length_squared() > 0.01:
		var forward := -Vector3(sin(_control_yaw()), 0.0, cos(_control_yaw()))
		var right := Vector3(cos(_control_yaw()), 0.0, -sin(_control_yaw()))
		dash_direction = (right * input_vector.x - forward * input_vector.y).normalized()
	dash_speed_override = speed
	dash_timer = duration

func take_damage(amount: int) -> void:
	if defeated_state or amount <= 0:
		return
	if ability_system != null and ability_system.invulnerable:
		return
	if in_vehicle:
		# inside a car the CAR BODY takes the shot (dents, smoke, fire — BQCityCar.take_body_damage);
		# a wrecked car throws the hero out (city_interact). Helicopters stay bullet-proof.
		var car = get_meta("bq_car") if has_meta("bq_car") else null
		if car != null and is_instance_valid(car) and car.has_method("take_body_damage"):
			car.take_body_damage(amount, "ballistic")
		return
	var state := get_node_or_null("/root/BQGameState")
	var cs := get_node_or_null("CharacterSystem")
	if state != null and cs != null and String(cs.get_active_character().get("id", "")) == "ella" and state.has_method("has_tech") and state.has_tech("shield"):
		amount = maxi(1, int(round(amount * 0.67)))   # Personal Shield Emitter (Ella's STORE)
	if state != null and cs != null and String(cs.get_active_character().get("id", "")) == "goodshina" and state.has_method("gs_level"):
		amount = maxi(1, int(round(amount * BQGoodshinaCatalog.damage_taken_multiplier(state.gs_level("gs_up_agility")))))   # GOODSHINA STORE
	var kit := get_node_or_null("EPKit")
	if kit != null and kit.has_method("damage_taken_multiplier"):
		amount = maxi(1, int(round(amount * kit.damage_taken_multiplier())))
	var zk := get_node_or_null("ZikingKit")
	if zk != null and zk.has_method("damage_taken_multiplier"):
		amount = maxi(1, int(round(amount * zk.damage_taken_multiplier())))
	var sk := get_node_or_null("StarKit")
	if sk != null and sk.has_method("damage_taken_multiplier"):
		amount = maxi(1, int(round(amount * sk.damage_taken_multiplier())))
	var ar := get_node_or_null("HeroArsenal")
	if ar != null and ar.has_method("damage_taken_multiplier"):
		amount = int(round(amount * ar.damage_taken_multiplier()))   # weapon shields (Guardian, Crown, Firewall)
		if amount <= 0:
			return
		if health - amount <= 0 and ar.has_method("try_phoenix_revive") and ar.try_phoenix_revive():
			health = maxi(1, max_health / 2)   # Phoenix Blades bring Star back once
			health_changed.emit(health, max_health)
			return
	health = max(0, health - amount)
	health_changed.emit(health, max_health)
	BQGameSettings.vibrate(350 if health == 0 else clampi(25 + amount, 30, 90))
	if health == 0:
		defeated_state = true
		velocity = Vector3.ZERO
		defeated.emit()
		_respawn_after_delay()

func heal(amount: int) -> void:
	if defeated_state or amount <= 0:
		return
	health = min(max_health, health + amount)
	health_changed.emit(health, max_health)

func reset_health() -> void:
	defeated_state = false
	health = max_health
	health_changed.emit(health, max_health)

func _respawn_after_delay() -> void:
	# While the REVIVE offer is on screen the player gets longer to decide (see scripts/ep_kit.gd).
	var kit := get_node_or_null("EPKit")
	var wait := respawn_delay
	if kit != null and kit.has_method("is_revive_offered"):
		await get_tree().process_frame
		if kit.is_revive_offered():
			wait = kit.revive_window
	await get_tree().create_timer(wait).timeout
	if not is_instance_valid(self) or not defeated_state:
		return  # revived in the meantime
	var lr := get_node_or_null("LifeRules")
	if lr != null:
		if not lr.use_extra_life():
			return   # no extra life: GAME OVER (BQLifeRules shows the screen); the hero stays down
		velocity = Vector3.ZERO   # extra life: back up on the spot
		defeated_state = false
		health = max_health
		health_changed.emit(health, max_health)
		respawned.emit()
		return
	global_position = spawn_position
	rotation = spawn_rotation
	velocity = Vector3.ZERO
	defeated_state = false
	health = max_health
	health_changed.emit(health, max_health)
	respawned.emit()

## Revive with coins: back up on the spot with full health.
func revive_here() -> void:
	if not defeated_state:
		return
	defeated_state = false
	velocity = Vector3.ZERO
	health = max_health
	health_changed.emit(health, max_health)
	respawned.emit()

## EP's TOUGHNESS boosts from EP STORE raise his maximum health.
func apply_ep_health_boosts() -> void:
	var system := get_node_or_null("CharacterSystem")
	if system == null or String(system.get_active_character().get("id", "")) != "ep":
		return
	var state := get_node_or_null("/root/BQGameState")
	var boosts := int(state.get("ep_health_boosts")) if state != null else 0
	var base := int(system.get_active_character().get("health", 100))
	var extra := base + boosts * 25 - max_health
	max_health = base + boosts * 25
	if extra > 0:
		health = mini(max_health, health + extra)
	health_changed.emit(health, max_health)

func _on_character_changed(character: Dictionary) -> void:
	max_health = int(character.get("health", 100))
	if String(character.get("id", "")) == "ep":
		var state := get_node_or_null("/root/BQGameState")
		if state != null:
			max_health += int(state.get("ep_health_boosts")) * 25
	health = max_health
	defeated_state = false
	health_changed.emit(health, max_health)

func set_character_visibility(visible_state: bool) -> void:
	for child in get_children():
		if child is MeshInstance3D or (child is Node3D and child.name == "CharacterVisual"):
			child.visible = visible_state
	var visual := get_node_or_null("CharacterVisual")
	if visual != null:
		visual.visible = visible_state

## World direction the player is steering in (camera-relative), or zero when not moving.
func get_move_direction() -> Vector3:
	var input_vector := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input_vector.length_squared() < 0.01:
		return Vector3.ZERO
	var cam_yaw := _control_yaw()
	var forward := -Vector3(sin(cam_yaw), 0.0, cos(cam_yaw))
	var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	return (right * input_vector.x - forward * input_vector.y).normalized()

func _control_yaw() -> float:
	if camera_rig == null:
		return rotation.y
	return _move_yaw if (face_zoom > 0.01 or face_zoom_target > 0.0) else camera_yaw


## FACE ZOOM / close-ups: the background softly goes out of focus so the hero stands out (cinematic look).
## Vulkan renderers only (PC Forward+ and phone Mobile); the battery-saver renderer skips it.
var _focus_attr: CameraAttributesPractical
func _update_face_focus(f: float) -> void:
	if camera_3d == null or str(RenderingServer.get_current_rendering_method()) == "gl_compatibility":
		return
	if _focus_attr == null:
		if f <= 0.02:
			return
		_focus_attr = CameraAttributesPractical.new()
		camera_3d.attributes = _focus_attr
	_focus_attr.dof_blur_far_enabled = f > 0.02
	_focus_attr.dof_blur_far_distance = FACE_DISTANCE + 2.5
	_focus_attr.dof_blur_far_transition = 6.0
	_focus_attr.dof_blur_amount = 0.07 * f
