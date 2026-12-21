class_name BQGoodshinaFX
extends RefCounted
## Goodshina's power effects (The Storm), in her yellow/gold palette. Built on BQHeroFX lightning and
## BQStarFX flare/spark/ring/light helpers. Kept light for phones: small particle counts, one light per burst
## (BQHeroFX's light budget), no new meshes or rigs.
##   strike_charge   sword hand charges with crackles before the Electric Strike leaves
##   zap             yellow electric hit on an enemy (flare, sparks, tiny arcs)
##   vanish/reappear Disappearance: a crackling shimmer swallows her, a flash ring brings her back
##   blink           Teleport: afterimage streak of sparks along the path, flash at both ends
##   storm_cloud     Thunder Storm: a dark storm disc gathers above her for the length of the storm
##   storm_bolt      one sky bolt with a scorch ring where it lands
##   storm_finale    the closing shockwave

const YELLOW := Color(1.0, 0.8, 0.08)
const GOLD := Color(1.0, 0.62, 0.05)
const HOT := Color(1.0, 0.95, 0.55)      # bright core: pale yellow
const STORM := Color(0.16, 0.15, 0.22, 0.85)
const CLOUD_NODE := "GoodshinaStormCloud"


static func _scene(n: Node) -> Node:
	if n == null or not n.is_inside_tree():
		return null
	return n.get_tree().current_scene

static func arc(where: Node, from: Vector3, to: Vector3, life := 0.16, thickness := 0.045) -> Node3D:
	var steps := clampi(int(from.distance_to(to) / 0.7), 3, 14)
	var bolt := BQHeroFX.lightning(where, from, to, YELLOW, steps, thickness * 3.4, life)
	if bolt != null:
		bolt.name = "GoodshinaArc"
		bolt.add_to_group("GoodshinaArc")
	return bolt

static func zap(where: Node, pos: Vector3, scale_amount := 1.0) -> void:
	if _scene(where) == null:
		return
	BQStarFX.flare(where, pos, YELLOW, 1.2 * scale_amount, 0.3, 6.0, 2.2)
	BQStarFX.flare(where, pos, HOT, 0.5 * scale_amount, 0.15, 4.0, 1.5)
	BQStarFX.sparks(where, pos, GOLD, int(26 * scale_amount), 9.0 * scale_amount, 0.45, 0.09, -8.0)
	for i in 2:
		var off := Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)) * 0.8 * scale_amount
		arc(where, pos, pos + off, 0.12, 0.03)

static func strike_charge(player: Node3D, hand: Vector3, forward: Vector3) -> void:
	if _scene(player) == null:
		return
	BQStarFX.flare(player, hand, YELLOW, 0.9, 0.25, 6.0, 2.4)
	BQStarFX.flare(player, hand, HOT, 0.4, 0.15, 4.0, 1.6)
	BQStarFX.sparks(player, hand, YELLOW, 24, 12.0, 0.3, 0.07, 0.0, 25.0, forward)
	for i in 3:
		arc(player, hand, hand + Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.8), randf_range(-0.6, 0.6)), 0.1, 0.025)
	BQStarFX.shake(player, 0.08, 0.12)

static func vanish(player: Node3D) -> void:
	if _scene(player) == null:
		return
	var c := player.global_position + Vector3.UP * 1.0
	BQStarFX.flare(player, c, YELLOW, 1.6, 0.35, 6.0, 0.4)     # shrinks in: she is swallowed
	BQStarFX.sparks(player, c, YELLOW, 50, 3.0, 0.9, 0.06, 2.5)  # sparks drift up
	BQStarFX.ring(player, player.global_position, GOLD, 2.2, 0.4)
	for i in 4:
		var a := float(i) / 4.0 * TAU
		arc(player, c + Vector3(cos(a), randf_range(-0.6, 0.8), sin(a)) * 0.9, c, 0.14, 0.03)
	BQStarFX.light_flash(player, c, YELLOW, 4.0, 5.0, 0.3)

static func reappear(player: Node3D) -> void:
	if _scene(player) == null:
		return
	var c := player.global_position + Vector3.UP * 1.0
	BQStarFX.flare(player, c, HOT, 0.6, 0.25, 6.0, 3.2)
	BQStarFX.sparks(player, c, YELLOW, 40, 8.0, 0.5, 0.08, -6.0)
	BQStarFX.ring(player, player.global_position, YELLOW, 3.0, 0.45)
	BQStarFX.light_flash(player, c, YELLOW, 6.0, 6.0, 0.3)

static func blink(player: Node3D, from: Vector3, to: Vector3) -> void:
	if _scene(player) == null:
		return
	var a := from + Vector3.UP
	var b := to + Vector3.UP
	BQStarFX.flare(player, a, YELLOW, 1.1, 0.25, 6.0, 0.5)
	arc(player, a, b, 0.2, 0.05)
	var n := clampi(int(a.distance_to(b) / 1.5), 2, 8)
	for i in n:
		var p := a.lerp(b, (float(i) + 0.5) / float(n))
		BQStarFX.sparks(player, p, GOLD, 8, 2.0, 0.4, 0.07, 1.0)
	BQStarFX.flare(player, b, HOT, 0.5, 0.2, 6.0, 3.0)
	BQStarFX.ring(player, to, YELLOW, 2.0, 0.35)
	BQStarFX.light_flash(player, b, YELLOW, 5.0, 6.0, 0.25)

## A dark storm disc that gathers 14 m above her and follows her until it fades.
static func storm_cloud(player: Node3D, seconds: float, radius := 12.0) -> MeshInstance3D:
	var scene := _scene(player)
	if scene == null:
		return null
	var old := scene.get_node_or_null(CLOUD_NODE)
	if old != null:
		old.queue_free()
	var mi := MeshInstance3D.new()
	mi.name = CLOUD_NODE
	mi.add_to_group(CLOUD_NODE)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 0.8
	cyl.height = 0.25
	cyl.radial_segments = 20
	cyl.rings = 1
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(STORM.r, STORM.g, STORM.b, 0.0)
	mat.emission_enabled = true
	mat.emission = GOLD * 0.15
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mi)
	mi.global_position = player.global_position + Vector3.UP * 14.0
	mi.scale = Vector3(radius * 0.3, 1.0, radius * 0.3)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 1.0, radius), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", STORM.a, 0.4)
	tw.chain().tween_interval(maxf(0.1, seconds - 0.9))
	tw.chain().tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.chain().tween_callback(mi.queue_free)
	# follow her while it lasts
	var follow := func(_t: float):
		if is_instance_valid(player) and is_instance_valid(mi):
			mi.global_position = mi.global_position.lerp(player.global_position + Vector3.UP * 14.0, 0.15)
	mi.create_tween().tween_method(follow, 0.0, 1.0, seconds)
	return mi

static func storm_bolt(player: Node3D, point: Vector3) -> void:
	if _scene(player) == null:
		return
	var sky := point + Vector3(randf_range(-2, 2), 14.0, randf_range(-2, 2))
	arc(player, sky, point, 0.22, 0.07)
	arc(player, sky, point + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)), 0.15, 0.03)
	BQStarFX.flare(player, point + Vector3.UP * 0.3, YELLOW, 1.4, 0.3, 6.0, 2.2)
	BQStarFX.sparks(player, point + Vector3.UP * 0.2, GOLD, 22, 8.0, 0.5, 0.08, -9.0)
	BQStarFX.ring(player, point, GOLD, 2.6, 0.35)

static func storm_finale(player: Node3D, radius: float) -> void:
	if _scene(player) == null:
		return
	var c := player.global_position + Vector3.UP * 1.0
	BQStarFX.flare(player, c, YELLOW, 4.0, 0.5, 6.0, 2.2)
	BQStarFX.flare(player, c, HOT, 1.6, 0.25, 4.0, 1.6)
	BQStarFX.ring(player, player.global_position, YELLOW, radius, 0.55)
	BQStarFX.ring(player, player.global_position, GOLD, radius * 0.6, 0.4)
	BQStarFX.sparks(player, c, YELLOW, 90, 18.0, 0.7, 0.1, -5.0)
	BQStarFX.light_flash(player, c, YELLOW, 10.0, radius * 2.0, 0.5)
	for i in 6:
		var a := float(i) / 6.0 * TAU + randf() * 0.4
		var d := radius * randf_range(0.4, 0.9)
		arc(player, c, player.global_position + Vector3(cos(a) * d, 0.1, sin(a) * d), 0.2, 0.04)
	BQStarFX.shake(player, 0.4, 0.35)
