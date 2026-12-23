extends RefCounted
class_name BQIntlTerminal
## LANDLY AIRPORT main terminal (expansion district, x 30..160, z 186..214) - a real walk-in, two-level hall
## replacing the old sealed 130 x 28 m glass box (owner 23 Dec: no painted places, upstairs + rooftops,
## snipers on roofs). Godot-built, no Blender, ~20k tris:
##   ARRIVALS / CHECK-IN (ground): 5 landside entrances, 4 check-in islands with lit airline walls + belts,
##     2 baggage carousels, info desk, cafe, seating, departure boards.
##   DEPARTURES (+5 m): gallery along the airside glass with 3 gates opening onto the jet bridges (walkable),
##     gate desks, seating, duty-free; 2 walkable stairs up from check-in (east + west) and a glass lift.
##   ROOF (+14 m): walkable roof with sniper parapet, skylights, plant; reached by a real switchback stair
##     core (east end, walk it) or the lift (BQLift: ARRIVALS -> DEPARTURES -> ROOF).
const C := Vector3(95.0, 0.08, 200.0)
const HX := 65.0
const HZ := 14.0
const H := 14.0
const MZ := 5.0                       # departures gallery level
const MZ_Z0 := 3.0                    # gallery front edge (local z)
const DOORS := [-40.0, -20.0, 0.0, 20.0, 40.0]
const GATES := [-47.0, 0.0, 47.0]
const STAIRS := [-55.0, 55.0]
const CORE := Rect2(57.0, -13.5, 7.0, 11.5)   # switchback stair core (local x, z)

static func clear_old(city: Node) -> Dictionary:
	var a := BQPlotClear.clear(city, 29.5, 185.4, 160.5, 214.6, PackedStringArray(["glass_teal", "roof", "mullion", "sign_airport"]), 0.2)
	var b := BQPlotClear.clear(city, 26.0, 180.0, 164.0, 220.0, PackedStringArray(["white", "lamp"]), 13.5)   # old wave roof
	return {"tris": int(a["tris"]) + int(b["tris"]), "faces": int(a["faces"]) + int(b["faces"])}

static func entrances() -> Array:
	return DOORS.map(func(x): return C + Vector3(x, 0, -HZ - 2.0))

func _ramp(k: BQMeshKit, x: float, z0: float, z1: float, y0: float, y1: float, w: float, col: Color, steps: int) -> void:
	# visual steps + one sloped collider from (z0, y0) to (z1, y1)
	var run := z1 - z0
	for s in steps:
		var t0 := float(s) / steps
		var ty := y0 + (y1 - y0) * (s + 1) / steps
		var zc := z0 + run * (t0 + 0.5 / steps)
		k.box(Vector3(x, (ty + y0) * 0.5 if s == 0 else ty - 0.12, zc), Vector3(w, (ty - y0) if s == 0 else 0.24, absf(run) / steps + 0.02), col)
	var L := Vector2(absf(run), y1 - y0).length()
	var ang := atan2(y1 - y0, absf(run))
	var b := Basis(Vector3.RIGHT, -ang if run > 0 else ang)
	k.collider_basis(Vector3(x, (y0 + y1) * 0.5 - 0.12, (z0 + z1) * 0.5), Vector3(w, 0.24, L), b)

func build(root: Node3D, glass: Material) -> Dictionary:
	var k := BQMeshKit.new(C)
	var gs := SurfaceTool.new()
	gs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var white := Color(0.94, 0.95, 0.96)
	var steel := Color(0.55, 0.58, 0.62)
	var dark := Color(0.18, 0.2, 0.24)
	var floor_c := Color(0.82, 0.82, 0.8)
	var blue := Color(0.25, 0.6, 1.0)
	var amber := Color(1.0, 0.78, 0.25)
	var warm := Color(1.0, 0.92, 0.75)
	# ---------------------------------------------------------------- floor (terrazzo tiles)
	for i in 26:
		for j in 6:
			var x0 := -HX + i * 5.0
			var z0 := -HZ + j * 28.0 / 6.0
			var c := floor_c if (i + j) % 2 else floor_c.darkened(0.06)
			BQMeshKit.quad(k.st, Vector3(x0, 0.03, z0), Vector3(x0, 0.03, z0 + 28.0 / 6.0), Vector3(x0 + 5.0, 0.03, z0 + 28.0 / 6.0), Vector3(x0 + 5.0, 0.03, z0), c)
	# ---------------------------------------------------------------- landside glass wall + 5 entrances
	var pw := 130.0 / 40.0
	for i in 40:
		var xa := -HX + i * pw
		var xb := xa + pw
		var xc := (xa + xb) * 0.5
		var door := false
		for d in DOORS:
			if absf(xc - d) < 1.9:
				door = true
		var y0 := 4.0 if door else 0.0
		BQMeshKit.quad(gs, Vector3(xa, y0, -HZ), Vector3(xb, y0, -HZ), Vector3(xb, H - 0.4, -HZ), Vector3(xa, H - 0.4, -HZ), Color.WHITE)
		k.collider(Vector3(xc, (y0 + H) * 0.5, -HZ), Vector3(pw, H - y0, 0.4))
		k.box(Vector3(xa, H * 0.5, -HZ - 0.1), Vector3(0.18, H, 0.3), white)
		if door:
			k.box(Vector3(xc, 4.0, -HZ - 0.12), Vector3(pw, 0.25, 0.35), white)
			k.box(Vector3(xc, 3.7, -HZ - 0.3), Vector3(pw - 0.4, 0.08, 0.1), warm, 0.0, true)
	for y in [4.0, 9.0]:
		k.box(Vector3(0, y, -HZ - 0.1), Vector3(HX * 2.0, 0.14, 0.24), white)
	# ---------------------------------------------------------------- airside glass wall + 3 gate openings (upper level)
	for i in 40:
		var xa := -HX + i * pw
		var xb := xa + pw
		var xc := (xa + xb) * 0.5
		var gate := false
		for g in GATES:
			if absf(xc - g) < 1.7:
				gate = true
		if gate:
			BQMeshKit.quad(gs, Vector3(xa, 0, HZ), Vector3(xb, 0, HZ), Vector3(xb, MZ, HZ), Vector3(xa, MZ, HZ), Color.WHITE)
			BQMeshKit.quad(gs, Vector3(xa, MZ + 3.0, HZ), Vector3(xb, MZ + 3.0, HZ), Vector3(xb, H - 0.4, HZ), Vector3(xa, H - 0.4, HZ), Color.WHITE)
			k.collider(Vector3(xc, MZ * 0.5, HZ), Vector3(pw, MZ, 0.4))
			k.collider(Vector3(xc, (MZ + 3.0 + H) * 0.5, HZ), Vector3(pw, H - MZ - 3.0, 0.4))
		else:
			BQMeshKit.quad(gs, Vector3(xa, 0, HZ), Vector3(xb, 0, HZ), Vector3(xb, H - 0.4, HZ), Vector3(xa, H - 0.4, HZ), Color.WHITE)
			k.collider(Vector3(xc, H * 0.5, HZ), Vector3(pw, H, 0.4))
		k.box(Vector3(xa, H * 0.5, HZ + 0.1), Vector3(0.18, H, 0.3), white)
	# jet bridges: walkable floor, side walls, end wall (the old GLB tube is the outside skin)
	for g in GATES:
		k.box(Vector3(g, MZ - 0.1, HZ + 6.0), Vector3(3.0, 0.2, 12.0), Color(0.3, 0.32, 0.36), 0.0, false, true)
		for sd in [-1.0, 1.0]:
			k.collider(Vector3(g + sd * 1.55, MZ + 1.4, HZ + 6.0), Vector3(0.1, 2.8, 12.0))
		k.collider(Vector3(g, MZ + 1.4, HZ + 12.0), Vector3(3.0, 2.8, 0.2))
		k.box(Vector3(g, MZ + 2.7, HZ + 6.0), Vector3(2.6, 0.05, 11.0), warm, 0.0, true)
		k.box(Vector3(g, MZ + 3.6, HZ - 0.3), Vector3(3.0, 0.6, 0.1), blue, 0.0, true)
	# end walls (white panels + glass band)
	for sd in [-1.0, 1.0]:
		k.box(Vector3(sd * HX, H * 0.5, 0), Vector3(0.5, H, HZ * 2.0), white, 0.0, false, true)
		k.box(Vector3(sd * (HX + 0.27), 9.0, 0), Vector3(0.05, 2.0, HZ * 2.0 - 2.0), Color(0.3, 0.55, 0.7), 0.0, true)
	# ---------------------------------------------------------------- roof (walkable, hole over the stair core)
	var rcol := Color(0.62, 0.64, 0.66)
	BQMeshKit.quad(k.st, Vector3(-HX, H - 0.45, -HZ), Vector3(HX, H - 0.45, -HZ), Vector3(HX, H - 0.45, HZ), Vector3(-HX, H - 0.45, HZ), Color(0.9, 0.92, 0.94))
	k.box(Vector3((-HX + CORE.position.x) * 0.5, H - 0.2, 0), Vector3(CORE.position.x + HX, 0.4, HZ * 2.0), rcol, 0.0, false, true)
	k.box(Vector3((CORE.end.x + HX) * 0.5, H - 0.2, 0), Vector3(HX - CORE.end.x, 0.4, HZ * 2.0), rcol, 0.0, false, true)
	k.box(Vector3(CORE.get_center().x, H - 0.2, (CORE.end.y + HZ) * 0.5), Vector3(CORE.size.x, 0.4, HZ - CORE.end.y), rcol, 0.0, false, true)
	k.box(Vector3(CORE.get_center().x, H - 0.2, (-HZ + CORE.position.y) * 0.5), Vector3(CORE.size.x, 0.4, CORE.position.y + HZ), rcol, 0.0, false, true)
	for sd in [-1.0, 1.0]:   # parapet: sniper cover
		k.box(Vector3(0, H + 0.55, sd * (HZ - 0.15)), Vector3(HX * 2.0, 1.1, 0.3), white, 0.0, false, true)
		k.box(Vector3(sd * (HX - 0.15), H + 0.55, 0), Vector3(0.3, 1.1, HZ * 2.0), white, 0.0, false, true)
	for i in 10:   # skylights
		k.box(Vector3(-54.0 + i * 11.0, H + 0.05, 0), Vector3(6.0, 0.1, 10.0), Color(0.45, 0.7, 0.85), 0.0, true)
	for p in [Vector3(-30, H + 1.0, 9), Vector3(-10, H + 1.0, 9), Vector3(25, H + 1.0, -9)]:
		k.box(p, Vector3(5.0, 2.0, 3.0), steel, 0.0, false, true)
	# wave fins on the roof edge (keeps the photo's wave-roof look)
	for i in 14:
		var fx := -60.0 + i * 120.0 / 13.0
		var fh := 0.6 + 1.6 * sin(i / 13.0 * PI)
		k.box(Vector3(fx, H + 1.1 + fh * 0.5, -HZ - 0.6), Vector3(0.3, fh, 1.2), white)
	# ---------------------------------------------------------------- departures gallery (+5 m)
	var gx0 := -HX + 1.0
	var gx1 := HX - 1.0
	k.box(Vector3((gx0 + gx1) * 0.5, MZ - 0.15, (MZ_Z0 + HZ) * 0.5), Vector3(gx1 - gx0, 0.3, HZ - MZ_Z0), Color(0.86, 0.86, 0.84), 0.0, false, true)
	k.box(Vector3((gx0 + gx1) * 0.5, MZ - 0.32, MZ_Z0 + 0.05), Vector3(gx1 - gx0, 0.05, 0.12), warm, 0.0, true)
	# glass balustrade with stair gaps
	var bx := gx0
	var bstops := [STAIRS[0] - 1.8, STAIRS[0] + 1.8, -1.8, 1.8, STAIRS[1] - 1.8, STAIRS[1] + 1.8]
	var seg := [[gx0, bstops[0]], [bstops[1], bstops[2]], [bstops[3], bstops[4]], [bstops[5], gx1]]
	for sg in seg:
		var a: float = sg[0]
		var b: float = sg[1]
		BQMeshKit.quad(gs, Vector3(a, MZ, MZ_Z0), Vector3(b, MZ, MZ_Z0), Vector3(b, MZ + 1.1, MZ_Z0), Vector3(a, MZ + 1.1, MZ_Z0), Color.WHITE)
		k.box(Vector3((a + b) * 0.5, MZ + 1.12, MZ_Z0), Vector3(b - a, 0.06, 0.1), steel)
		k.collider(Vector3((a + b) * 0.5, MZ + 0.6, MZ_Z0), Vector3(b - a, 1.2, 0.15))
	# columns under the gallery
	for i in 12:
		var cx := -60.0 + i * 10.4
		if absf(cx) < 3.0:
			continue
		k.cyl(Vector3(cx, 0, MZ_Z0 + 0.6), 0.35, MZ - 0.3, white, 10)
		k.collider(Vector3(cx, (MZ - 0.3) * 0.5, MZ_Z0 + 0.6), Vector3(0.7, MZ - 0.3, 0.7))
	# stairs up from check-in (walk), with lit handrails
	for sx in STAIRS:
		_ramp(k, sx, -7.0, MZ_Z0, 0.0, MZ, 3.2, Color(0.75, 0.76, 0.78), 20)
		for sd in [-1.0, 1.0]:
			var a := Vector3(sx + sd * 1.65, 1.0, -7.0)
			var b := Vector3(sx + sd * 1.65, MZ + 1.0, MZ_Z0)
			k.box((a + b) * 0.5, Vector3(0.08, 0.08, (b - a).length()), blue, 0.0, true)
			k.collider(Vector3(sx + sd * 1.7, MZ * 0.5 + 0.5, (-7.0 + MZ_Z0) * 0.5), Vector3(0.12, MZ + 1.0, 10.0))
	# gates: desks, seating, labels
	var gi := 0
	for g in GATES:
		k.box(Vector3(g + 4.5, MZ + 0.55, HZ - 3.0), Vector3(2.8, 1.1, 1.0), white, 0.0, false, true)
		k.box(Vector3(g + 4.5, MZ + 2.4, HZ - 3.55), Vector3(2.4, 0.9, 0.1), blue, 0.0, true)
		for r in 2:
			for sd in [-1.0, 1.0]:
				var sp := Vector3(g + sd * 9.0, MZ, 6.5 + r * 2.6)
				k.box(sp + Vector3(0, 0.45, 0), Vector3(8.0, 0.1, 0.6), dark)
				k.box(sp + Vector3(0, 0.75, 0.28), Vector3(8.0, 0.6, 0.06), dark)
				k.box(sp + Vector3(0, 0.22, 0), Vector3(7.6, 0.44, 0.1), steel)
				k.collider(sp + Vector3(0, 0.45, 0), Vector3(8.0, 0.9, 0.7))
		gi += 1
	# duty free
	k.box(Vector3(-25.0, MZ + 1.6, 10.5), Vector3(12.0, 3.2, 6.0), Color(0.12, 0.1, 0.14), 0.0, false, true)
	k.box(Vector3(-25.0, MZ + 1.5, 7.45), Vector3(10.0, 2.4, 0.05), Color(0.95, 0.85, 0.6), 0.0, true)
	k.box(Vector3(25.0, MZ + 1.6, 10.5), Vector3(10.0, 3.2, 6.0), Color(0.14, 0.12, 0.1), 0.0, false, true)
	k.box(Vector3(25.0, MZ + 1.5, 7.45), Vector3(8.0, 2.4, 0.05), Color(0.6, 0.9, 1.0), 0.0, true)
	# departure boards facing the hall (gallery front)
	for bx2 in [-30.0, 10.0, 30.0]:
		k.box(Vector3(bx2, MZ - 1.2, MZ_Z0 - 0.15), Vector3(8.0, 1.6, 0.1), Color(0.05, 0.08, 0.15), 0.0, true)
		for row in 4:
			k.box(Vector3(bx2, MZ - 0.65 - row * 0.35, MZ_Z0 - 0.22), Vector3(7.4, 0.12, 0.02), amber if row % 2 == 0 else Color(0.9, 0.95, 1.0), 0.0, true)
	# ---------------------------------------------------------------- arrivals / check-in (ground)
	var logos := [Color(0.9, 0.15, 0.2), Color(0.1, 0.5, 0.95), Color(0.1, 0.7, 0.45), Color(0.95, 0.65, 0.1)]
	var isl := 0
	for ix in [-36.0, -14.0, 14.0, 36.0]:
		k.box(Vector3(ix, 0.55, -1.0), Vector3(14.0, 1.1, 1.2), white, 0.0, false, true)
		k.box(Vector3(ix, 1.12, -1.0), Vector3(14.2, 0.05, 1.3), dark)
		k.box(Vector3(ix, 1.75, 0.0), Vector3(14.0, 3.5, 0.3), dark, 0.0, false, true)
		k.box(Vector3(ix, 2.6, -0.17), Vector3(10.0, 1.2, 0.04), logos[isl], 0.0, true)
		k.box(Vector3(ix, 0.35, 0.6), Vector3(14.0, 0.25, 0.8), Color(0.15, 0.15, 0.16))
		for q in 6:   # queue posts
			k.cyl(Vector3(ix - 6.0 + q * 2.4, 0, -4.2), 0.05, 1.0, steel, 6)
		k.box(Vector3(ix, 0.95, -4.2), Vector3(12.0, 0.06, 0.03), Color(0.1, 0.2, 0.6))
		isl += 1
	for cx2 in [-44.0, 44.0]:   # baggage carousels
		k.cyl(Vector3(cx2, 0, -8.5), 3.0, 0.6, steel, 18)
		k.cyl(Vector3(cx2, 0.6, -8.5), 2.6, 0.05, Color(0.12, 0.12, 0.13), 18)
		k.cyl(Vector3(cx2, 0.65, -8.5), 1.4, 0.4, steel.darkened(0.2), 12)
		k.collider(Vector3(cx2, 0.3, -8.5), Vector3(6.0, 0.6, 6.0))
	k.cyl(Vector3(0, 0, -8.0), 2.2, 1.1, white, 16)                     # information desk
	k.cyl(Vector3(0, 1.1, -8.0), 2.3, 0.06, blue, 16, 1.0, true)
	k.collider(Vector3(0, 0.55, -8.0), Vector3(4.4, 1.1, 4.4))
	for row in 2:   # landside seating
		for sx2 in [-26.0, 26.0]:
			var sp := Vector3(sx2, 0, -10.0 + row * 2.4)
			k.box(sp + Vector3(0, 0.45, 0), Vector3(10.0, 0.1, 0.6), dark)
			k.box(sp + Vector3(0, 0.75, 0.28), Vector3(10.0, 0.6, 0.06), dark)
			k.box(sp + Vector3(0, 0.22, 0), Vector3(9.6, 0.44, 0.1), steel)
			k.collider(sp + Vector3(0, 0.45, 0), Vector3(10.0, 0.9, 0.7))
	k.box(Vector3(-60.0, 0.55, -6.0), Vector3(1.2, 1.1, 8.0), Color(0.4, 0.25, 0.15), 0.0, false, true)   # cafe
	k.box(Vector3(-62.0, 2.0, -6.0), Vector3(0.1, 1.2, 7.0), Color(1.0, 0.7, 0.35), 0.0, true)
	for i in 8:   # ceiling light lines (ground floor, landside half)
		k.box(Vector3(-56.0 + i * 16.0, H - 0.5, -7.0), Vector3(0.4, 0.05, 12.0), warm, 0.0, true)
	# ---------------------------------------------------------------- switchback stair core to the roof (east end)
	var la := CORE.position.x + 1.75
	var lb := CORE.position.x + 5.25
	var zs := CORE.position.y + 2.5     # -11
	var zn := CORE.end.y - 2.0          # -4
	var sc := Color(0.7, 0.72, 0.74)
	_ramp(k, la, zs, zn, 0.0, 3.5, 3.4, sc, 14)
	_ramp(k, lb, zn, zs, 3.5, 7.0, 3.4, sc, 14)
	_ramp(k, la, zs, zn, 7.0, 10.5, 3.4, sc, 14)
	_ramp(k, lb, zn, zs, 10.5, H, 3.4, sc, 14)
	for lv in [3.5, 10.5]:
		k.box(Vector3(CORE.get_center().x, lv - 0.15, (zn + CORE.end.y) * 0.5), Vector3(CORE.size.x, 0.3, CORE.end.y - zn), sc, 0.0, false, true)
	for lv in [7.0, H]:
		k.box(Vector3(CORE.get_center().x, lv - 0.15, (CORE.position.y + zs) * 0.5), Vector3(CORE.size.x, 0.3, zs - CORE.position.y), sc, 0.0, false, true)
	k.box(Vector3(CORE.position.x + 3.5, H * 0.5, (zs + zn) * 0.5), Vector3(0.2, H, zn - zs), white, 0.0, false, true)   # middle wall
	# core walls: west (door at ground, south end), north
	k.box(Vector3(CORE.position.x, H * 0.5 + 1.5, (CORE.position.y + zs) * 0.5), Vector3(0.3, H - 3.0, zs - CORE.position.y), white, 0.0, false, true)
	k.box(Vector3(CORE.position.x, H * 0.5, (zs + CORE.end.y) * 0.5), Vector3(0.3, H, CORE.end.y - zs), white, 0.0, false, true)
	k.box(Vector3(CORE.get_center().x, H * 0.5, CORE.end.y), Vector3(CORE.size.x, H, 0.3), white, 0.0, false, true)
	k.box(Vector3(CORE.position.x - 0.2, 3.2, (CORE.position.y + zs) * 0.5), Vector3(0.1, 0.3, 2.4), Color(0.3, 1.0, 0.5), 0.0, true)
	# roof stair hut over the core (door west, at the top landing)
	for w in [[Vector3(CORE.get_center().x, H + 1.5, CORE.end.y), Vector3(CORE.size.x, 3.0, 0.3)],
			[Vector3(CORE.end.x, H + 1.5, CORE.get_center().y), Vector3(0.3, 3.0, CORE.size.y)],
			[Vector3(CORE.get_center().x, H + 1.5, CORE.position.y), Vector3(CORE.size.x, 3.0, 0.3)],
			[Vector3(CORE.position.x, H + 1.5, (zs + CORE.end.y) * 0.5), Vector3(0.3, 3.0, CORE.end.y - zs)]]:
		k.box(w[0], w[1], white, 0.0, false, true)
	k.box(Vector3(CORE.get_center().x, H + 3.1, CORE.get_center().y), Vector3(CORE.size.x + 0.4, 0.2, CORE.size.y + 0.4), rcol, 0.0, false, true)
	k.box(Vector3(CORE.position.x - 0.2, H + 2.6, (CORE.position.y + zs) * 0.5), Vector3(0.1, 0.3, 2.0), Color(0.3, 1.0, 0.5), 0.0, true)
	# glass lift shaft (centre, behind the info desk)
	var lz := 4.7
	k.box(Vector3(0, (H + 3.0) * 0.5, lz), Vector3(3.0, H + 3.0, 3.0), Color(0.3, 0.5, 0.6), 0.0, false, true)
	for y in [0.0, MZ, H]:
		k.box(Vector3(0, y + 1.25, lz - 1.53), Vector3(1.6, 2.5, 0.05), Color(0.75, 0.78, 0.8))
		k.box(Vector3(0, y + 2.75, lz - 1.55), Vector3(1.6, 0.3, 0.05), Color(0.3, 1.0, 0.5), 0.0, true)
	# ---------------------------------------------------------------- commit
	var tris := k.commit(root, "IntlTerminal", 0.5, 0.15)
	var gm := gs.commit()
	var gmi := MeshInstance3D.new()
	gmi.name = "IntlTerminalGlass"
	gmi.mesh = gm
	gmi.material_override = glass
	gmi.position = C
	root.add_child(gmi)
	tris += gm.get_faces().size() / 3
	var lift := BQLift.new()
	lift.name = "IntlTerminalLift"
	# ground stop in front of the shaft (south), gallery stop also south of the shaft but on the gallery, roof stop on the roof
	lift.stops = [[C + Vector3(0, 0.05, lz - 2.6), "ARRIVALS"], [C + Vector3(2.6, MZ + 0.05, lz + 0.5), "DEPARTURES"], [C + Vector3(0, H + 0.05, lz - 2.6), "ROOF"]]
	root.add_child(lift)
	for spec in [[Vector3(0, 11.6, -HZ - 0.4), "LANDLY INTERNATIONAL AIRPORT", 180.0, 3.0, Color(0.2, 0.45, 0.8)],
			[Vector3(-55, 6.4, -7.4), "DEPARTURES  ▲", 180.0, 0.9, Color(1.0, 0.85, 0.3)], [Vector3(55, 6.4, -7.4), "DEPARTURES  ▲", 180.0, 0.9, Color(1.0, 0.85, 0.3)],
			[Vector3(0, 3.3, lz - 1.6), "LIFT  •  ROOF", 180.0, 0.6, Color(0.6, 1.0, 0.7)], [Vector3(CORE.position.x - 0.3, 3.6, (CORE.position.y + zs) * 0.5), "ROOF STAIRS", -90.0, 0.6, Color(0.6, 1.0, 0.7)],
			[Vector3(-47 + 4.5, MZ + 2.4, HZ - 3.65), "GATE 1", 180.0, 0.7, Color.WHITE], [Vector3(4.5, MZ + 2.4, HZ - 3.65), "GATE 2", 180.0, 0.7, Color.WHITE],
			[Vector3(51.5, MZ + 2.4, HZ - 3.65), "GATE 3", 180.0, 0.7, Color.WHITE], [Vector3(-25, MZ + 3.6, 7.4), "DUTY FREE", 180.0, 0.8, Color(1.0, 0.9, 0.6)],
			[Vector3(25, MZ + 3.6, 7.4), "BQ LOUNGE", 180.0, 0.8, Color(0.6, 0.9, 1.0)], [Vector3(-61.8, 3.0, -6.0), "SKY CAFÉ", 90.0, 0.7, Color(1.0, 0.8, 0.5)]]:
		var l := Label3D.new()
		l.text = spec[1]
		l.pixel_size = 0.01
		l.font_size = int(64 * float(spec[3]))
		l.modulate = spec[4]
		l.outline_size = 6
		l.position = C + spec[0]
		l.rotation_degrees.y = spec[2]
		l.double_sided = false
		root.add_child(l)
	for x in [-35.0, 0.0, 35.0]:
		var o := OmniLight3D.new()
		o.light_color = warm
		o.light_energy = 1.3
		o.omni_range = 26.0
		o.position = C + Vector3(x, 9.0, 0)
		root.add_child(o)
	return {"tris": tris, "entrances": entrances(), "lift": lift}
