class_name BQEPFX
extends RefCounted
## EP's power effects (Blue Lightning): Blade Storm launch, electric blade trails, Speed Burst
## streaks with crackling arcs, and the Electric Surge (charge, dome, rings, sky bolts, stun sparks).
## Built on BQStarFX's flare / spark / ring / light helpers in EP's electric-blue palette.

const BLUE := Color(0.18, 0.55, 1.0)
const CYAN := Color(0.45, 0.88, 1.0)
const HOT := Color(0.5, 0.8, 1.0)   # bright core: light electric blue, never white
const NAVY := Color(0.1, 0.25, 0.75)
const SHELL_SHADER := preload("res://shaders/star_fx_shell.gdshader")
const SPEED_NODE := "EPSpeedFX"


static func _scene(n: Node) -> Node:
	if n == null or not n.is_inside_tree():
		return null
	return n.get_tree().current_scene

## A jagged lightning arc between two points in EP's blue, bright core in light blue (never white).
static func arc(where: Node, from: Vector3, to: Vector3, life := 0.18, jag := 0.35, thickness := 0.045) -> Node3D:
	var steps := clampi(int(from.distance_to(to) / 0.7), 3, 14)
	var bolt := BQHeroFX.lightning(where, from, to, BLUE, steps, thickness * 3.4, life)
	if bolt != null:
		bolt.name = "EPArc"
		bolt.add_to_group("EPArc")
	return bolt

## Electric hit: blue flare, crackle sparks, tiny arcs, flash.
static func zap(where: Node, pos: Vector3, scale_amount := 1.0) -> void:
	BQStarFX.flare(where, pos, BLUE, 1.2 * scale_amount, 0.3, 6.0, 2.2)
	BQStarFX.flare(where, pos, HOT, 0.5 * scale_amount, 0.15, 4.0, 1.5)
	BQStarFX.sparks(where, pos, CYAN, int(30 * scale_amount), 10.0 * scale_amount, 0.45, 0.09, -8.0)
	BQStarFX.light_flash(where, pos, CYAN, 5.0 * scale_amount, 6.0 * scale_amount, 0.25)
	for i in 2:
		var off := Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)) * 0.8 * scale_amount
		arc(where, pos, pos + off, 0.12, 0.15, 0.03)

## Blade Storm launch: charged right hand, a fan of sparks forward, and a shock flash.
static func blade_storm(player: Node3D, from: Vector3, forward: Vector3) -> void:
	BQStarFX.flare(player, from, CYAN, 1.1, 0.3, 6.0, 2.4)
	BQStarFX.flare(player, from, HOT, 0.45, 0.18, 4.0, 1.6)
	BQStarFX.sparks(player, from, CYAN, 40, 16.0, 0.35, 0.08, 0.0, 22.0, forward)
	BQStarFX.light_flash(player, from, BLUE, 4.5, 6.0, 0.22)
	for i in 3:
		arc(player, from, from + forward * randf_range(0.8, 1.6) + Vector3(randf_range(-0.4, 0.4), randf_range(-0.3, 0.3), randf_range(-0.4, 0.4)), 0.14, 0.18, 0.03)
	BQStarFX.shake(player, 0.12, 0.15)

## A cyan electric streak that follows a thrown blade for its whole flight.
static func blade_trail(blade: Node3D) -> CPUParticles3D:
	if blade == null:
		return null
	var p := CPUParticles3D.new()
	p.name = "EPBladeTrail"
	p.amount = 28
	p.lifetime = 0.22
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.16
	q.material = BQStarFX._particle_mat()
	p.mesh = q
	p.spread = 180.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.6
	p.gravity = Vector3.ZERO
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.color_ramp = BQStarFX._ramp(HOT, BLUE)
	blade.add_child(p)
	var l := OmniLight3D.new()
	l.name = "EPBladeGlow"
	l.light_color = CYAN
	l.light_energy = 1.4
	l.omni_range = 2.5
	blade.add_child(l)
	return p

## Speed Burst: electric-blue streaks from feet and hips, a launch ring, and arcs crackling off his body.
static func speed_trail(player: Node3D, seconds: float) -> void:
	if player == null:
		return
	BQStarFX._clear(player, SPEED_NODE)
	var root := Node3D.new()
	root.name = SPEED_NODE
	player.add_child(root)
	for b in ["foot.L", "foot.R", "hips"]:
		var e := BQStarFX._bone_emitter(player, root, b, BLUE if b != "hips" else CYAN, 40, 0.3 if b == "hips" else 0.2, Vector3.ZERO, 0.38)
		e.name = "Streak_" + b
	var glow := OmniLight3D.new()
	glow.name = "SpeedGlow"
	glow.light_color = BLUE
	glow.light_energy = 1.6
	glow.omni_range = 4.0
	glow.position = Vector3(0, 1.0, 0)
	root.add_child(glow)
	var crackle := Timer.new()
	crackle.name = "Crackle"
	crackle.wait_time = 0.12
	crackle.autostart = true
	root.add_child(crackle)
	crackle.timeout.connect(func():
		if not is_instance_valid(player) or not player.is_inside_tree():
			return
		var c := player.global_position + Vector3.UP * randf_range(0.5, 1.5)
		arc(player, c, c + Vector3(randf_range(-0.7, 0.7), randf_range(-0.6, 0.6), randf_range(-0.7, 0.7)), 0.1, 0.12, 0.025))
	BQStarFX.ring(player, player.global_position, BLUE, 2.8, 0.35)
	BQStarFX.sparks(player, player.global_position + Vector3.UP * 0.4, CYAN, 34, 7.0, 0.4, 0.1, -2.0, 60.0, -player.global_transform.basis.z)
	player.get_tree().create_timer(seconds).timeout.connect(func():
		if is_instance_valid(player) and player.get_node_or_null(SPEED_NODE) == root:
			BQStarFX._clear(player, SPEED_NODE))

static func speed_on(player: Node3D) -> bool:
	return player != null and player.get_node_or_null(SPEED_NODE) != null and not player.get_node(SPEED_NODE).is_queued_for_deletion()

## Electric Surge: crackling charge around him, then a blue energy dome, rings, sparks,
## lightning from the sky onto every enemy in range, a big flash and a camera shake.
static func surge(player: Node3D, radius: float, targets: Array = []) -> void:
	var scene := _scene(player)
	if scene == null:
		return
	var c := player.global_position + Vector3.UP * 1.1
	for i in 5:
		var a := float(i) / 5.0 * TAU
		arc(player, c + Vector3(cos(a), randf_range(-0.4, 0.6), sin(a)) * 1.2, c, 0.16, 0.2, 0.03)
	BQStarFX.flare(player, c, CYAN, 1.2, 0.3, 6.0, 2.5)
	var hit_points: Array[Vector3] = []
	for t in targets:
		if t is Node3D and is_instance_valid(t):
			hit_points.append((t as Node3D).global_position + Vector3.UP * 0.9)
	player.get_tree().create_timer(0.08).timeout.connect(func():
		if not is_instance_valid(player) or not player.is_inside_tree():
			return
		var pc := player.global_position + Vector3.UP * 1.1
		BQStarFX.flare(player, pc, BLUE, 5.0, 0.6, 6.0, 2.2)
		BQStarFX.flare(player, pc, HOT, 2.0, 0.3, 4.0, 1.6)
		_dome(player, pc, radius, 0.55)
		BQStarFX.ring(player, player.global_position, BLUE, radius, 0.6)
		BQStarFX.ring(player, player.global_position, CYAN, radius * 0.65, 0.45)
		BQStarFX.ring(player, player.global_position, HOT, radius * 0.35, 0.35)
		BQStarFX.sparks(player, pc, CYAN, 140, 20.0, 0.8, 0.12, -5.0)
		BQStarFX.sparks(player, pc, HOT, 60, 10.0, 1.1, 0.07, -2.0)
		BQStarFX.light_flash(player, pc, CYAN, 12.0, radius * 2.0, 0.6)
		for i in 8:
			var a := float(i) / 8.0 * TAU + randf() * 0.3
			var d := radius * randf_range(0.4, 0.9)
			arc(player, pc, player.global_position + Vector3(cos(a) * d, 0.1, sin(a) * d), 0.22, 0.45, 0.04)
		for p in hit_points:
			arc(player, p + Vector3(randf_range(-1, 1), 9.0, randf_range(-1, 1)), p, 0.3, 0.6, 0.06)
			zap(player, p, 1.0)
		BQStarFX.shake(player, 0.45, 0.4))

static func _dome(where: Node, pos: Vector3, radius: float, time: float) -> void:
	var scene := _scene(where)
	if scene == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "EPSurgeDome"
	mi.add_to_group("EPSurgeDome")
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	mi.mesh = s
	var mat := ShaderMaterial.new()
	mat.shader = SHELL_SHADER
	mat.set_shader_parameter("color", BLUE)
	mat.set_shader_parameter("accent", HOT)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.5
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): mat.set_shader_parameter("life", v), 1.0, 0.0, time)
	tw.chain().tween_callback(mi.queue_free)

static func clear_all(player: Node3D) -> void:
	if player == null:
		return
	BQStarFX._clear(player, SPEED_NODE)
