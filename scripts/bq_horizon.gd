extends Node3D
## BQHorizon: everything you see BEYOND the streets of Landly City, so the city never ends at a flat green edge.
## Landly is an island city:
##   * a sand BEACH ring with palm trees and a boardwalk promenade (walkable, railing + invisible sea wall at 334 m)
##   * the SEA all round (shaders/landly_water.gdshader, waves + sun glint, darkens at night)
##   * the MAINLAND across the water: a ring of green hills and rocky, snow-capped mountains 1.5-3.5 km out
##   * the LANDLY BAY BRIDGE: an orange suspension bridge running north from the island to the mainland
##   * a striped LIGHTHOUSE on a rocky islet whose beam sweeps the bay at night
##   * ferries and sailboats cruising round the island
## Phone safety: ~16k triangles in a handful of meshes, no real lights, no per-frame scripts except 6 boats
## and the lighthouse beam (cheap transforms). Far meshes fade into the fog. No Blender: all built here in code.

const WATER_SHADER := preload("res://shaders/landly_water.gdshader")
const SKYLINE_SHADER := preload("res://shaders/landly_skyline.gdshader")
const SKYLINE_FROM := 440.0     # BQCity building meshes end at 480 m; the far boxes take over from here
const TEX := "res://assets/city/real/"
const SHORE := 300.0        # city grass ends here
const RAIL := 334.0         # promenade railing / sea wall
const SEA_Y := -0.45
const BRIDGE_X := 0.0

var stats := {"triangles": 0, "palms": 0, "boats": 0}
var _water_mat: ShaderMaterial
var _sky_mat: ShaderMaterial
var _night_mats: Array = []         # [material, day_energy, night_energy]
var _beam: Node3D
var _beam_mat: StandardMaterial3D
var _boats: Array = []              # [node, radius, speed, phase, bob]
var _t := 0.0
var _tick := 0.0
var noise := FastNoiseLite.new()

## a tiny mesh builder: triangles with flat or given normals and vertex colours
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	func tri(a: Vector3, b: Vector3, cc: Vector3, col: Color, out := Vector3.ZERO, na := Vector3.ZERO, nb := Vector3.ZERO, nc := Vector3.ZERO, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
		var fn := (b - a).cross(cc - a)
		if fn.length_squared() < 1e-10:
			return
		fn = fn.normalized()
		if out != Vector3.ZERO and fn.dot(out) < 0.0:
			var t := b; b = cc; cc = t
			var tn := nb; nb = nc; nc = tn
			var tu := ub; ub = uc; uc = tu
			fn = -fn
		if na == Vector3.ZERO:
			na = fn; nb = fn; nc = fn
		# Godot front faces are clockwise: emit a, c, b
		v.append_array([a, cc, b]); n.append_array([na, nc, nb]); c.append_array([col, col, col]); uv.append_array([ua, uc, ub])
	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, col: Color, out: Vector3, ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO, ud := Vector2.ZERO) -> void:
		tri(a, b, cc, col, out, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, ua, ub, uc)
		tri(a, cc, d, col, out, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, ua, uc, ud)
	## axis-aligned box (rotated by `b`) centred at `p`
	func box(p: Vector3, size: Vector3, col: Color, b := Basis.IDENTITY) -> void:
		var h := size * 0.5
		var k := []
		for i in 8:
			k.append(p + b * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
		var faces := [[0, 1, 3, 2, Vector3(0, 0, -1)], [4, 5, 7, 6, Vector3(0, 0, 1)], [0, 2, 6, 4, Vector3(-1, 0, 0)],
			[1, 3, 7, 5, Vector3(1, 0, 0)], [2, 3, 7, 6, Vector3(0, 1, 0)], [0, 1, 5, 4, Vector3(0, -1, 0)]]
		for f in faces:
			quad(k[f[0]], k[f[1]], k[f[2]], k[f[3]], col, b * f[4])
	## a beam from a to b with a square cross-section
	func beam(a: Vector3, b: Vector3, w: float, col: Color) -> void:
		var d := b - a
		var l := d.length()
		if l < 0.01:
			return
		var z := d / l
		var up := Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT
		var x := up.cross(z).normalized()
		var y := z.cross(x)
		box((a + b) * 0.5, Vector3(w, w, l), col, Basis(x, y, z))
	func cyl(cen: Vector3, r0: float, r1: float, y0: float, y1: float, seg: int, col: Color) -> void:
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			quad(cen + d0 * r0 + Vector3(0, y0, 0), cen + d1 * r0 + Vector3(0, y0, 0), cen + d1 * r1 + Vector3(0, y1, 0), cen + d0 * r1 + Vector3(0, y1, 0), col, (d0 + d1) * 0.5)
			if r1 > 0.01:
				tri(cen + Vector3(0, y1, 0), cen + d0 * r1 + Vector3(0, y1, 0), cen + d1 * r1 + Vector3(0, y1, 0), col, Vector3.UP)
	func count() -> int:
		return v.size() / 3
	func mesh(mat: Material) -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		var m := ArrayMesh.new()
		if v.size() > 0:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			m.surface_set_material(0, mat)
		return m

func build() -> void:
	name = "Horizon"
	noise.seed = 7171
	noise.frequency = 0.0016
	noise.fractal_octaves = 4
	_build_beach()
	_build_sea()
	_build_skyline()
	_build_mainland()
	_build_bridge()
	_build_lighthouse()
	_build_boats()
	_tune_env.call_deferred()

## phones (2 Jan 2027): the whole horizon in one frame was a ~120 ms hitch right after the city finished
## streaming; build_async() does one part per frame (same RNG/noise order = same island).
signal horizon_built
func build_async() -> void:
	name = "Horizon"
	noise.seed = 7171
	noise.frequency = 0.0016
	noise.fractal_octaves = 4
	for step in [_build_beach, _build_sea, _build_skyline, _build_mainland, _build_bridge, _build_lighthouse, _build_boats]:
		step.call()
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_tune_env()
	horizon_built.emit()

func _add(g: Geo, mat: Material, node_name: String, vis_end := 0.0, shadows := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = g.mesh(mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = vis_end * 0.1
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mi)
	stats["triangles"] += g.count()
	return mi

func _vc_mat(rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	return m

func _glow_mat(col: Color, day := 0.0, night := 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = day
	_night_mats.append([m, day, night])
	return m

# ------------------------------------------------------------------ beach + promenade (walkable)
func _ring_strips(g: Geo, r0: float, r1: float, y0: float, y1: float, col: Color, tile := 0.0) -> void:
	# a square ring between half-sizes r0 and r1 (4 trapezoids), y0 at r0 and y1 at r1
	var c0 := [Vector3(-r0, y0, -r0), Vector3(r0, y0, -r0), Vector3(r0, y0, r0), Vector3(-r0, y0, r0)]
	var c1 := [Vector3(-r1, y1, -r1), Vector3(r1, y1, -r1), Vector3(r1, y1, r1), Vector3(-r1, y1, r1)]
	for i in 4:
		var a: Vector3 = c0[i]; var b: Vector3 = c0[(i + 1) % 4]; var cc: Vector3 = c1[(i + 1) % 4]; var d: Vector3 = c1[i]
		var uv := func(p: Vector3) -> Vector2: return Vector2(p.x, p.z) * tile
		g.quad(a, b, cc, d, col, Vector3.UP, uv.call(a), uv.call(b), uv.call(cc), uv.call(d))

func _build_beach() -> void:
	var sand := StandardMaterial3D.new()
	sand.albedo_texture = load(TEX + "sand.jpg")
	sand.normal_enabled = true
	sand.normal_texture = load(TEX + "sand_n.jpg")
	sand.vertex_color_use_as_albedo = true
	sand.roughness = 0.95
	var g := Geo.new()
	_ring_strips(g, SHORE, RAIL - 8.0, 0.015, 0.015, Color(1, 0.97, 0.9), 0.12)        # dry sand
	_ring_strips(g, RAIL + 0.5, RAIL + 34.0, -0.2, -3.0, Color(0.78, 0.72, 0.6), 0.12)  # wet sand under the waves
	_add(g, sand, "Beach")
	# boardwalk promenade (wood planks) + railing
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = load(TEX + "floor_wood.jpg")
	wood.vertex_color_use_as_albedo = true
	wood.roughness = 0.8
	var bw := Geo.new()
	_ring_strips(bw, RAIL - 8.0, RAIL, 0.06, 0.06, Color(0.85, 0.72, 0.58), 0.25)
	for i in 4:     # boardwalk edge facing the sea
		var s := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		var a := Vector3(s[i].x * RAIL, 0.06, s[i].y * RAIL)
		var b := Vector3(s[(i + 1) % 4].x * RAIL, 0.06, s[(i + 1) % 4].y * RAIL)
		bw.quad(a, b, b + Vector3(0, -1.2, 0), a + Vector3(0, -1.2, 0), Color(0.6, 0.5, 0.4), Vector3(a.x + b.x, 0, a.z + b.z).normalized())
	_add(bw, wood, "Boardwalk")
	var rail := Geo.new()
	var steel := Color(0.82, 0.84, 0.86)
	for i in 4:
		var s := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		var r := RAIL - 0.3
		var a := Vector3(s[i].x * r, 0, s[i].y * r)
		var b := Vector3(s[(i + 1) % 4].x * r, 0, s[(i + 1) % 4].y * r)
		rail.beam(a + Vector3(0, 1.25, 0), b + Vector3(0, 1.25, 0), 0.09, steel)
		rail.beam(a + Vector3(0, 0.75, 0), b + Vector3(0, 0.75, 0), 0.05, steel)
		var posts := int(a.distance_to(b) / 6.0)
		for k in posts + 1:
			var p := a.lerp(b, float(k) / posts)
			rail.beam(p + Vector3(0, 0.06, 0), p + Vector3(0, 1.3, 0), 0.08, steel)
	_add(rail, _vc_mat(0.35), "Railing", 220.0)
	# promenade lamps every 30 m (glowing heads, no real lights)
	var lamps := Geo.new()
	var heads := Geo.new()
	for i in 4:
		var s := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		var r := RAIL - 1.2
		var a := Vector3(s[i].x * r, 0, s[i].y * r)
		var b := Vector3(s[(i + 1) % 4].x * r, 0, s[(i + 1) % 4].y * r)
		var n := int(a.distance_to(b) / 30.0)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n)
			lamps.cyl(p, 0.09, 0.07, 0.06, 4.2, 6, Color(0.12, 0.13, 0.15))
			heads.box(p + Vector3(0, 4.35, 0), Vector3(0.45, 0.3, 0.45), Color.WHITE)
	_add(lamps, _vc_mat(0.4), "PromenadeLamps", 260.0)
	_add(heads, _glow_mat(Color(1.0, 0.85, 0.6), 0.0, 4.0), "PromenadeLampGlow", 600.0)
	# collision: sand + boardwalk floor and an invisible sea wall at the railing
	var body := StaticBody3D.new()
	body.name = "BeachCollision"
	add_child(body)
	var floor_shape := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(RAIL * 2.0 + 2.0, 1.0, RAIL * 2.0 + 2.0)
	floor_shape.shape = fb
	floor_shape.position = Vector3(0, -0.485, 0)
	body.add_child(floor_shape)
	for i in 4:
		var w := CollisionShape3D.new()
		var wb := BoxShape3D.new()
		var along := RAIL * 2.0 + 2.0
		wb.size = Vector3(along, 12.0, 1.0) if i % 2 == 0 else Vector3(1.0, 12.0, along)
		w.shape = wb
		var off := RAIL - 0.3 + 0.5
		w.position = [Vector3(0, 6, -off), Vector3(off, 6, 0), Vector3(0, 6, off), Vector3(-off, 6, 0)][i]
		body.add_child(w)
	# palm trees along the dry sand
	_palms()

func _palms() -> void:
	var g := Geo.new()
	# one palm: a leaning, curving trunk and 8 drooping fronds
	var top := Vector3.ZERO
	var prev := Vector3.ZERO
	for i in 8:
		var t := (i + 1) / 8.0
		var p := Vector3(t * t * 1.6, t * 9.0, 0)
		_seg(g, prev, p, lerpf(0.28, 0.16, t), Color(0.55, 0.45, 0.33))
		prev = p
	top = prev
	for f in 8:
		var a := TAU * f / 8.0 + 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		var side := dir.cross(Vector3.UP).normalized()
		var mid := top + dir * 2.2 + Vector3(0, 0.5, 0)
		var tip := top + dir * 4.2 + Vector3(0, -1.4, 0)
		var leaf := Color(0.28, 0.5, 0.2) if f % 2 == 0 else Color(0.34, 0.56, 0.22)
		for s in [-1.0, 1.0]:
			g.tri(top, mid + side * 0.7 * s, mid, leaf, Vector3.UP)
			g.tri(mid, mid + side * 0.7 * s, tip, leaf, Vector3.UP)
	var leaf_mat := _vc_mat(0.8)
	leaf_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = g.mesh(leaf_mat)
	var spots: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for i in 4:
		var n := 18
		for k in n:
			var along := -SHORE + 20.0 + (SHORE * 2.0 - 40.0) * (k + rng.randf_range(0.2, 0.8)) / n
			var inset := rng.randf_range(SHORE + 6.0, RAIL - 12.0)
			var p: Vector3 = [Vector3(along, 0, -inset), Vector3(inset, 0, along), Vector3(-along, 0, inset), Vector3(-inset, 0, -along)][i]
			if absf(p.x - BRIDGE_X) < 16.0 and p.z < 0.0:
				continue
			spots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.25)), p))
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Palms"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mmi.visibility_range_end = 520.0
	add_child(mmi)
	stats["palms"] = spots.size()
	stats["triangles"] += g.count() * spots.size()

func _seg(g: Geo, a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var z := (b - a).normalized()
	var x := Vector3.FORWARD.cross(z).normalized()
	if x.length_squared() < 0.5:
		x = Vector3.RIGHT
	var y := z.cross(x)
	for i in 6:
		var a0 := TAU * i / 6.0
		var a1 := TAU * (i + 1) / 6.0
		var d0 := x * cos(a0) + y * sin(a0)
		var d1 := x * cos(a1) + y * sin(a1)
		g.quad(a + d0 * r, a + d1 * r, b + d1 * r * 0.92, b + d0 * r * 0.92, col, (d0 + d1) * 0.5)

# ------------------------------------------------------------------ sea
func _build_sea() -> void:
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER_SHADER
	_water_mat.set_shader_parameter("deep_color", Color(0.02, 0.12, 0.2))
	_water_mat.set_shader_parameter("shallow_color", Color(0.05, 0.32, 0.38))
	_water_mat.set_shader_parameter("wave_scale", 0.22)
	_water_mat.set_shader_parameter("reflection", 0.55)
	var g := Geo.new()
	var rings := [RAIL - 2.0, 420.0, 700.0, 1200.0, 2200.0, 4200.0, 7000.0]
	for i in rings.size() - 1:
		_ring_strips(g, rings[i], rings[i + 1], SEA_Y, SEA_Y, Color.WHITE)
	_add(g, _water_mat, "Sea")

# ------------------------------------------------------------------ far skyline of the city itself
## The city's real buildings fade out at ~480 m (phone budget). From further away - the beach on the far side,
## the sea, the bridge, a helicopter - you now still see every building as a box in its facade colour, and at
## night thousands of lit windows. One mesh, ~5 triangles per building.
func _build_skyline() -> void:
	var city: Node = null
	for n in get_parent().get_children():
		if n != self and "skyline" in n:
			city = n
	if city == null:
		return
	var g := Geo.new()
	for b in city.skyline:
		var c: Vector3 = b[0]
		var yaw: float = b[1]
		var w: float = float(b[2]) * 0.97
		var d: float = float(b[3]) * 0.97
		var top: float = b[4]
		var col: Color = b[5]
		col.a = 1.0
		var bs := Basis(Vector3.UP, yaw)
		var k := [c + bs * Vector3(-w * 0.5, 0, -d * 0.5), c + bs * Vector3(w * 0.5, 0, -d * 0.5), c + bs * Vector3(w * 0.5, 0, d * 0.5), c + bs * Vector3(-w * 0.5, 0, d * 0.5)]
		var along := 0.0
		for i in 4:
			var p0: Vector3 = k[i]
			var p1: Vector3 = k[(i + 1) % 4]
			var l := p0.distance_to(p1)
			var out := (p1 - p0).cross(Vector3.UP)
			var a0 := Vector3(p0.x, c.y, p0.z); var a1 := Vector3(p1.x, c.y, p1.z)
			g.quad(a0, a1, a1 + Vector3(0, top - c.y, 0), a0 + Vector3(0, top - c.y, 0), col, out,
				Vector2(along, 0), Vector2(along + l, 0), Vector2(along + l, top - c.y), Vector2(along, top - c.y))
			along += l
		var tc := Color(col.r * 0.8, col.g * 0.8, col.b * 0.8, 0.0)     # alpha 0 = roof: no windows
		g.quad(Vector3(k[0].x, top, k[0].z), Vector3(k[1].x, top, k[1].z), Vector3(k[2].x, top, k[2].z), Vector3(k[3].x, top, k[3].z), tc, Vector3.UP)
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKYLINE_SHADER
	var mi := _add(g, _sky_mat, "CitySkyline")
	var gfx := get_node_or_null("/root/BQGraphics")
	mi.visibility_range_begin = SKYLINE_FROM * (float(gfx.view_scale()) if gfx != null and gfx.has_method("view_scale") else 1.0)
	mi.visibility_range_begin_margin = 30.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	stats["skyline"] = city.skyline.size()

# ------------------------------------------------------------------ mainland: hills and snowy mountains
func _height(p: Vector2) -> float:
	var r := p.length()
	var a := atan2(p.y, p.x)
	var shore := 1150.0 + 120.0 * sin(a * 3.0 + 1.0) + 70.0 * sin(a * 7.0)
	var k := clampf((r - shore) / 800.0, 0.0, 1.0)
	var ridge := 1.0 - absf(noise.get_noise_2d(p.x, p.y))
	ridge = ridge * ridge
	var hills := (noise.get_noise_2d(p.x * 2.5 + 900.0, p.y * 2.5) * 0.5 + 0.5) * 70.0
	var mtn := ridge * 360.0 * smoothstep(0.15, 1.0, k)
	return -6.0 + smoothstep(0.0, 0.12, k) * (14.0 + hills) + mtn

func _ground_col(h: float, slope: float, r_rng: float) -> Color:
	if h < 4.0:
		return Color(0.8, 0.74, 0.6)
	var grass := Color(0.24, 0.38, 0.18).lerp(Color(0.33, 0.42, 0.2), r_rng)
	var rock := Color(0.42, 0.4, 0.38)
	var col := grass.lerp(rock, clampf((h - 170.0) / 110.0 + slope * 1.2 - 0.35, 0.0, 1.0))
	return col.lerp(Color(0.93, 0.94, 0.97), clampf((h - 290.0) / 40.0 - slope * 0.5, 0.0, 1.0))

func _build_mainland() -> void:
	var g := Geo.new()
	var seg := 200
	var radii := [950.0, 1080.0, 1200.0, 1330.0, 1480.0, 1650.0, 1850.0, 2080.0, 2350.0, 2700.0, 3100.0]
	var pts := []
	for j in radii.size():
		var row := []
		for i in seg:
			var a := TAU * i / seg
			var p := Vector2(cos(a), sin(a)) * float(radii[j])
			row.append(Vector3(p.x, _height(p), p.y))
		pts.append(row)
	var e := 25.0
	var nrm := func(q: Vector3) -> Vector3:
		var p := Vector2(q.x, q.z)
		var hx := _height(p + Vector2(e, 0)) - _height(p - Vector2(e, 0))
		var hz := _height(p + Vector2(0, e)) - _height(p - Vector2(0, e))
		return Vector3(-hx, 2.0 * e, -hz).normalized()
	for j in radii.size() - 1:
		for i in seg:
			var a: Vector3 = pts[j][i]; var b: Vector3 = pts[j][(i + 1) % seg]
			var c: Vector3 = pts[j + 1][(i + 1) % seg]; var d: Vector3 = pts[j + 1][i]
			for t in [[a, b, c], [a, c, d]]:
				var na: Vector3 = nrm.call(t[0]); var nb: Vector3 = nrm.call(t[1]); var nc: Vector3 = nrm.call(t[2])
				var hm: float = (t[0].y + t[1].y + t[2].y) / 3.0
				var slope := 1.0 - (na.y + nb.y + nc.y) / 3.0
				var col := _ground_col(hm, slope, fposmod(sin(float(i) * 12.9898 + j * 78.233) * 43758.5, 1.0))
				g.tri(t[0], t[1], t[2], col, Vector3.UP, na, nb, nc)
	_add(g, _vc_mat(1.0), "Mainland")
	# a far skyline of the mainland town on the north shore, beside the bridge landing
	var town := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in 40:
		var p := Vector3(BRIDGE_X + rng.randf_range(-260.0, 260.0), 0, -rng.randf_range(1200.0, 1380.0))
		var gy := maxf(_height(Vector2(p.x, p.z)), 0.0)
		var h := rng.randf_range(12.0, 70.0)
		var w := rng.randf_range(10.0, 22.0)
		town.box(Vector3(p.x, gy + h * 0.5 - 2.0, p.z), Vector3(w, h, rng.randf_range(10.0, 20.0)), Color(0.62, 0.66, 0.72).lerp(Color(0.85, 0.82, 0.76), rng.randf()))
	_add(town, _vc_mat(0.6), "MainlandTown")
	var win := Geo.new()
	for i in 120:
		var p := Vector3(BRIDGE_X + rng.randf_range(-260.0, 260.0), rng.randf_range(4.0, 50.0), -1195.0 + rng.randf_range(-6.0, 0.0))
		win.box(p, Vector3(rng.randf_range(2.0, 6.0), 1.2, 0.4), Color.WHITE)
	_add(win, _glow_mat(Color(1.0, 0.82, 0.5), 0.0, 3.0), "MainlandTownLights")

# ------------------------------------------------------------------ Landly Bay Bridge (scenery: past the sea wall)
func _build_bridge() -> void:
	var g := Geo.new()
	var orange := Color(0.78, 0.26, 0.12)
	var deck_col := Color(0.35, 0.35, 0.37)
	var z0 := -RAIL - 4.0
	var z_land := -1250.0
	var ta := -620.0
	var tb := -1040.0
	var dy := 26.0
	var deck := func(z: float) -> float:
		return lerpf(1.0, dy, clampf((z0 - z) / 90.0, 0.0, 1.0)) if z > -500.0 else (lerpf(dy, 14.0, clampf((-1160.0 - z) / 90.0, 0.0, 1.0)) if z < -1160.0 else dy)
	# deck in 40 m pieces so it follows the approach ramp
	var z := z0
	while z > z_land:
		var z2 := maxf(z - 40.0, z_land)
		var y1: float = deck.call(z)
		var y2: float = deck.call(z2)
		g.box(Vector3(BRIDGE_X, (y1 + y2) * 0.5, (z + z2) * 0.5), Vector3(26.0, 2.2, z - z2 + 0.1), deck_col, Basis(Vector3.RIGHT, atan2(y1 - y2, z - z2)))
		# truss under the deck
		g.box(Vector3(BRIDGE_X - 12.0, (y1 + y2) * 0.5 - 2.6, (z + z2) * 0.5), Vector3(1.0, 3.0, z - z2), orange, Basis(Vector3.RIGHT, atan2(y1 - y2, z - z2)))
		g.box(Vector3(BRIDGE_X + 12.0, (y1 + y2) * 0.5 - 2.6, (z + z2) * 0.5), Vector3(1.0, 3.0, z - z2), orange, Basis(Vector3.RIGHT, atan2(y1 - y2, z - z2)))
		z = z2
	# two towers, art-deco style: 2 legs, 4 portal beams
	var top := dy + 150.0
	for tz in [ta, tb]:
		for sx in [-1.0, 1.0]:
			g.box(Vector3(BRIDGE_X + sx * 14.0, top * 0.5 - 4.0, tz), Vector3(5.0, top + 8.0, 7.0), orange)
		for k in 4:
			var y := dy + 20.0 + k * 34.0
			g.box(Vector3(BRIDGE_X, y, tz), Vector3(28.0, 4.0, 4.0), orange)
		g.box(Vector3(BRIDGE_X, -2.0, tz), Vector3(40.0, 6.0, 16.0), Color(0.55, 0.55, 0.52))     # pier
	# main cables: back span (island anchor -> tower A), main span (A -> B, sagging), back span (B -> land)
	var spans := [[z0 - 20.0, dy + 6.0, ta, top], [ta, top, tb, top], [tb, top, z_land + 20.0, 14.0]]
	for sx in [-1.0, 1.0]:
		var x: float = BRIDGE_X + sx * 13.0
		for sp in spans:
			var n := 20
			var prev := Vector3.ZERO
			for k in n + 1:
				var t := float(k) / n
				var zz: float = lerpf(sp[0], sp[2], t)
				var yy: float = lerpf(sp[1], sp[3], t)
				if sp[1] == sp[3]:
					yy -= (1.0 - pow(2.0 * t - 1.0, 2.0)) * (top - dy - 8.0)
				var p := Vector3(x, yy, zz)
				if k > 0:
					g.beam(prev, p, 1.1, orange)
					var d_y: float = deck.call(zz)
					if k % 2 == 0 and yy - d_y > 3.0:
						g.beam(Vector3(x, d_y + 1.0, zz), p, 0.25, orange)       # suspender
				prev = p
	_add(g, _vc_mat(0.55), "BayBridge", 0.0, false)
	# aircraft warning lights on the tower tops and lamps along the deck
	var red := Geo.new()
	for tz in [ta, tb]:
		for sx in [-1.0, 1.0]:
			red.box(Vector3(BRIDGE_X + sx * 14.0, top + 1.0, tz), Vector3(1.2, 1.2, 1.2), Color.WHITE)
	_add(red, _glow_mat(Color(1.0, 0.1, 0.05), 1.0, 6.0), "BridgeBeacons")
	var lam := Geo.new()
	z = z0 - 20.0
	while z > z_land + 20.0:
		for sx in [-1.0, 1.0]:
			lam.box(Vector3(BRIDGE_X + sx * 12.5, float(deck.call(z)) + 6.0, z), Vector3(0.5, 0.4, 0.5), Color.WHITE)
		z -= 36.0
	_add(lam, _glow_mat(Color(1.0, 0.8, 0.45), 0.0, 5.0), "BridgeLamps")

# ------------------------------------------------------------------ lighthouse islet
func _build_lighthouse() -> void:
	var c := Vector3(725.0, 0.0, 300.0)
	var g := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 14:      # rocks
		var a := rng.randf() * TAU
		var p := c + Vector3(cos(a), 0, sin(a)) * rng.randf_range(4.0, 26.0)
		var s := rng.randf_range(5.0, 12.0)
		g.box(p + Vector3(0, s * 0.2 - 1.5, 0), Vector3(s, s * 0.7, s * rng.randf_range(0.7, 1.2)), Color(0.36, 0.34, 0.32).lerp(Color(0.5, 0.48, 0.44), rng.randf()), Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)))
	g.cyl(c, 18.0, 15.0, -1.0, 3.0, 12, Color(0.46, 0.45, 0.4))
	for k in 6:      # red and white bands
		g.cyl(c, lerpf(3.6, 2.4, k / 6.0), lerpf(3.6, 2.4, (k + 1) / 6.0), 3.0 + k * 5.5, 3.0 + (k + 1) * 5.5, 12, Color(0.95, 0.95, 0.93) if k % 2 == 0 else Color(0.78, 0.12, 0.1))
	g.cyl(c, 3.4, 3.4, 36.0, 36.6, 12, Color(0.15, 0.15, 0.16))
	g.cyl(c, 1.8, 0.0, 40.5, 43.0, 10, Color(0.15, 0.15, 0.16))
	g.box(c + Vector3(-8, 4.5, 2), Vector3(7, 3, 5), Color(0.93, 0.92, 0.88))       # keeper's cottage
	_add(g, _vc_mat(0.8), "Lighthouse")
	var lamp := Geo.new()
	lamp.cyl(c, 1.8, 1.8, 36.6, 40.5, 10, Color.WHITE)
	_add(lamp, _glow_mat(Color(1.0, 0.95, 0.75), 0.6, 8.0), "LighthouseLamp")
	# the sweeping beam: two long translucent cones, only at night
	_beam = Node3D.new()
	_beam.name = "LighthouseBeam"
	_beam.position = c + Vector3(0, 38.5, 0)
	add_child(_beam)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.no_depth_test = false
	_beam_mat.albedo_color = Color(1.0, 0.95, 0.7, 0.06)
	for s in [1.0, -1.0]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.6
		cm.bottom_radius = 14.0
		cm.height = 420.0
		cm.radial_segments = 10
		cm.rings = 1
		cm.cap_top = false
		cm.cap_bottom = false
		cone.mesh = cm
		cone.material_override = _beam_mat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.rotation = Vector3(0, 0, -PI * 0.5 * s - 0.03 * s)
		cone.position = Vector3(210.0 * s, -6.0, 0)
		_beam.add_child(cone)
	_beam.visible = false

# ------------------------------------------------------------------ boats cruising round the island
func _boat_mesh(kind: int) -> Geo:
	var g := Geo.new()
	var hull: Color = [Color(0.95, 0.95, 0.95), Color(0.12, 0.2, 0.36), Color(0.75, 0.15, 0.12)][kind % 3]
	var L := 34.0 if kind == 0 else 10.0
	var W := 9.0 if kind == 0 else 3.2
	g.box(Vector3(0, 0.6, 0), Vector3(W, 2.2, L * 0.8), hull)
	# pointed bow
	var f := L * 0.4
	var b := Vector3(0, 1.7, f + L * 0.2)
	g.tri(Vector3(-W * 0.5, 1.7, f), Vector3(W * 0.5, 1.7, f), b, hull, Vector3.UP)
	g.tri(Vector3(-W * 0.5, -0.5, f), Vector3(-W * 0.5, 1.7, f), b, hull, Vector3.LEFT)
	g.tri(Vector3(W * 0.5, -0.5, f), Vector3(W * 0.5, 1.7, f), b, hull, Vector3.RIGHT)
	if kind == 0:        # ferry: two cabin decks, funnel
		g.box(Vector3(0, 3.2, -2.0), Vector3(W * 0.9, 3.0, L * 0.55), Color(0.97, 0.97, 0.97))
		g.box(Vector3(0, 5.6, -4.0), Vector3(W * 0.7, 1.8, L * 0.3), Color(0.97, 0.97, 0.97))
		g.box(Vector3(0, 3.25, -2.0), Vector3(W * 0.92, 1.0, L * 0.5), Color(0.1, 0.15, 0.22))     # window band
		g.cyl(Vector3(0, 0, -8.0), 1.2, 1.1, 6.5, 9.5, 8, Color(0.85, 0.2, 0.12))
	else:                # sailboat: mast and two sails
		g.beam(Vector3(0, 1.7, 1.0), Vector3(0, 14.0, 1.0), 0.18, Color(0.85, 0.85, 0.85))
		var sail := Color(0.98, 0.97, 0.93)
		g.tri(Vector3(0, 2.4, 0.8), Vector3(0, 13.5, 0.9), Vector3(0, 2.4, -3.8), sail, Vector3.RIGHT)
		g.tri(Vector3(0, 2.4, 0.8), Vector3(0, 13.5, 0.9), Vector3(0, 2.4, -3.8), sail, Vector3.LEFT)
		g.tri(Vector3(0, 2.0, 1.4), Vector3(0, 12.0, 1.1), Vector3(0, 2.0, 5.4), sail, Vector3.RIGHT)
		g.tri(Vector3(0, 2.0, 1.4), Vector3(0, 12.0, 1.1), Vector3(0, 2.0, 5.4), sail, Vector3.LEFT)
	return g

func _build_boats() -> void:
	var specs := [[0, 470.0, 0.018, 0.0], [0, 820.0, -0.012, 2.5], [1, 400.0, 0.03, 1.0], [1, 520.0, -0.025, 3.7], [2, 640.0, 0.022, 5.0], [1, 760.0, 0.015, 4.2]]
	var mat := _vc_mat(0.5)
	for s in specs:
		var g := _boat_mesh(int(s[0]))
		var mi := MeshInstance3D.new()
		mi.name = "Boat"
		mi.mesh = g.mesh(mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 1600.0
		add_child(mi)
		_boats.append([mi, s[1], s[2], s[3], randf() * TAU])
		stats["boats"] += 1
		stats["triangles"] += g.count()
	_place_boats()

## boats follow a rounded square round the island so they never cut through the bridge piers
func _boat_pos(r: float, a: float) -> Vector3:
	var d := Vector2(cos(a), sin(a))
	var k := pow(pow(absf(d.x), 4.0) + pow(absf(d.y), 4.0), 0.25)
	return Vector3(d.x / k * r, SEA_Y - 0.6, d.y / k * r)

func _place_boats() -> void:
	for b in _boats:
		var a: float = float(b[3]) + _t * float(b[2])
		var p := _boat_pos(b[1], a)
		var ahead := _boat_pos(b[1], a + 0.01 * signf(b[2]))
		var node: Node3D = b[0]
		node.position = p
		node.look_at(Vector3(ahead.x, p.y, ahead.z), Vector3.UP, true)
		node.rotation.x = sin(_t * 1.1 + float(b[4])) * 0.025
		node.rotation.z = sin(_t * 0.8 + float(b[4])) * 0.04
		# the bridge spans x=-14..14 from z=-334 to -1400: keep boats out of the piers by passing under at speed
		# (deck is 26 m up; masts are 14 m) - nothing to do.

func _process(delta: float) -> void:
	_t += delta
	_place_boats()
	if _beam != null and _beam.visible:
		_beam.rotation.y += delta * 0.6
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.0
		_refresh_time_of_day()

func _night() -> float:
	var dn := get_tree().current_scene.get_node_or_null("DayNight") if get_tree().current_scene != null else null
	if dn != null and "night" in dn:
		return float(dn.night)
	return 0.0

func _refresh_time_of_day() -> void:
	var n := _night()
	if _water_mat != null:
		_water_mat.set_shader_parameter("night", n)
		var dn := get_tree().current_scene.get_node_or_null("DayNight") if get_tree().current_scene != null else null
		if dn != null and dn.get("sky_mat") != null:
			var hz = (dn.sky_mat as ShaderMaterial).get_shader_parameter("horizon_color")
			if hz is Color:
				_water_mat.set_shader_parameter("sky_color", hz)
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("night", n)
	for e in _night_mats:
		(e[0] as StandardMaterial3D).emission_energy_multiplier = lerpf(float(e[1]), float(e[2]), n)
	if _beam != null:
		_beam.visible = n > 0.45

## aerial perspective: far mountains take the sky colour instead of going flat grey
func _tune_env() -> void:
	var we: Array = get_tree().current_scene.find_children("*", "WorldEnvironment", true, false) if get_tree().current_scene != null else []
	for w in we:
		var env: Environment = (w as WorldEnvironment).environment
		if env != null and env.fog_enabled:
			env.fog_aerial_perspective = 0.55
			env.fog_sky_affect = 0.35
