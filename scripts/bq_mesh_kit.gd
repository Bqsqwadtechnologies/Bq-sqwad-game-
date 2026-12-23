extends RefCounted
class_name BQMeshKit
## Small toolkit for building real landmark geometry in GDScript (no Blender): merged vertex-coloured meshes
## (one draw call per material), boxes, prisms, cylinders, domes, box colliders. Used by the casino, library ...
var st := SurfaceTool.new()
var glow := SurfaceTool.new()     # unshaded vertex-colour surface: screens, lamps, neon, lit windows
var origin := Vector3.ZERO
var colliders: Array = []          # [centre, size, yaw]

func _init(o: Vector3) -> void:
	origin = o
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	glow.begin(Mesh.PRIMITIVE_TRIANGLES)

static func quad(s: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color) -> void:
	var n := (p1 - p0).cross(p3 - p0).normalized()
	s.set_color(col)
	s.set_normal(n)
	for p in [p0, p1, p2, p0, p2, p3]:
		s.add_vertex(p)

## axis box (optionally rotated about Y by yaw radians around its own centre); faces shaded slightly per side
func box(c: Vector3, size: Vector3, col: Color, yaw := 0.0, lit := false, collide := false) -> void:
	var s := glow if lit else st
	var h := size * 0.5
	var b := Basis(Vector3.UP, yaw)
	var v := []
	for k in 8:
		v.append(c + b * Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z))
	quad(s, v[4], v[5], v[7], v[6], col)                    # +z
	quad(s, v[1], v[0], v[2], v[3], col)                    # -z
	quad(s, v[5], v[1], v[3], v[7], col.darkened(0.07))     # +x
	quad(s, v[0], v[4], v[6], v[2], col.darkened(0.07))     # -x
	quad(s, v[2], v[6], v[7], v[3], col.lightened(0.05))    # top
	quad(s, v[0], v[1], v[5], v[4], col.darkened(0.25))     # bottom
	if collide:
		colliders.append([c, size, yaw])

func collider(c: Vector3, size: Vector3, yaw := 0.0) -> void:
	colliders.append([c, size, yaw])

## sloped collider (ramps over steps): basis instead of yaw
func collider_basis(c: Vector3, size: Vector3, b: Basis) -> void:
	colliders.append([c, size, b])

## vertical cylinder (sides + top), n sides; taper = top radius factor
func cyl(c: Vector3, r: float, h: float, col: Color, n := 12, taper := 1.0, lit := false, cap := true) -> void:
	var s := glow if lit else st
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		var q0 := c + Vector3(cos(a0) * r * taper, h, sin(a0) * r * taper)
		var q1 := c + Vector3(cos(a1) * r * taper, h, sin(a1) * r * taper)
		quad(s, p1, p0, q0, q1, col.darkened(0.12 * absf(sin(a0 * 0.5))))
		if cap:
			s.set_color(col.lightened(0.05)); s.set_normal(Vector3.UP)
			s.add_vertex(c + Vector3(0, h, 0)); s.add_vertex(q1); s.add_vertex(q0)

## hemisphere dome (rings x n), squash sy
func dome(c: Vector3, r: float, col: Color, rings := 6, n := 20, sy := 1.0) -> void:
	for j in rings:
		var b0 := PI * 0.5 * j / rings
		var b1 := PI * 0.5 * (j + 1) / rings
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var f := func(a: float, b: float) -> Vector3: return c + Vector3(cos(a) * cos(b) * r, sin(b) * r * sy, sin(a) * cos(b) * r)
			quad(st, f.call(a1, b0), f.call(a0, b0), f.call(a0, b1), f.call(a1, b1), col.lightened(0.15 * j / rings))

## triangular prism (pediment): base from a to b (horizontal, along x), apex height h, depth d toward -z
func pediment(a: Vector3, b: Vector3, h: float, d: float, col: Color) -> void:
	var m := (a + b) * 0.5 + Vector3(0, h, 0)
	var dz := Vector3(0, 0, -d)
	st.set_color(col); st.set_normal(Vector3(0, 0, -1))
	for p in [a + dz, m + dz, b + dz]:
		st.add_vertex(p)
	quad(st, a, a + dz, m + dz, m, col.darkened(0.05))
	quad(st, m, m + dz, b + dz, b, col.darkened(0.05))

static func vc_mat(rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## commit meshes + colliders under root; returns triangle count
func commit(root: Node3D, name: String, rough := 0.75, metal := 0.1) -> int:
	var tris := 0
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.name = name
		mi.mesh = mesh
		mi.material_override = vc_mat(rough, metal)
		mi.position = origin
		root.add_child(mi)
		tris += mesh.get_faces().size() / 3
	var gm := glow.commit()
	if gm.get_surface_count() > 0:
		var gi := MeshInstance3D.new()
		gi.name = name + "Glow"
		gi.mesh = gm
		gi.material_override = glow_mat()
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.position = origin
		root.add_child(gi)
		tris += gm.get_faces().size() / 3
	if not colliders.is_empty():
		var body := StaticBody3D.new()
		body.name = name + "Collision"
		body.position = origin
		for cd in colliders:
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = cd[1]
			cs.shape = bs
			cs.position = cd[0]
			if cd[2] is Basis:
				cs.basis = cd[2]
			else:
				cs.rotation.y = cd[2]
			body.add_child(cs)
		root.add_child(body)
	return tris
