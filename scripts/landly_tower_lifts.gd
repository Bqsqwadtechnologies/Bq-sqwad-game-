extends RefCounted
class_name BQTowerLifts
## 23 Dec 2026 — ROOF ACCESS FOR THE LAST SEALED TALL BUILDINGS (city tower scan, tools/ai/_tower_scan.gd).
## The park-edge apartment blocks + towers (Central City Park) and the tall Neon Strip venues were solid boxes with
## no way up. Each now has, built in GDScript (no Blender), merged into one mesh per district (phones stay light):
##  • a lit steel LIFT door on the street face with a "LIFT ▲ ROOF" sign (BQLift stop "STREET");
##  • a lift hut on the roof with its door facing the roof (stop "ROOF") and a 1 m parapet round the edge = sniper cover.
## The concrete roof cap of the park buildings gets a collider so heroes stand on top of it, not inside it.
## The Landly Grand Hotel's neon crown gets a walkable top (roof = the crown). Casino dome is left clear.
const K := preload("res://scripts/landly_build_kit.gd")
const G := 0.1                                   # landly_batch3 GROUND_Y
const STEEL := Color(0.62, 0.64, 0.68)
const DARK := Color(0.16, 0.17, 0.2)
const HUT := Color(0.78, 0.78, 0.76)
const PARAPET := Color(0.7, 0.7, 0.68)
const LAMP := Color(1.0, 0.82, 0.45)

## [name, footprint centre (ground), Vector3(w, h, d) (x, height, z), front dir, door offset along the face, roof y, extra]
static func towers() -> Array:
	var t: Array = []
	for i in 5:   # landly_batch3.build_central_park: apartment blocks framing the park (face the park, +z)
		var h := 18.0 + (i % 3) * 6.0
		t.append(["ParkBlock%d" % i, Vector3(162.0 + i * 25.0, G, -425.0), Vector3(20, h, 8), Vector3(0, 0, 1), -6.0, G + h + 0.6, "cap"])
	for i in 3:   # skyline towers on the park's east side (face the park, -x); tower 2 door moved off a park prop at z -381
		var h := 24.0 + i * 8.0
		t.append(["ParkTower%d" % i, Vector3(279.0, G, -320.0 - i * 34.0), Vector3(8, h, 26), Vector3(-1, 0, 0), 7.0 if i < 2 else -7.0, G + h + 0.6, "cap"])
	# landly_batch3.build_nightlife: venues 22 m deep, front 8.5 m from the strip (z -100); side +1 faces -z
	for v in [["StarlightCasino", 312.0, 1.0, 22.0, 26.0], ["LandlyGrandHotel", 364.0, 1.0, 24.0, 58.0], ["SkyBar", 417.0, 1.0, 20.0, 18.0],
			["PulseNightclub", 338.0, -1.0, 20.0, 34.0], ["RoyaleTower", 392.0, -1.0, 22.0, 42.0]]:
		var side: float = v[2]
		var w: float = v[3]
		var h: float = v[4]
		var c := Vector3(v[1], G, -100.0 + side * (8.5 + 11.0))
		var roof := G + h
		var extra := ""
		if v[0] == "LandlyGrandHotel":
			roof = G + 61.2          # top of the neon crown (box at y 60.1, 2.4 m tall)
			extra = "crown"
		# door at the left end of the front: clear of the red carpet, rope line and the club queue
		t.append([v[0], c, Vector3(w, h, 22.0), Vector3(0, 0, -side), -(w * 0.5 - 2.5), roof, extra])
	return t

## lateral axis of a face (the direction "along" the front)
static func _lat(front: Vector3) -> Vector3:
	return Vector3(absf(front.z), 0, absf(front.x))

static func street_point(t: Array) -> Vector3:
	var c: Vector3 = t[1]; var s: Vector3 = t[2]; var f: Vector3 = t[3]
	var half := s.z * 0.5 if absf(f.z) > 0.5 else s.x * 0.5
	return Vector3(c.x, G, c.z) + f * (half + 1.3) + _lat(f) * float(t[4])

static func roof_point(t: Array) -> Vector3:
	var c: Vector3 = t[1]; var s: Vector3 = t[2]; var f: Vector3 = t[3]
	var half := s.z * 0.5 if absf(f.z) > 0.5 else s.x * 0.5
	return Vector3(c.x, float(t[5]), c.z) + f * (half - 5.0) + _lat(f) * float(t[4])

static func build(city: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "LandlyTowerLifts"
	city.add_child(root)
	var kits := {"park": BQMeshKit.new(Vector3.ZERO), "strip": BQMeshKit.new(Vector3.ZERO)}
	for t in towers():
		var kit: BQMeshKit = kits["park" if String(t[0]).begins_with("Park") else "strip"]
		_tower(root, kit, t)
	for k in kits:
		(kits[k] as BQMeshKit).commit(root, "TowerLifts_" + k, 0.6, 0.3)
	return root

static func _tower(root: Node3D, kit: BQMeshKit, t: Array) -> void:
	var c: Vector3 = t[1]; var s: Vector3 = t[2]; var f: Vector3 = t[3]
	var lat := _lat(f)
	var along_z := absf(f.z) > 0.5
	var half := s.z * 0.5 if along_z else s.x * 0.5
	var roof_y: float = t[5]
	var face := Vector3(c.x, G, c.z) + f * half + lat * float(t[4])
	var yaw := atan2(f.x, f.z)          # basis turning +z onto the front
	# --- street: steel frame, two doors, call panel, lit strip, sign
	kit.box(face + f * 0.08 + Vector3(0, 1.5, 0), _sz(lat, Vector3(2.6, 3.0, 0.16)), STEEL)
	kit.box(face + f * 0.17 + lat * -0.56 + Vector3(0, 1.3, 0), _sz(lat, Vector3(1.08, 2.5, 0.05)), DARK.lightened(0.15))
	kit.box(face + f * 0.17 + lat * 0.56 + Vector3(0, 1.3, 0), _sz(lat, Vector3(1.08, 2.5, 0.05)), DARK.lightened(0.15))
	kit.box(face + f * 0.2 + Vector3(0, 2.75, 0), _sz(lat, Vector3(2.3, 0.12, 0.05)), LAMP, 0.0, true)
	kit.box(face + f * 0.2 + lat * 1.55 + Vector3(0, 1.2, 0), _sz(lat, Vector3(0.22, 0.34, 0.05)), Color(0.3, 0.7, 1.0), 0.0, true)
	K.text_sign(root, face + f * 0.25 + Vector3(0, 3.35, 0), "LIFT ▲ ROOF", LAMP, 0.9, rad_to_deg(yaw), 2.0, false)
	# --- roof: walkable top for capped / crowned roofs
	var top_c := Vector3(c.x, roof_y - 0.3, c.z)
	if t[6] == "cap":
		kit.collider(top_c, Vector3(s.x + 0.4, 0.6, s.z + 0.4))
	elif t[6] == "crown":
		kit.collider(Vector3(c.x, roof_y - 1.2, c.z), Vector3(s.x + 0.4, 2.4, s.z + 0.4))
		kit.box(Vector3(c.x, roof_y + 0.01, c.z), Vector3(s.x, 0.02, s.z), Color(0.3, 0.31, 0.34))
	# parapet (sniper cover) round the roof edge
	var hx := s.x * 0.5 + (0.2 if t[6] != "" else 0.0)
	var hz := s.z * 0.5 + (0.2 if t[6] != "" else 0.0)
	for e in [[Vector3(0, 0, hz - 0.15), Vector3(hx * 2, 1.0, 0.3)], [Vector3(0, 0, -hz + 0.15), Vector3(hx * 2, 1.0, 0.3)],
			[Vector3(hx - 0.15, 0, 0), Vector3(0.3, 1.0, hz * 2)], [Vector3(-hx + 0.15, 0, 0), Vector3(0.3, 1.0, hz * 2)]]:
		kit.box(Vector3(c.x, roof_y + 0.5, c.z) + e[0], e[1], PARAPET, 0.0, false, true)
	# lift hut: 3 x 3 m, 2.8 m tall, its door faces into the roof (-front)
	var hut_c := Vector3(c.x, roof_y, c.z) + f * (half - 2.0) + lat * float(t[4])
	kit.box(hut_c + Vector3(0, 1.4, 0), _sz(lat, Vector3(3.0, 2.8, 3.0)), HUT, 0.0, false, true)
	kit.box(hut_c + Vector3(0, 2.9, 0), _sz(lat, Vector3(3.4, 0.2, 3.4)), DARK)
	var hd := hut_c - f * 1.53
	kit.box(hd + Vector3(0, 1.2, 0), _sz(lat, Vector3(1.6, 2.3, 0.05)), STEEL)
	kit.box(hd - f * 0.02 + Vector3(0, 2.5, 0), _sz(lat, Vector3(1.4, 0.1, 0.04)), LAMP, 0.0, true)
	K.text_sign(root, hd - f * 0.05 + Vector3(0, 2.75, 0), "LIFT ▼ STREET", LAMP, 0.6, rad_to_deg(yaw) + 180.0, 2.0, false)
	var lift := BQLift.new()
	lift.name = "TowerLift_" + String(t[0])
	lift.stops = [[street_point(t), "STREET"], [roof_point(t), "ROOF"]]
	root.add_child(lift)

## box size given in face space (x = along the face, z = out of the face) -> world axes
static func _sz(lat: Vector3, v: Vector3) -> Vector3:
	return Vector3(v.x, v.y, v.z) if lat.x > 0.5 else Vector3(v.z, v.y, v.x)
