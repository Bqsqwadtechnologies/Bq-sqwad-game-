extends RefCounted
class_name BQTerminal
## LANDLY INTERNATIONAL AIRPORT terminal - a real, walk-in hall instead of one solid glass box
## (owner, 22 Dec: landmarks must be real 3D, enterable). Built in GDScript, no Blender:
##   - WAVE ROOF: one continuous mesh, arched across the hall and rippling along it, 3 m overhangs, solid
##     top (trimesh) so the Tier 46/50 roof snipers still land on it.
##   - GLASS CURTAIN WALLS on all sides with a steel mullion/transom grid; three walk-in ENTRANCES on the
##     landside (west) face, everything else closed with box collision.
##   - Inside: polished floor, 10 branching "tree" columns holding the roof, two check-in islands (12 desks
##     with bag belts and lit logos), DEPARTURES boards, rows of gate seating, ceiling light strips.
## ~9k triangles, a handful of materials, shared with Tier 46 (Airport Lockdown) / Tier 50 airport siege.
const HALF_X := 15.0
const HALF_Z := 60.0
const OVER := 3.0
const ENTRANCES := [-40.0, 0.0, 40.0]   # z offsets of the landside doors
const DOOR_W := 3.2                       # half width
const DOOR_H := 3.4

var t: Vector3

func _init(center: Vector3) -> void:
	t = center

## roof underside height at local (x, z)
static func roof_y(x: float, z: float) -> float:
	return 11.5 + 3.0 * cos(PI * x / 40.0) + 0.7 * sin(z * TAU / 40.0)

static func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color) -> void:
	var n := (p1 - p0).cross(p3 - p0).normalized()
	st.set_color(col)
	st.set_normal(n)
	for p in [p0, p1, p2, p0, p2, p3]:
		st.add_vertex(p)

static func _boxq(st: SurfaceTool, ctr: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var c := [ctr + Vector3(-h.x, -h.y, -h.z), ctr + Vector3(h.x, -h.y, -h.z), ctr + Vector3(h.x, h.y, -h.z), ctr + Vector3(-h.x, h.y, -h.z),
		ctr + Vector3(-h.x, -h.y, h.z), ctr + Vector3(h.x, -h.y, h.z), ctr + Vector3(h.x, h.y, h.z), ctr + Vector3(-h.x, h.y, h.z)]
	_quad(st, c[4], c[5], c[6], c[7], col)                  # +z
	_quad(st, c[1], c[0], c[3], c[2], col)                  # -z
	_quad(st, c[5], c[1], c[2], c[6], col.darkened(0.08))   # +x
	_quad(st, c[0], c[4], c[7], c[3], col.darkened(0.08))   # -x
	_quad(st, c[3], c[7], c[6], c[2], col.lightened(0.06))  # top
	_quad(st, c[0], c[1], c[5], c[4], col.darkened(0.3))    # bottom

func _collider(root: Node3D, ctr: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "TerminalWall"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	body.position = t + ctr
	root.add_child(body)

func _mi(root: Node3D, name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = t
	root.add_child(mi)
	return mi

static func _vc_mat(rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func build(root: Node3D, glass: Material, glow: Material, logo_glow: Material) -> Dictionary:
	var tris := 0
	# ------------------------------------------------------------------ wave roof
	var rf := SurfaceTool.new()
	rf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 18
	var nz := 60
	var x0 := -HALF_X - OVER
	var z0 := -HALF_Z - OVER
	var dx := (2.0 * (HALF_X + OVER)) / nx
	var dz := (2.0 * (HALF_Z + OVER)) / nz
	var top := Color(0.9, 0.91, 0.93)
	var under := Color(0.78, 0.72, 0.62)   # warm timber-look soffit
	for i in nx:
		for k in nz:
			var xa := x0 + dx * i
			var xb := xa + dx
			var za := z0 + dz * k
			var zb := za + dz
			var a := Vector3(xa, roof_y(xa, za), za)
			var b := Vector3(xb, roof_y(xb, za), za)
			var c := Vector3(xb, roof_y(xb, zb), zb)
			var d := Vector3(xa, roof_y(xa, zb), zb)
			var up := Vector3(0, 0.6, 0)
			_quad(rf, a + up, d + up, c + up, b + up, top)
			_quad(rf, a, b, c, d, under if (i + k) % 2 == 0 else under.darkened(0.05))
	# fascia round the edge
	for i in nx:
		var xa := x0 + dx * i
		var xb := xa + dx
		for zz in [z0, -z0]:
			_quad(rf, Vector3(xa, roof_y(xa, zz), zz), Vector3(xb, roof_y(xb, zz), zz), Vector3(xb, roof_y(xb, zz) + 0.6, zz), Vector3(xa, roof_y(xa, zz) + 0.6, zz), top.darkened(0.1))
	for k in nz:
		var za := z0 + dz * k
		var zb := za + dz
		for xx in [x0, -x0]:
			_quad(rf, Vector3(xx, roof_y(xx, za), za), Vector3(xx, roof_y(xx, zb), zb), Vector3(xx, roof_y(xx, zb) + 0.6, zb), Vector3(xx, roof_y(xx, za) + 0.6, za), top.darkened(0.1))
	var roof_mesh := rf.commit()
	_mi(root, "TerminalRoof", roof_mesh, _vc_mat(0.45, 0.2))
	var rbody := StaticBody3D.new()
	rbody.name = "TerminalRoofCollision"
	var rcs := CollisionShape3D.new()
	rcs.shape = roof_mesh.create_trimesh_shape()
	rbody.add_child(rcs)
	rbody.position = t
	root.add_child(rbody)
	tris += roof_mesh.get_faces().size() / 3
	# ------------------------------------------------------------------ glass walls + steel frame
	var gl := SurfaceTool.new()
	gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fr := SurfaceTool.new()
	fr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color(0.32, 0.34, 0.37)
	var step := 4.0
	# long walls (x = -HALF_X landside with doors, x = +HALF_X airside)
	for side in [-1.0, 1.0]:
		var x: float = side * HALF_X
		var z := -HALF_Z
		while z < HALF_Z - 0.01:
			var z2 := minf(z + step, HALF_Z)
			var ya := roof_y(x, z)
			var yb := roof_y(x, z2)
			var door := false
			if side < 0.0:
				for e in ENTRANCES:
					if absf((z + z2) * 0.5 - e) < DOOR_W:
						door = true
			var y0 := DOOR_H if door else 0.0
			_quad(gl, Vector3(x, y0, z), Vector3(x, y0, z2), Vector3(x, yb, z2), Vector3(x, ya, z), Color.WHITE)
			if not door:
				_collider(root, Vector3(x, 3.0, (z + z2) * 0.5), Vector3(0.4, 6.0, z2 - z))
			else:
				_boxq(fr, Vector3(x, DOOR_H + 0.15, (z + z2) * 0.5), Vector3(0.5, 0.3, z2 - z), Color(0.85, 0.15, 0.15))  # red canopy beam
			# mullion at z
			_boxq(fr, Vector3(x, ya * 0.5, z), Vector3(0.18, ya, 0.18), steel)
			z = z2
		for h in [4.2, 8.4]:   # transoms
			_boxq(fr, Vector3(x + side * 0.05, h, 0), Vector3(0.12, 0.14, HALF_Z * 2.0), steel)
		_collider(root, Vector3(x, 9.5, 0), Vector3(0.4, 7.0, HALF_Z * 2.0))   # upper wall above the doors
	# end walls (z = +-HALF_Z)
	for side in [-1.0, 1.0]:
		var z: float = side * HALF_Z
		var x := -HALF_X
		while x < HALF_X - 0.01:
			var x2 := minf(x + step, HALF_X)
			_quad(gl, Vector3(x, 0, z), Vector3(x2, 0, z), Vector3(x2, roof_y(x2, z), z), Vector3(x, roof_y(x, z), z), Color.WHITE)
			_boxq(fr, Vector3(x, roof_y(x, z) * 0.5, z), Vector3(0.18, roof_y(x, z), 0.18), steel)
			x = x2
		_collider(root, Vector3(0, 7.0, z), Vector3(HALF_X * 2.0, 14.0, 0.4))
	# ------------------------------------------------------------------ inside: tree columns, check-in, boards, seats
	var col_steel := Color(0.86, 0.87, 0.9)
	for zc in [-48.0, -24.0, 0.0, 24.0, 48.0]:
		for xc in [-6.5, 6.5]:
			var top_y := roof_y(xc, zc)
			_boxq(fr, Vector3(xc, 4.0, zc), Vector3(0.7, 8.0, 0.7), col_steel)
			_collider(root, Vector3(xc, 4.0, zc), Vector3(0.8, 8.0, 0.8))
			for br in [Vector3(2.6, 0, 2.6), Vector3(-2.6, 0, 2.6), Vector3(2.6, 0, -2.6), Vector3(-2.6, 0, -2.6)]:
				# branch: thin box from the trunk head to the roof, tilted
				var a := Vector3(xc, 8.0, zc)
				var b: Vector3 = Vector3(xc, top_y, zc) + br
				var mid := (a + b) * 0.5
				var len := a.distance_to(b)
				var bst := SurfaceTool.new()
				bst.begin(Mesh.PRIMITIVE_TRIANGLES)
				_boxq(bst, Vector3.ZERO, Vector3(0.28, len, 0.28), col_steel)
				var arr := bst.commit_to_arrays()
				var basis := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var cs: PackedColorArray = arr[Mesh.ARRAY_COLOR]
				for vi in vs.size():
					fr.set_color(cs[vi])
					fr.set_normal(basis * ns[vi])
					fr.add_vertex(mid + basis * vs[vi])
	# check-in islands: desks along both sides of a bag belt
	var desk := Color(0.92, 0.92, 0.94)
	var belt := Color(0.15, 0.15, 0.17)
	for zc in [-30.0, 30.0]:
		_boxq(fr, Vector3(-4.0, 0.35, zc), Vector3(1.2, 0.7, 16.0), belt)
		_boxq(fr, Vector3(-4.0, 2.6, zc), Vector3(0.4, 1.4, 16.0), Color(0.12, 0.25, 0.55))   # logo wall
		_collider(root, Vector3(-4.0, 0.6, zc), Vector3(4.6, 1.2, 16.0))
		for d in 6:
			var dz2: float = zc - 6.7 + d * 2.7
			for sx in [-1.0, 1.0]:
				_boxq(fr, Vector3(-4.0 + sx * 1.5, 0.55, dz2), Vector3(1.0, 1.1, 2.2), desk)
	# gate seating rows near the airside glass
	for zc in [-45.0, -15.0, 15.0, 45.0]:
		for row in 3:
			var xs := 8.5 + row * 1.6
			_boxq(fr, Vector3(xs, 0.45, zc), Vector3(0.6, 0.1, 9.0), Color(0.1, 0.32, 0.75))
			_boxq(fr, Vector3(xs + 0.28, 0.8, zc), Vector3(0.08, 0.6, 9.0), Color(0.1, 0.32, 0.75))
			_boxq(fr, Vector3(xs, 0.2, zc), Vector3(0.3, 0.4, 8.6), steel)
	# polished floor
	_quad(fr, Vector3(-HALF_X, 0.03, -HALF_Z), Vector3(-HALF_X, 0.03, HALF_Z), Vector3(HALF_X, 0.03, HALF_Z), Vector3(HALF_X, 0.03, -HALF_Z), Color(0.82, 0.8, 0.76))
	var glass_mesh := gl.commit()
	_mi(root, "TerminalGlass", glass_mesh, glass)
	var frame_mesh := fr.commit()
	var fm := _vc_mat(0.35, 0.4)
	_mi(root, "TerminalFrame", frame_mesh, fm)
	tris += glass_mesh.get_faces().size() / 3 + frame_mesh.get_faces().size() / 3
	# ceiling light strips under the roof + lit logo panels
	var ls := SurfaceTool.new()
	ls.begin(Mesh.PRIMITIVE_TRIANGLES)
	for xl in [-10.0, -2.0, 2.0, 10.0]:
		for k in nz:
			var za := -HALF_Z + (2.0 * HALF_Z) * k / nz
			var zb := za + (2.0 * HALF_Z) / nz
			_quad(ls, Vector3(xl - 0.15, roof_y(xl, za) - 0.05, za), Vector3(xl + 0.15, roof_y(xl, za) - 0.05, za), Vector3(xl + 0.15, roof_y(xl, zb) - 0.05, zb), Vector3(xl - 0.15, roof_y(xl, zb) - 0.05, zb), Color.WHITE)
	_mi(root, "TerminalLights", ls.commit(), glow)
	var lg := SurfaceTool.new()
	lg.begin(Mesh.PRIMITIVE_TRIANGLES)
	for zc in [-30.0, 30.0]:
		for sx in [-1.0, 1.0]:
			_boxq(lg, Vector3(-4.0 + sx * 0.21, 2.6, zc), Vector3(0.02, 0.9, 12.0), Color.WHITE)
	_mi(root, "TerminalLogos", lg.commit(), logo_glow)
	return {"tris": tris, "entrances": ENTRANCES.map(func(e): return t + Vector3(-HALF_X - 1.5, 0, e))}
