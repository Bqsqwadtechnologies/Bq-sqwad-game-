extends RefCounted
class_name BQAim
## MOBILE AIM (Jan 2027): one place for aim feel on touch.
##  * Aim sensitivity — its own speed while aiming (finger on FIRE / weapon button, or scoped), separate from the
##    normal camera sensitivity, so fine aim and fast turning can both be comfortable.
##  * Responsive look — quick swipes turn further (acceleration), slow drags stay precise.
##  * Aim assist Off / Light / Strong — how wide the auto-aim cone is and how hard the camera is pulled onto a
##    target while firing. Assist NEVER locks through walls (line-of-sight check).
## Settings > Controls writes these (game_settings.gd -> set_prefs); read from user://bq_sqwad_settings.cfg at start.

const SETTINGS_PATH := "user://bq_sqwad_settings.cfg"
const ASSIST_NAMES := ["Off", "Light", "Strong"]
const CONE_DOT := [0.996, 0.97, 0.94]        # auto-aim cone: ~5 / ~14 / ~20 degrees
const PULL_RATE := [0.0, 1.6, 3.4]           # rad/s camera pull onto the target while firing
const PULL_CONE := [1.0, 0.93, 0.88]

static var assist := 1
static var aim_sensitivity := 0.8
static var responsive := true
static var _loaded := false

static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		assist = clampi(int(cfg.get_value("controls", "aim_assist", 1)), 0, 2)
		aim_sensitivity = clampf(float(cfg.get_value("controls", "aim_sensitivity", 0.8)), 0.2, 2.5)
		responsive = bool(cfg.get_value("controls", "responsive_look", true))

static func set_prefs(p_assist: int, p_aim_sens: float, p_responsive: bool) -> void:
	_loaded = true
	assist = clampi(p_assist, 0, 2)
	aim_sensitivity = clampf(p_aim_sens, 0.2, 2.5)
	responsive = p_responsive

static func cone_dot() -> float:
	_load()
	return float(CONE_DOT[assist])

## multiplier for one touch drag: aim sensitivity while aiming, and acceleration on quick swipes
static func drag_mult(relative: Vector2, aiming: bool) -> float:
	_load()
	var m := aim_sensitivity if aiming else 1.0
	if responsive:
		# 0-6 px per event = precise (x1), a fast flick of 40+ px = up to x1.7
		m *= 1.0 + clampf((relative.length() - 6.0) / 48.0, 0.0, 0.7)
	return m

## clear line of fire from `from` to the target's chest (the shooter and the target are ignored)
static func has_los(shooter: CollisionObject3D, target: Node3D, from: Vector3) -> bool:
	if shooter == null or target == null or not shooter.is_inside_tree():
		return false
	var q := PhysicsRayQueryParameters3D.create(from, target.global_position + Vector3.UP * 1.0)
	var ex: Array[RID] = [shooter.get_rid()]
	if target is CollisionObject3D:
		ex.append((target as CollisionObject3D).get_rid())
	q.exclude = ex
	var hit := shooter.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	# hitting a part of the target (hitbox child) still counts as a clear shot
	var c := hit.get("collider") as Node
	return c != null and (c == target or target.is_ancestor_of(c))

## Called every frame while FIRE is held: turns the camera (and so the hero) a little towards the target
## the assist picked. Returns the yaw change applied (radians, for tests).
static func pull(player: Node3D, target: Node3D, delta: float) -> float:
	_load()
	if assist == 0 or player == null or target == null or not ("camera_yaw" in player):
		return 0.0
	var d := target.global_position - player.global_position
	d.y = 0.0
	if d.length() < 1.0:
		return 0.0
	var fwd := player.global_transform.basis.z
	fwd.y = 0.0
	if fwd.normalized().dot(d.normalized()) < float(PULL_CONE[assist]):
		return 0.0
	var want := atan2(d.x, d.z) - PI   # the hero faces camera_yaw + PI
	var diff := wrapf(want - float(player.camera_yaw), -PI, PI)
	var step := clampf(diff, -float(PULL_RATE[assist]) * delta, float(PULL_RATE[assist]) * delta)
	player.camera_yaw = float(player.camera_yaw) + step
	return step
