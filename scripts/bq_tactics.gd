extends RefCounted
class_name BQTactics
## ENEMY TACTICS (Jan 2027): cover, flanking and difficulty for the open-world gang AI (enemy_prototype.gd).
##  * COVER  — a gunman who was just hit, is reloading or is hurt looks for a spot a few metres away where a wall
##             / car / crate blocks the hero's line of fire, runs there, waits, then PEEKS out to shoot.
##  * FLANK  — gang members fighting the same hero share out angles (front, left, right, behind...) so they
##             spread round him instead of queueing in one line; melee fighters close in from the side.
##  * SKILL  — Settings > Enemy difficulty (Easy / Normal / Hard) x the mission tier: reaction time before the
##             first shot, aim spread, how often they take cover, how many flank, burst length.
## Phone cost: cover searches are capped to SEARCHES_PER_FRAME for the whole city (<= 32 short rays each).

const SETTINGS_PATH := "user://bq_sqwad_settings.cfg"
const DIFFICULTY_NAMES := ["Easy", "Normal", "Hard"]
const DIFFICULTY_MULT := [0.7, 1.0, 1.35]
const SEARCHES_PER_FRAME := 2
const FLANK_ANGLES := [0.0, 1.15, -1.15, 2.3, -2.3, 0.6, -0.6, PI]

static var _budget_frame := -1
static var _budget := 0
static var _difficulty := -1

static func difficulty_index() -> int:
	if _difficulty < 0:
		var cfg := ConfigFile.new()
		_difficulty = 1
		if cfg.load(SETTINGS_PATH) == OK:
			_difficulty = clampi(int(cfg.get_value("gameplay", "difficulty", 1)), 0, 2)
	return _difficulty

static func set_difficulty(i: int) -> void:
	_difficulty = clampi(i, 0, 2)

## 0.5 (easy, low tier) ... ~1.8 (hard, top tier). 1.0 = normal difficulty on an ordinary mission.
static func skill(enemy: Node) -> float:
	var tier := 1.0
	if enemy != null and enemy.has_meta("tier_health"):
		tier = clampf(float(enemy.get_meta("tier_health")), 0.6, 2.5)
	var s := float(DIFFICULTY_MULT[difficulty_index()]) * (0.8 + 0.2 * tier)
	if enemy != null and str(enemy.get("enemy_type")) in ["elite_guard", "boss"]:
		s *= 1.15
	return clampf(s, 0.45, 1.9)

## seconds a gunman needs after first seeing the hero before his first shot
static func reaction_time(s: float) -> float:
	return clampf(1.1 / s, 0.35, 2.0)

## chance a gunman looks for cover when the moment comes
static func cover_chance(s: float) -> float:
	return clampf(0.35 + 0.35 * s, 0.3, 0.95)

## share of a squad that is sent round the side
static func flank_share(s: float) -> float:
	return clampf(0.25 + 0.3 * s, 0.2, 0.8)

## aim spread in metres at `dist`, larger when the target is moving fast
static func aim_spread(s: float, dist: float, target_speed: float) -> float:
	return (0.02 * dist + 0.09 * target_speed) / s

static func take_budget() -> bool:
	var f := Engine.get_physics_frames()
	if f != _budget_frame:
		_budget_frame = f
		_budget = SEARCHES_PER_FRAME
	if _budget <= 0:
		return false
	_budget -= 1
	return true

## Flank angle for this enemy: engaged enemies on the same target are ordered by instance id and take the next
## slot; only the first `flank_share` of the squad flanks, the rest push straight in (angle 0).
static func flank_angle(enemy: Node3D, target: Node3D) -> float:
	if enemy == null or target == null:
		return 0.0
	var squad: Array = []
	for e in enemy.get_tree().get_nodes_in_group("bq_engaged"):
		if is_instance_valid(e) and e.get("target") == target:
			squad.append(e.get_instance_id())
	if squad.size() <= 1:
		return 0.0
	squad.sort()
	var i := squad.find(enemy.get_instance_id())
	if i < 0:
		return 0.0
	var flankers := int(ceil(squad.size() * flank_share(skill(enemy))))
	if i == 0 or i > flankers:
		return 0.0
	return float(FLANK_ANGLES[i % FLANK_ANGLES.size()])

## One step of a flanking run: circle round the target at `radius` towards the side `flank_dir` points to.
## Returns the flat direction to move in, or Vector3.ZERO once the enemy is on his side (then he attacks).
static func flank_step(pos: Vector3, target_pos: Vector3, flank_dir: Vector3, radius: float) -> Vector3:
	var rel := pos - target_pos
	rel.y = 0.0
	var dist := rel.length()
	if dist < 0.1:
		return Vector3.ZERO
	var diff := wrapf(atan2(flank_dir.x, flank_dir.z) - atan2(rel.x, rel.z), -PI, PI)
	if absf(diff) < 0.35:
		return Vector3.ZERO
	var r := clampf(dist, radius, radius + 4.0) if dist > radius else radius
	var next := target_pos + (rel / dist).rotated(Vector3.UP, signf(diff) * minf(absf(diff), 0.6)) * r
	var d := next - pos
	d.y = 0.0
	return d.normalized() if d.length() > 0.05 else Vector3.ZERO

## Look for cover near `enemy` against `threat`: a point within `radius` that the enemy can run to in a straight
## line and where a solid object blocks the threat's line of fire to chest height. Returns Vector3.INF if none.
static func find_cover(enemy: CharacterBody3D, threat: Node3D, radius := 9.0) -> Vector3:
	if enemy == null or threat == null or not enemy.is_inside_tree():
		return Vector3.INF
	var space := enemy.get_world_3d().direct_space_state
	var eye := threat.global_position + Vector3.UP * 1.5
	var away := enemy.global_position - threat.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.BACK
	var ex: Array = [enemy.get_rid()]
	if threat is CollisionObject3D:
		ex.append((threat as CollisionObject3D).get_rid())
	var best := Vector3.INF
	var best_d := INF
	for k in 20:
		# ring of candidate spots round the enemy (two distances), never towards the threat
		var th := float(k % 10) * TAU / 10.0
		var dir := Vector3(sin(th), 0.0, cos(th))
		if dir.dot(-away) > 0.6:
			continue
		var p := enemy.global_position + dir * (radius * (0.4 if k < 10 else 0.8))
		# 1. the threat cannot see the spot at chest height (something solid in between, close to the spot)
		var q := PhysicsRayQueryParameters3D.create(eye, p + Vector3.UP * 1.0)
		q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty():
			continue
		var blocker_to_spot := (h.position as Vector3).distance_to(p + Vector3.UP * 1.0)
		if blocker_to_spot > 5.0 or blocker_to_spot < 0.4:
			continue
		# 2. the enemy can run there in a straight line
		var q2 := PhysicsRayQueryParameters3D.create(enemy.global_position + Vector3.UP * 0.6, p + Vector3.UP * 0.6)
		q2.exclude = ex
		if not space.intersect_ray(q2).is_empty():
			continue
		if BQSafeZone.contains(p, 2.0):
			continue
		var d := enemy.global_position.distance_to(p)
		if d < best_d:
			best_d = d
			best = p
	return best
