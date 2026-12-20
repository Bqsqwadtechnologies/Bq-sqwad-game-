class_name BQHeroFX
extends RefCounted
## One colour palette and one set of fast effect pieces for every hero's powers.
## Rules (owner, 20 Dec): every hero's effects are in that hero's own colour, never white, and snappy.
##  - The bright core of a flash, beam or bolt is a LIGHTER TINT of the hero colour (hot()), not white.
##  - Shaders cap brightness so ACES tonemapping cannot bleach the colour.
##  - Lights from effects share a small budget so big fights stay smooth on phones.
## Built on BQStarFX's flare / sparks / ring / light helpers.

const PALETTE := {
	# main = signature colour, hot = bright core (same hue), deep = shadow/outer glow, accent = second colour
	"ziking":    {"main": Color(0.58, 0.32, 1.0), "hot": Color(0.78, 0.62, 1.0), "deep": Color(0.32, 0.12, 0.78), "accent": Color(0.66, 0.7, 0.82)},
	"ep":        {"main": Color(0.18, 0.55, 1.0), "hot": Color(0.5, 0.8, 1.0), "deep": Color(0.08, 0.25, 0.8), "accent": Color(0.3, 0.9, 1.0)},
	"goodshina": {"main": Color(1.0, 0.8, 0.08), "hot": Color(1.0, 0.92, 0.42), "deep": Color(0.95, 0.5, 0.0), "accent": Color(1.0, 0.66, 0.1)},
	"star":      {"main": Color(1.0, 0.28, 0.72), "hot": Color(1.0, 0.6, 0.86), "deep": Color(0.75, 0.08, 0.5), "accent": Color(1.0, 0.82, 0.38)},
	"ella":      {"main": Color(0.22, 1.0, 0.45), "hot": Color(0.62, 1.0, 0.72), "deep": Color(0.05, 0.6, 0.25), "accent": Color(0.2, 0.95, 1.0)},
}
const BEAM_SHADER := preload("res://shaders/hero_fx_beam.gdshader")
const MAX_LIGHTS := 6

static var _lights := 0

static func pal(hero: String, key := "main") -> Color:
	var p: Dictionary = PALETTE.get(hero, PALETTE["ziking"])
	return p.get(key, p["main"])

## Bright core for a colour that keeps its hue (lifts the colour, never reaches white).
static func hot(c: Color) -> Color:
	for p in PALETTE.values():
		if (p["main"] as Color).is_equal_approx(c):
			return p["hot"]
	var m := maxf(c.r, maxf(c.g, c.b))
	var lifted := Color(c.r / maxf(m, 0.001), c.g / maxf(m, 0.001), c.b / maxf(m, 0.001))
	return lifted.lerp(Color(1, 1, 1), 0.38)

static func _scene(n: Node) -> Node:
	if n == null or not n.is_inside_tree():
		return null
	return n.get_tree().current_scene

## True while the effect-light budget still has room (and reserves a slot).
static func take_light() -> bool:
	if _lights >= MAX_LIGHTS:
		return false
	_lights += 1
	return true

static func give_light() -> void:
	_lights = maxi(0, _lights - 1)

## A glowing beam between two points (laser, tracer, sky beam). Camera-facing, hero-coloured core.
static func beam(where: Node, from: Vector3, to: Vector3, color: Color, width := 0.12, life := 0.12) -> Node3D:
	var scene := _scene(where)
	if scene == null or from.distance_to(to) < 0.05:
		return null
	var root := Node3D.new()
	root.name = "HeroBeam"
	root.add_to_group("HeroBeam")
	scene.add_child(root)
	var mat := _beam_mat(color, 0.0)
	_segment(root, from, to, width, mat)
	_fade(root, mat, life)
	return root

## A jagged lightning bolt in one node: shared material, re-forks once while it fades so it crackles.
static func lightning(where: Node, from: Vector3, to: Vector3, color: Color, segments := 8, width := 0.14, life := 0.2) -> Node3D:
	var scene := _scene(where)
	if scene == null:
		return null
	var root := Node3D.new()
	root.name = "HeroBolt"
	root.add_to_group("HeroBolt")
	scene.add_child(root)
	var mat := _beam_mat(color, randf() * 100.0)
	mat.set_shader_parameter("flicker", 1.0)
	var segs: Array = []
	for i in maxi(segments, 2):
		var mi := MeshInstance3D.new()
		mi.mesh = _quad()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 8.0
		root.add_child(mi)
		segs.append(mi)
	_shape_bolt(segs, from, to, width)
	var tw := root.create_tween().set_parallel(true)
	tw.tween_method(func(v: float): mat.set_shader_parameter("life", v), 1.0, 0.0, life).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if is_instance_valid(root):
			_shape_bolt(segs, from, to, width)).set_delay(life * 0.45)
	tw.chain().tween_callback(root.queue_free)
	return root

static var _quad_mesh: QuadMesh
static func _quad() -> QuadMesh:
	if _quad_mesh == null:
		_quad_mesh = QuadMesh.new()
		_quad_mesh.size = Vector2.ONE
	return _quad_mesh

static func _beam_mat(color: Color, seed: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BEAM_SHADER
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("core_color", hot(color))
	mat.set_shader_parameter("seed", seed)
	mat.set_shader_parameter("flicker", 0.0)
	return mat

static func _segment(root: Node3D, a: Vector3, b: Vector3, width: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 8.0
	root.add_child(mi)
	_place(mi, a, b, width)
	return mi

static func _place(mi: MeshInstance3D, a: Vector3, b: Vector3, width: float) -> void:
	var d := b - a
	var l := maxf(d.length(), 0.001)
	var y := d / l
	var x := y.cross(Vector3.UP if absf(y.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	mi.global_transform = Transform3D(Basis(x * width, y * l, z), (a + b) * 0.5)

static func _shape_bolt(segs: Array, from: Vector3, to: Vector3, width: float) -> void:
	var n := segs.size()
	var jitter := clampf(from.distance_to(to) * 0.07, 0.08, 1.3)
	var prev := from
	for i in n:
		var p := to
		if i < n - 1:
			p = from.lerp(to, float(i + 1) / float(n)) + Vector3(randf_range(-jitter, jitter), randf_range(-jitter, jitter), randf_range(-jitter, jitter))
		_place(segs[i], prev, p, width)
		prev = p

static func _fade(root: Node3D, mat: ShaderMaterial, life: float) -> void:
	var tw := root.create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("life", v), 1.0, 0.0, maxf(life, 0.02)).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)

## Small hit / muzzle / impact burst: flare + sparks + (budgeted) light, all in the hero colour.
static func burst(where: Node, pos: Vector3, color: Color, scale_amount := 1.0) -> void:
	var s := clampf(scale_amount, 0.15, 4.0)
	BQStarFX.flare(where, pos, color, 1.1 * s, 0.22, 6.0, 2.2)
	if s >= 0.5:
		BQStarFX.sparks(where, pos, color, int(clampf(22.0 * s, 8.0, 70.0)), 8.0 * s, 0.38, 0.09, -7.0)
	if s >= 0.8:
		BQStarFX.light_flash(where, pos, color, 4.0 * s, 5.0 * s, 0.2)

## Power cast around a hero: body flare, ground ring, sparks, light. Scale ~1 for a skill, 2+ for an ultimate.
static func power(player: Node3D, color: Color, scale_amount := 1.0) -> void:
	if player == null:
		return
	var s := clampf(scale_amount, 0.3, 4.0)
	var c := player.global_position + Vector3.UP * 1.1
	BQStarFX.flare(player, c, color, 1.6 * s, 0.3, 6.0, 2.4)
	BQStarFX.ring(player, player.global_position, color, 2.4 * s, 0.32)
	if s >= 1.6:
		BQStarFX.ring(player, player.global_position, hot(color), 1.4 * s, 0.26)
	BQStarFX.sparks(player, c, color, int(clampf(30.0 * s, 12.0, 110.0)), 9.0 * s, 0.45, 0.11, -4.0)
	BQStarFX.light_flash(player, c, color, 5.0 * s, 5.0 * s, 0.28)
	if s >= 1.6:
		BQStarFX.shake(player, 0.12 * s, 0.25)

## Shield bubble around a hero for a while (Ziking's Control Guard): fresnel shell + ring, follows him.
static func shield(player: Node3D, color: Color, seconds: float) -> Node3D:
	if player == null:
		return null
	var old := player.get_node_or_null("HeroShield")
	if old != null:
		old.queue_free()
	var mi := MeshInstance3D.new()
	mi.name = "HeroShield"
	mi.add_to_group("HeroShield")
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	mi.mesh = sm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/star_fx_shell.gdshader")
	mat.set_shader_parameter("color", color)
	mat.set_shader_parameter("accent", hot(color))
	mat.set_shader_parameter("life", 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.add_child(mi)
	mi.position = Vector3(0, 1.0, 0)
	mi.scale = Vector3(0.9, 1.15, 0.9) * 0.4
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(0.95, 1.2, 0.95) * 1.15, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float): mat.set_shader_parameter("life", v), 0.0, 0.8, 0.14)
	tw.chain().tween_interval(maxf(seconds - 0.34, 0.05))
	tw.chain().tween_method(func(v: float): mat.set_shader_parameter("life", v), 0.8, 0.0, 0.2)
	tw.chain().tween_callback(mi.queue_free)
	BQStarFX.ring(player, player.global_position, color, 2.6, 0.25)
	return mi
