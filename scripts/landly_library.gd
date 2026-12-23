extends RefCounted
class_name BQLibrary
## LANDLY COLLEGE LIBRARY (photo IMG-20261212-WA0038) - a real walk-in neoclassical library replacing the old
## 68 x 24 m stone box (owner 23 Dec: "no painted places, everything enterable"). Godot-built, no Blender:
## stone plinth + wide front stair (ramp collision, easy to walk), portico of 8 columns with bases/capitals,
## entablature + pediment, 3 bronze front doors, tall framed windows between pilasters, cornice, drum + dome +
## lantern. Inside: double-height reading room, parquet floor, wall-to-wall bookshelves full of book spines,
## a gallery level with railings along the back, 10 reading tables with green lamps + chairs, a round
## circulation desk under the dome oculus. ~16k tris, 2 materials + glass, box collision.
const C := Vector3(-70.0, 0.08, 250.0)    # building centre (old box x -104..-36, z 238..262)
const HX := 34.0
const HZ := 12.0
const FL := 1.2                           # floor level on the plinth
const H := 14.0
const DOORS := [-4.0, 0.0, 4.0]
const DOOR_HW := 1.2
const DOOR_H := 4.4

static func clear_old(city: Node) -> Dictionary:
	return BQPlotClear.clear(city, -105.0, 228.0, -35.0, 263.0,
		PackedStringArray(["stone", "roof", "roof_slate", "glass_blue", "sign_library", "white"]), 0.2)

static func entrances() -> Array:
	return DOORS.map(func(x): return C + Vector3(x, 0, -HZ - 8.5))

func build(root: Node3D, glass: Material) -> Dictionary:
	var k := BQMeshKit.new(C)
	var gs := SurfaceTool.new()
	gs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stone := Color(0.86, 0.82, 0.74)
	var stone_d := Color(0.74, 0.7, 0.62)
	var white := Color(0.95, 0.94, 0.9)
	var bronze := Color(0.42, 0.3, 0.18)
	var frame := Color(0.18, 0.2, 0.24)
	var warm := Color(1.0, 0.88, 0.62)
	var wood := Color(0.45, 0.28, 0.14)
	# ---------------------------------------------------------------- plinth, terrace, stair
	k.box(Vector3(0, FL * 0.5, 0), Vector3(HX * 2.0, FL, HZ * 2.0), stone_d, 0.0, false, true)
	k.box(Vector3(0, FL * 0.5, -HZ - 2.0), Vector3(34.0, FL, 4.0), stone_d, 0.0, false, true)       # portico floor
	for s in 6:
		var top := FL * (6 - s) / 7.0
		k.box(Vector3(0, top * 0.5, -HZ - 4.3 - s * 0.6), Vector3(34.0 - s * 0.4, top, 0.6), stone.darkened(0.04 * (s % 2)))
	var ang := atan2(FL, 3.9)
	k.collider_basis(Vector3(0, FL * 0.5 - 0.15, -HZ - 5.95), Vector3(34.0, 0.3, 4.15), Basis(Vector3.RIGHT, -ang))
	# ---------------------------------------------------------------- portico
	for i in 8:
		var cx := -14.0 + i * 4.0
		var base := Vector3(cx, FL, -HZ - 2.6)
		k.box(base + Vector3(0, 0.25, 0), Vector3(1.6, 0.5, 1.6), white)
		k.cyl(base + Vector3(0, 0.5, 0), 0.62, 8.4, white, 16, 0.88)
		k.box(base + Vector3(0, 9.1, 0), Vector3(1.6, 0.4, 1.6), white)
		k.collider(base + Vector3(0, 4.6, 0), Vector3(1.3, 9.2, 1.3))
	k.box(Vector3(0, FL + 10.0, -HZ - 2.1), Vector3(34.0, 1.4, 4.2), white)                       # entablature
	k.box(Vector3(0, FL + 10.85, -HZ - 2.1), Vector3(34.6, 0.3, 4.6), stone)
	k.pediment(Vector3(-17.3, FL + 11.0, -HZ), Vector3(17.3, FL + 11.0, -HZ), 4.2, 4.4, white)
	# ---------------------------------------------------------------- walls
	# front wall with 3 doors
	var segs := [[-HX, DOORS[0] - DOOR_HW], [DOORS[0] + DOOR_HW, DOORS[1] - DOOR_HW], [DOORS[1] + DOOR_HW, DOORS[2] - DOOR_HW], [DOORS[2] + DOOR_HW, HX]]
	for sg in segs:
		var w: float = sg[1] - sg[0]
		k.box(Vector3((sg[0] + sg[1]) * 0.5, (FL + H) * 0.5, -HZ), Vector3(w, H - FL, 0.6), stone, 0.0, false, true)
	for d in DOORS:
		k.box(Vector3(d, (FL + DOOR_H + H) * 0.5, -HZ), Vector3(DOOR_HW * 2.0, H - FL - DOOR_H, 0.6), stone, 0.0, false, true)
		# bronze door leaves swung open + lit transom
		for sd in [-1.0, 1.0]:
			k.box(Vector3(d + sd * (DOOR_HW - 0.05), FL + DOOR_H * 0.5 - 0.1, -HZ + 0.55), Vector3(0.08, DOOR_H - 0.2, 1.1), bronze)
		k.box(Vector3(d, FL + DOOR_H + 0.3, -HZ - 0.32), Vector3(DOOR_HW * 2.0, 0.5, 0.04), warm, 0.0, true)
	k.box(Vector3(0, (FL + H) * 0.5, HZ), Vector3(HX * 2.0, H - FL, 0.6), stone, 0.0, false, true)    # back wall
	for side in [-1.0, 1.0]:
		k.box(Vector3(side * HX, (FL + H) * 0.5, 0), Vector3(0.6, H - FL, HZ * 2.0), stone, 0.0, false, true)
	# tall windows between pilasters on the front (outside the portico) and both ends
	for i in 10:
		var wx := -30.0 + i * 6.6
		if absf(wx) < 17.0:
			continue
		for face in [-1.0, 1.0]:
			var zf := -HZ - 0.31 if face < 0 else -HZ + 0.31
			BQMeshKit.quad(gs, Vector3(wx - 1.3, FL + 2.0, zf), Vector3(wx + 1.3, FL + 2.0, zf), Vector3(wx + 1.3, FL + 9.0, zf), Vector3(wx - 1.3, FL + 9.0, zf), Color.WHITE)
		k.box(Vector3(wx, FL + 5.5, -HZ - 0.36), Vector3(2.9, 7.4, 0.1), frame)
		k.box(Vector3(wx, FL + 5.5, -HZ - 0.42), Vector3(0.12, 7.0, 0.06), white)                 # mullion
		k.box(Vector3(wx, FL + 7.0, -HZ - 0.42), Vector3(2.6, 0.12, 0.06), white)                 # transom
		k.box(Vector3(wx + 3.3, (FL + H) * 0.5, -HZ - 0.4), Vector3(0.9, H - FL, 0.25), white)    # pilaster
	k.box(Vector3(0, H - 0.3, -HZ - 0.45), Vector3(HX * 2.0 + 0.6, 0.6, 0.9), white)               # cornice
	k.box(Vector3(0, H + 0.4, 0), Vector3(HX * 2.0 + 0.4, 0.8, HZ * 2.0 + 0.4), white)             # parapet band
	k.box(Vector3(0, H + 0.05, 0), Vector3(HX * 2.0, 0.1, HZ * 2.0), Color(0.4, 0.42, 0.45))       # roof
	k.collider(Vector3(0, H + 0.2, 0), Vector3(HX * 2.0, 0.8, HZ * 2.0))
	# drum, dome, lantern
	k.cyl(Vector3(0, H + 0.8, 0), 9.0, 3.2, white, 24)
	for i in 12:
		var a := TAU * i / 12.0
		k.box(Vector3(cos(a) * 9.05, H + 2.4, sin(a) * 9.05), Vector3(0.8, 1.8, 0.8), Color(0.2, 0.28, 0.36), -a)
	k.dome(Vector3(0, H + 4.0, 0), 8.6, Color(0.36, 0.52, 0.5), 7, 24, 0.82)
	k.cyl(Vector3(0, H + 4.0 + 7.05, 0), 1.0, 2.6, white, 10)
	k.cyl(Vector3(0, H + 4.0 + 9.65, 0), 1.2, 0.3, white, 10)
	k.cyl(Vector3(0, H + 4.0 + 9.95, 0), 0.12, 1.6, Color(0.95, 0.78, 0.3), 6)
	# ---------------------------------------------------------------- interior
	for i in 34:
		for j in 12:
			var x0 := -HX + 0.3 + i * 1.98
			var z0 := -HZ + 0.3 + j * 1.95
			var c := wood if (i + j) % 2 else wood.lightened(0.12)
			BQMeshKit.quad(k.st, Vector3(x0, FL + 0.02, z0), Vector3(x0, FL + 0.02, z0 + 1.95), Vector3(x0 + 1.98, FL + 0.02, z0 + 1.95), Vector3(x0 + 1.98, FL + 0.02, z0), c)
	BQMeshKit.quad(k.st, Vector3(-HX, H - 0.5, -HZ), Vector3(HX, H - 0.5, -HZ), Vector3(HX, H - 0.5, HZ), Vector3(-HX, H - 0.5, HZ), Color(0.93, 0.9, 0.82))
	for i in 8:   # ceiling coffers (beams)
		k.box(Vector3(-28.0 + i * 8.0, H - 0.8, 0), Vector3(0.6, 0.6, HZ * 2.0 - 0.6), white)
	k.cyl(Vector3(0, H - 0.56, 0), 4.0, 0.04, Color(1.0, 0.96, 0.85), 24, 1.0, true)              # oculus light
	# bookshelves: back wall (two levels with the gallery) + both end walls
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var spine := [Color(0.55, 0.1, 0.1), Color(0.1, 0.22, 0.45), Color(0.12, 0.35, 0.2), Color(0.6, 0.45, 0.2), Color(0.25, 0.15, 0.1), Color(0.75, 0.7, 0.6)]
	var shelf_run := func(p0: Vector3, along: Vector3, length: float, out: Vector3, y0: float, rows: int) -> void:
		k.box(p0 + along * (length * 0.5) + out * 0.25 + Vector3(0, y0 + rows * 0.55 * 0.5, 0), Vector3(absf(along.x) * length + absf(out.x) * 0.5, rows * 0.55, absf(along.z) * length + absf(out.z) * 0.5), wood.darkened(0.3))
		for r in rows:
			var y := y0 + 0.08 + r * 0.55
			var t := 0.0
			while t < length - 0.3:
				var w := rng.randf_range(0.12, 0.3)
				var hh := rng.randf_range(0.32, 0.45)
				var a := p0 + along * t + out * 0.52 + Vector3(0, y, 0)
				var b := a + along * (w - 0.02)
				BQMeshKit.quad(k.st, a, b, b + Vector3(0, hh, 0), a + Vector3(0, hh, 0), spine[rng.randi() % spine.size()].lightened(rng.randf() * 0.15))
				t += w
	shelf_run.call(Vector3(-HX + 0.4, FL, HZ - 0.8), Vector3.RIGHT, HX * 2.0 - 0.8, Vector3(0, 0, -1), 0.0, 10)
	shelf_run.call(Vector3(-HX + 0.4, FL, HZ - 3.6), Vector3.RIGHT, 22.0, Vector3(0, 0, -1), 6.4, 9)     # gallery shelves (left)
	shelf_run.call(Vector3(HX - 22.4, FL, HZ - 3.6), Vector3.RIGHT, 22.0, Vector3(0, 0, -1), 6.4, 9)     # (right)
	for side in [-1.0, 1.0]:
		shelf_run.call(Vector3(side * (HX - 0.8), FL, -HZ + 1.0), Vector3(0, 0, 1), HZ * 2.0 - 2.0, Vector3(-side, 0, 0), 0.0, 10)
		k.collider(Vector3(side * (HX - 0.8), FL + 2.75, 0), Vector3(1.2, 5.5, HZ * 2.0 - 2.0))
	k.collider(Vector3(0, FL + 2.75, HZ - 0.6), Vector3(HX * 2.0, 5.5, 1.2))
	# gallery level along the back with railings + 2 spiral-ish stairs at its ends (visual)
	k.box(Vector3(0, FL + 6.2, HZ - 2.4), Vector3(HX * 2.0 - 1.2, 0.3, 3.6), wood.darkened(0.15), 0.0, false, true)
	k.box(Vector3(0, FL + 7.25, HZ - 4.15), Vector3(HX * 2.0 - 1.2, 0.08, 0.1), Color(0.8, 0.65, 0.3))
	var px := -HX + 1.0
	while px < HX - 0.9:
		k.box(Vector3(px, FL + 6.8, HZ - 4.15), Vector3(0.06, 1.0, 0.06), Color(0.8, 0.65, 0.3))
		px += 1.0
	for side in [-1.0, 1.0]:
		k.cyl(Vector3(side * (HX - 3.0), FL, HZ - 6.0), 0.15, 6.2, Color(0.8, 0.65, 0.3), 8)
		for s in 12:
			var a := TAU * s / 14.0
			k.box(Vector3(side * (HX - 3.0) + cos(a) * 0.8, FL + 0.25 + s * 0.5, HZ - 6.0 + sin(a) * 0.8), Vector3(1.4, 0.08, 0.5), wood, -a)
	# reading tables with green lamps + chairs
	for row in [-4.0, 4.0]:
		for i in 6:
			var tx := -26.0 + i * 10.4
			if absf(tx) < 4.0:
				continue
			var tp := Vector3(tx, FL, row)
			k.box(tp + Vector3(0, 0.76, 0), Vector3(5.0, 0.08, 1.5), wood)
			for lx in [-2.2, 2.2]:
				for lz in [-0.6, 0.6]:
					k.box(tp + Vector3(lx, 0.36, lz), Vector3(0.1, 0.72, 0.1), wood.darkened(0.2))
			k.collider(tp + Vector3(0, 0.4, 0), Vector3(5.0, 0.8, 1.5))
			for lx in [-1.4, 1.4]:
				k.cyl(tp + Vector3(lx, 0.8, 0), 0.03, 0.4, Color(0.8, 0.65, 0.3), 6)
				k.box(tp + Vector3(lx, 1.22, 0), Vector3(0.5, 0.12, 0.22), Color(0.1, 0.6, 0.3), 0.0, true)
			for c in 4:
				for sd in [-1.0, 1.0]:
					var cp := tp + Vector3(-1.9 + c * 1.25, 0, sd * 1.15)
					k.box(cp + Vector3(0, 0.45, 0), Vector3(0.45, 0.06, 0.45), wood.darkened(0.1))
					k.box(cp + Vector3(0, 0.75, sd * 0.2), Vector3(0.45, 0.6, 0.05), wood.darkened(0.1))
	# circulation desk under the dome
	k.cyl(Vector3(0, FL, 0), 2.6, 1.05, wood.darkened(0.1), 20)
	k.cyl(Vector3(0, FL + 1.05, 0), 2.75, 0.06, Color(0.15, 0.3, 0.2), 20)
	k.collider(Vector3(0, FL + 0.55, 0), Vector3(5.0, 1.1, 5.0))
	var tris := k.commit(root, "CollegeLibrary", 0.8, 0.0)
	var gm := gs.commit()
	var gi := MeshInstance3D.new()
	gi.name = "CollegeLibraryGlass"
	gi.mesh = gm
	gi.material_override = glass
	gi.position = C
	root.add_child(gi)
	tris += gm.get_faces().size() / 3
	for spec in [[Vector3(0, FL + 10.0, -HZ - 4.25), "LANDLY COLLEGE LIBRARY", 180.0, 1.7, Color(0.25, 0.2, 0.12)],
			[Vector3(0, FL + 1.6, 0.0), "LIBRARY DESK", 180.0, 0.5, Color(1.0, 0.9, 0.6)],
			[Vector3(0, FL + 7.6, HZ - 4.3), "RARE BOOKS GALLERY", 180.0, 0.6, Color(1.0, 0.85, 0.5)]]:
		var l := Label3D.new()
		l.text = spec[1]
		l.pixel_size = 0.01
		l.font_size = int(64 * float(spec[3]))
		l.modulate = spec[4]
		l.position = C + spec[0]
		l.rotation_degrees.y = spec[2]
		l.double_sided = false
		root.add_child(l)
	for xx in [-18.0, 18.0]:
		var o := OmniLight3D.new()
		o.light_color = warm
		o.light_energy = 1.4
		o.omni_range = 22.0
		o.position = C + Vector3(xx, FL + 9.0, 0)
		root.add_child(o)
	return {"tris": tris, "entrances": entrances()}
