extends RefCounted
class_name BQStadiumBowl
## LANDLY CITY STADIUM - real architecture instead of 36 rotated boxes (owner, 22 Dec: "real 3D, no fakes").
## One continuous elliptical seating BOWL built as real geometry: 12-row lower tier, glass VIP/hospitality
## band, 9-row steeper upper tier - every row a concrete tread + riser with a seat strip on it (crowd-filled
## seats tinted per cell), four walk-through GATE TUNNELS at the ends and sides, a continuous facade with
## vertical fins and a glazed concourse level, and a cantilevered ROOF ring on radial trusses with a light
## strip under its edge. ~30k triangles in 4 meshes (vertex colours, one material each), trimesh collision
## for stands + facade so the hero can walk in through the gates and climb the rows. No Blender, no imports.
const SEGS := 112
const GATE_W := 3.6        # half width of a gate tunnel (m)
const GATE_H := 4.4        # gate tunnel clear height (m)

var c: Vector3
var A: float
var B: float
var rng := RandomNumberGenerator.new()

func _init(center: Vector3, half_len: float, half_wid: float) -> void:
	c = center
	A = half_len
	B = half_wid
	rng.seed = 4205

func E(a: float, r: float, y: float) -> Vector3:
	return Vector3(cos(a) * A * r, y, sin(a) * B * r)

func _ang(i: int) -> float:
	return TAU * float(i) / float(SEGS)

## true when the middle of segment i lies inside one of the four gate openings
func in_gate(i: int, r := 1.2) -> bool:
	var a := TAU * (float(i) + 0.5) / float(SEGS)
	for g in [0.0, PI * 0.5, PI, PI * 1.5]:
		var d := absf(wrapf(a - g, -PI, PI))
		var speed := sqrt(pow(A * sin(g), 2.0) + pow(B * cos(g), 2.0)) * r
		if d * speed < GATE_W:
			return true
	return false

static func _quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color) -> void:
	## p0..p3 counter-clockwise seen from the visible side
	var n := (p1 - p0).cross(p3 - p0).normalized()
	st.set_color(col)
	st.set_normal(n)
	for p in [p0, p1, p2, p0, p2, p3]:
		st.add_vertex(p)

func _ring_wall(st: SurfaceTool, r: float, y0: float, y1: float, col: Color, outward: bool, skip_gates := false) -> void:
	for i in SEGS:
		if skip_gates and in_gate(i, r) and y0 < GATE_H:
			if y1 <= GATE_H:
				continue
			_ring_wall_seg(st, i, r, GATE_H, y1, col, outward)
			continue
		_ring_wall_seg(st, i, r, y0, y1, col, outward)

func _ring_wall_seg(st: SurfaceTool, i: int, r: float, y0: float, y1: float, col: Color, outward: bool) -> void:
	var a0 := _ang(i)
	var a1 := _ang(i + 1)
	if outward:
		_quad(st, E(a1, r, y0), E(a0, r, y0), E(a0, r, y1), E(a1, r, y1), col)
	else:
		_quad(st, E(a0, r, y0), E(a1, r, y0), E(a1, r, y1), E(a0, r, y1), col)

func _ring_flat(st: SurfaceTool, r0: float, r1: float, y: float, col: Color, up := true, skip_gate := false) -> void:
	for i in SEGS:
		if skip_gate and in_gate(i, (r0 + r1) * 0.5):
			continue
		var a0 := _ang(i)
		var a1 := _ang(i + 1)
		if up:
			_quad(st, E(a0, r0, y), E(a0, r1, y), E(a1, r1, y), E(a1, r0, y), col)
		else:
			_quad(st, E(a1, r0, y), E(a1, r1, y), E(a0, r1, y), E(a0, r0, y), col)

## builds everything under root; mats: {"steel", "dark"} from landly_batch3
func build(root: Node3D, glow_white: Material, glow_blue: Material, glass: Material) -> Dictionary:
	var concrete := Color(0.72, 0.72, 0.74)
	var riser_col := Color(0.6, 0.6, 0.63)
	var seat_cols := [Color(0.1, 0.3, 0.78), Color(0.95, 0.95, 0.97), Color(0.82, 0.1, 0.12)]
	var crowd := [Color(0.9, 0.2, 0.2), Color(0.15, 0.3, 0.8), Color(0.95, 0.95, 0.9), Color(0.95, 0.8, 0.2),
		Color(0.2, 0.2, 0.22), Color(0.55, 0.35, 0.25), Color(0.1, 0.55, 0.3)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# --------------------------------------------------------------- tiers: [rows, r_start, dr, y_start, rise, seat colour]
	var tiers := [[12, 1.04, 0.017, 0.9, 0.42, 0], [9, 1.265, 0.017, 8.6, 0.5, 2]]
	var seats := 0
	var tier_top := []
	for t in tiers:
		var rows: int = t[0]
		var r0: float = t[1]
		var dr: float = t[2]
		var y0: float = t[3]
		var rise: float = t[4]
		var scol: Color = seat_cols[t[5]]
		# front wall of the tier (pitch side) down to the ground / gap below
		_ring_wall(st, r0, 0.0 if y0 < 2.0 else y0 - 1.2, y0, Color(0.25, 0.3, 0.45), false, true)
		for row in rows:
			var ra := r0 + dr * row
			var rb := ra + dr
			var y := y0 + rise * row
			for i in SEGS:
				if in_gate(i, ra) and y < GATE_H + 0.4:
					continue
				var a0 := _ang(i)
				var a1 := _ang(i + 1)
				# tread
				_quad(st, E(a0, ra, y), E(a0, rb, y), E(a1, rb, y), E(a1, ra, y), concrete)
				# riser up to the next row (faces the pitch)
				_quad(st, E(a0, rb, y), E(a0, rb, y + rise), E(a1, rb, y + rise), E(a1, rb, y), riser_col)
				# seat strip: seat back plane + top, filled with fans most of the way round
				var col: Color = crowd[rng.randi() % crowd.size()] if rng.randf() < 0.64 else scol
				var rs := ra + dr * 0.55
				_quad(st, E(a0, rs, y), E(a0, rs, y + 0.48), E(a1, rs, y + 0.48), E(a1, rs, y), col)
				_quad(st, E(a0, rs, y + 0.48), E(a0, rs + dr * 0.25, y + 0.48), E(a1, rs + dr * 0.25, y + 0.48), E(a1, rs, y + 0.48), col.darkened(0.2))
				seats += 1
		tier_top.append([r0 + dr * rows, y0 + rise * rows])
		# gate tunnel ceilings (slab across the gap) for the lower tier
		if y0 < GATE_H:
			for i in SEGS:
				if in_gate(i, r0):
					var a0 := _ang(i)
					var a1 := _ang(i + 1)
					_quad(st, E(a1, r0, GATE_H), E(a1, r0 + dr * rows, GATE_H), E(a0, r0 + dr * rows, GATE_H), E(a0, r0, GATE_H), Color(0.35, 0.35, 0.38))
	# back wall of the lower tier up to the VIP band, VIP floor slab
	var lt: Array = tier_top[0]
	_ring_wall(st, lt[0], 0.0, lt[1] + 0.6, Color(0.45, 0.46, 0.5), false, true)
	_ring_flat(st, lt[0], 1.265, lt[1] + 0.6, concrete)
	_ring_flat(st, lt[0], 1.265, 7.4, Color(0.3, 0.3, 0.32), false)
	var ut: Array = tier_top[1]
	_ring_wall(st, ut[0], 0.0, ut[1] + 1.2, Color(0.82, 0.83, 0.86), false, true)   # top parapet
	# --------------------------------------------------------------- facade: concrete fins + glazed concourse
	var fr := 1.43
	var fin := Color(0.9, 0.9, 0.92)
	_ring_wall(st, fr, 0.0, 15.6, Color(0.82, 0.83, 0.86), true, true)
	for i in SEGS:
		if i % 4 != 0:
			continue
		var a := _ang(i)
		var w := 0.012
		for k in [-1.0, 1.0]:   # fin sides
			_quad(st, E(a + k * w, fr, 0.0), E(a + k * w, fr + 0.05, 0.0), E(a + k * w, fr + 0.05, 16.2), E(a + k * w, fr, 16.2), fin.darkened(0.1))
		_quad(st, E(a + w, fr + 0.05, 0.0), E(a - w, fr + 0.05, 0.0), E(a - w, fr + 0.05, 16.2), E(a + w, fr + 0.05, 16.2), fin)
	_ring_flat(st, ut[0], fr, ut[1] + 1.2, Color(0.4, 0.4, 0.42))       # concourse roof deck
	st.index()
	var bowl := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "StadiumBowl"
	mi.mesh = bowl
	mi.material_override = mat
	mi.position = c
	root.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "StadiumBowlCollision"
	var cs := CollisionShape3D.new()
	cs.shape = bowl.create_trimesh_shape()
	body.add_child(cs)
	body.position = c
	root.add_child(body)
	# --------------------------------------------------------------- glass VIP band + glazed concourse band (night glow)
	var g := SurfaceTool.new()
	g.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring_wall(g, 1.262, lt[1] + 0.6, 7.4, Color(1, 1, 1), false, false)
	var gm := MeshInstance3D.new()
	gm.name = "StadiumVIPGlass"
	gm.mesh = g.commit()
	gm.material_override = glass
	gm.position = c
	root.add_child(gm)
	var bl := SurfaceTool.new()
	bl.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring_wall(bl, fr + 0.06, 10.6, 11.6, Color(1, 1, 1), true, false)
	var blm := MeshInstance3D.new()
	blm.name = "StadiumBlueBand"
	blm.mesh = bl.commit()
	blm.material_override = glow_blue
	blm.position = c
	root.add_child(blm)
	# --------------------------------------------------------------- cantilevered roof ring + trusses + light strip
	var rf := SurfaceTool.new()
	rf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roof_col := Color(0.93, 0.94, 0.96)
	var ri := 1.17
	var ro := 1.47
	for i in SEGS:
		var a0 := _ang(i)
		var a1 := _ang(i + 1)
		_quad(rf, E(a0, ri, 19.0), E(a0, ro, 17.6), E(a1, ro, 17.6), E(a1, ri, 19.0), roof_col)             # top
		_quad(rf, E(a1, ri, 18.4), E(a1, ro, 17.0), E(a0, ro, 17.0), E(a0, ri, 18.4), roof_col.darkened(0.25)) # underside
		_quad(rf, E(a0, ri, 18.4), E(a1, ri, 18.4), E(a1, ri, 19.0), E(a0, ri, 19.0), roof_col.darkened(0.1))   # inner fascia
		_quad(rf, E(a1, ro, 17.0), E(a0, ro, 17.0), E(a0, ro, 17.6), E(a1, ro, 17.6), roof_col.darkened(0.1))   # outer fascia
	# radial trusses under the roof + columns down to the facade
	var steel := Color(0.55, 0.58, 0.62)
	for i in SEGS:
		if i % 4 != 2:
			continue
		var a := _ang(i)
		var w := 0.006
		var p_in := 18.4
		var p_out := 17.0
		# top chord is the roof underside; bottom chord + web as two slim plates
		for k in [-1.0, 1.0]:
			_quad(rf, E(a + k * w, ri + 0.01, p_in), E(a + k * w, ro, p_out), E(a + k * w, ro, p_out - 1.6), E(a + k * w, ri + 0.01, p_in - 0.3), steel)
		_quad(rf, E(a - w, ri + 0.01, p_in - 0.3), E(a - w, ro, p_out - 1.6), E(a + w, ro, p_out - 1.6), E(a + w, ri + 0.01, p_in - 0.3), steel.darkened(0.2))
		# column on the facade line
		_quad(rf, E(a - w, fr + 0.06, 15.6), E(a + w, fr + 0.06, 15.6), E(a + w, fr + 0.06, 17.0), E(a - w, fr + 0.06, 17.0), steel)
	var roof := MeshInstance3D.new()
	roof.name = "StadiumRoof"
	roof.mesh = rf.commit()
	var rmat := StandardMaterial3D.new()
	rmat.vertex_color_use_as_albedo = true
	rmat.roughness = 0.4
	rmat.metallic = 0.3
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	roof.material_override = rmat
	roof.position = c
	root.add_child(roof)
	var ls := SurfaceTool.new()
	ls.begin(Mesh.PRIMITIVE_TRIANGLES)
	_ring_flat(ls, ri + 0.004, ri + 0.012, 18.36, Color(1, 1, 1), false)
	var lsm := MeshInstance3D.new()
	lsm.name = "StadiumRoofLights"
	lsm.mesh = ls.commit()
	lsm.material_override = glow_white
	lsm.position = c
	root.add_child(lsm)
	# gate signs + dark tunnel portals
	var gates := []
	for gi in 4:
		var ga := PI * 0.5 * gi
		gates.append(c + E(ga, fr + 0.02, 0.0))   # just outside the facade
	var tris := 0
	for m in [bowl, gm.mesh, blm.mesh, roof.mesh, lsm.mesh]:
		tris += (m as Mesh).get_faces().size() / 3
	return {"seat_cells": seats, "gates": gates, "tris": tris, "bowl": mi, "roof": roof}
