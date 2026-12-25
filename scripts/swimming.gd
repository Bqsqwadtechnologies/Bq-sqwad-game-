extends Node
class_name BQSwimming
## SWIMMING for every hero.
## Walk or fall into the sea (west of the seawall) or the harbour and the hero swims instead of sinking:
## - standing still: treads water, head and shoulders above the surface
## - moving: front crawl, the hero lies flat on the water (sprint swims faster)
## - swimming into a quay, pier or low wall: the hero pulls themself out onto it (or press JUMP there)
## Splash on entry, stroke sounds, ripples around the hero. A sea floor stops anything (cars, props)
## from falling forever.
## CENTRAL PARK LAKE (25 Dec): walk off the bank into the lake and the hero sinks in and swims too. The lake
## floor stays solid for cars, people and bullets (no dug basin, no new collision): the hero's BODY stays on
## the lake bed while the MODEL is lowered ("sink") so only head and shoulders show above the water. Swimming
## into the rim (or JUMP near it) climbs out onto the nearest bank (BQPaddleRide.shore_point).

signal entered_water
signal left_water

const SEA_Y := -0.4               # sea surface height (LandlyExpansion "sea" meshes)
const TREAD_DEPTH := 1.32         # feet this far below the surface while treading (shoulders out)
const SWIM_DEPTH := 1.08          # lying flat: body just under the surface
const ENTER_DEPTH := 0.9          # feet this deep = swimming
const SWIM_SPEED := 3.4
const SPRINT_SWIM_SPEED := 5.6
const PIVOT := Vector3(0, 1.0, 0) # the body tips forward around the hips
const FLAT_PITCH := deg_to_rad(78.0)
const CLIMB_OUT_MAX := 2.3        # highest quay edge (above the water) the hero can pull up onto
const CLIMB_TIME := 0.55
const LAKE_Y := 0.18              # Central Park lake surface (landly_batch3 lake discs)
## VILLA POOLS (25 Dec): the 9 villa pools (BQPhotoDistricts.VILLAS, glowing water at local (4.5, -6), 7.4 x 3.4 m)
## swim the same way as the lake: body on the flat ground, model sunk in, climb out over the nearest edge.
const POOL_Y := 0.26
const POOL_C := Vector2(4.5, -6.0)
const POOL_HALF := Vector2(3.7, 1.7)
const LAKE_IN := 0.9              # this far inside the rim = deep enough to swim
const LAKE_OUT := 0.35            # swimming closer than this to the rim = climb out onto the bank

var swimming := false
var moving := false
var times_entered := 0
var climb_outs := 0
var _pitch := 0.0
var _stroke_t := 0.0
var _climb_t := -1.0
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _ripples: Node3D
var _ripple_rings: Array[MeshInstance3D] = []
var _ripple_t := 0.0
## SPLASH POLISH (24 Dec): ONE reused spray emitter (no new nodes per stroke - phone friendly) puffs at the
## leading hand on every stroke, a sprint leaves a white wake behind, and climbing out drips water.
## Skipped while BQPerfGuard has cut quality (scale < 0.6).
var _spray: CPUParticles3D
var spray_puffs := 0
static var _drop_mesh: SphereMesh
## lake swimming: how far the model is lowered below the body (m), and whether we swim in the park lake
var in_lake := false
var lake_entries := 0
var pool_entries := 0
var _sink := 0.0
var _sink_from := 0.0

@onready var player: CharacterBody3D = get_parent() as CharacterBody3D

## Water surface height at x/z, or NAN on dry land.
## Sea: everything west of the seawall (x < -240). Harbour: west of the quay (x < -165) south of z = -165.
static func water_level_at(p: Vector3) -> float:
	if p.x < -240.0 or (p.x < -165.0 and p.z < -165.0):
		return SEA_Y
	if is_lake(p):
		return LAKE_Y
	if pool_at(p) >= 0:
		return POOL_Y
	return NAN

## Index of the villa pool at p (margin > 0 = that far in from its edge), or -1.
static func pool_at(p: Vector3, margin := 0.0) -> int:
	if p.x > -70.0 or p.x < -132.0 or p.z < 15.0 or p.z > 145.0:
		return -1
	for i in BQPhotoDistricts.VILLAS.size():
		var lp := _pool_local(BQPhotoDistricts.VILLAS[i], p)
		if absf(lp.x) <= POOL_HALF.x - margin and absf(lp.y) <= POOL_HALF.y - margin:
			return i
	return -1

static func _pool_local(v: Array, p: Vector3) -> Vector2:
	var l := Basis(Vector3.UP, -deg_to_rad(float(v[2]))) * (p - Vector3(float(v[0]), 0.0, float(v[1])))
	return Vector2(l.x - POOL_C.x, l.z - POOL_C.y)

## A spot on the deck just outside the nearest pool edge.
static func pool_exit(p: Vector3) -> Vector3:
	var i := pool_at(p, -0.5)
	if i < 0:
		return p
	var v: Array = BQPhotoDistricts.VILLAS[i]
	var lp := _pool_local(v, p)
	var dx := POOL_HALF.x - absf(lp.x)
	var dz := POOL_HALF.y - absf(lp.y)
	if dx < dz:
		lp.x = signf(lp.x if lp.x != 0.0 else 1.0) * (POOL_HALF.x + 0.7)
	else:
		lp.y = signf(lp.y if lp.y != 0.0 else 1.0) * (POOL_HALF.y + 0.7)
	var w: Vector3 = BQPhotoDistricts.villa_point(v, Vector3(lp.x + POOL_C.x, 0.0, lp.y + POOL_C.y))
	return Vector3(w.x, p.y, w.z)

## Lake or pool (the "shallow" waters where the body stays on the ground).
static func _in_shallow(p: Vector3, margin: float, lvl: float) -> bool:
	return is_lake(p, margin) if lvl == LAKE_Y else pool_at(p, margin) >= 0

## Inside the Central Park lake ovals (margin > 0 = that far in from the rim).
static func is_lake(p: Vector3, margin := 0.0) -> bool:
	return BQPaddleRide.on_lake(p.x, p.z, margin)

static func is_water(p: Vector3) -> bool:
	return not is_nan(water_level_at(p))

func _ready() -> void:
	_ensure_sea_floor.call_deferred()

## Swimming state for other systems (animations, camera, controls).
func is_swimming() -> bool:
	return swimming or _climb_t >= 0.0

## Called from player._physics_process. Returns true while swimming (the player skips normal movement).
func handles(delta: float) -> bool:
	if player == null:
		return false
	if _climb_t >= 0.0:
		_climb_step(delta)
		return true
	var pos := player.global_position
	var lvl := water_level_at(pos)
	var abilities := player.get_node_or_null("AbilitySystem")
	var flying: bool = abilities != null and abilities.get("flying") == true
	if is_nan(lvl) or flying or ("defeated_state" in player and player.defeated_state):
		if swimming:
			_leave()
		return false
	if lvl == LAKE_Y or lvl == POOL_Y:
		return _lake_handles(delta, pos, lvl)
	var depth := lvl - pos.y
	if not swimming:
		if depth < ENTER_DEPTH:
			return false
		_enter(lvl)
	# --- steering: camera-relative like on land
	var dir: Vector3 = player.get_move_direction() if player.has_method("get_move_direction") else Vector3.ZERO
	moving = dir.length_squared() > 0.01
	var sprint := Input.is_action_pressed("sprint")
	var speed := (SPRINT_SWIM_SPEED if sprint else SWIM_SPEED) if moving else 0.0
	var want := dir * speed
	var drag := minf(1.0, delta * (2.2 if moving else 1.4))
	player.velocity.x = lerpf(player.velocity.x, want.x, drag)
	player.velocity.z = lerpf(player.velocity.z, want.z, drag)
	# float at the right depth (a dive from height sinks first, then bobs back up)
	var target_y := lvl - (SWIM_DEPTH if moving else TREAD_DEPTH) + sin(Time.get_ticks_msec() * 0.0021) * 0.04
	var spring := (target_y - pos.y) * 3.2
	player.velocity.y = lerpf(player.velocity.y, clampf(spring, -4.0, 3.0), minf(1.0, delta * 3.0))
	if moving:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 5.0))
	player.move_and_slide()
	# --- pull out onto a quay / pier when swimming into it (or JUMP next to it)
	var jump := Input.is_action_just_pressed("jump")
	if (moving or jump) and _try_climb_out(lvl, dir if moving else player.global_transform.basis.z):
		return true
	_stroke_sounds(delta, sprint)
	_update_visual(delta)
	_update_ripples(delta, lvl)
	return true

## Park lake: body walks the lake bed, the model sinks in. Returns false while still in the shallow rim.
func _lake_handles(delta: float, pos: Vector3, lvl := LAKE_Y) -> bool:
	if not swimming:
		if not _in_shallow(pos, LAKE_IN, lvl) or not player.is_on_floor():
			return false
		in_lake = true
		if lvl == POOL_Y: pool_entries += 1
		else: lake_entries += 1
		_enter(lvl)
	var dir: Vector3 = player.get_move_direction() if player.has_method("get_move_direction") else Vector3.ZERO
	moving = dir.length_squared() > 0.01
	var sprint := Input.is_action_pressed("sprint")
	var speed := (SPRINT_SWIM_SPEED if sprint else SWIM_SPEED) if moving else 0.0
	var drag := minf(1.0, delta * (2.2 if moving else 1.4))
	player.velocity.x = lerpf(player.velocity.x, dir.x * speed, drag)
	player.velocity.z = lerpf(player.velocity.z, dir.z * speed, drag)
	player.velocity.y = -4.0
	if moving:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 5.0))
	# reaching the rim (or JUMP close to it) = climb out onto the bank
	var ahead := pos + Vector3(player.velocity.x, 0.0, player.velocity.z) * delta * 3.0
	var jump := Input.is_action_just_pressed("jump")
	if (moving and not _in_shallow(ahead, LAKE_OUT, lvl)) or (jump and not _in_shallow(pos, 2.5 if lvl == LAKE_Y else 1.0, lvl)):
		_lake_climb_out(pos, lvl)
		return true
	player.move_and_slide()
	# the model sinks in: feet TREAD / SWIM depth under the surface (a short drop on entry)
	var want := player.global_position.y - (lvl - (SWIM_DEPTH if moving else TREAD_DEPTH))
	want += sin(Time.get_ticks_msec() * 0.0021) * 0.04
	_sink = lerpf(_sink, want, minf(1.0, delta * 4.0))
	_stroke_sounds(delta, sprint)
	_update_visual(delta)
	_update_ripples(delta, lvl)
	return true

func _lake_climb_out(pos: Vector3, lvl := LAKE_Y) -> void:
	var to := BQPaddleRide.shore_point(pos) if lvl == LAKE_Y else pool_exit(pos)
	if not to.is_finite():
		to = pos
	_climb_from = pos
	_climb_to = Vector3(to.x, maxf(to.y, pos.y), to.z) + Vector3.UP * 0.05
	_sink_from = _sink
	_climb_t = 0.0
	climb_outs += 1
	_puff(pos, 0.5, Vector3.UP)
	swimming = false
	player.velocity = Vector3.ZERO
	var fwd := to - pos
	if Vector2(fwd.x, fwd.z).length() > 0.1:
		player.rotation.y = atan2(fwd.x, fwd.z)
	var pres := player.get_node_or_null("CharacterPresentation")
	if pres != null and pres.has_method("play_action_animation"):
		pres.play_action_animation("hero_landing", CLIMB_TIME + 0.3)
	_play("swim_stroke", 2.0)

func _enter(lvl: float) -> void:
	swimming = true
	times_entered += 1
	var fall := absf(minf(player.velocity.y, 0.0))
	player.velocity.y *= 0.25
	_splash(Vector3(player.global_position.x, lvl, player.global_position.z), clampf(fall / 10.0, 0.4, 1.4))
	var cs := player.get_node_or_null("CombatSystem")
	if cs != null and cs.has_method("cancel_attack"):
		cs.cancel_attack()
	entered_water.emit()

func _leave() -> void:
	swimming = false
	moving = false
	in_lake = false
	_sink = 0.0
	_pitch = 0.0
	_apply_pitch(0.0)
	if _ripples != null:
		_ripples.visible = false
	left_water.emit()

# ------------------------------------------------------------------ climbing out
func _try_climb_out(lvl: float, fwd: Vector3) -> bool:
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		return false
	fwd = fwd.normalized()
	var space := player.get_world_3d().direct_space_state
	var chest := Vector3(player.global_position.x, lvl + 0.15, player.global_position.z)
	var q := PhysicsRayQueryParameters3D.create(chest, chest + fwd * 1.1)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return false
	var top_from: Vector3 = (hit.position as Vector3) + fwd * 0.45 + Vector3.UP * (CLIMB_OUT_MAX + 0.6)
	var q2 := PhysicsRayQueryParameters3D.create(top_from, top_from + Vector3.DOWN * (CLIMB_OUT_MAX + 1.0))
	q2.exclude = [player.get_rid()]
	var top := space.intersect_ray(q2)
	if top.is_empty():
		return false
	var top_y: float = (top.position as Vector3).y
	if top_y <= lvl + 0.05 or top_y - lvl > CLIMB_OUT_MAX:
		return false   # a sheer wall or the invisible seawall: keep swimming along it
	if is_water(top.position):
		return false
	_climb_from = player.global_position
	_climb_to = (top.position as Vector3) + Vector3.UP * 0.05
	_climb_t = 0.0
	climb_outs += 1
	_puff(player.global_position, 0.5, Vector3.UP)   # water streaming off as the hero pulls out
	swimming = false
	player.velocity = Vector3.ZERO
	player.rotation.y = atan2(fwd.x, fwd.z)
	var pres := player.get_node_or_null("CharacterPresentation")
	if pres != null and pres.has_method("play_action_animation"):
		pres.play_action_animation("hero_landing", CLIMB_TIME + 0.3)
	_play("swim_stroke", 2.0)
	return true

func _climb_step(delta: float) -> void:
	_climb_t += delta / CLIMB_TIME
	var u := clampf(_climb_t, 0.0, 1.0)
	# up first, then forward over the edge
	var up := clampf(u / 0.6, 0.0, 1.0)
	var over := clampf((u - 0.45) / 0.55, 0.0, 1.0)
	var p := _climb_from
	p.y = lerpf(_climb_from.y, _climb_to.y, 1.0 - pow(1.0 - up, 2.0))
	p.x = lerpf(_climb_from.x, _climb_to.x, over)
	p.z = lerpf(_climb_from.z, _climb_to.z, over)
	player.global_position = p
	player.velocity = Vector3.ZERO
	if in_lake:   # the model rises back out of the lake as the hero steps onto the bank
		_sink = lerpf(_sink_from, 0.0, up)
	_pitch = lerpf(_pitch, 0.0, minf(1.0, delta * 10.0))
	_apply_pitch(_pitch)
	if u >= 1.0:
		_climb_t = -1.0
		_leave()

# ------------------------------------------------------------------ look + sound
func _update_visual(delta: float) -> void:
	var want := FLAT_PITCH if moving else 0.0
	_pitch = lerpf(_pitch, want, minf(1.0, delta * 4.0))
	_apply_pitch(_pitch)

## Tips the hero model (imported GLB or the simple fallback body) forward around the hips.
func _apply_pitch(p: float) -> void:
	var b := Basis(Vector3.RIGHT, p)
	var tilt := Transform3D(b, PIVOT - b * PIVOT + Vector3.DOWN * _sink)
	for n in ["ImportedCharacterModel", "CharacterVisual"]:
		var visual := player.get_node_or_null(n) as Node3D
		if visual == null:
			continue
		if not visual.has_meta("bq_swim_base"):
			visual.set_meta("bq_swim_base", visual.transform)
		var base: Transform3D = visual.get_meta("bq_swim_base")
		visual.transform = tilt * base
		if p == 0.0 and _sink == 0.0:
			visual.remove_meta("bq_swim_base")

func tilt() -> float:
	return _pitch

func _stroke_sounds(delta: float, sprint: bool) -> void:
	if not moving:
		_stroke_t = 0.0
		return
	_stroke_t += delta
	var every := 0.45 if sprint else 0.65
	if _stroke_t >= every:
		_stroke_t = 0.0
		_play("swim_stroke", -4.0)
		var fwd := player.global_transform.basis.z
		if sprint and spray_puffs % 3 == 2:   # every 3rd sprint stroke: white wake kicked up behind
			_puff(player.global_position - fwd * 0.9, 0.8, -fwd)
		else:   # spray at the leading hand, left / right in turn
			var side := player.global_transform.basis.x * (0.35 if spray_puffs % 2 == 0 else -0.35)
			_puff(player.global_position + fwd * 0.9 + side, 1.0 if sprint else 0.6, Vector3.UP)

func _splash(at: Vector3, strength: float) -> void:
	_play("splash", lerpf(-6.0, 2.0, clampf(strength, 0.0, 1.0)))
	var scene := player.get_tree().current_scene
	if scene == null:
		return
	var p := CPUParticles3D.new()
	p.name = "SwimSplash"
	p.one_shot = true
	p.emitting = false
	p.amount = int(60 * strength) + 20
	p.lifetime = 1.1
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 35.0
	p.initial_velocity_min = 2.5 * strength
	p.initial_velocity_max = 6.0 * strength
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.22
	p.mesh = drop_mesh()
	scene.add_child(p)
	p.global_position = at
	p.emitting = true
	p.get_tree().create_timer(1.6).timeout.connect(p.queue_free)

## Shared water-drop mesh (built once for every splash / spray).
static func drop_mesh() -> SphereMesh:
	if _drop_mesh == null:
		_drop_mesh = SphereMesh.new()
		_drop_mesh.radius = 0.5; _drop_mesh.height = 1.0; _drop_mesh.radial_segments = 6; _drop_mesh.rings = 3
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.92, 0.97, 1.0, 0.85)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_drop_mesh.material = mat
	return _drop_mesh

func _low_perf() -> bool:
	var guard := get_node_or_null("/root/BQPerfGuard")
	return guard != null and "scale" in guard and float(guard.scale) < 0.6

## A small spray puff at `at` (water level), reusing one emitter. Returns false when skipped.
func _puff(at: Vector3, strength: float, dir: Vector3) -> bool:
	if _low_perf():
		return false
	if _spray == null or not is_instance_valid(_spray):
		_spray = CPUParticles3D.new()
		_spray.name = "SwimSpray"
		_spray.top_level = true
		_spray.one_shot = true
		_spray.emitting = false
		_spray.amount = 14
		_spray.lifetime = 0.6
		_spray.explosiveness = 0.9
		_spray.spread = 30.0
		_spray.gravity = Vector3(0, -12, 0)
		_spray.scale_amount_min = 0.05
		_spray.scale_amount_max = 0.13
		_spray.mesh = drop_mesh()
		_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		player.add_child(_spray)
	var lvl := water_level_at(at)
	_spray.global_position = Vector3(at.x, (SEA_Y if is_nan(lvl) else lvl) + 0.05, at.z)
	_spray.direction = (dir.normalized() + Vector3.UP * 1.5).normalized()
	_spray.initial_velocity_min = 1.2 * strength
	_spray.initial_velocity_max = 3.2 * strength
	_spray.restart()
	_spray.emitting = true
	spray_puffs += 1
	return true

func _update_ripples(delta: float, lvl: float) -> void:
	if _ripples == null or not is_instance_valid(_ripples):
		_ripples = Node3D.new()
		_ripples.name = "SwimRipples"
		_ripples.top_level = true
		player.add_child(_ripples)
		_ripple_rings.clear()
		for i in 3:
			var ring := MeshInstance3D.new()
			var t := TorusMesh.new()
			t.inner_radius = 0.9; t.outer_radius = 1.0; t.rings = 24; t.ring_segments = 4
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.9, 0.96, 1.0, 0.5)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			t.material = mat
			ring.mesh = t
			ring.scale = Vector3(1, 0.02, 1)
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_ripples.add_child(ring)
			_ripple_rings.append(ring)
	_ripples.visible = true
	_ripples.global_position = Vector3(player.global_position.x, lvl + 0.03, player.global_position.z)
	_ripple_t += delta * (0.9 if moving else 0.55)
	for i in _ripple_rings.size():
		var ph := fmod(_ripple_t + float(i) / 3.0, 1.0)
		var r := lerpf(0.5, 2.6 if moving else 1.8, ph)
		_ripple_rings[i].scale = Vector3(r, 0.02, r)
		var mat := (_ripple_rings[i].mesh as TorusMesh).material as StandardMaterial3D
		mat.albedo_color.a = 0.45 * (1.0 - ph)

func _play(event: String, vol := 0.0) -> void:
	var sfx := player.get_node_or_null("/root/BQSfx")
	if sfx != null and sfx.has_method("play"):
		sfx.play(event, player.global_position, vol)

# ------------------------------------------------------------------ sea floor
## The sea and harbour had no floor: anything driving or falling in dropped forever.
func _ensure_sea_floor() -> void:
	var scene := player.get_tree().current_scene if player != null and player.is_inside_tree() else null
	if scene == null or scene.get_node_or_null("BQSeaFloor") != null:
		return
	var body := StaticBody3D.new()
	body.name = "BQSeaFloor"
	scene.add_child(body)
	# west sea, and the harbour basin between the seawall and the quay
	for box in [AABB(Vector3(-1400, -9, -1400), Vector3(1160, 1, 2800)), AABB(Vector3(-240, -9, -1400), Vector3(75, 1, 1235))]:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = box.size
		cs.shape = sh
		cs.position = box.get_center()
		body.add_child(cs)
