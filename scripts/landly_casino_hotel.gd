extends RefCounted
class_name BQCasinoHotel
## LANDLY CITY CASINO & HOTEL podium (photo IMG-20261212-WA0037) - a real walk-in building replacing the
## old 38 x 74 m dark box with painted shopfront (owner 23 Dec: "no painted places, everything enterable").
## Godot-built, no Blender: glazed ground floor with gold mullions and 3 walk-in entrances under a gold valet
## canopy (Financial Street, east), LED diamond facade + neon bands above, gold-finned stone sides, roof with
## parapet. Inside: patterned casino carpet, hotel lift lobby round the tower core, 6 table games with chairs,
## 3 rows of slot machines (lit screens), round bar, cashier cage, gold columns, lit ceiling panels.
## The hotel tower (megakit) rises out of the core untouched. ~14k tris, 3 materials, box collision.
const C := Vector3(187.0, 0.08, 109.0)       # podium centre (old box: x 168..206, z 72..146)
const HX := 19.0
const HZ := 37.0
const GF := 5.6                               # gaming-floor ceiling
const H := 12.0
const CORE := Rect2(-12.5, -4.5, 25.0, 23.0)  # hotel tower core (local x, z)
const DOORS := [-6.0, 0.0, 6.0]               # entrance z offsets on the east facade
const DOOR_HW := 1.6

static func clear_old(city: Node) -> Dictionary:
	var a := BQPlotClear.clear(city, 167.5, 71.5, 206.6, 146.5,
		PackedStringArray(["dark", "roof", "neon_pink", "neon_purple", "sign_casino", "shopfront"]), 0.2, Rect2(174.5, 104.5, 25.0, 23.0))
	var b := BQPlotClear.clear(city, 206.0, 97.0, 213.0, 121.0, PackedStringArray(["gold", "neon_gold", "metal"]), 0.2)
	return {"tris": int(a["tris"]) + int(b["tris"]), "faces": int(a["faces"]) + int(b["faces"])}

static func entrances() -> Array:
	return DOORS.map(func(z): return C + Vector3(HX + 1.5, 0, z))

func build(root: Node3D, glass: Material) -> Dictionary:
	var k := BQMeshKit.new(C)
	var gs := SurfaceTool.new()
	gs.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gold := Color(0.85, 0.66, 0.28)
	var stone := Color(0.16, 0.13, 0.15)
	var panel := Color(0.09, 0.07, 0.1)
	var pink := Color(1.0, 0.25, 0.75)
	var purple := Color(0.6, 0.25, 1.0)
	var warm := Color(1.0, 0.86, 0.6)
	# ---------------------------------------------------------------- east facade (street): glass + doors
	var z := -HZ
	while z < HZ - 0.01:
		var z2 := minf(z + 3.0, HZ)
		var door := false
		for d in DOORS:
			if absf((z + z2) * 0.5 - d) < DOOR_HW + 0.1:
				door = true
		# glass panel (transparent) on the ground floor; doors leave a 3.2 m opening with a lit frame
		if not door:
			BQMeshKit.quad(gs, Vector3(HX, 0, z2), Vector3(HX, 0, z), Vector3(HX, GF, z), Vector3(HX, GF, z2), Color.WHITE)
			k.collider(Vector3(HX, GF * 0.5, (z + z2) * 0.5), Vector3(0.4, GF, z2 - z))
		else:
			k.box(Vector3(HX + 0.05, 3.6, (z + z2) * 0.5), Vector3(0.3, 0.2, z2 - z), warm, 0.0, true)
			k.box(Vector3(HX, 4.6, (z + z2) * 0.5), Vector3(0.2, 2.0, z2 - z), panel)
			k.collider(Vector3(HX, 4.6, (z + z2) * 0.5), Vector3(0.4, 2.0, z2 - z))
		k.box(Vector3(HX + 0.05, GF * 0.5, z), Vector3(0.22, GF, 0.22), gold)    # mullion
		z = z2
	k.box(Vector3(HX + 0.05, 2.9, 0), Vector3(0.12, 0.12, HZ * 2.0), gold)      # transom
	# upper facade 5.6..12: dark panel with LED diamonds + neon bands
	k.box(Vector3(HX - 0.2, (GF + H) * 0.5, 0), Vector3(0.4, H - GF, HZ * 2.0), panel)
	for row in 3:
		for col in 25:
			var dz := -HZ + 1.5 + col * 2.95
			var dy := GF + 1.4 + row * 1.7
			var c := pink if (row + col) % 3 else Color(1.0, 0.8, 0.3)
			var p := Vector3(HX + 0.02, dy, dz)
			BQMeshKit.quad(k.glow, p + Vector3(0, -0.55, 0), p + Vector3(0, 0, -0.55), p + Vector3(0, 0.55, 0), p + Vector3(0, 0, 0.55), c)
	for y in [GF + 0.15, H - 0.2]:
		k.box(Vector3(HX + 0.08, y, 0), Vector3(0.1, 0.18, HZ * 2.0), pink, 0.0, true)
		k.box(Vector3(0, y, -HZ - 0.08), Vector3(HX * 2.0, 0.18, 0.1), purple, 0.0, true)
		k.box(Vector3(0, y, HZ + 0.08), Vector3(HX * 2.0, 0.18, 0.1), purple, 0.0, true)
	# other three sides: stone walls with gold fins
	for side in [-1.0, 1.0]:
		k.box(Vector3(0, H * 0.5, side * HZ), Vector3(HX * 2.0, H, 0.5), stone, 0.0, false, true)
		var x := -HX + 2.0
		while x < HX - 1.0:
			k.box(Vector3(x, H * 0.5, side * (HZ + 0.25)), Vector3(0.25, H, 0.3), gold)
			x += 4.0
	k.box(Vector3(-HX, H * 0.5, 0), Vector3(0.5, H, HZ * 2.0), stone, 0.0, false, true)
	var zf := -HZ + 2.0
	while zf < HZ - 1.0:
		k.box(Vector3(-HX - 0.25, H * 0.5, zf), Vector3(0.3, H, 0.25), gold)
		zf += 4.0
	# roof slab + gold parapet + plant on the roof
	k.box(Vector3(0, H - 0.2, 0), Vector3(HX * 2.0, 0.4, HZ * 2.0), Color(0.22, 0.22, 0.24))
	for side in [-1.0, 1.0]:
		k.box(Vector3(0, H + 0.45, side * (HZ - 0.15)), Vector3(HX * 2.0, 0.9, 0.3), gold)
		k.box(Vector3(side * (HX - 0.15), H + 0.45, 0), Vector3(0.3, 0.9, HZ * 2.0), gold)
	for p in [Vector3(-12, H + 1.0, -28), Vector3(-4, H + 1.0, -28), Vector3(8, H + 1.0, 28)]:
		k.box(p, Vector3(5, 2, 3), Color(0.55, 0.57, 0.6))
	k.collider(Vector3(0, (GF + H) * 0.5, 0), Vector3(HX * 2.0, H - GF, HZ * 2.0))   # upper mass + walkable roof
	# ---------------------------------------------------------------- valet canopy
	k.box(Vector3(HX + 3.3, 4.8, 0), Vector3(6.6, 0.45, 22.0), gold)
	k.box(Vector3(HX + 6.55, 4.8, 0), Vector3(0.1, 0.5, 22.0), Color(1.0, 0.8, 0.35), 0.0, true)
	for zc in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		k.box(Vector3(HX + 3.3, 4.56, zc), Vector3(4.0, 0.04, 0.5), warm, 0.0, true)       # downlights
	for zc in [-10.0, 10.0]:
		k.cyl(Vector3(HX + 6.0, 0, zc), 0.25, 4.6, gold, 10)
		k.collider(Vector3(HX + 6.0, 2.3, zc), Vector3(0.5, 4.6, 0.5))
	k.box(Vector3(HX + 3.0, 0.03, 0), Vector3(6.0, 0.04, 4.0), Color(0.6, 0.06, 0.1))          # red carpet
	k.box(Vector3(HX + 4.5, 0.6, -6.5), Vector3(0.8, 1.2, 0.6), Color(0.1, 0.1, 0.12), 0.0, false, true)  # valet podium
	# ---------------------------------------------------------------- inside: carpet, ceiling, lights
	for i in 19:
		for j in 37:
			var x0 := -HX + 0.25 + i * 2.0
			var z0 := -HZ + 0.25 + j * 2.0
			var cc := Color(0.42, 0.05, 0.09) if (i + j) % 2 else Color(0.3, 0.04, 0.08)
			BQMeshKit.quad(k.st, Vector3(x0, 0.03, z0), Vector3(x0, 0.03, z0 + 2.0), Vector3(x0 + 2.0, 0.03, z0 + 2.0), Vector3(x0 + 2.0, 0.03, z0), cc)
			if (i + j) % 4 == 0:
				var m := Vector3(x0 + 1.0, 0.035, z0 + 1.0)
				BQMeshKit.quad(k.st, m + Vector3(-0.35, 0, 0), m + Vector3(0, 0, 0.35), m + Vector3(0.35, 0, 0), m + Vector3(0, 0, -0.35), gold.darkened(0.2))
	BQMeshKit.quad(k.st, Vector3(-HX, GF, -HZ), Vector3(HX, GF, -HZ), Vector3(HX, GF, HZ), Vector3(-HX, GF, HZ), Color(0.2, 0.14, 0.08))
	for i in 9:
		for j in 18:
			var p := Vector3(-16.0 + i * 4.0, GF - 0.02, -34.0 + j * 4.0)
			if CORE.has_point(Vector2(p.x, p.z)):
				continue
			BQMeshKit.quad(k.glow, p + Vector3(-0.7, 0, -0.7), p + Vector3(0.7, 0, -0.7), p + Vector3(0.7, 0, 0.7), p + Vector3(-0.7, 0, 0.7), warm)
	# hotel tower core: marble walls, gold lift doors facing the entrance lobby
	var cc2 := CORE.get_center()
	k.box(Vector3(cc2.x, GF * 0.5, cc2.y), Vector3(CORE.size.x, GF, CORE.size.y), Color(0.86, 0.84, 0.8), 0.0, false, true)
	for zc in [0.5, 4.5, 8.5, 12.5]:
		k.box(Vector3(CORE.end.x + 0.05, 1.4, zc), Vector3(0.1, 2.8, 1.8), gold)
		k.box(Vector3(CORE.end.x + 0.06, 3.0, zc), Vector3(0.1, 0.2, 0.8), Color(1.0, 0.6, 0.2), 0.0, true)
	# gold columns
	for p in [Vector3(-16, 0, -30), Vector3(-16, 0, -14), Vector3(0, 0, -30), Vector3(0, 0, -14), Vector3(16, 0, -30), Vector3(16, 0, -14),
			Vector3(-16, 0, 26), Vector3(0, 0, 26), Vector3(16, 0, 26)]:
		k.cyl(p, 0.45, GF, gold, 12)
		k.collider(p + Vector3(0, GF * 0.5, 0), Vector3(0.9, GF, 0.9))
	# table games (south floor)
	var felt := Color(0.05, 0.4, 0.22)
	for i in 3:
		for j in 2:
			var tp := Vector3(-11.0 + i * 8.0, 0, -31.0 + j * 9.0)
			k.box(tp + Vector3(0, 0.45, 0), Vector3(3.6, 0.9, 2.0), Color(0.32, 0.16, 0.08), 0.0, false, true)
			k.box(tp + Vector3(0, 0.92, 0), Vector3(3.3, 0.04, 1.7), felt)
			if (i + j) % 2 == 0:
				k.cyl(tp + Vector3(-0.9, 0.94, 0), 0.55, 0.12, Color(0.3, 0.1, 0.05), 16)
				k.cyl(tp + Vector3(-0.9, 1.06, 0), 0.08, 0.15, gold, 8)
			for s in 5:
				var sp := tp + Vector3(-1.6 + s * 0.8, 0.3, 1.5)
				k.box(sp, Vector3(0.5, 0.6, 0.5), Color(0.55, 0.08, 0.12))
				k.box(sp + Vector3(0, 0.55, 0.22), Vector3(0.5, 0.6, 0.08), Color(0.55, 0.08, 0.12))
			k.box(tp + Vector3(0, 3.6, 0), Vector3(2.4, 0.06, 1.2), warm, 0.0, true)     # table lamp
	# round bar + bottles (south-west)
	var bar := Vector3(-10.0, 0, -9.0)
	k.cyl(bar, 3.2, 1.1, Color(0.2, 0.1, 0.06), 20)
	k.cyl(bar + Vector3(0, 1.1, 0), 3.4, 0.08, gold, 20)
	k.cyl(bar, 1.0, 2.6, Color(0.12, 0.08, 0.06), 12)
	for b in 10:
		var a := TAU * b / 10.0
		k.box(bar + Vector3(cos(a) * 1.15, 2.0, sin(a) * 1.15), Vector3(0.12, 0.35, 0.12), Color.from_hsv(b / 10.0, 0.7, 1.0), 0.0, true)
	k.collider(bar + Vector3(0, 0.55, 0), Vector3(6.4, 1.1, 6.4))
	k.cyl(bar + Vector3(0, GF - 0.3, 0), 3.6, 0.1, pink, 20, 1.0, true)
	# cashier cage (west wall, south)
	k.box(Vector3(-17.8, 0.6, -24.0), Vector3(1.6, 1.2, 10.0), Color(0.25, 0.2, 0.12), 0.0, false, true)
	for b in 21:
		k.box(Vector3(-17.1, 2.2, -29.0 + b * 0.5), Vector3(0.05, 2.0, 0.05), gold)
	k.box(Vector3(-17.0, 3.4, -24.0), Vector3(0.1, 0.5, 6.0), Color(1.0, 0.8, 0.3), 0.0, true)
	# slot machine rows (north floor)
	var cols := [pink, Color(0.3, 0.8, 1.0), Color(1.0, 0.8, 0.3), Color(0.4, 1.0, 0.5)]
	for row in 3:
		var rz := 22.5 + row * 4.5
		var n := 0
		var x := -16.5
		while x <= 16.5:
			var sp := Vector3(x, 0, rz)
			k.box(sp + Vector3(0, 0.85, 0), Vector3(0.9, 1.7, 0.8), Color(0.12, 0.12, 0.14))
			k.box(sp + Vector3(0, 1.15, -0.41), Vector3(0.7, 0.55, 0.02), cols[(n + row) % 4], 0.0, true)       # screen
			k.box(sp + Vector3(0, 1.85, -0.1), Vector3(0.9, 0.3, 0.6), cols[(n + row + 1) % 4], 0.0, true)     # topper
			k.box(sp + Vector3(0, 0.35, -0.9), Vector3(0.45, 0.7, 0.45), Color(0.55, 0.08, 0.12))              # stool
			n += 1
			x += 1.2
		k.collider(Vector3(0, 0.95, rz), Vector3(34.0, 1.9, 0.9))
	# lobby: reception desk, sign, plants
	k.box(Vector3(15.0, 0.6, -2.0), Vector3(1.2, 1.2, 5.0), Color(0.86, 0.84, 0.8), 0.0, false, true)
	k.box(Vector3(15.0, 1.22, -2.0), Vector3(1.3, 0.06, 5.1), gold)
	var tris := k.commit(root, "CasinoHotelPodium", 0.55, 0.25)
	var gmesh := gs.commit()
	var gi := MeshInstance3D.new()
	gi.name = "CasinoHotelGlass"
	gi.mesh = gmesh
	gi.material_override = glass
	gi.position = C
	root.add_child(gi)
	tris += gmesh.get_faces().size() / 3
	# signs
	for spec in [[Vector3(HX + 0.3, 9.0, 0), "LANDLY CASINO", 90.0, 3.0], [Vector3(0, 8.6, -HZ - 0.4), "LANDLY CASINO & HOTEL", 180.0, 2.4],
			[Vector3(HX + 6.7, 5.4, 0), "VALET  •  HOTEL  •  CASINO", 90.0, 0.8], [Vector3(CORE.end.x + 0.15, 4.2, 6.5), "HOTEL LIFTS", 90.0, 0.7],
			[Vector3(-16.9, 3.0, -24.0), "CASHIER", 90.0, 0.7]]:
		var l := Label3D.new()
		l.text = spec[1]
		l.pixel_size = 0.01
		l.font_size = int(64 * float(spec[3]))
		l.modulate = Color(1.0, 0.85, 0.4)
		l.outline_size = 8
		l.outline_modulate = Color(0.4, 0.0, 0.2)
		l.position = C + spec[0]
		l.rotation_degrees.y = spec[2]
		l.double_sided = false
		root.add_child(l)
	# two soft hall lights (no shadows) so the floor reads at night
	for zc in [-20.0, 28.0]:
		var o := OmniLight3D.new()
		o.light_color = warm
		o.light_energy = 1.6
		o.omni_range = 20.0
		o.position = C + Vector3(0, GF - 0.8, zc)
		root.add_child(o)
	return {"tris": tris, "entrances": entrances()}
