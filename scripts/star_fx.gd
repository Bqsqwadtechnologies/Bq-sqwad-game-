class_name BQStarFX
extends RefCounted
## Star's power effects (Esther Umogane): Hand Energy bolts, Energy Burst, Enhanced Speed trail,
## Flight jets and the Star Nova blast. Everything is built from glow flares, spark particles,
## shockwave rings and light flashes in her pink/gold palette, and cleans itself up.

const PINK := Color(1.0, 0.28, 0.72)
const ROSE := Color(1.0, 0.55, 0.85)
const GOLD := Color(1.0, 0.82, 0.38)
const HOT := Color(1.0, 0.6, 0.86)   # bright core: a lighter pink, never white
const FLARE_SHADER := preload("res://shaders/star_fx_flare.gdshader")
const RING_SHADER := preload("res://shaders/star_fx_ring.gdshader")
const SHELL_SHADER := preload("res://shaders/star_fx_shell.gdshader")
const FLIGHT_NODE := "StarFlightFX"
const SPEED_NODE := "StarSpeedFX"

static var _dot_tex: Texture2D

static func _scene(n: Node) -> Node:
	if n == null or not n.is_inside_tree():
		return null
	return n.get_tree().current_scene

static func _dot() -> Texture2D:
	if _dot_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.25, Color(1, 1, 1, 0.75))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_dot_tex = t
	return _dot_tex

static func _particle_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _dot()
	m.no_depth_test = false
	m.disable_receive_shadows = true
	return m

static func _ramp(a: Color, b: Color) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, Color(b.r, b.g, b.b, 0.0))
	return g

## A camera-facing glow flare with star spikes.
static func flare(where: Node, pos: Vector3, color: Color, size: float, life: float, spikes := 4.0, grow := 1.8) -> MeshInstance3D:
	var scene := _scene(where)
	if scene == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "StarFlare"
	mi.add_to_group("StarFlare")
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	mi.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = FLARE_SHADER
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("core_color", BQHeroFX.hot(color))
	mat.set_shader_parameter("spikes", spikes)
	mat.set_shader_parameter("intensity", 1.6)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * size
	if life > 0.0:
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "scale", Vector3.ONE * size * grow, life).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: float): mat.set_shader_parameter("intensity", v), 1.6, 0.0, life).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(mi.queue_free)
	return mi

## One-shot burst of glowing sparks.
static func sparks(where: Node, pos: Vector3, color: Color, amount: int, speed: float, life: float, size := 0.12, gravity := -6.0, spread := 180.0, dir := Vector3.UP) -> CPUParticles3D:
	var scene := _scene(where)
	if scene == null:
		return null
	var p := CPUParticles3D.new()
	p.name = "StarSparks"
	p.add_to_group("StarSparks")
	p.one_shot = true
	p.emitting = false
	p.amount = maxi(amount, 1)
	p.lifetime = life
	p.explosiveness = 0.95
	p.randomness = 0.5
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = _particle_mat()
	p.mesh = q
	p.direction = dir
	p.spread = spread
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, gravity, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0))
	p.scale_amount_curve = curve
	p.color_ramp = _ramp(BQHeroFX.hot(color), color)
	scene.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)
	return p

## Expanding ground shockwave ring.
static func ring(where: Node, pos: Vector3, color: Color, radius: float, time: float) -> MeshInstance3D:
	var scene := _scene(where)
	if scene == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "StarRing"
	mi.add_to_group("StarRing")
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	mi.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = RING_SHADER
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("core_color", BQHeroFX.hot(color))
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mi)
	mi.global_position = pos + Vector3.UP * 0.06
	mi.scale = Vector3(0.2, 1, 0.2)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 1, radius), time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): mat.set_shader_parameter("life", v), 1.0, 0.0, time).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)
	return mi

static func light_flash(where: Node, pos: Vector3, color: Color, energy: float, rng: float, time: float) -> OmniLight3D:
	var scene := _scene(where)
	if scene == null or not BQHeroFX.take_light():
		return null
	var l := OmniLight3D.new()
	l.name = "StarFlash"
	l.add_to_group("StarFlash")
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = false
	scene.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, time).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		BQHeroFX.give_light()
		l.queue_free())
	return l

static func shake(where: Node, strength: float, seconds: float) -> void:
	if where == null or not where.is_inside_tree():
		return
	var feel := where.get_node_or_null("/root/BQCombatFeel")
	if feel != null and feel.has_method("shake"):
		feel.shake(strength, seconds)

## Impact: flash, star flare, sparks and a small ring.
static func impact(where: Node, pos: Vector3, color: Color, scale_amount := 1.0) -> void:
	flare(where, pos, color, 1.4 * scale_amount, 0.35, 4.0, 2.4)
	flare(where, pos, BQHeroFX.hot(color), 0.6 * scale_amount, 0.16, 8.0, 1.6)
	sparks(where, pos, color, int(36 * scale_amount), 9.0 * scale_amount, 0.6)
	sparks(where, pos, GOLD, int(14 * scale_amount), 5.0, 0.9, 0.08, -2.0)
	light_flash(where, pos, color, 6.0 * scale_amount, 7.0 * scale_amount, 0.3)
	ring(where, Vector3(pos.x, pos.y - 0.9, pos.z), color, 2.4 * scale_amount, 0.45)

## Hand bone positions (falls back to chest height in front of her).
static func hand_positions(player: Node3D) -> Array:
	var out: Array = []
	var sk := _skeleton(player)
	if sk != null:
		for b in ["hand.L", "hand.R"]:
			var i := sk.find_bone(b)
			if i >= 0:
				out.append(sk.global_transform * sk.get_bone_global_pose(i).origin)
	if out.is_empty():
		var f := player.global_transform.basis.z
		var r := player.global_transform.basis.x
		for s in [-0.22, 0.22]:
			out.append(player.global_position + Vector3.UP * 1.25 + f * 0.45 + r * s)
	return out

static func _skeleton(player: Node) -> Skeleton3D:
	if player == null:
		return null
	var found := player.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null

## A travelling energy bolt: a bright star head with a glowing particle trail, impact on arrival.
static func bolt(where: Node, from: Vector3, to: Vector3, color: Color, travel: float, curve_side := 0.0) -> Node3D:
	var scene := _scene(where)
	if scene == null:
		return null
	var head := Node3D.new()
	head.name = "StarBolt"
	head.add_to_group("StarBolt")
	scene.add_child(head)
	head.global_position = from
	var core := MeshInstance3D.new()
	var q := QuadMesh.new()
	core.mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = FLARE_SHADER
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("core_color", BQHeroFX.hot(color))
	mat.set_shader_parameter("spikes", 4.0)
	mat.set_shader_parameter("spin", 6.0)
	mat.set_shader_parameter("intensity", 2.0)
	core.material_override = mat
	core.scale = Vector3.ONE * 0.7
	head.add_child(core)
	var trail := CPUParticles3D.new()
	trail.amount = 48
	trail.lifetime = 0.35
	trail.local_coords = false
	var tq := QuadMesh.new()
	tq.size = Vector2.ONE * 0.22
	tq.material = _particle_mat()
	trail.mesh = tq
	trail.spread = 180.0
	trail.initial_velocity_min = 0.2
	trail.initial_velocity_max = 0.8
	trail.gravity = Vector3.ZERO
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	trail.scale_amount_curve = c
	trail.color_ramp = _ramp(BQHeroFX.hot(color), color)
	head.add_child(trail)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 2.5
	l.omni_range = 4.0
	head.add_child(l)
	var side := Vector3.UP.cross(to - from).normalized() * curve_side
	var tw := head.create_tween()
	tw.tween_method(func(t: float):
		if is_instance_valid(head):
			head.global_position = from.lerp(to, t) + side * sin(t * PI), 0.0, 1.0, maxf(travel, 0.01))
	tw.tween_callback(func():
		impact(head, to, color, 1.0)
		trail.emitting = false
		core.visible = false
		l.visible = false
		head.get_tree().create_timer(0.4).timeout.connect(head.queue_free))
	return head

## PWR — Hand Energy: both hands flare, twin curving bolts fly to the target and burst.
static func hand_energy(player: Node3D, to: Vector3) -> void:
	var hands := hand_positions(player)
	var i := 0
	for h in hands:
		flare(player, h, PINK, 0.7, 0.25, 4.0, 2.0)
		bolt(player, h, to, PINK if i == 0 else ROSE, clampf(h.distance_to(to) / 95.0, 0.05, 0.28), 0.6 if i == 0 else -0.6)
		i += 1
	light_flash(player, player.global_position + Vector3.UP * 1.3, PINK, 3.0, 5.0, 0.25)

## Energy Burst: a pink pulse rolling out from her body.
static func energy_burst(player: Node3D, radius: float) -> void:
	var c := player.global_position + Vector3.UP * 1.1
	flare(player, c, PINK, 2.2, 0.4, 8.0, 3.0)
	ring(player, player.global_position, PINK, radius, 0.55)
	ring(player, player.global_position, GOLD, radius * 0.6, 0.4)
	sparks(player, c, PINK, 70, 14.0, 0.7, 0.14, -3.0)
	light_flash(player, c, PINK, 8.0, radius * 1.4, 0.4)
	shake(player, 0.25, 0.25)

## STAR NOVA (ultimate): a gathering charge, then a star-shaped blast, blast shell, rings, sparks, flash.
static func star_nova(player: Node3D, radius: float) -> void:
	var scene := _scene(player)
	if scene == null:
		return
	var c := player.global_position + Vector3.UP * 1.2
	# charge: sparks rushing in
	var inward := sparks(player, c, ROSE, 60, 1.0, 0.45, 0.1, 0.0)
	if inward != null:
		inward.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
		inward.emission_sphere_radius = 3.0
		inward.radial_accel_min = -30.0
		inward.radial_accel_max = -20.0
		inward.initial_velocity_min = 0.0
		inward.initial_velocity_max = 0.0
		inward.restart()
	flare(player, c, PINK, 1.0, 0.45, 4.0, 3.0)
	player.get_tree().create_timer(0.1).timeout.connect(func():
		if not is_instance_valid(player) or not player.is_inside_tree():
			return
		var pc := player.global_position + Vector3.UP * 1.2
		flare(player, pc, PINK, 6.0, 0.7, 4.0, 2.2)
		flare(player, pc, GOLD, 4.0, 0.5, 8.0, 2.0)
		flare(player, pc, HOT, 2.0, 0.26, 4.0, 1.6)
		_shell(player, pc, radius, 0.6)
		ring(player, player.global_position, PINK, radius, 0.7)
		ring(player, player.global_position, GOLD, radius * 0.7, 0.55)
		ring(player, player.global_position, HOT, radius * 0.4, 0.34)
		sparks(player, pc, PINK, 160, 22.0, 1.0, 0.16, -4.0)
		sparks(player, pc, GOLD, 80, 12.0, 1.4, 0.1, -1.5)
		light_flash(player, pc, PINK, 14.0, radius * 2.0, 0.7)
		shake(player, 0.6, 0.5))

static func _shell(where: Node, pos: Vector3, radius: float, time: float) -> void:
	var scene := _scene(where)
	if scene == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "StarNovaShell"
	mi.add_to_group("StarNovaShell")
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	mi.mesh = s
	var mat := ShaderMaterial.new()
	mat.shader = SHELL_SHADER
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3.ONE * 0.5
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): mat.set_shader_parameter("life", v), 1.0, 0.0, time)
	tw.chain().tween_callback(mi.queue_free)

## Continuous emitter bolted to a bone (or the body if the bone is missing).
static func _bone_emitter(player: Node3D, parent: Node, bone: String, color: Color, amount: int, size: float, vel: Vector3, life: float) -> CPUParticles3D:
	var holder: Node3D = null
	var sk := _skeleton(player)
	if sk != null and sk.find_bone(bone) >= 0:
		var ba := BoneAttachment3D.new()
		ba.name = "FX_" + bone.replace(".", "_")
		ba.bone_name = bone
		sk.add_child(ba)
		holder = ba
		parent.set_meta("attachments", (parent.get_meta("attachments", []) as Array) + [ba])
	else:
		holder = Node3D.new()
		parent.add_child(holder)
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = _particle_mat()
	p.mesh = q
	p.direction = vel.normalized() if vel.length() > 0.0 else Vector3.DOWN
	p.spread = 14.0
	p.initial_velocity_min = vel.length() * 0.6
	p.initial_velocity_max = vel.length()
	p.gravity = Vector3.ZERO
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	p.scale_amount_curve = c
	p.color_ramp = _ramp(BQHeroFX.hot(color), color)
	holder.add_child(p)
	return p

static func _clear(player: Node3D, node_name: String) -> void:
	var n := player.get_node_or_null(node_name)
	if n == null:
		return
	for a in n.get_meta("attachments", []):
		if is_instance_valid(a):
			a.queue_free()
	n.queue_free()

## Flight: pink jets under both feet, a soft trail from her hands and a glow under her.
static func set_flight(player: Node3D, on: bool) -> void:
	if player == null:
		return
	_clear(player, FLIGHT_NODE)
	if not on:
		return
	var root := Node3D.new()
	root.name = FLIGHT_NODE
	player.add_child(root)
	for b in ["foot.L", "foot.R"]:
		_bone_emitter(player, root, b, PINK, 40, 0.28, Vector3(0, -5, 0), 0.32).name = "Jet_" + b
	for b in ["hand.L", "hand.R"]:
		_bone_emitter(player, root, b, ROSE, 24, 0.14, Vector3(0, 0, 0.1), 0.5).name = "Trail_" + b
	var l := OmniLight3D.new()
	l.name = "FlightGlow"
	l.light_color = PINK
	l.light_energy = 2.2
	l.omni_range = 5.0
	l.position = Vector3(0, 0.2, 0)
	root.add_child(l)
	flare(player, player.global_position + Vector3.UP * 0.2, PINK, 2.0, 0.4, 8.0, 2.0)
	ring(player, player.global_position, PINK, 3.0, 0.4)

static func flight_on(player: Node3D) -> bool:
	return player != null and player.get_node_or_null(FLIGHT_NODE) != null and not player.get_node(FLIGHT_NODE).is_queued_for_deletion()

## Enhanced Speed: a pink-gold streak from her feet and body while the speed lasts.
static func speed_trail(player: Node3D, seconds: float) -> void:
	if player == null:
		return
	_clear(player, SPEED_NODE)
	var root := Node3D.new()
	root.name = SPEED_NODE
	player.add_child(root)
	for b in ["foot.L", "foot.R", "hips"]:
		var e := _bone_emitter(player, root, b, PINK if b != "hips" else GOLD, 36, 0.3 if b == "hips" else 0.2, Vector3.ZERO, 0.4)
		e.name = "Streak_" + b
	ring(player, player.global_position, PINK, 2.5, 0.35)
	sparks(player, player.global_position + Vector3.UP * 0.4, PINK, 30, 6.0, 0.4, 0.12, -2.0, 60.0, -player.global_transform.basis.z)
	player.get_tree().create_timer(seconds).timeout.connect(func():
		if is_instance_valid(player) and player.get_node_or_null(SPEED_NODE) == root:
			_clear(player, SPEED_NODE))

static func clear_all(player: Node3D) -> void:
	if player == null:
		return
	_clear(player, FLIGHT_NODE)
	_clear(player, SPEED_NODE)
