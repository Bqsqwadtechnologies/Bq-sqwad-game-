extends Node
class_name BQParkour
## ROOFTOP RUNNING for every hero.
## - CLIMB (C / phone CLIMB, or JUMP while running into a tall wall): climb straight up a building.
## - At the top the hero pulls up onto the roof by themself (mantle).
## - Falling past a roof edge or ledge: the hero GRABS it and hangs. JUMP / CLIMB pulls up, DOWN (Z) / back drops.
## - Sprint + JUMP on a roof is a long jump to cross the gap to the next roof.
## - Landing from high up turns into a safety roll: no damage.

signal state_changed(state: String)

enum { NONE, CLIMB, HANG, MANTLE }

const CLIMB_SPEED := 5.0
const SPRINT_CLIMB_SPEED := 7.0
const REACH := 0.9             # how far in front of the chest a wall counts
const MIN_WALL := 1.6          # walls lower than this are just jumped over
const GRAB_UP := 1.1           # a ledge this far above the hands can be grabbed while falling
const MANTLE_TIME := 0.38
const ROOF_HEIGHT := 3.0       # above this a sprint jump becomes a long jump
const LONG_JUMP_UP := 1.25
const LONG_JUMP_FORWARD := 11.0
const ROLL_SPEED := 11.0       # landing faster than this rolls

var state := NONE
var wall_normal := Vector3.ZERO
var ledge_point := Vector3.ZERO
var _mantle_from := Vector3.ZERO
var _mantle_t := 0.0
var _regrab_block := 0.0
var _fall_speed := 0.0
var rolls := 0
var long_jumps := 0
var _long_air := false     # flying through the air after a long jump: momentum is kept

@onready var player: CharacterBody3D = get_parent() as CharacterBody3D

func _ready() -> void:
	BQAbilitySystem._ensure_input("climb", [KEY_C])

func state_name() -> String:
	return ["none", "climb", "hang", "mantle"][state]

func is_busy() -> bool:
	return state != NONE

func _set_state(s: int) -> void:
	if s == state:
		return
	if s != NONE:
		_long_air = false
	state = s
	state_changed.emit(state_name())
	match s:
		CLIMB: _anim("climb", 30.0)
		HANG: _anim("hang", 30.0)
		MANTLE: _anim("vault", MANTLE_TIME + 0.1)
		NONE: _anim_release()

func _abilities() -> Node:
	return player.get_node_or_null("AbilitySystem")

func _flying() -> bool:
	var a := _abilities()
	return a != null and bool(a.get("flying"))

func _forward() -> Vector3:
	var f := player.global_transform.basis.z
	f.y = 0.0
	return f.normalized()

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	q.collide_with_areas = false
	return player.get_world_3d().direct_space_state.intersect_ray(q)

## Wall right in front of the hero at this height above the feet (empty when there is none).
func wall_at(height: float, dir := Vector3.ZERO) -> Dictionary:
	var f := dir if dir != Vector3.ZERO else _forward()
	var from := player.global_position + Vector3.UP * height
	var hit := _ray(from, from + f * REACH)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.4:
		return {}
	if hit.collider is Node and (hit.collider as Node).is_in_group("enemies"):
		return {}
	return hit

## Top of the wall in front: the roof point the hero would pull up onto (or null).
func ledge_top(max_up: float) -> Variant:
	var f := -wall_normal if wall_normal != Vector3.ZERO else _forward()
	f.y = 0.0
	f = f.normalized()
	var start := player.global_position + Vector3.UP * (1.2 + max_up) + f * (REACH + 0.35)
	var hit := _ray(start, start + Vector3.DOWN * (max_up + 1.0))
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
		return null
	# room to stand up there
	var p: Vector3 = hit.position
	if not _ray(p + Vector3.UP * 0.1, p + Vector3.UP * 1.8).is_empty():
		return null
	return p

## A wall tall enough to climb is in front.
func near_wall() -> bool:
	return not _flying() and not wall_at(1.0).is_empty() and not wall_at(MIN_WALL).is_empty()

## What the phone CLIMB button should say right now ("" hides it).
func button_label() -> String:
	match state:
		HANG: return "UP"
		CLIMB: return "DROP"
		MANTLE: return ""
	return "CLIMB" if near_wall() else ""

func _input_dir() -> Vector3:
	var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if iv.length_squared() < 0.01:
		return Vector3.ZERO
	var yaw: float = player._control_yaw() if player.has_method("_control_yaw") else 0.0
	var forward := -Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	return (right * iv.x - forward * iv.y).normalized()

func start_climb() -> bool:
	if _flying() or state == MANTLE:
		return false
	var hit := wall_at(1.0)
	if hit.is_empty():
		return false
	wall_normal = hit.normal
	wall_normal.y = 0.0
	wall_normal = wall_normal.normalized()
	_face_wall()
	_set_state(CLIMB)
	_sfx("climb_grab")
	return true

func drop() -> void:
	if state == CLIMB or state == HANG:
		_set_state(NONE)
		player.velocity = wall_normal * 2.5 + Vector3.DOWN * 1.0
		player.global_position += wall_normal * 0.25
		_regrab_block = 0.6

func pull_up() -> void:
	var top = ledge_top(GRAB_UP + 1.2)
	if top == null:
		return
	ledge_point = top
	_mantle_from = player.global_position
	_mantle_t = 0.0
	player.velocity = Vector3.ZERO
	_set_state(MANTLE)
	_sfx("climb_mantle")

func _face_wall() -> void:
	player.rotation.y = atan2(-wall_normal.x, -wall_normal.z)

## Called first thing by the player every physics frame. True = parkour moved the hero this frame.
func handles(delta: float) -> bool:
	_regrab_block = maxf(0.0, _regrab_block - delta)
	var on_floor := player.is_on_floor()
	# safety roll on hard landings
	if not on_floor:
		_fall_speed = minf(_fall_speed, player.velocity.y)
	elif _fall_speed < -ROLL_SPEED and state == NONE:
		_roll()
		_fall_speed = 0.0
	else:
		_fall_speed = 0.0
	if _flying() or bool(player.get("in_vehicle")):
		if state != NONE:
			_set_state(NONE)
		return false
	match state:
		NONE:
			return _idle_checks(delta, on_floor)
		CLIMB:
			return _climb(delta)
		HANG:
			return _hang()
		MANTLE:
			return _mantle(delta)
	return false

func _idle_checks(_delta: float, on_floor: bool) -> bool:
	var dir := _input_dir()
	var into_wall := false
	if dir != Vector3.ZERO:
		var w := wall_at(1.0, dir)
		into_wall = not w.is_empty() and not wall_at(MIN_WALL, dir).is_empty() and dir.dot(-(w.normal as Vector3)) > 0.5
	if Input.is_action_just_pressed("climb") and near_wall():
		return start_climb()
	if Input.is_action_just_pressed("jump") and into_wall:
		player.rotation.y = atan2(dir.x, dir.z)
		return start_climb()
	# long jump off a roof while sprinting
	if on_floor and Input.is_action_just_pressed("jump") and player.global_position.y > ROOF_HEIGHT \
			and (Input.is_key_pressed(KEY_SHIFT) or Input.is_action_pressed("sprint")) and dir != Vector3.ZERO:
		long_jump(dir)
		return true
	# grab a ledge while falling past it
	if not on_floor and player.velocity.y < -1.0 and _regrab_block <= 0.0:
		var hand := wall_at(1.4)
		if not hand.is_empty():
			wall_normal = hand.normal
			wall_normal.y = 0.0
			wall_normal = wall_normal.normalized()
			var top = ledge_top(GRAB_UP)
			if top != null:
				ledge_point = top
				_face_wall()
				player.velocity = Vector3.ZERO
				# hands on the edge
				player.global_position.y = ledge_point.y - 1.9
				_long_air = false
				_set_state(HANG)
				_sfx("climb_grab")
				return true
	if _long_air:
		if on_floor and player.velocity.y <= 0.0:
			_long_air = false
			return false
		# keep the run-up speed across the gap, steer a little
		var g := float(player.get("gravity")) if player.get("gravity") != null else 20.0
		player.velocity.y -= g * _delta
		if dir != Vector3.ZERO:
			var hv := Vector3(player.velocity.x, 0, player.velocity.z)
			hv = hv.move_toward(dir * maxf(hv.length(), 6.0), 6.0 * _delta)
			player.velocity.x = hv.x
			player.velocity.z = hv.z
		player.move_and_slide()
		return true
	return false

func long_jump(dir: Vector3) -> void:
	var jv := float(player.get("jump_velocity")) if player.get("jump_velocity") != null else 8.0
	player.velocity = dir * LONG_JUMP_FORWARD + Vector3.UP * jv * LONG_JUMP_UP
	player.rotation.y = atan2(dir.x, dir.z)
	long_jumps += 1
	_long_air = true
	_anim("jump", 0.8)
	_sfx("climb_jump")
	player.move_and_slide()

func _climb(_delta: float) -> bool:
	if Input.is_action_just_pressed("descend") or Input.is_action_just_pressed("climb"):
		drop()
		return true
	if Input.is_action_just_pressed("jump") and ledge_top(GRAB_UP + 1.2) != null:
		pull_up()
		return true
	var chest := wall_at(1.0, -wall_normal)
	var head := wall_at(1.9, -wall_normal)
	if chest.is_empty() and head.is_empty():
		# wall ended under the hands: pull up or let go
		if ledge_top(GRAB_UP + 1.2) != null:
			pull_up()
		else:
			_set_state(NONE)
		return true
	if head.is_empty():
		if ledge_top(GRAB_UP + 1.2) != null:
			pull_up()
			return true
	var iv := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var sprint := Input.is_key_pressed(KEY_SHIFT) or Input.is_action_pressed("sprint")
	var up := (SPRINT_CLIMB_SPEED if sprint else CLIMB_SPEED)
	if iv.y > 0.5:
		up = -CLIMB_SPEED * 0.8          # holding back climbs down
	var side := wall_normal.cross(Vector3.UP).normalized() * iv.x * -2.0
	player.velocity = Vector3.UP * up + side - wall_normal * 1.0
	player.move_and_slide()
	if player.is_on_floor() and up < 0.0:
		_set_state(NONE)
	return true

func _hang() -> bool:
	player.velocity = Vector3.ZERO
	if Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("climb"):
		pull_up()
	elif Input.is_action_just_pressed("descend") or Input.get_vector("move_left", "move_right", "move_forward", "move_back").y > 0.6:
		drop()
	return true

func _mantle(delta: float) -> bool:
	_mantle_t += delta / MANTLE_TIME
	var t := clampf(_mantle_t, 0.0, 1.0)
	var target := ledge_point + Vector3.UP * 0.05
	# up first, then over the edge
	var up_pos := Vector3(_mantle_from.x, target.y + 0.3, _mantle_from.z)
	var p: Vector3
	if t < 0.6:
		p = _mantle_from.lerp(up_pos, t / 0.6)
	else:
		p = up_pos.lerp(target, (t - 0.6) / 0.4)
	player.global_position = p
	player.velocity = Vector3.ZERO
	if t >= 1.0:
		_set_state(NONE)
		_regrab_block = 0.4
	return true

func _roll() -> void:
	rolls += 1
	_anim("roll", 0.6)
	_sfx("climb_roll")

func _anim(action: String, hold: float) -> void:
	var pres := player.get_node_or_null("CharacterPresentation")
	if pres != null and pres.has_method("play_action_animation"):
		pres.play_action_animation(action, hold)

func _anim_release() -> void:
	var pres := player.get_node_or_null("CharacterPresentation")
	if pres != null and "_action_until_msec" in pres:
		pres._action_until_msec = 0

const SOUNDS := {"climb_grab": "cloth", "climb_mantle": "step_concrete", "climb_jump": "whoosh", "climb_roll": "cloth"}
func _sfx(event: String) -> void:
	var s := get_node_or_null("/root/BQSfx")
	if s != null and s.has_method("play"):
		s.play(String(SOUNDS.get(event, "cloth")), player.global_position, -2.0)
		if event == "climb_roll":
			s.play("step_concrete", player.global_position, 0.0)
