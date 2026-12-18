class_name BQEPFX
extends RefCounted
## EP's power effects (Blue Lightning): Blade Storm launch, electric blade trails, Speed Burst
## streaks with crackling arcs, and the Electric Surge (charge, dome, rings, sky bolts, stun sparks).
## Built on BQStarFX's flare / spark / ring / light helpers in EP's electric-blue palette.

const BLUE := Color(0.18, 0.55, 1.0)
const CYAN := Color(0.45, 0.88, 1.0)
const WHITE := Color(0.92, 0.97, 1.0)
const NAVY := Color(0.1, 0.25, 0.75)
const SHELL_SHADER := preload("res://shaders/star_fx_shell.gdshader")
const SPEED_NODE := "EPSpeedFX"

static var _bolt_mat: StandardMaterial3D

static func _scene(n: Node) -> Node:
	if n == null or not n.is_inside_tree():
		return null
	return n.get_tree().current_scene

static func _arc_mat() -> StandardMaterial3D:
	if _bolt_mat == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.7, 0.92, 1.0, 1.0)
		m.disable_receive_shadows = true
		_bolt_mat = m
	return _bolt_mat

## A jagged lightning arc between two points: bright core segments plus a soft cyan glow, flickers out.
static func arc(where: Node, from: Vector3, to: Vector3, life := 0.18, jag := 0.35, thickness := 0.045) -> Node3D:
	var scene := _scene(where)
	if scene == null:
		return null
	var root := Node3D.new()
	root.name = "EPArc"
	root.add_to_group("EPArc")
	scene.add_child(root)
	var steps := clampi(int(from.distance_to(to) / 0.6), 4, 18)
	var pts: Array[Vector3] = [from]
	for i in range(1, steps):
		var t := float(i) / float(steps)
		pts.append(from.lerp(to, t) + Vector3(randf_range(-jag, jag), randf_range(-jag, jag), randf_range(-jag, jag)))
	pts.append(to)
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var len := a.distance_to(b)
		if len < 0.01:
			continue
		for layer in 2:
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = thickness * (1.0 if layer == 0 else 3.2)
			cm.bottom_radius = cm.top_radius
			cm.height = len
			cm.radial_segments = 5
			cm.rings = 1
			mi.mesh = cm
			var m := _arc_mat().duplicate() as StandardMaterial3D
			m.albedo_color = WHITE if layer == 0 else Color(CYAN.r, CYAN.g, CYAN.b, 0.35)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
			var mid := (a + b) * 0.5
			var up := (b - a).normalized()
			var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
			mi.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), mid)
	var l := OmniLight3D.new()
	l.light_color = CYAN
	l.light_energy = 3.0
	l.omni_range = 4.0
	root.add_child(l)
	l.global_position = to
	var tw := root.create_tween()
	tw.tween_property(root, "visible", false, 0.0).set_delay(life * 0.45)
	tw.tween_property(root, "visible", true, 0.0).set_delay(0.03)
	tw.tween_interval(life * 0.5)
	tw.tween_callback(root.queue_free)
	return root

## Electric hit: white-blue flare, crackle sparks, tiny arcs, flash.
static func zap(where: Node, pos: Vector3, scale_amount := 1.0) -> void:
	BQStarFX.flare(where, pos, BLUE, 1.2 * scale_amount, 0.3, 6.0, 2.2)
	BQStarFX.flare(where, pos, WHITE, 0.5 * scale_amount, 0.15, 4.0, 1.5)
	BQStarFX.sparks(where, pos, CYAN, int(30 * scale_amount), 10.0 * scale_amount, 0.45, 0.09, -8.0)
	BQStarFX.light_flash(where, pos, CYAN, 5.0 * scale_amount, 6.0 * scale_amount, 0.25)
	for i in 2:
		var off := Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)) * 0.8 * scale_amount
		arc(where, pos, pos + off, 0.12, 0.15, 0.03)

## Blade Storm launch: charged right hand, a fan of sparks forward, and a shock flash.
static func blade_storm(player: Node3D, from: Vector3, forward: Vector3) -> void:
	BQStarFX.flare(player, from, CYAN, 1.1, 0.3, 6.0, 2.4)
	BQStarFX.flare(player, from, WHITE, 0.45, 0.18, 4.0, 1.6)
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
	p.color_ramp = BQStarFX._ramp(WHITE, BLUE)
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
	player.get_tree().create_timer(0.15).timeout.connect(func():
		if not is_instance_valid(player) or not player.is_inside_tree():
			return
		var pc := player.global_position + Vector3.UP * 1.1
		BQStarFX.flare(player, pc, BLUE, 5.0, 0.6, 6.0, 2.2)
		BQStarFX.flare(player, pc, WHITE, 2.0, 0.3, 4.0, 1.6)
		_dome(player, pc, radius, 0.55)
		BQStarFX.ring(player, player.global_position, BLUE, radius, 0.6)
		BQStarFX.ring(player, player.global_position, CYAN, radius * 0.65, 0.45)
		BQStarFX.ring(player, player.global_position, WHITE, radius * 0.35, 0.35)
		BQStarFX.sparks(player, pc, CYAN, 140, 20.0, 0.8, 0.12, -5.0)
		BQStarFX.sparks(player, pc, WHITE, 60, 10.0, 1.1, 0.07, -2.0)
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
	mat.set_shader_parameter("accent", WHITE)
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
