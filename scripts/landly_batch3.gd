extends Node3D
class_name BQLandlyBatch3
## Landly City photo batch 3 (Dec 2026): the city grows east (x 270..430) and south (z -270..-430).
## Every build_* function is one of the owner's photos in assets/world/landly_city/reference_photos/:
##   WA0043 International Airport   WA0044 City Stadium (night)    WA0045 Fire Station + City Hall
##   WA0046 Sunset Harbour          WA0047 Central Park + lake     WA0049 Freight Rail Yard
##   WA0050 Neon Nightlife District
## Built at runtime with BQBuildKit so things move: planes taxi/take off/land, trains shunt, cranes
## work, boats sail, fire engines roll out, supercars cruise the neon strip, paddle boats on the lake,
## swings swing, crowds walk to the stadium, shoppers carry bags, travellers pull suitcases.
## Moving things use the shared Unix clock so every online player sees them in the same place.
## Glow materials register with BQBuildKit.night_materials, so BQDayNight lights them up at night.

const K := preload("res://scripts/landly_build_kit.gd")

# ------------------------------------------------------------------ layout (metres, north = +z)
const OLD_HALF := 270.0
const EAST_X1 := 430.0          # new east edge
const SOUTH_Z1 := -430.0        # new south edge
const HARB := -165.0            # south strip starts at the harbour quay (water west of it)
const GROUND_Y := 0.1           # pavement top
const ROAD_TOP := 0.04          # asphalt top (old roads are at 0.0, the step is invisible)

const ROADS := [
	[270.0, -8.4, EAST_X1, 8.4],            # Landly Boulevard east extension
	[270.0, -210.0, EAST_X1, -200.0],       # Transit Street extension
	[285.0, SOUTH_Z1, 295.0, OLD_HALF],     # East Parkway (x = 290)
	[HARB, -295.0, 295.0, -285.0],          # Harbour Road (z = -290), ends at East Parkway
	[-8.4, SOUTH_Z1, 8.4, -270.0],          # Avenue South extension
	[295.0, 125.0, EAST_X1, 135.0],         # Stadium Drive (z = 130)
	[295.0, -105.0, EAST_X1, -95.0],        # Neon Strip (z = -100)
]

var player: Node3D
var built_places: PackedStringArray = []
var movers: Array[Dictionary] = []      # generic shared-clock movers: {node, fn, phase, ...}
var swings: Array[Node3D] = []
var flags: Array[Node3D] = []
var blinkers: Array[Dictionary] = []    # {node, period, phase} flashing emergency/beacon lights
var crane_trolleys: Array[Dictionary] = []
var airliner: Node3D
var _t := 0.0

# ------------------------------------------------------------------ shared materials
var M := {}

func _mats() -> void:
	M["asphalt"] = K.mat(Color(0.16, 0.17, 0.19), 0.85)
	M["asphalt_wet"] = K.mat(Color(0.07, 0.07, 0.09), 0.18, 0.35)
	M["pave"] = K.mat(Color(0.36, 0.37, 0.37), 0.92)
	M["plaza"] = K.mat(Color(0.68, 0.64, 0.58), 0.85)
	M["grass"] = K.mat(Color(0.24, 0.5, 0.2), 0.95)
	M["pitch"] = K.mat(Color(0.18, 0.55, 0.2), 0.9)
	M["line"] = K.mat(Color(0.96, 0.96, 0.94), 0.6)
	M["yellow"] = K.mat(Color(0.98, 0.8, 0.15), 0.6)
	M["white"] = K.mat(Color(0.94, 0.94, 0.92), 0.5)
	M["stone"] = K.mat(Color(0.88, 0.85, 0.78), 0.7)
	M["concrete"] = K.mat(Color(0.62, 0.62, 0.6), 0.9)
	M["steel"] = K.mat(Color(0.55, 0.58, 0.62), 0.4, 0.7)
	M["dark"] = K.mat(Color(0.12, 0.13, 0.15), 0.5, 0.3)
	M["brick"] = K.mat(Color(0.58, 0.24, 0.17), 0.9)
	M["red"] = K.mat(Color(0.8, 0.07, 0.05), 0.35, 0.2)
	M["water"] = K.mat(Color(0.08, 0.3, 0.42, 0.88), 0.05, 0.2)
	M["lake"] = K.mat(Color(0.12, 0.36, 0.38, 0.9), 0.05, 0.1)
	M["glass"] = K.glass(Color(0.42, 0.62, 0.78, 0.7))
	M["glass_dark"] = K.glass(Color(0.18, 0.28, 0.38, 0.85))
	M["win_warm"] = K.mat(Color(0.95, 0.85, 0.6), 0.3, 0.0, Color(1.0, 0.82, 0.5), 0.55, true)
	M["win_cool"] = K.mat(Color(0.75, 0.88, 1.0), 0.3, 0.0, Color(0.7, 0.85, 1.0), 0.5, true)
	M["trunk"] = K.mat(Color(0.36, 0.26, 0.17), 0.95)
	M["leaf"] = K.mat(Color(0.2, 0.42, 0.16), 0.9)
	M["leaf2"] = K.mat(Color(0.3, 0.5, 0.18), 0.9)
	M["ballast"] = K.mat(Color(0.42, 0.38, 0.34), 1.0)
	M["rail"] = K.mat(Color(0.5, 0.48, 0.45), 0.35, 0.8)
	M["sleeper"] = K.mat(Color(0.3, 0.22, 0.16), 0.95)
	M["wood"] = K.mat(Color(0.55, 0.38, 0.22), 0.8)

# ------------------------------------------------------------------ entry
func build(p_player: Node3D, city_root: Node3D = null) -> void:
	player = p_player
	_mats()
	if city_root != null:
		open_old_edge(city_root)
	build_ground()
	build_walls()
	build_stadium()
	build_civic_centre()
	build_nightlife()
	build_harbour()
	build_rail_yard()
	build_central_park()
	build_international_airport()
	_set_draw_ranges(self)
	_update_movers(0.0)

static func shared_time() -> float:
	return fmod(Time.get_unix_time_from_system(), 86400.0)

func _mark(id: String) -> void:
	built_places.append(id)

func _root(n: String) -> Node3D:
	var r := Node3D.new()
	r.name = n
	add_child(r)
	return r

## Far meshes switch off (mobile): big buildings stay visible from far away, small props only near.
func _set_draw_ranges(n: Node) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			var gi := c as GeometryInstance3D
			var big := 0.0
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				var aabb := (c as MeshInstance3D).mesh.get_aabb()
				big = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
			if c is Label3D:
				gi.visibility_range_end = 220.0
			elif big < 1.5:
				gi.visibility_range_end = 110.0
			elif big < 6.0:
				gi.visibility_range_end = 240.0
			else:
				gi.visibility_range_end = 900.0
		if not (c is CharacterBody3D):
			_set_draw_ranges(c)

# ------------------------------------------------------------------ edge, ground, roads, walls
static func in_new_land(x: float, z: float) -> bool:
	var east := x > OLD_HALF and x <= EAST_X1 and z >= SOUTH_Z1 and z <= OLD_HALF
	var south := z < -OLD_HALF and z >= SOUTH_Z1 and x >= HARB and x <= EAST_X1
	return east or south

static func is_road(x: float, z: float) -> bool:
	for r in ROADS:
		if x >= r[0] and x <= r[2] and z >= r[1] and z <= r[3]:
			return true
	return false

## The batch-2 model had invisible walls at x = 270 and z = -270. Cut those wall faces out of its
## collision so the hero and cars can walk/drive into the new districts.
func open_old_edge(city_root: Node3D) -> int:
	var removed := 0
	for shape_node in city_root.find_children("*", "CollisionShape3D", true, false):
		var cs := shape_node as CollisionShape3D
		if not (cs.shape is ConcavePolygonShape3D):
			continue
		var shape := cs.shape as ConcavePolygonShape3D
		var faces := shape.get_faces()
		var xf := cs.global_transform
		var kept := PackedVector3Array()
		var changed := false
		for i in range(0, faces.size(), 3):
			var a := xf * faces[i]
			var b := xf * faces[i + 1]
			var c := xf * faces[i + 2]
			if _is_old_wall_face(a, b, c):
				changed = true
				removed += 1
				continue
			kept.append(faces[i]); kept.append(faces[i + 1]); kept.append(faces[i + 2])
		if changed:
			var ns := ConcavePolygonShape3D.new()
			ns.set_faces(kept)
			cs.shape = ns
	return removed

static func _is_old_wall_face(a: Vector3, b: Vector3, c: Vector3) -> bool:
	var top := maxf(a.y, maxf(b.y, c.y))
	if top < 1.0:
		return false
	var east := true
	var south := true
	for v in [a, b, c]:
		if v.x < 269.9 or v.x > 271.1:
			east = false
		if v.z < -271.1 or v.z > -269.9 or v.x < HARB - 1.0:
			south = false
	return east or south

func build_ground() -> void:
	var root := _root("Batch3Ground")
	var xs := [HARB, -8.4, 8.4, OLD_HALF, 285.0, 295.0, EAST_X1]
	var zs := [SOUTH_Z1, -295.0, -285.0, -OLD_HALF, -210.0, -200.0, -105.0, -95.0, -8.4, 8.4, 125.0, 135.0, OLD_HALF]
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var x0: float = xs[i]; var x1: float = xs[i + 1]
			var z0: float = zs[j]; var z1: float = zs[j + 1]
			var cx := (x0 + x1) * 0.5
			var cz := (z0 + z1) * 0.5
			if not in_new_land(cx, cz):
				continue
			if is_road(cx, cz):
				K.box(root, Vector3(cx, ROAD_TOP - 0.5, cz), Vector3(x1 - x0, 1.0, z1 - z0), M["asphalt"], true)
			else:
				K.box(root, Vector3(cx, GROUND_Y - 0.5, cz), Vector3(x1 - x0, 1.0, z1 - z0), M["pave"], true)
	# lane markings + kerbs + street lamps along every new road
	for r in ROADS:
		var x0: float = r[0]; var z0: float = r[1]; var x1: float = r[2]; var z1: float = r[3]
		var along_x := (x1 - x0) > (z1 - z0)
		var length := (x1 - x0) if along_x else (z1 - z0)
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		var start := maxf(x0, OLD_HALF) if along_x and x0 < OLD_HALF and z0 > -OLD_HALF else (x0 if along_x else z0)
		var stop := x1 if along_x else z1
		var d := start + 4.0
		while d < stop - 4.0:
			var p := Vector3(d, ROAD_TOP + 0.01, cz) if along_x else Vector3(cx, ROAD_TOP + 0.01, d)
			if in_new_land(p.x, p.z) and not _near_crossing(p, r):
				K.box(root, p, Vector3(3.0, 0.02, 0.18) if along_x else Vector3(0.18, 0.02, 3.0), M["line"])
			d += 9.0
		var lamp_d := start + 12.0
		var k := 0
		while lamp_d < stop - 6.0:
			for side in [-1.0, 1.0]:
				var lp := Vector3(lamp_d, GROUND_Y, cz + side * ((z1 - z0) * 0.5 + 0.8)) if along_x else Vector3(cx + side * ((x1 - x0) * 0.5 + 0.8), GROUND_Y, lamp_d)
				if in_new_land(lp.x, lp.z) and not is_road(lp.x, lp.z) and k % 2 == int(side > 0):
					K.lamp(root, lp, 7.0, Color(1.0, 0.86, 0.62))
			lamp_d += 26.0
			k += 1

func _near_crossing(p: Vector3, own: Array) -> bool:
	for r in ROADS:
		if r == own:
			continue
		if p.x > r[0] - 3.0 and p.x < r[2] + 3.0 and p.z > r[1] - 3.0 and p.z < r[3] + 3.0:
			return true
	return false

func build_walls() -> void:
	var root := _root("Batch3Walls")
	var h := 8.0
	var walls := [
		[Vector3(EAST_X1 + 0.5, h * 0.5, (SOUTH_Z1 + OLD_HALF) * 0.5), Vector3(1, h, OLD_HALF - SOUTH_Z1)],       # east edge
		[Vector3((OLD_HALF + EAST_X1) * 0.5, h * 0.5, OLD_HALF + 0.5), Vector3(EAST_X1 - OLD_HALF, h, 1)],        # north edge of the east strip
		[Vector3((HARB + EAST_X1) * 0.5, h * 0.5, SOUTH_Z1 - 0.5), Vector3(EAST_X1 - HARB, h, 1)],                # south edge
		# (no wall along the harbour quay any more: heroes can dive in and swim — scripts/swimming.gd —
		#  and climb back out onto the quay; BQSeaFloor stops cars/props from falling forever)
	]
	for w in walls:
		var body := StaticBody3D.new()
		body.position = w[0]
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = w[1]
		cs.shape = bs
		body.add_child(cs)
		root.add_child(body)

# ------------------------------------------------------------------ small reusable props
func tree(parent: Node3D, p: Vector3, h := 7.0, alt := false) -> void:
	if BQNature.tree(parent, p, h, alt):   # real Quaternius tree model (scripts/landly_nature.gd)
		return
	K.cyl(parent, p, 0.25, h * 0.55, M["trunk"], true, 0.18, 6)
	var leaf: Material = M["leaf2"] if alt else M["leaf"]
	K.sphere(parent, p + Vector3(0, h * 0.68, 0), h * 0.3, leaf, 8)
	K.sphere(parent, p + Vector3(h * 0.14, h * 0.82, h * 0.08), h * 0.22, leaf, 7)
	K.sphere(parent, p + Vector3(-h * 0.12, h * 0.78, -h * 0.1), h * 0.2, leaf, 7)

func bench(parent: Node3D, p: Vector3, yaw := 0.0) -> void:
	var b := K.box(parent, p + Vector3(0, 0.45, 0), Vector3(1.8, 0.08, 0.5), M["wood"])
	b.rotation_degrees.y = yaw
	var back := K.box(parent, p + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0.75, -0.22), Vector3(1.8, 0.4, 0.06), M["wood"])
	back.rotation_degrees.y = yaw

func flag(parent: Node3D, p: Vector3, color: Color, h := 12.0) -> void:
	K.cyl(parent, p, 0.09, h, M["steel"], false, 0.06, 6)
	var pivot := Node3D.new()
	pivot.position = p + Vector3(0, h - 0.9, 0)
	parent.add_child(pivot)
	K.box(pivot, Vector3(1.1, 0, 0), Vector3(2.2, 1.3, 0.03), K.mat(color, 0.8))
	flags.append(pivot)

func windows(parent: Node3D, center: Vector3, w: float, h: float, d: float, floors: int, warm := true) -> void:
	## glowing window bands on all four faces of a w x h x d block (center = block centre)
	var mat: Material = M["win_warm"] if warm else M["win_cool"]
	var fh := h / float(floors)
	for f in floors:
		var y := center.y - h * 0.5 + fh * (f + 0.55)
		K.box(parent, Vector3(center.x, y, center.z + d * 0.5 + 0.03), Vector3(w * 0.9, fh * 0.32, 0.04), mat)
		K.box(parent, Vector3(center.x, y, center.z - d * 0.5 - 0.03), Vector3(w * 0.9, fh * 0.32, 0.04), mat)
		K.box(parent, Vector3(center.x + w * 0.5 + 0.03, y, center.z), Vector3(0.04, fh * 0.32, d * 0.9), mat)
		K.box(parent, Vector3(center.x - w * 0.5 - 0.03, y, center.z), Vector3(0.04, fh * 0.32, d * 0.9), mat)

func building(parent: Node3D, p: Vector3, w: float, h: float, d: float, facade: Material, floors := 0, warm := true) -> void:
	K.box(parent, p + Vector3(0, h * 0.5, 0), Vector3(w, h, d), facade, true)
	K.box(parent, p + Vector3(0, h + 0.3, 0), Vector3(w + 0.4, 0.6, d + 0.4), M["concrete"])
	windows(parent, p + Vector3(0, h * 0.5, 0), w, h, d, floors if floors > 0 else maxi(1, int(h / 3.4)), warm)

func parked(parent: Node3D, kind: String, p: Vector3, yaw_deg: float) -> Node3D:
	var packed := K.vehicle_scene(kind)
	if packed == null:
		return null
	var car := packed.instantiate() as Node3D
	car.position = p
	car.rotation_degrees.y = yaw_deg
	parent.add_child(car)
	return car

func walker(parent: Node3D, pts: Array, seed_i: int, carry := "") -> Node3D:
	var models := ["citizen_01", "citizen_02", "citizen_03", "citizen_04", "citizen_05", "citizen_06", "citizen_07", "citizen_08", "business_01"]
	var n := K.person(parent, pts, "walk", models[seed_i % models.size()], seed_i)
	if n != null and carry != "":
		_carry(n, carry, seed_i)
	return n

func stander(parent: Node3D, p: Vector3, mode: String, model: String, seed_i: int, face: Vector3) -> Node3D:
	return K.person(parent, [p], mode, model, seed_i, face)

## Shopping bags, suitcase or a box in the hand of a walking citizen.
func _carry(n: Node3D, kind: String, seed_i: int) -> void:
	var cols := [Color(0.9, 0.2, 0.3), Color(0.95, 0.75, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.95, 0.95), Color(0.2, 0.7, 0.4)]
	match kind:
		"bags":
			K.box(n, Vector3(0.32, 0.62, 0.05), Vector3(0.28, 0.34, 0.12), K.mat(cols[seed_i % cols.size()], 0.8))
			K.box(n, Vector3(-0.32, 0.6, 0.0), Vector3(0.24, 0.3, 0.1), K.mat(cols[(seed_i + 2) % cols.size()], 0.8))
		"suitcase":
			K.box(n, Vector3(0.34, 0.3, -0.35), Vector3(0.38, 0.56, 0.22), K.mat(cols[seed_i % cols.size()].darkened(0.3), 0.5))
			K.box(n, Vector3(0.34, 0.75, -0.25), Vector3(0.03, 0.5, 0.03), M["steel"])
		"box":
			K.box(n, Vector3(0, 1.05, 0.32), Vector3(0.5, 0.36, 0.36), K.mat(Color(0.7, 0.55, 0.35), 0.9))
		"drink":
			K.cyl(n, Vector3(0.3, 1.0, 0.12), 0.04, 0.16, K.mat(Color(0.95, 0.6, 0.2), 0.4))

# =====================================================================================
# PHOTO IMG-20261212-WA0044.jpg — LANDLY CITY STADIUM at night: oval bowl with tiered stands,
# roof ring, four floodlight masts, glowing name board, full car park, crowds walking in.
# =====================================================================================
const STADIUM_C := Vector3(362.0, GROUND_Y, 205.0)
const ST_A := 44.0     # half length (x)
const ST_B := 34.0     # half width (z)

func build_stadium() -> void:
	var root := _root("LandlyStadium")
	var c := STADIUM_C
	# pitch + running track
	K.box(root, c + Vector3(0, 0.02, 0), Vector3(ST_A * 1.5, 0.04, ST_B * 1.45), K.mat(Color(0.62, 0.25, 0.2), 0.9))
	K.box(root, c + Vector3(0, 0.05, 0), Vector3(ST_A * 1.22, 0.04, ST_B * 1.15), M["pitch"])
	for k in 8:   # mowing stripes
		K.box(root, c + Vector3(-ST_A * 0.61 + ST_A * 1.22 * (k + 0.5) / 8.0, 0.075, 0), Vector3(ST_A * 1.22 / 16.0, 0.01, ST_B * 1.15), K.mat(Color(0.22, 0.62, 0.24), 0.9))
	K.box(root, c + Vector3(0, 0.09, 0), Vector3(0.15, 0.01, ST_B * 1.1), M["line"])
	K.cyl(root, c + Vector3(0, 0.08, 0), 6.0, 0.01, M["line"], false, -1.0, 28)
	K.cyl(root, c + Vector3(0, 0.085, 0), 5.85, 0.01, M["pitch"], false, -1.0, 28)
	for side in [-1.0, 1.0]:
		K.box(root, c + Vector3(side * ST_A * 0.6, 0.09, 0), Vector3(0.15, 0.01, ST_B * 1.1), M["line"])
		K.box(root, c + Vector3(side * ST_A * 0.53, 0.09, 0), Vector3(ST_A * 0.14, 0.01, 14.0), M["line"])
		K.box(root, c + Vector3(side * ST_A * 0.53, 0.095, 0), Vector3(ST_A * 0.14 - 0.3, 0.01, 13.7), M["pitch"])
		# goals
		var gx: float = c.x + side * ST_A * 0.61
		for gz in [-3.6, 3.6]:
			K.cyl(root, Vector3(gx, GROUND_Y, c.z + gz), 0.08, 2.4, M["white"], false, -1.0, 6)
		K.box(root, Vector3(gx, GROUND_Y + 2.4, c.z), Vector3(0.12, 0.12, 7.3), M["white"])
		K.box(root, Vector3(gx + side * 1.0, GROUND_Y + 1.2, c.z), Vector3(0.05, 2.4, 7.3), K.mat(Color(1, 1, 1, 0.35), 0.9))
	# tiered stands around an ellipse (3 rising tiers), coloured seats + crowd specks
	var seg := 36
	var seat_cols := [Color(0.1, 0.32, 0.75), Color(0.85, 0.12, 0.12), Color(0.95, 0.95, 0.95)]
	var crowd_cols := [Color(0.9, 0.2, 0.2), Color(0.15, 0.3, 0.8), Color(0.95, 0.95, 0.9), Color(0.95, 0.8, 0.2), Color(0.2, 0.2, 0.22)]
	var shell := K.mat(Color(0.82, 0.83, 0.86), 0.5, 0.3)
	for i in seg:
		var a := TAU * (float(i) + 0.5) / float(seg)
		var tangent := Vector3(-sin(a) * ST_A, 0, cos(a) * ST_B).normalized()
		var yaw := atan2(tangent.x, tangent.z)
		var seg_len := TAU * sqrt((ST_A * ST_A + ST_B * ST_B) * 0.5) / float(seg) * 1.12
		for t in 3:
			var r := 1.0 + 0.12 * t
			var p := c + Vector3(cos(a) * ST_A * r * 1.0, 1.6 + t * 3.4, sin(a) * ST_B * r * 1.05)
			var tier := K.box(root, p, Vector3(seg_len * r, 3.2, 5.5), K.mat(seat_cols[t], 0.7), t == 2)
			tier.rotation.y = yaw
			tier.rotation.x = 0.0
			# crowd specks on the seats (cheap: a few boxes per segment per tier)
			for s in 3:
				var off := (float(s) - 1.0) * seg_len * r * 0.3
				var cp := p + tangent * off + Vector3(0, 1.75, 0) - Vector3(cos(a), 0, sin(a)) * 0.8
				var crowd := K.box(root, cp, Vector3(seg_len * r * 0.26, 0.5, 1.6), K.mat(crowd_cols[(i + s + t) % crowd_cols.size()], 0.9))
				crowd.rotation.y = yaw
		# outer shell wall + roof ring segment
		var op := c + Vector3(cos(a) * ST_A * 1.42, 6.5, sin(a) * ST_B * 1.48)
		var wall := K.box(root, op, Vector3(seg_len * 1.42, 13.0, 0.8), shell, true)
		wall.rotation.y = yaw
		var rp := c + Vector3(cos(a) * ST_A * 1.3, 14.2, sin(a) * ST_B * 1.34)
		var roof := K.box(root, rp, Vector3(seg_len * 1.38, 0.5, 9.0), K.mat(Color(0.92, 0.93, 0.95), 0.4, 0.4))
		roof.rotation.y = yaw
		# light strip under the roof edge (glows at night)
		var lp := c + Vector3(cos(a) * ST_A * 1.2, 13.8, sin(a) * ST_B * 1.24)
		var strip := K.box(root, lp, Vector3(seg_len * 1.25, 0.25, 0.4), K.neon(Color(0.95, 0.97, 1.0), 2.5))
		strip.rotation.y = yaw
		# blue facade band (like the photo's lit outer ring)
		var bp := c + Vector3(cos(a) * ST_A * 1.43, 11.0, sin(a) * ST_B * 1.49)
		var band := K.box(root, bp, Vector3(seg_len * 1.42, 0.9, 0.9), K.neon(Color(0.25, 0.55, 1.0), 2.0))
		band.rotation.y = yaw
	# floodlight masts at the four corners
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var mp := c + Vector3(sx * ST_A * 1.18, 0, sz * ST_B * 1.25)
			K.cyl(root, mp, 0.7, 32.0, M["steel"], true, 0.45, 8)
			var head := K.box(root, mp + Vector3(0, 33.0, 0), Vector3(7.0, 3.6, 0.6), M["dark"])
			head.rotation.y = atan2(-sx, -sz)
			for lx in 4:
				for ly in 2:
					var lamp := K.box(root, mp + Basis(Vector3.UP, atan2(-sx, -sz)) * Vector3(-2.6 + lx * 1.75, 32.2 + ly * 1.6, 0.35), Vector3(1.4, 1.2, 0.1), K.neon(Color(1.0, 1.0, 0.95), 3.5))
					lamp.rotation.y = atan2(-sx, -sz)
	# name board + giant screen
	K.text_sign(root, c + Vector3(0, 16.0, -ST_B * 1.52), "LANDLY CITY STADIUM", Color(0.95, 0.97, 1.0), 6.0, 180.0, 3.0)
	K.box(root, c + Vector3(-ST_A * 1.05, 18.0, 0), Vector3(0.8, 7.0, 12.0), M["dark"])
	K.box(root, c + Vector3(-ST_A * 1.05 + 0.45, 18.0, 0), Vector3(0.1, 6.2, 11.2), K.neon(Color(0.2, 0.6, 1.0), 1.6))
	K.text_sign(root, c + Vector3(-ST_A * 1.05 + 0.55, 18.0, 0), "LANDLY FC  2 - 1", Color(1, 1, 1), 2.4, 90.0, 2.0, false)
	# car park (south, between Stadium Drive and the stadium) full of cars
	var kinds := ["sedan", "suv", "hatchback", "ev_sedan", "taxi", "pickup", "van", "ev_crossover", "luxury_suv"]
	var n := 0
	for row in 3:
		var z := 139.5 + row * 5.8
		K.box(root, Vector3(362, GROUND_Y + 0.01, z + 2.6), Vector3(124, 0.02, 0.15), M["line"])
		for x in range(302, 424, 4):
			if (x + row * 7) % 5 == 0:
				continue
			parked(root, kinds[n % kinds.size()], Vector3(x, GROUND_Y, z), 0.0 if row % 2 == 0 else 180.0)
			n += 1
	# fans walking to the gates and milling around outside
	var s := 3000
	var scarf := [Color(0.85, 0.12, 0.12), Color(0.1, 0.32, 0.75)]
	for i in 14:
		var gx := 305.0 + i * 8.5
		var w := walker(root, [Vector3(gx, GROUND_Y, 137.5), Vector3(c.x + (gx - c.x) * 0.55, GROUND_Y, c.z - ST_B * 1.55)], s, "drink" if i % 4 == 0 else "")
		if w != null:
			K.box(w, Vector3(0, 1.45, 0.05), Vector3(0.36, 0.08, 0.3), K.mat(scarf[i % 2], 0.9))
		s += 1
	for i in 8:
		var a := PI * 1.2 + i * 0.22
		var p := c + Vector3(cos(a) * ST_A * 1.6, 0, sin(a) * ST_B * 1.62)
		stander(root, p, ["talk", "clap", "wave", "idle"][i % 4], "citizen_%02d" % ((i % 8) + 1), s, c); s += 1
	# players on the pitch jogging, referee
	for i in 6:
		var pz := -ST_B * 0.4 + i * ST_B * 0.16
		walker(root, [c + Vector3(-ST_A * 0.45, 0.06, pz), c + Vector3(ST_A * 0.45, 0.06, -pz)], s); s += 1
	stander(root, c + Vector3(0, 0.06, 3.0), "point", "police_01", s, c + Vector3(20, 0, 0)); s += 1
	_mark("stadium")

# =====================================================================================
# PHOTO IMG-20261212-WA0045.jpg — LANDLY CITY FIRE STATION beside CITY HALL: red-brick station
# with three bays and fire engines, white domed City Hall with columns and steps, plaza with
# fountain, flagpole, leafy trees. A fire engine rolls out on a call and comes back, lights flashing.
# =====================================================================================
const HALL_C := Vector3(385.0, GROUND_Y, 72.0)
const FIRE_C := Vector3(318.0, GROUND_Y, 26.0)

func fire_engine(parent: Node3D) -> Node3D:
	var t := Node3D.new()
	t.name = "FireEngine"
	parent.add_child(t)
	var red: Material = M["red"]
	K.box(t, Vector3(0, 1.55, 0.0), Vector3(2.5, 2.3, 9.0), red)
	K.box(t, Vector3(0, 1.4, 3.9), Vector3(2.5, 2.0, 1.6), red)
	K.box(t, Vector3(0, 2.0, 4.72), Vector3(2.3, 0.9, 0.05), M["glass_dark"])
	K.box(t, Vector3(0, 0.75, 0), Vector3(2.56, 0.25, 9.05), M["white"])
	K.box(t, Vector3(0, 2.85, -0.5), Vector3(0.9, 0.3, 7.5), M["steel"])        # ladder
	for z in range(-4, 4):
		K.box(t, Vector3(0, 3.02, z * 0.9), Vector3(0.9, 0.05, 0.08), M["steel"])
	for wz in [-3.2, -1.8, 3.4]:
		for wx in [-1.2, 1.2]:
			var w := K.cyl(t, Vector3(wx, 0.5, wz), 0.5, 0.35, M["dark"], false, -1.0, 12)
			w.rotation.z = PI * 0.5
			w.position = Vector3(wx, 0.5, wz)
	var bar_l := K.box(t, Vector3(-0.6, 2.62, 3.9), Vector3(0.8, 0.2, 0.4), K.neon(Color(1.0, 0.1, 0.05), 3.0))
	var bar_r := K.box(t, Vector3(0.6, 2.62, 3.9), Vector3(0.8, 0.2, 0.4), K.neon(Color(0.2, 0.4, 1.0), 3.0))
	blinkers.append({"node": bar_l, "period": 0.5, "phase": 0.0})
	blinkers.append({"node": bar_r, "period": 0.5, "phase": 0.25})
	K.box(t, Vector3(0, 1.0, 4.73), Vector3(2.0, 0.2, 0.05), K.mat(Color(1, 1, 0.9), 0.3, 0.0, Color(1, 1, 0.9), 2.0, true))
	K.text_sign(t, Vector3(1.27, 1.6, 0), "LANDLY FIRE", Color(1, 0.95, 0.8), 0.9, 90.0, 0.5, false)
	return t

func build_civic_centre() -> void:
	var root := _root("CivicCentre")
	var h := HALL_C
	# ---- City Hall: white classical block, portico with columns, dome, wide steps
	K.box(root, h + Vector3(0, 6.0, 0), Vector3(30, 12, 44), M["stone"], true)
	windows(root, h + Vector3(0, 6.0, 0), 30, 12, 44, 3, true)
	K.box(root, h + Vector3(0, 12.4, 0), Vector3(31, 0.8, 45), M["white"])
	K.box(root, h + Vector3(-17.5, 1.0, 0), Vector3(5, 2.0, 22), M["stone"], true)          # podium
	for k in 5:
		K.box(root, h + Vector3(-20.5 - k * 0.6, 0.2 + k * 0.38 - 0.2, 0), Vector3(0.6, 0.4 + k * 0.76, 22), M["white"], true)  # steps
	for i in 8:
		K.cyl(root, h + Vector3(-19.0, 2.0, -9.1 + i * 2.6), 0.55, 9.0, M["white"], true, 0.5, 12)
	var ped := K.box(root, h + Vector3(-19.0, 11.6, 0), Vector3(3.0, 1.4, 22.5), M["white"])
	ped.position.y = h.y + 11.6
	K.box(root, h + Vector3(-19.0, 12.9, 0), Vector3(2.6, 1.0, 16.0), M["white"])
	K.box(root, h + Vector3(-19.0, 13.8, 0), Vector3(2.2, 0.8, 9.0), M["white"])
	K.cyl(root, h + Vector3(0, 12.8, 0), 6.5, 4.0, M["stone"], false, -1.0, 24)              # drum
	for i in 12:
		var a := TAU * i / 12.0
		K.box(root, h + Vector3(cos(a) * 6.6, 14.8, sin(a) * 6.6), Vector3(0.6, 3.2, 0.6), M["white"])
	K.sphere(root, h + Vector3(0, 17.0, 0), 6.6, K.mat(Color(0.55, 0.72, 0.68), 0.5, 0.4), 18)   # copper-green dome
	K.cyl(root, h + Vector3(0, 23.4, 0), 0.6, 2.0, M["white"], false, -1.0, 8)
	K.sphere(root, h + Vector3(0, 25.6, 0), 0.5, K.mat(Color(0.95, 0.78, 0.3), 0.3, 0.8, Color(1.0, 0.8, 0.4), 1.2, true), 8)
	K.text_sign(root, h + Vector3(-20.6, 10.5, 0), "CITY HALL", Color(0.25, 0.22, 0.18), 3.2, -90.0, 0.0, false)
	# dome floodlight glow at night
	K.box(root, h + Vector3(0, 12.9, 0), Vector3(14, 0.2, 14), K.mat(Color(1, 0.95, 0.8), 0.4, 0.0, Color(1.0, 0.9, 0.7), 0.6, true))
	# ---- plaza: paving, fountain, flags, trees, benches
	var pz := Vector3(h.x - 40.0, GROUND_Y, h.z)
	K.box(root, pz + Vector3(0, 0.01, 0), Vector3(36, 0.03, 50), M["plaza"])
	K.cyl(root, pz + Vector3(0, 0.02, 0), 6.0, 0.7, M["stone"], true, -1.0, 24)
	K.cyl(root, pz + Vector3(0, 0.6, 0), 5.4, 0.1, M["water"], false, -1.0, 24)
	K.cyl(root, pz + Vector3(0, 0.6, 0), 0.6, 2.6, M["stone"], false, -1.0, 10)
	var jet_mat := K.mat(Color(0.8, 0.92, 1.0, 0.5), 0.1, 0.0, Color(0.6, 0.85, 1.0), 0.8, true)
	var water_jet := K.cyl(root, pz + Vector3(0, 3.0, 0), 0.25, 2.5, jet_mat, false, 0.05, 8)
	movers.append({"node": water_jet, "fn": "fountain", "phase": 0.0, "base": water_jet.position})
	flag(root, pz + Vector3(12, 0, -18), Color(0.12, 0.35, 0.8))
	flag(root, pz + Vector3(12, 0, 18), Color(0.95, 0.85, 0.2))
	flag(root, pz + Vector3(14, 0, 0), Color(0.85, 0.15, 0.15), 15.0)
	for i in 6:
		tree(root, pz + Vector3(-14, 0, -22 + i * 8.8), 8.0, i % 2 == 0)
		tree(root, h + Vector3(i * 6.0 - 12.0, 0, 27.0), 7.5, i % 2 == 1)
		tree(root, h + Vector3(i * 6.0 - 12.0, 0, -27.0), 7.5, i % 2 == 0)
	for i in 4:
		bench(root, pz + Vector3(-8, 0, -14 + i * 9.0), 90.0)
	var s := 3200
	for i in 4:
		stander(root, pz + Vector3(-7.4, 0.45, -14 + i * 9.0), "sit", "citizen_%02d" % ((i * 3 % 8) + 1), s, pz); s += 1
	for i in 10:
		walker(root, [pz + Vector3(-16 + i * 3.2, 0, -24), pz + Vector3(-16 + i * 3.2, 0, 24)], s, "box" if i == 3 else ""); s += 1
	stander(root, h + Vector3(-22.5, 0, -6), "talk", "business_01", s, h + Vector3(-22.5, 0, -4)); s += 1
	stander(root, h + Vector3(-22.5, 0, -4), "talk", "citizen_04", s, h + Vector3(-22.5, 0, -6)); s += 1
	stander(root, h + Vector3(-23.0, 0, 6), "guard", "police_02", s, pz); s += 1
	# ---- Fire Station: red brick, three bays facing the parkway (west), tower, apron
	var f := FIRE_C
	K.box(root, f + Vector3(0, 5.0, 0), Vector3(16, 10, 30), M["brick"], true)
	K.box(root, f + Vector3(0, 10.3, 0), Vector3(16.6, 0.6, 30.6), M["white"])
	windows(root, f + Vector3(0, 7.8, 0), 16, 3.0, 30, 1, true)
	for i in 3:
		var bz := f.z - 9.0 + i * 9.0
		K.box(root, Vector3(f.x - 8.02, GROUND_Y + 2.6, bz), Vector3(0.1, 5.2, 7.0), K.mat(Color(0.85, 0.87, 0.9), 0.4, 0.3))
		K.box(root, Vector3(f.x - 8.06, GROUND_Y + 2.6, bz), Vector3(0.06, 4.8, 6.6), K.mat(Color(0.3, 0.32, 0.36, 0.55), 0.2, 0.4, Color(1.0, 0.85, 0.6), 0.5, true))
	K.text_sign(root, f + Vector3(-8.15, 8.6, 0), "LANDLY CITY FIRE STATION 1", Color(1, 0.96, 0.85), 1.6, -90.0, 1.5, false)
	K.box(root, f + Vector3(4, 8.0, 16.5), Vector3(5, 16, 5), M["brick"], true)              # hose tower
	K.box(root, f + Vector3(4, 16.3, 16.5), Vector3(5.6, 0.6, 5.6), M["white"])
	K.sphere(root, f + Vector3(4, 17.2, 16.5), 0.4, K.neon(Color(1, 0.15, 0.1), 3.0), 8)
	K.box(root, f + Vector3(-13.0, 0.02, 0), Vector3(10, 0.03, 30), M["concrete"])           # apron
	for i in 3:
		K.box(root, f + Vector3(-13.0, 0.04, -9.0 + i * 9.0), Vector3(10, 0.01, 0.2), M["yellow"])
	# parked engines in the open bays + the one that answers calls
	for i in 2:
		var e := fire_engine(root)
		e.position = Vector3(f.x - 4.0, GROUND_Y, f.z - 9.0 + i * 18.0)
		e.rotation.y = -PI * 0.5
	var callout := fire_engine(root)
	callout.name = "FireEngineOnCall"
	movers.append({"node": callout, "fn": "fire_call", "phase": 0.0})
	stander(root, f + Vector3(-9.0, 0, -12.5), "talk", "citizen_06", s, f + Vector3(-9.0, 0, -11.0)); s += 1
	stander(root, f + Vector3(-9.0, 0, -11.0), "radio", "paramedic_01", s, f + Vector3(-9.0, 0, -12.5)); s += 1
	walker(root, [f + Vector3(-11.0, 0, -14.0), f + Vector3(-11.0, 0, 14.0)], s); s += 1
	parked(root, "ambulance", f + Vector3(-13.0, 0, 18.0), 0.0)
	_mark("city_hall")
	_mark("fire_station")

## On call: wait in the middle bay, pull out, drive north up East Parkway with lights, come back.
static func fire_call_state(t: float) -> Array:
	var cyc := 150.0
	var c := fmod(t, cyc)
	var bay := Vector3(FIRE_C.x - 4.0, GROUND_Y, FIRE_C.z)
	var apron := Vector3(FIRE_C.x - 16.0, GROUND_Y, FIRE_C.z)
	var lane_out := 287.6
	var lane_in := 292.4
	if c < 60.0:
		return [bay, -PI * 0.5, false]
	if c < 66.0:
		var k := (c - 60.0) / 6.0
		return [bay.lerp(apron, k), -PI * 0.5, true]
	if c < 72.0:
		var k := (c - 66.0) / 6.0
		return [apron.lerp(Vector3(lane_in, GROUND_Y - 0.06, FIRE_C.z + 6.0), k), lerpf(-PI * 0.5, 0.0, k), true]
	if c < 100.0:
		var k := (c - 72.0) / 28.0
		return [Vector3(lane_in, GROUND_Y - 0.06, lerpf(FIRE_C.z + 6.0, 255.0, k)), 0.0, true]
	if c < 104.0:
		return [Vector3(lane_out, GROUND_Y - 0.06, 255.0), PI, true]
	if c < 132.0:
		var k := (c - 104.0) / 28.0
		return [Vector3(lane_out, GROUND_Y - 0.06, lerpf(255.0, FIRE_C.z - 6.0, k)), PI, false]
	if c < 140.0:
		var k := (c - 132.0) / 8.0
		return [Vector3(lane_out, GROUND_Y - 0.06, FIRE_C.z - 6.0).lerp(apron, k), lerpf(PI, PI * 0.5, k), false]
	var k2 := (c - 140.0) / 10.0
	return [apron.lerp(bay, k2), -PI * 0.5 if k2 > 0.5 else PI * 0.5, false]

# =====================================================================================
# PHOTO IMG-20261212-WA0050.jpg — LANDLY CITY NIGHTLIFE: Neon Strip (z = -100) lined with a
# casino, hotel tower, clubs, lounges and restaurants. Neon outlines, glowing signs, wet shiny
# road, supercars cruising, queues at club doors with bouncers, people with drinks.
# =====================================================================================
const STRIP_Z := -100.0

func neon_frame(parent: Node3D, center: Vector3, w: float, h: float, face_z: float, color: Color) -> void:
	var n := K.neon(color, 1.6)
	K.box(parent, Vector3(center.x, center.y + h * 0.5, face_z), Vector3(w, 0.18, 0.12), n)
	K.box(parent, Vector3(center.x, center.y - h * 0.5, face_z), Vector3(w, 0.18, 0.12), n)
	K.box(parent, Vector3(center.x - w * 0.5, center.y, face_z), Vector3(0.18, h, 0.12), n)
	K.box(parent, Vector3(center.x + w * 0.5, center.y, face_z), Vector3(0.18, h, 0.12), n)

func strip_venue(parent: Node3D, x: float, side: float, w: float, h: float, title: String, color: Color, facade: Color) -> void:
	## side = +1 north of the strip (faces south), -1 south (faces north)
	var d := 22.0
	var cz := STRIP_Z + side * (5.0 + 3.5 + d * 0.5)
	var front_z := STRIP_Z + side * (5.0 + 3.5)
	K.box(parent, Vector3(x, GROUND_Y + h * 0.5, cz), Vector3(w, h, d), K.mat(facade, 0.35, 0.3), true)
	windows(parent, Vector3(x, GROUND_Y + h * 0.5, cz), w, h, d, maxi(2, int(h / 3.6)), side > 0)
	neon_frame(parent, Vector3(x, GROUND_Y + h * 0.5, 0), w - 0.4, h - 0.4, front_z - side * 0.08, color)
	K.box(parent, Vector3(x, GROUND_Y + 2.0, front_z - side * 0.06), Vector3(w * 0.7, 4.0, 0.1), K.mat(color.darkened(0.6), 0.2, 0.2, color, 0.6, true))
	K.box(parent, Vector3(x, GROUND_Y + 4.6, front_z - side * 1.6), Vector3(w * 0.8, 0.25, 3.2), K.mat(Color(0.1, 0.1, 0.12), 0.4, 0.4))   # canopy
	K.box(parent, Vector3(x, GROUND_Y + 4.45, front_z - side * 3.1), Vector3(w * 0.8, 0.12, 0.12), K.neon(Color(1.0, 0.85, 0.5), 1.2))
	K.text_sign(parent, Vector3(x, GROUND_Y + minf(h - 2.0, 9.0), front_z - side * 0.25), title, color, 2.6 if title.length() < 12 else 2.0, 0.0 if side < 0 else 180.0, 3.0, false)
	# red carpet + rope line
	K.box(parent, Vector3(x, GROUND_Y + 0.01, front_z - side * 1.7), Vector3(2.0, 0.02, 3.4), K.mat(Color(0.65, 0.05, 0.08), 0.9))
	for k in 3:
		K.cyl(parent, Vector3(x + 1.6, GROUND_Y, front_z - side * (0.6 + k * 1.2)), 0.05, 0.9, K.mat(Color(0.95, 0.78, 0.3), 0.3, 0.8), false, -1.0, 6)

func build_nightlife() -> void:
	var root := _root("NeonStrip")
	# wet, reflective road over the strip
	K.box(root, Vector3(362.5, ROAD_TOP + 0.005, STRIP_Z), Vector3(135, 0.01, 10), M["asphalt_wet"])
	var venues := [
		[312.0, 1.0, 22.0, 26.0, "STARLIGHT CASINO", Color(1.0, 0.25, 0.75), Color(0.12, 0.08, 0.16)],
		[338.0, 1.0, 20.0, 14.0, "CLUB AURA", Color(0.2, 0.85, 1.0), Color(0.08, 0.08, 0.12)],
		[364.0, 1.0, 24.0, 58.0, "LANDLY GRAND HOTEL", Color(1.0, 0.8, 0.35), Color(0.16, 0.18, 0.24)],
		[392.0, 1.0, 22.0, 12.0, "THE VELVET", Color(0.75, 0.3, 1.0), Color(0.1, 0.06, 0.1)],
		[417.0, 1.0, 20.0, 18.0, "SKY BAR", Color(0.3, 1.0, 0.6), Color(0.08, 0.1, 0.1)],
		[312.0, -1.0, 22.0, 16.0, "NEON LOUNGE", Color(1.0, 0.35, 0.2), Color(0.1, 0.07, 0.07)],
		[338.0, -1.0, 20.0, 34.0, "PULSE NIGHTCLUB", Color(0.2, 0.5, 1.0), Color(0.06, 0.07, 0.14)],
		[364.0, -1.0, 24.0, 12.0, "BELLA NOTTE", Color(1.0, 0.65, 0.25), Color(0.18, 0.1, 0.07)],
		[392.0, -1.0, 22.0, 42.0, "ROYALE TOWER", Color(1.0, 0.85, 0.4), Color(0.1, 0.1, 0.14)],
		[417.0, -1.0, 20.0, 15.0, "SUSHI 88", Color(1.0, 0.25, 0.3), Color(0.1, 0.06, 0.06)],
	]
	for v in venues:
		strip_venue(root, v[0], v[1], v[2], v[3], v[4], v[5], v[6])
	# hotel crown + casino dome lights
	K.box(root, Vector3(364, GROUND_Y + 60.0, STRIP_Z + 19.5), Vector3(24.4, 2.4, 22.4), K.neon(Color(1.0, 0.8, 0.35), 2.5))
	K.sphere(root, Vector3(312, GROUND_Y + 27.0, STRIP_Z + 19.5), 7.0, K.mat(Color(0.95, 0.4, 0.8, 0.85), 0.2, 0.3, Color(1.0, 0.3, 0.8), 1.5, true), 16)
	K.text_sign(root, Vector3(362, GROUND_Y + 11.0, STRIP_Z - 0.0), "LANDLY NIGHTS", Color(1.0, 0.35, 0.8), 5.0, 0.0, 3.0)
	K.box(root, Vector3(362, GROUND_Y + 10.0, STRIP_Z), Vector3(0.3, 0.3, 10.0), M["dark"])
	for gx in [355.0, 369.0]:
		K.cyl(root, Vector3(gx, GROUND_Y, STRIP_Z - 4.6), 0.15, 10.2, M["dark"], false, -1.0, 6)
		K.cyl(root, Vector3(gx, GROUND_Y, STRIP_Z + 4.6), 0.15, 10.2, M["dark"], false, -1.0, 6)
	# string lights across the street
	for x in range(302, 425, 12):
		for k in 8:
			var bz := STRIP_Z - 4.5 + k * 1.3
			K.sphere(root, Vector3(x, GROUND_Y + 6.2 - sin(PI * k / 7.0) * 0.8, bz), 0.12, K.neon([Color(1, 0.8, 0.4), Color(1, 0.3, 0.7), Color(0.3, 0.8, 1)][k % 3], 1.5), 5)
	# palms + lamps on both pavements
	for x in range(300, 428, 14):
		K.palm(root, Vector3(x, GROUND_Y, STRIP_Z + 6.8), 8.0)
		K.palm(root, Vector3(x + 7, GROUND_Y, STRIP_Z - 6.8), 8.0)
	# luxury cars parked at the kerb + cruising the strip
	var lux := ["supercar", "grand_coupe", "luxury_suv", "ev_sedan"]
	for i in 8:
		parked(root, lux[i % lux.size()], Vector3(304.0 + i * 15.0, ROAD_TOP, STRIP_Z + (3.6 if i % 2 == 0 else -3.6)), 90.0 if i % 2 == 0 else -90.0)
	for i in 4:
		var packed := K.vehicle_scene(lux[i % lux.size()])
		if packed != null:
			var car := packed.instantiate() as Node3D
			car.name = "StripCruiser_%d" % i
			root.add_child(car)
			movers.append({"node": car, "fn": "strip_car", "phase": float(i) * 23.0, "lane": 1.5 if i % 2 == 0 else -1.5})
	# people: queues, bouncers, walkers with drinks and bags
	var s := 3400
	for v in venues:
		var front_z: float = STRIP_Z + float(v[1]) * 8.5
		var fx: float = v[0]
		stander(root, Vector3(fx - 1.4, GROUND_Y, front_z - float(v[1]) * 1.0), "guard", "bodyguard_0%d" % ((s % 4) + 1), s, Vector3(fx - 1.4, GROUND_Y, STRIP_Z)); s += 1
		for q in 3:
			var qp := Vector3(fx + 2.6 + q * 0.9, GROUND_Y, front_z - float(v[1]) * 1.4)
			stander(root, qp, ["talk", "idle", "look_around"][q], "citizen_%02d" % (((s + q) % 8) + 1), s, qp + Vector3(1, 0, 0)); s += 1
	for i in 10:
		var side := 1.0 if i % 2 == 0 else -1.0
		var x0 := 300.0 + (i % 5) * 4.0
		walker(root, [Vector3(x0, GROUND_Y, STRIP_Z + side * 6.0), Vector3(x0 + 110.0, GROUND_Y, STRIP_Z + side * 6.0)], s, ["drink", "bags", "", "drink", ""][i % 5]); s += 1
	_mark("nightlife")

## Supercar loop along the Neon Strip: east on the north lane, U-turn, west on the south lane.
static func strip_car_state(t: float, lane: float) -> Array:
	var span := 124.0
	var spd := 9.0
	var d := fmod(t * spd, span * 2.0 + 16.0)
	if d < span:
		return [Vector3(300.0 + d, ROAD_TOP, STRIP_Z - absf(lane)), PI * 0.5]
	if d < span + 8.0:
		var a := (d - span) / 8.0 * PI
		return [Vector3(424.0 + sin(a) * 1.5, ROAD_TOP, STRIP_Z - absf(lane) * cos(a)), PI * 0.5 - a]
	if d < span * 2.0 + 8.0:
		return [Vector3(424.0 - (d - span - 8.0), ROAD_TOP, STRIP_Z + absf(lane)), -PI * 0.5]
	var a2 := (d - span * 2.0 - 8.0) / 8.0 * PI
	return [Vector3(300.0 - sin(a2) * 1.5, ROAD_TOP, STRIP_Z + absf(lane) * cos(a2)), -PI * 0.5 - a2]

# =====================================================================================
# PHOTO IMG-20261212-WA0046.jpg — LANDLY HARBOUR at sunset: cargo ships at the quay, gantry cranes
# that work, container yard, marina pontoons with bobbing boats, waterfront restaurants with diners
# and string lights, boats sailing in the bay, hillside homes on terraces above the water.
# =====================================================================================
const QUAY_X := HARB              # water is west of this line

func cargo_ship(parent: Node3D, p: Vector3, length: float, hull: Color) -> Node3D:
	var ship := Node3D.new()
	ship.position = p
	parent.add_child(ship)
	K.box(ship, Vector3(0, 1.2, 0), Vector3(14.0, 5.0, length), K.mat(hull, 0.6, 0.2))
	K.box(ship, Vector3(0, -0.6, 0), Vector3(13.6, 1.6, length - 2.0), K.mat(Color(0.55, 0.12, 0.1), 0.7))
	var bow := K.box(ship, Vector3(0, 1.2, length * 0.5 + 2.5), Vector3(9.0, 5.0, 6.0), K.mat(hull, 0.6, 0.2))
	bow.rotation.y = PI * 0.25
	K.box(ship, Vector3(0, 6.5, -length * 0.5 + 6.0), Vector3(12.0, 8.0, 8.0), M["white"])     # bridge
	windows(ship, Vector3(0, 7.5, -length * 0.5 + 6.0), 12.0, 4.0, 8.0, 2, true)
	K.cyl(ship, Vector3(0, 10.5, -length * 0.5 + 3.5), 1.2, 4.0, K.mat(Color(0.85, 0.2, 0.15), 0.6), false, -1.0, 10)
	var cols := [Color(0.75, 0.15, 0.12), Color(0.15, 0.35, 0.7), Color(0.9, 0.6, 0.15), Color(0.2, 0.55, 0.3), Color(0.85, 0.85, 0.85), Color(0.45, 0.2, 0.55)]
	var rows := int((length - 18.0) / 6.4)
	for r in rows:
		for c in 4:
			var hgt := 1 + ((r * 7 + c * 3) % 3)
			for lvl in hgt:
				K.box(ship, Vector3(-4.8 + c * 3.2, 4.9 + lvl * 2.6, -length * 0.5 + 13.0 + r * 6.4), Vector3(3.0, 2.5, 6.0), K.mat(cols[(r + c + lvl) % cols.size()], 0.8))
	var mast := K.sphere(ship, Vector3(0, 13.0, -length * 0.5 + 6.0), 0.3, K.neon(Color(1, 1, 0.9), 2.0), 6)
	mast.name = "MastLight"
	return ship

func gantry(parent: Node3D, p: Vector3) -> Node3D:
	var g := Node3D.new()
	g.position = p
	parent.add_child(g)
	var col := K.mat(Color(0.95, 0.55, 0.12), 0.6, 0.3)
	for dz in [-6.0, 6.0]:
		for dx in [0.0, 16.0]:
			K.box(g, Vector3(dx, 14.0, dz), Vector3(1.2, 28.0, 1.2), col, dx == 16.0)
	K.box(g, Vector3(-6.0, 29.0, 0), Vector3(48.0, 2.2, 13.0), col)
	K.box(g, Vector3(26.0, 33.0, 0), Vector3(6.0, 6.0, 8.0), col)
	var trolley := Node3D.new()
	trolley.position = Vector3(0, 27.4, 0)
	g.add_child(trolley)
	K.box(trolley, Vector3(0, 0, 0), Vector3(3.0, 1.4, 4.0), K.mat(Color(0.2, 0.2, 0.22), 0.5, 0.5))
	K.box(trolley, Vector3(0, -6.0, 0), Vector3(0.1, 12.0, 0.1), M["steel"])
	K.box(trolley, Vector3(0, -12.4, 0), Vector3(2.6, 2.4, 6.0), K.mat(Color(0.15, 0.35, 0.7), 0.8))
	K.sphere(g, Vector3(26.0, 36.5, 0), 0.4, K.neon(Color(1, 0.15, 0.1), 3.0), 6)
	crane_trolleys.append({"node": trolley, "phase": p.z * 0.37})
	return g

func build_harbour() -> void:
	var root := _root("LandlyHarbour")
	var ship_cols := [Color(0.1, 0.2, 0.4), Color(0.2, 0.22, 0.25)]
	# quay edge + bollards
	K.box(root, Vector3(QUAY_X + 0.6, GROUND_Y + 0.15, -350.0), Vector3(1.2, 0.3, 160.0), M["concrete"])
	for z in range(-425, -275, 10):
		K.cyl(root, Vector3(QUAY_X + 1.4, GROUND_Y, z), 0.3, 0.7, M["dark"], false, -1.0, 8)
	# two ships moored + two cranes over them
	cargo_ship(root, Vector3(QUAY_X - 9.0, -0.2, -318.0), 72.0, ship_cols[0])
	cargo_ship(root, Vector3(QUAY_X - 9.0, -0.2, -372.0), 52.0, ship_cols[1])
	for z in [-300.0, -330.0, -365.0]:
		gantry(root, Vector3(QUAY_X + 4.0, GROUND_Y, z))
	# container yard
	var cols := [Color(0.75, 0.15, 0.12), Color(0.15, 0.35, 0.7), Color(0.9, 0.6, 0.15), Color(0.2, 0.55, 0.3), Color(0.85, 0.85, 0.85), Color(0.45, 0.2, 0.55)]
	for gx in 6:
		for gz in 8:
			var hgt := 1 + ((gx * 5 + gz * 3) % 4)
			for lvl in hgt:
				K.box(root, Vector3(-138.0 + gx * 3.4, GROUND_Y + 1.3 + lvl * 2.6, -305.0 - gz * 6.8), Vector3(3.0, 2.5, 6.0), K.mat(cols[(gx + gz + lvl) % cols.size()], 0.8), lvl == 0)
	# port trucks shuttling containers
	for i in 3:
		var tr := Node3D.new()
		tr.name = "PortTruck_%d" % i
		root.add_child(tr)
		K.box(tr, Vector3(0, 1.4, 4.2), Vector3(2.4, 2.4, 2.2), K.mat([Color(0.9, 0.9, 0.9), Color(0.2, 0.3, 0.6), Color(0.85, 0.2, 0.15)][i], 0.5))
		K.box(tr, Vector3(0, 0.8, -1.0), Vector3(2.4, 0.4, 8.0), M["dark"])
		K.box(tr, Vector3(0, 2.3, -1.0), Vector3(2.5, 2.5, 7.0), K.mat(cols[i + 1], 0.8))
		movers.append({"node": tr, "fn": "port_truck", "phase": float(i) * 20.0})
	# marina pontoons + bobbing boats (south part of the quay)
	for k in 3:
		var pz := -395.0 - k * 11.0
		K.box(root, Vector3(QUAY_X - 13.0, 0.05, pz), Vector3(26.0, 0.25, 2.0), M["wood"], true)
		for b in 4:
			var boat := _small_boat(root, Vector3(QUAY_X - 5.0 - b * 6.0, 0.0, pz + (3.0 if b % 2 == 0 else -3.0)), b + k)
			movers.append({"node": boat, "fn": "bob", "phase": float(b * 3 + k), "base": boat.position})
	# boats sailing out in the bay
	for i in 3:
		var sb := _small_boat(root, Vector3.ZERO, i + 5)
		movers.append({"node": sb, "fn": "bay_boat", "phase": float(i) * 40.0, "x": QUAY_X - 30.0 - i * 14.0})
	# waterfront restaurants with terraces, umbrellas, string lights (east of the marina)
	var rest := [["MARINA GRILL", Color(1.0, 0.75, 0.3)], ["OCEAN BLUE", Color(0.3, 0.75, 1.0)], ["THE ANCHOR", Color(1.0, 0.4, 0.3)], ["SUNSET CAFE", Color(1.0, 0.6, 0.2)]]
	var s := 3600
	for i in rest.size():
		var rz := -384.0 - i * 8.5
		var rx2 := -122.0
		K.box(root, Vector3(rx2, GROUND_Y + 3.0, rz), Vector3(14.0, 6.0, 8.0), K.mat([Color(0.95, 0.9, 0.8), Color(0.9, 0.85, 0.75)][i % 2], 0.8), true)
		windows(root, Vector3(rx2, GROUND_Y + 3.0, rz), 14.0, 6.0, 8.0, 1, true)
		K.text_sign(root, Vector3(rx2 - 7.1, GROUND_Y + 4.6, rz), rest[i][0], rest[i][1], 1.4, -90.0, 2.5, false)
		for t in 3:
			var tp := Vector3(rx2 - 11.0, GROUND_Y, rz - 2.6 + t * 2.6)
			K.cyl(root, tp, 0.5, 0.75, M["white"], false, -1.0, 10)
			K.cyl(root, tp, 0.04, 2.4, M["steel"], false, -1.0, 4)
			K.cyl(root, tp + Vector3(0, 2.2, 0), 0.0, 0.5, K.mat([Color(0.95, 0.95, 0.9), Color(0.2, 0.45, 0.8), Color(0.9, 0.3, 0.25)][(i + t) % 3], 0.9), false, 1.3, 10)
			stander(root, tp + Vector3(0.75, 0.0, 0), "sit", "citizen_%02d" % (((s) % 8) + 1), s, tp); s += 1
		for k in 10:
			K.sphere(root, Vector3(rx2 - 7.2 - k * 0.5, GROUND_Y + 3.2 - sin(PI * k / 9.0) * 0.4, rz + 3.5), 0.08, K.neon(Color(1, 0.85, 0.5), 2.5), 5)
		stander(root, Vector3(rx2 - 8.0, GROUND_Y, rz - 3.0), "talk", "citizen_0%d" % ((i % 8) + 1), s, Vector3(rx2 - 11.0, GROUND_Y, rz)); s += 1
	# promenade walkers
	for i in 8:
		walker(root, [Vector3(QUAY_X + 2.2 + (i % 2) * 0.8, GROUND_Y, -280.0), Vector3(QUAY_X + 2.2 + (i % 2) * 0.8, GROUND_Y, -410.0)], s, "bags" if i == 2 else ""); s += 1
	stander(root, Vector3(QUAY_X + 6.0, GROUND_Y, -318.0), "radio", "soldier_02", s, Vector3(QUAY_X - 9, 0, -318)); s += 1
	stander(root, Vector3(QUAY_X + 6.0, GROUND_Y, -340.0), "point", "citizen_06", s, Vector3(QUAY_X - 9, 0, -340)); s += 1
	# hillside homes on stepped terraces (south edge, rising behind the restaurants)
	var pastel := [Color(0.98, 0.9, 0.75), Color(0.95, 0.78, 0.7), Color(0.85, 0.9, 0.95), Color(0.98, 0.96, 0.92), Color(0.9, 0.82, 0.62)]
	for tier in 3:
		var tz := -414.0 - tier * 5.0
		var ty := GROUND_Y + tier * 3.0
		K.box(root, Vector3(-80.0, ty + 1.5 - 0.0, tz), Vector3(150.0, 3.0, 5.0), K.mat(Color(0.6, 0.55, 0.45), 0.95), true)
		for hx in range(-150, -12, 9):
			if (hx + tier * 4) % 3 == 0:
				continue
			var hp := Vector3(hx + tier * 3.0, ty + 3.0, tz)
			K.box(root, hp + Vector3(0, 2.6, 0), Vector3(7.0, 5.2, 4.4), K.mat(pastel[(hx / 9 + tier) % pastel.size()], 0.85))
			K.box(root, hp + Vector3(0, 5.5, 0), Vector3(7.6, 0.6, 5.0), K.mat(Color(0.7, 0.32, 0.2), 0.9))
			K.box(root, hp + Vector3(0, 2.8, 2.25), Vector3(5.0, 1.4, 0.05), M["win_warm"])
	_mark("harbour")

func _small_boat(parent: Node3D, p: Vector3, i: int) -> Node3D:
	var b := Node3D.new()
	b.position = p
	parent.add_child(b)
	var hull := K.mat([Color(0.97, 0.97, 0.97), Color(0.15, 0.25, 0.5), Color(0.85, 0.2, 0.2)][i % 3], 0.4)
	K.box(b, Vector3(0, 0.4, 0), Vector3(2.4, 1.0, 7.0), hull)
	var bow := K.box(b, Vector3(0, 0.4, 3.6), Vector3(1.7, 1.0, 1.7), hull)
	bow.rotation.y = PI * 0.25
	K.box(b, Vector3(0, 1.3, -0.6), Vector3(1.9, 0.9, 2.6), M["white"])
	K.box(b, Vector3(0, 1.4, 0.75), Vector3(1.8, 0.6, 0.05), M["glass_dark"])
	if i % 2 == 1:
		K.cyl(b, Vector3(0, 1.0, 0.8), 0.06, 8.0, M["white"], false, -1.0, 4)
		var sail := K.box(b, Vector3(0, 5.0, -0.6), Vector3(0.04, 6.5, 2.6), K.mat(Color(0.98, 0.98, 0.95), 0.9))
		sail.rotation.x = 0.05
	return b

static func port_truck_state(t: float, phase: float) -> Array:
	var cyc := 60.0
	var c := fmod(t + phase, cyc)
	var x := QUAY_X + 8.5
	if c < 25.0:
		return [Vector3(x, GROUND_Y, lerpf(-290.0, -390.0, c / 25.0)), PI]
	if c < 30.0:
		return [Vector3(x, GROUND_Y, -390.0), PI]
	if c < 55.0:
		return [Vector3(x + 4.0, GROUND_Y, lerpf(-390.0, -290.0, (c - 30.0) / 25.0)), 0.0]
	return [Vector3(x + 4.0, GROUND_Y, -290.0), 0.0]

# =====================================================================================
# PHOTO IMG-20261212-WA0049.jpg — LANDLY FREIGHT RAIL YARD: many parallel tracks, freight trains
# that move (container wagons, tankers), rows of wagons, warehouses with loading docks, a rail
# gantry crane over the tracks, trucks and yard workers.
# =====================================================================================
const YARD_X0 := 14.0
const YARD_X1 := 150.0
const TRACK_Z := [-305.0, -311.0, -317.0, -323.0, -329.0, -335.0, -341.0]

func wagon(parent: Node3D, p: Vector3, kind: int, seed_i: int) -> Node3D:
	var w := Node3D.new()
	w.position = p
	parent.add_child(w)
	K.box(w, Vector3(0, 1.1, 0), Vector3(13.0, 0.4, 2.6), M["dark"])
	for bx in [-4.8, 4.8]:
		K.box(w, Vector3(bx, 0.55, 0), Vector3(2.2, 0.7, 2.4), M["dark"])
	var cols := [Color(0.75, 0.15, 0.12), Color(0.15, 0.35, 0.7), Color(0.9, 0.6, 0.15), Color(0.2, 0.55, 0.3), Color(0.85, 0.85, 0.85), Color(0.45, 0.2, 0.55)]
	match kind:
		0:
			K.box(w, Vector3(-3.2, 2.6, 0), Vector3(6.0, 2.6, 2.5), K.mat(cols[seed_i % 6], 0.8))
			K.box(w, Vector3(3.2, 2.6, 0), Vector3(6.0, 2.6, 2.5), K.mat(cols[(seed_i + 2) % 6], 0.8))
		1:
			var tank := K.cyl(w, Vector3(0, 2.6, 0), 1.35, 12.0, K.mat([Color(0.85, 0.85, 0.85), Color(0.15, 0.15, 0.17)][seed_i % 2], 0.4, 0.5), false, -1.0, 14)
			tank.rotation.z = PI * 0.5
			tank.position = Vector3(0, 2.6, 0)
		_:
			K.box(w, Vector3(0, 2.6, 0), Vector3(12.6, 2.8, 2.7), K.mat([Color(0.45, 0.25, 0.18), Color(0.3, 0.38, 0.45)][seed_i % 2], 0.85))
	return w

func locomotive(parent: Node3D, livery: Color) -> Node3D:
	var l := Node3D.new()
	parent.add_child(l)
	K.box(l, Vector3(0, 1.1, 0), Vector3(18.0, 0.5, 2.8), M["dark"])
	K.box(l, Vector3(0, 2.7, 0), Vector3(17.0, 2.8, 2.7), K.mat(livery, 0.5, 0.3))
	K.box(l, Vector3(7.0, 3.4, 0), Vector3(3.0, 1.2, 2.75), M["glass_dark"])
	K.box(l, Vector3(0, 2.2, 1.37), Vector3(17.0, 0.35, 0.02), K.mat(Color(0.98, 0.85, 0.15), 0.5))
	K.box(l, Vector3(0, 2.2, -1.37), Vector3(17.0, 0.35, 0.02), K.mat(Color(0.98, 0.85, 0.15), 0.5))
	K.box(l, Vector3(9.02, 2.0, 0), Vector3(0.05, 0.4, 1.6), K.mat(Color(1, 1, 0.9), 0.3, 0.0, Color(1, 1, 0.85), 2.5, true))
	K.text_sign(l, Vector3(0, 3.0, 1.38), "LANDLY FREIGHT", Color(1, 1, 1), 0.9, 0.0, 0.3, false)
	for bx in [-6.0, 6.0]:
		K.box(l, Vector3(bx, 0.55, 0), Vector3(3.0, 0.7, 2.5), M["dark"])
	return l

func build_rail_yard() -> void:
	var root := _root("FreightRailYard")
	K.box(root, Vector3((YARD_X0 + YARD_X1) * 0.5, GROUND_Y + 0.02, -323.0), Vector3(YARD_X1 - YARD_X0, 0.06, 46.0), M["ballast"])
	for tz in TRACK_Z:
		for dz in [-0.72, 0.72]:
			K.box(root, Vector3((YARD_X0 + YARD_X1) * 0.5, GROUND_Y + 0.14, tz + dz), Vector3(YARD_X1 - YARD_X0, 0.14, 0.12), M["rail"])
		var x := YARD_X0 + 0.5
		while x < YARD_X1:
			K.box(root, Vector3(x, GROUND_Y + 0.07, tz), Vector3(0.25, 0.08, 2.4), M["sleeper"])
			x += 2.2
	# moving trains on tracks 1, 4, 6 (shared clock, back and forth through the yard)
	var liveries := [Color(0.9, 0.25, 0.12), Color(0.15, 0.35, 0.75), Color(0.2, 0.5, 0.3)]
	for k in 3:
		var train := Node3D.new()
		train.name = "FreightTrain_%d" % k
		root.add_child(train)
		var loco := locomotive(train, liveries[k])
		loco.position = Vector3(0, GROUND_Y + 0.1, 0)
		for i in 5:
			wagon(train, Vector3(-16.0 - i * 13.6, GROUND_Y + 0.1, 0), (i + k) % 3, i + k * 5)
		movers.append({"node": train, "fn": "train", "phase": float(k) * 37.0, "z": TRACK_Z[[0, 3, 5][k]], "speed": 5.0 + k})
	# standing wagon rows
	for row in [1, 2, 4, 6]:
		var n := 6 if row != 6 else 4
		for i in n:
			wagon(root, Vector3(YARD_X0 + 10.0 + i * 13.8 + (row % 2) * 5.0, GROUND_Y + 0.1, TRACK_Z[row]), (i + row) % 3, i * 3 + row)
	# warehouses with loading docks (south of the tracks)
	for i in 3:
		var wx := 34.0 + i * 42.0
		K.box(root, Vector3(wx, GROUND_Y + 6.0, -372.0), Vector3(36.0, 12.0, 26.0), K.mat([Color(0.72, 0.74, 0.76), Color(0.82, 0.78, 0.7), Color(0.65, 0.7, 0.75)][i], 0.7, 0.2), true)
		K.box(root, Vector3(wx, GROUND_Y + 12.4, -372.0), Vector3(36.6, 0.8, 26.6), M["steel"])
		for d in 5:
			K.box(root, Vector3(wx - 14.0 + d * 7.0, GROUND_Y + 2.4, -358.95), Vector3(4.0, 4.4, 0.1), K.mat(Color(0.35, 0.38, 0.42), 0.6, 0.4))
			K.box(root, Vector3(wx - 14.0 + d * 7.0, GROUND_Y + 4.9, -358.8), Vector3(0.8, 0.25, 0.3), K.neon(Color(1, 0.9, 0.7), 1.5))
		K.text_sign(root, Vector3(wx, GROUND_Y + 10.0, -358.85), ["LANDLY LOGISTICS", "BQ CARGO", "PORT RAIL DEPOT"][i], Color(0.15, 0.3, 0.6), 2.0, 0.0, 0.5, false)
		parked(root, "van", Vector3(wx - 10.5, GROUND_Y, -353.0), 180.0)
		parked(root, "pickup", Vector3(wx + 3.5, GROUND_Y, -353.0), 180.0)
	# rail gantry crane spanning tracks
	var g := gantry(root, Vector3(96.0, GROUND_Y, -323.0))
	g.rotation.y = PI * 0.5
	# yard workers
	var s := 3800
	var vest := K.mat(Color(1.0, 0.55, 0.05), 0.8, 0.0, Color(1.0, 0.55, 0.05), 0.4, false)
	for i in 6:
		var wp := Vector3(YARD_X0 + 8.0 + i * 22.0, GROUND_Y, -347.5)
		var n := walker(root, [wp, wp + Vector3(16.0, 0, 0)], s)
		if n != null:
			K.box(n, Vector3(0, 1.25, 0), Vector3(0.48, 0.5, 0.3), vest)
		s += 1
	var boss := stander(root, Vector3(70, GROUND_Y, -350.0), "radio", "citizen_06", s, Vector3(70, 0, -323)); s += 1
	if boss != null:
		K.box(boss, Vector3(0, 1.25, 0), Vector3(0.48, 0.5, 0.3), vest)
	stander(root, Vector3(92, GROUND_Y, -350.0), "point", "citizen_03", s, Vector3(96, 0, -323)); s += 1
	_mark("rail_yard")

static func train_state(t: float, phase: float, speed: float) -> float:
	var span := (YARD_X1 - YARD_X0) + 70.0
	var d := fmod(t * speed + phase * 10.0, span * 2.0)
	var x := d if d < span else span * 2.0 - d
	return YARD_X0 - 70.0 + 16.0 + x + 2.0

# =====================================================================================
# PHOTO IMG-20261212-WA0047.jpg — LANDLY CENTRAL PARK: lake with a footbridge, paddle boats,
# winding paths, lawns, lots of trees, playground (swings move, slide, roundabout), benches with
# people, joggers and families, apartment blocks around the park, towers on the skyline.
# =====================================================================================
const PARK_C := Vector3(218.0, GROUND_Y, -362.0)

func build_central_park() -> void:
	var root := _root("CentralPark")
	var c := PARK_C
	K.box(root, c + Vector3(0, 0.01, 0), Vector3(124, 0.03, 120), M["grass"])
	# lake (three overlapping ovals) + rim + footbridge
	var lake_parts := [[Vector3(-14, 0, 6), 20.0, 1.4], [Vector3(10, 0, -4), 17.0, 1.2], [Vector3(-2, 0, 18), 12.0, 1.6]]
	for lp in lake_parts:
		var rim := K.cyl(root, c + lp[0] + Vector3(0, 0.02, 0), float(lp[1]) + 0.6, 0.06, M["stone"], false, -1.0, 28)
		rim.scale = Vector3(float(lp[2]), 1, 1)
		var w := K.cyl(root, c + lp[0] + Vector3(0, 0.06, 0), lp[1], 0.03, M["lake"], false, -1.0, 28)
		w.scale = Vector3(float(lp[2]), 1, 1)
	var bridge_mat := K.mat(Color(0.92, 0.9, 0.86), 0.6)
	var bridge := K.box(root, c + Vector3(-2, 0.9, 2), Vector3(3.0, 0.3, 36.0), bridge_mat, true)
	bridge.rotation.y = 0.35
	for side in [-1.0, 1.0]:
		var rail := K.box(root, c + Vector3(-2, 1.6, 2) + Basis(Vector3.UP, 0.35) * Vector3(side * 1.45, 0, 0), Vector3(0.08, 1.0, 36.0), M["white"])
		rail.rotation.y = 0.35
	for k in 6:   # lamp posts on the bridge
		K.lamp(root, c + Vector3(-2, 1.05, 2) + Basis(Vector3.UP, 0.35) * Vector3(1.4, 0, -15.0 + k * 6.0), 3.0, Color(1.0, 0.88, 0.65))
	# paddle boats on the lake
	for i in 4:
		var pb := Node3D.new()
		pb.name = "PaddleBoat_%d" % i
		root.add_child(pb)
		K.box(pb, Vector3(0, 0.3, 0), Vector3(1.6, 0.5, 2.6), K.mat([Color(1, 1, 1), Color(0.2, 0.6, 0.95), Color(1.0, 0.8, 0.2), Color(0.95, 0.35, 0.3)][i], 0.5))
		K.box(pb, Vector3(0, 1.2, -0.3), Vector3(1.5, 0.08, 1.4), K.mat(Color(0.95, 0.95, 0.9), 0.6))
		K.box(pb, Vector3(-0.35, 0.85, 0.1), Vector3(0.4, 0.6, 0.3), K.mat([Color(0.9, 0.3, 0.3), Color(0.3, 0.4, 0.8)][i % 2], 0.8))
		K.sphere(pb, Vector3(-0.35, 1.3, 0.1), 0.16, K.mat(Color(0.75, 0.55, 0.4), 0.8), 8)
		K.box(pb, Vector3(0.35, 0.85, 0.1), Vector3(0.4, 0.6, 0.3), K.mat([Color(0.95, 0.85, 0.3), Color(0.2, 0.6, 0.4)][i % 2], 0.8))
		K.sphere(pb, Vector3(0.35, 1.3, 0.1), 0.16, K.mat(Color(0.45, 0.3, 0.2), 0.8), 8)
		movers.append({"node": pb, "fn": "paddle", "phase": float(i) * 1.6, "center": c + lake_parts[i % 2][0], "r": float(lake_parts[i % 2][1]) * 0.55})
	# winding path ring + cross paths
	var path_mat := K.mat(Color(0.82, 0.78, 0.7), 0.9)
	for i in 40:
		var a := TAU * i / 40.0
		var p := c + Vector3(cos(a) * 48.0, 0.04, sin(a) * 46.0)
		var seg := K.box(root, p, Vector3(3.0, 0.03, 8.2), path_mat)
		seg.rotation.y = -a
	K.box(root, c + Vector3(0, 0.035, -40.0), Vector3(124.0, 0.03, 3.0), path_mat)
	K.box(root, c + Vector3(44.0, 0.035, 0), Vector3(3.0, 0.03, 120.0), path_mat)
	# trees everywhere except the lake and the playground
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var placed := 0
	var tries := 0
	while placed < 70 and tries < 600:
		tries += 1
		var tp := Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-58, 58))
		var in_lake := false
		for lp in lake_parts:
			var d: Vector3 = tp - lp[0]
			if Vector2(d.x / float(lp[2]), d.z).length() < float(lp[1]) + 4.0:
				in_lake = true
		var on_path := absf(Vector2(tp.x / 48.0, tp.z / 46.0).length() - 1.0) < 0.08 or absf(tp.z + 40.0) < 3.0 or absf(tp.x - 44.0) < 3.0
		var in_play := tp.x > 18 and tp.x < 42 and tp.z > -36 and tp.z < -16
		if in_lake or on_path or in_play:
			continue
		tree(root, c + tp, rng.randf_range(6.0, 10.0), placed % 3 == 0)
		placed += 1
	# playground: swings (moving), slide, roundabout
	var pg := c + Vector3(30, 0, -26)
	K.box(root, pg + Vector3(0, 0.03, 0), Vector3(24, 0.04, 20), K.mat(Color(0.85, 0.45, 0.25), 0.95))
	K.box(root, pg + Vector3(-6, 2.6, 0), Vector3(0.2, 0.2, 7.0), M["steel"])
	for z in [-3.4, 3.4]:
		var leg := K.box(root, pg + Vector3(-6, 1.3, z), Vector3(0.15, 2.7, 0.15), M["steel"])
		leg.rotation.x = 0.0
	for k in 3:
		var pivot := Node3D.new()
		pivot.position = pg + Vector3(-6, 2.55, -2.2 + k * 2.2)
		root.add_child(pivot)
		K.box(pivot, Vector3(0, -1.0, 0), Vector3(0.03, 2.0, 0.03), M["steel"])
		K.box(pivot, Vector3(0, -2.0, 0), Vector3(0.5, 0.06, 0.4), K.mat(Color(0.95, 0.75, 0.15), 0.6))
		K.box(pivot, Vector3(0, -1.55, 0), Vector3(0.28, 0.7, 0.24), K.mat([Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.9), Color(0.2, 0.7, 0.3)][k], 0.8))   # child
		swings.append(pivot)
	K.box(root, pg + Vector3(4, 1.5, 2), Vector3(2.0, 3.0, 2.0), K.mat(Color(0.2, 0.55, 0.9), 0.6), true)
	var slide := K.box(root, pg + Vector3(4, 1.2, 5.6), Vector3(1.2, 0.12, 5.0), K.mat(Color(0.95, 0.75, 0.15), 0.4))
	slide.rotation.x = -0.55
	var rnd := K.cyl(root, pg + Vector3(5, 0.1, -5), 2.0, 0.3, K.mat(Color(0.9, 0.25, 0.25), 0.6), false, -1.0, 16)
	movers.append({"node": rnd, "fn": "spin", "phase": 0.0})
	# benches + people
	var s := 3900
	for i in 10:
		var a := TAU * i / 10.0 + 0.2
		var bp := c + Vector3(cos(a) * 44.5, 0, sin(a) * 42.5)
		bench(root, bp, rad_to_deg(-a) + 90.0)
		if i % 2 == 0:
			stander(root, bp + Vector3(0, 0.45, 0), "sit", "citizen_%02d" % ((i % 8) + 1), s, c); s += 1
	for i in 12:
		var a0 := TAU * i / 12.0
		var p0 := c + Vector3(cos(a0) * 48.0, 0.06, sin(a0) * 46.0)
		var p1 := c + Vector3(cos(a0 + 0.9) * 48.0, 0.06, sin(a0 + 0.9) * 46.0)
		walker(root, [p0, p1], s, "bags" if i % 5 == 0 else ""); s += 1
	for i in 4:
		stander(root, pg + Vector3(-9.0 + i * 1.2, 0, 7.5), ["talk", "wave", "clap", "idle"][i], "citizen_%02d" % (((i + 4) % 8) + 1), s, pg); s += 1
	for i in 3:
		stander(root, c + Vector3(-14 + i * 3, 0.06, -30), "talk" if i < 2 else "look_around", "citizen_0%d" % (i + 2), s, c + Vector3(-11, 0, -30)); s += 1
	# apartment blocks framing the park + skyline towers
	var facades := [Color(0.92, 0.88, 0.8), Color(0.85, 0.8, 0.72), Color(0.95, 0.93, 0.9), Color(0.8, 0.84, 0.88)]
	for i in 5:
		building(root, Vector3(162.0 + i * 25.0, GROUND_Y, -425.0 + 0.0), 20.0, 18.0 + (i % 3) * 6.0, 8.0, K.mat(facades[i % 4], 0.8), 0, true)
	for i in 3:
		building(root, Vector3(279.0, GROUND_Y, -320.0 - i * 34.0), 8.0, 24.0 + i * 8.0, 26.0, K.mat(facades[(i + 1) % 4], 0.8), 0, true)
	_mark("central_park")

# =====================================================================================
# PHOTO IMG-20261212-WA0043.jpg — LANDLY CITY INTERNATIONAL AIRPORT: long glass terminal with a
# curved roof, control tower, jet bridges with airliners at the gates, apron, taxiway and runway.
# An airliner taxis out, takes off, circles and lands again (shared clock). Kerb road with taxis,
# buses and travellers pulling suitcases.
# =====================================================================================
const AP_RUNWAY_X := 414.0
const AP_TAXI_X := 396.0
const AP_TERM := Vector3(334.0, GROUND_Y, -330.0)

func airliner_model(parent: Node3D, livery: Color) -> Node3D:
	var a := Node3D.new()
	parent.add_child(a)
	var white: Material = M["white"]
	var body := K.cyl(a, Vector3.ZERO, 2.0, 36.0, white, false, -1.0, 16)
	body.rotation.x = PI * 0.5
	body.position = Vector3(0, 3.6, 0)
	var nose := K.sphere(a, Vector3(0, 3.6, 18.0), 2.0, white, 12)
	nose.scale = Vector3(1, 1, 1.6)
	K.box(a, Vector3(0, 3.0, 0), Vector3(1.0, 0.6, 34.0), K.mat(livery, 0.5))         # belly stripe
	K.box(a, Vector3(0, 4.2, 16.2), Vector3(2.2, 0.6, 1.2), M["glass_dark"])        # cockpit windows
	for side in [-1.0, 1.0]:
		var wing := K.box(a, Vector3(side * 9.5, 2.6, 0.5), Vector3(17.0, 0.4, 6.0), white)
		wing.rotation.y = side * -0.35
		var eng := K.cyl(a, Vector3(side * 6.5, 1.5, 2.5), 1.0, 4.0, K.mat(Color(0.75, 0.77, 0.8), 0.4, 0.5), false, -1.0, 12)
		eng.rotation.x = PI * 0.5
		eng.position = Vector3(side * 6.5, 1.5, 2.5)
		var tail_w := K.box(a, Vector3(side * 4.0, 4.4, -16.5), Vector3(7.0, 0.3, 3.0), white)
		tail_w.rotation.y = side * -0.3
		K.sphere(a, Vector3(side * 17.5, 2.7, -2.3), 0.25, K.neon(Color(1, 0.1, 0.1) if side < 0 else Color(0.1, 1, 0.3), 3.0), 6)
	var fin := K.box(a, Vector3(0, 8.0, -16.0), Vector3(0.4, 7.5, 5.0), K.mat(livery, 0.5))
	fin.rotation.x = -0.35
	var beacon := K.sphere(a, Vector3(0, 5.7, 0), 0.25, K.neon(Color(1, 0.15, 0.1), 3.0), 6)
	blinkers.append({"node": beacon, "period": 1.2, "phase": 0.0})
	for gz in [14.0, -1.0]:
		K.cyl(a, Vector3(0 if gz > 0 else 2.5, 0.0, gz), 0.45, 1.6, M["dark"], false, -1.0, 8)
		if gz < 0:
			K.cyl(a, Vector3(-2.5, 0.0, gz), 0.45, 1.6, M["dark"], false, -1.0, 8)
	return a

func build_international_airport() -> void:
	var root := _root("LandlyInternationalAirport")
	var apron_mat := K.mat(Color(0.36, 0.37, 0.38), 0.9)
	# apron, taxiway, runway (north-south along the east edge)
	K.box(root, Vector3(372.0, GROUND_Y + 0.01, -330.0), Vector3(48.0, 0.03, 190.0), apron_mat)
	K.box(root, Vector3(AP_TAXI_X, GROUND_Y + 0.015, -322.0), Vector3(10.0, 0.03, 200.0), M["asphalt"])
	K.box(root, Vector3(AP_RUNWAY_X, GROUND_Y + 0.02, -322.0), Vector3(22.0, 0.03, 206.0), K.mat(Color(0.2, 0.21, 0.23), 0.85))
	var z := -420.0
	while z < -225.0:
		K.box(root, Vector3(AP_RUNWAY_X, GROUND_Y + 0.04, z), Vector3(0.5, 0.01, 6.0), M["line"])
		K.box(root, Vector3(AP_TAXI_X, GROUND_Y + 0.035, z), Vector3(0.25, 0.01, 4.0), M["yellow"])
		for side in [-1.0, 1.0]:
			K.box(root, Vector3(AP_RUNWAY_X + side * 11.6, GROUND_Y + 0.1, z), Vector3(0.3, 0.15, 0.3), K.neon(Color(1.0, 0.95, 0.7), 2.5))
		z += 12.0
	for k in 8:
		K.box(root, Vector3(AP_RUNWAY_X - 7.0 + k * 2.0, GROUND_Y + 0.04, -415.0), Vector3(1.0, 0.01, 8.0), M["line"])
		K.box(root, Vector3(AP_RUNWAY_X - 7.0 + k * 2.0, GROUND_Y + 0.04, -229.0), Vector3(1.0, 0.01, 8.0), M["line"])
	# terminal: long glass hall with curved (stepped) roof + concourse
	var t := AP_TERM
	K.box(root, t + Vector3(0, 6.0, 0), Vector3(30.0, 12.0, 120.0), M["glass"], true)
	K.box(root, t + Vector3(-14.9, 3.0, 0), Vector3(0.2, 6.0, 118.0), K.mat(Color(0.9, 0.95, 1.0, 0.4), 0.1, 0.3, Color(0.9, 0.95, 1.0), 0.6, true))
	for k in 7:
		var off := -15.0 + k * 5.0
		K.box(root, t + Vector3(off, 12.4 + sin(PI * (k + 0.5) / 7.0) * 3.0, 0), Vector3(5.2, 0.6, 124.0), K.mat(Color(0.9, 0.92, 0.95), 0.4, 0.5))
	for k in 12:
		K.box(root, t + Vector3(-15.1, 6.0, -55.0 + k * 10.0), Vector3(0.3, 12.0, 0.3), M["steel"])
	K.text_sign(root, t + Vector3(-15.4, 10.0, 0), "LANDLY INTERNATIONAL AIRPORT", Color(0.2, 0.55, 1.0), 3.0, -90.0, 2.5, false)
	# control tower
	var tw := t + Vector3(-6.0, 0, -78.0)
	K.cyl(root, tw, 2.6, 38.0, M["white"], true, 2.0, 14)
	K.cyl(root, tw + Vector3(0, 38.0, 0), 5.0, 5.0, K.glass(Color(0.25, 0.55, 0.75, 0.7)), false, 6.0, 14)
	K.cyl(root, tw + Vector3(0, 43.0, 0), 6.4, 0.8, M["white"], false, -1.0, 14)
	K.cyl(root, tw + Vector3(0, 43.8, 0), 0.15, 5.0, M["steel"], false, -1.0, 6)
	var tb := K.sphere(root, tw + Vector3(0, 49.0, 0), 0.4, K.neon(Color(1, 0.15, 0.1), 3.0), 8)
	blinkers.append({"node": tb, "period": 1.5, "phase": 0.3})
	K.box(root, tw + Vector3(0, 40.0, 0), Vector3(12.0, 0.25, 12.0), K.mat(Color(0.3, 0.6, 0.8), 0.3, 0.0, Color(0.4, 0.75, 1.0), 0.8, true))
	# jet bridges + parked airliners at gates
	var liveries := [Color(0.12, 0.35, 0.8), Color(0.85, 0.12, 0.12), Color(0.1, 0.55, 0.45), Color(0.95, 0.6, 0.1)]
	for g in 4:
		var gz := t.z - 45.0 + g * 30.0
		var jb := K.box(root, Vector3(t.x + 21.0, GROUND_Y + 4.0, gz), Vector3(12.0, 2.6, 3.0), K.mat(Color(0.85, 0.86, 0.88), 0.5, 0.3))
		jb.rotation.y = 0.0
		K.cyl(root, Vector3(t.x + 26.0, GROUND_Y, gz), 0.3, 2.8, M["steel"], false, -1.0, 6)
		K.text_sign(root, Vector3(t.x + 15.2, GROUND_Y + 9.0, gz), "GATE %d" % (g + 1), Color(1, 0.85, 0.2), 1.4, 90.0, 2.0, false)
		var plane := airliner_model(root, liveries[g])
		plane.position = Vector3(t.x + 30.0, GROUND_Y, gz + 2.0)
		plane.rotation.y = -PI * 0.5
		parked(root, "van", Vector3(t.x + 23.0, GROUND_Y, gz - 8.0), 90.0)
	# the flying airliner
	airliner = airliner_model(root, Color(0.15, 0.45, 0.9))
	airliner.name = "LandlyAirliner"
	movers.append({"node": airliner, "fn": "airliner", "phase": 0.0})
	# landside: kerb road west of the terminal (on East Parkway side) with taxis, bus, travellers
	for i in 6:
		parked(root, ["taxi", "taxi", "bus", "sedan", "taxi", "ev_sedan"][i], Vector3(t.x - 19.0, GROUND_Y, t.z - 40.0 + i * 15.0), 0.0 if i != 2 else 180.0)
	K.box(root, Vector3(t.x - 16.5, GROUND_Y + 4.5, t.z), Vector3(4.0, 0.3, 110.0), K.mat(Color(0.9, 0.92, 0.95), 0.4, 0.4))
	for k in 10:
		K.box(root, Vector3(t.x - 16.5, GROUND_Y + 4.3, t.z - 50.0 + k * 11.0), Vector3(3.0, 0.1, 0.3), K.neon(Color(1, 0.95, 0.85), 1.5))
	var s := 4100
	for i in 12:
		var x := t.x - 16.0 - (i % 3) * 0.9
		walker(root, [Vector3(x, GROUND_Y, t.z - 55.0 + i * 2.0), Vector3(x, GROUND_Y, t.z + 50.0 - i * 2.0)], s, "suitcase" if i % 3 != 2 else "bags"); s += 1
	stander(root, Vector3(t.x - 17.0, GROUND_Y, t.z - 30.0), "wave", "citizen_04", s, Vector3(t.x - 19.0, 0, t.z - 30.0)); s += 1
	stander(root, Vector3(t.x - 17.0, GROUND_Y, t.z + 5.0), "guard", "police_01", s, Vector3(t.x - 25.0, 0, t.z + 5.0)); s += 1
	stander(root, Vector3(t.x + 24.0, GROUND_Y, t.z - 40.0), "point", "pilot_01", s, Vector3(t.x + 30.0, 0, t.z - 43.0)); s += 1
	stander(root, Vector3(t.x + 36.0, GROUND_Y, t.z - 10.0), "radio", "citizen_06", s, Vector3(AP_RUNWAY_X, 0, t.z)); s += 1
	_mark("intl_airport")

## Airliner cycle (200 s, same for every player): hold at the north end, roll south and lift off,
## climb out over the sea, turn back west of the city, come round from the north and land
## southbound, slow down, then taxi back north up the taxiway to the holding point.
static func airliner_state(t: float) -> Array:
	var c := fmod(t, 200.0)
	var top := -235.0
	var bottom := -420.0
	var rx := AP_RUNWAY_X
	var R := 250.0
	var alt := 150.0
	if c < 18.0:     # holding point
		return [Vector3(rx, GROUND_Y, top), PI, 0.0]
	if c < 32.0:     # take-off roll and rotate
		var k := (c - 18.0) / 14.0
		var lift := maxf(0.0, (k - 0.65) / 0.35)
		return [Vector3(rx, GROUND_Y + lift * 12.0, lerpf(top, bottom + 30.0, k * k)), PI, -lift * 0.14]
	if c < 52.0:     # climb out south
		var k := (c - 32.0) / 20.0
		return [Vector3(rx, lerpf(GROUND_Y + 12.0, alt, k), lerpf(bottom + 30.0, -900.0, k)), PI, -0.14 * (1.0 - k)]
	if c < 82.0:     # turn west then north (centre rx - R, -900)
		var a := (c - 52.0) / 30.0 * PI
		var p := Vector3(rx - R + R * cos(a), alt, -900.0 - R * sin(a))
		return [p, PI + a, 0.0]
	if c < 122.0:    # fly north west of the city
		var k := (c - 82.0) / 40.0
		return [Vector3(rx - 2.0 * R, alt, lerpf(-900.0, 120.0, k)), 0.0, 0.0]
	if c < 150.0:    # turn east then south (centre rx - R, 120)
		var a := (c - 122.0) / 28.0 * PI
		var p := Vector3(rx - R - R * cos(a), alt, 120.0 + R * sin(a))
		return [p, a, 0.0]
	if c < 168.0:    # final approach southbound, touch down at the north end
		var k := (c - 150.0) / 18.0
		return [Vector3(rx, lerpf(alt, GROUND_Y, k), lerpf(120.0, top, k)), PI, 0.05 * (1.0 - k)]
	if c < 176.0:    # landing roll
		var k := (c - 168.0) / 8.0
		return [Vector3(rx, GROUND_Y, lerpf(top, bottom + 20.0, 1.0 - (1.0 - k) * (1.0 - k))), PI, 0.0]
	if c < 180.0:    # turn off onto the taxiway
		var k := (c - 176.0) / 4.0
		return [Vector3(lerpf(rx, AP_TAXI_X, k), GROUND_Y, bottom + 20.0), PI - k * PI, 0.0]
	if c < 196.0:    # taxi north
		var k := (c - 180.0) / 16.0
		return [Vector3(AP_TAXI_X, GROUND_Y, lerpf(bottom + 20.0, top, k)), 0.0, 0.0]
	var k2 := (c - 196.0) / 4.0     # line up again
	return [Vector3(lerpf(AP_TAXI_X, rx, k2), GROUND_Y, top), k2 * PI, 0.0]

# ------------------------------------------------------------------ animation (shared clock)
func _process(delta: float) -> void:
	_t += delta
	_update_movers(delta)

func _update_movers(_delta: float) -> void:
	var t := shared_time()
	for m in movers:
		var n: Node3D = m["node"]
		if not is_instance_valid(n):
			continue
		match String(m["fn"]):
			"airliner":
				var st := airliner_state(t)
				n.position = st[0]
				n.rotation = Vector3(st[2], st[1], 0.0)
			"fire_call":
				var fs := fire_call_state(t + float(m["phase"]))
				n.position = fs[0]
				n.rotation.y = fs[1]
				var on: bool = fs[2]
				for b in blinkers:
					var bn: Node3D = b["node"]
					if is_instance_valid(bn) and bn.get_parent() == n:
						bn.set_meta("active", on)
			"strip_car":
				var sc := strip_car_state(t + float(m["phase"]), float(m["lane"]))
				n.position = sc[0]
				n.rotation.y = sc[1]
			"port_truck":
				var pt := port_truck_state(t, float(m["phase"]))
				n.position = pt[0]
				n.rotation.y = pt[1]
			"train":
				var x := train_state(t, float(m["phase"]), float(m["speed"]))
				n.position = Vector3(x, 0.0, float(m["z"]))
			"bob":
				var base: Vector3 = m["base"]
				n.position = base + Vector3(0, sin(t * 1.3 + float(m["phase"])) * 0.12, 0)
				n.rotation.z = sin(t * 0.9 + float(m["phase"])) * 0.04
			"bay_boat":
				var span := 150.0
				var d := fmod(t * 4.0 + float(m["phase"]) * 4.0, span * 2.0)
				var north := d < span
				var z := -280.0 - (d if north else span * 2.0 - d)
				n.position = Vector3(float(m["x"]), sin(t * 1.1 + float(m["phase"])) * 0.15, z)
				n.rotation.y = PI if north else 0.0
			"paddle":
				var a := t * 0.08 + float(m["phase"])
				var cc: Vector3 = m["center"]
				var r: float = m["r"]
				n.position = cc + Vector3(cos(a) * r * 1.3, 0.05 + sin(t * 1.4 + a) * 0.04, sin(a) * r)
				n.rotation.y = -a
			"spin":
				n.rotation.y = t * 0.8
			"fountain":
				var base2: Vector3 = m["base"]
				n.scale = Vector3(1, 0.85 + sin(t * 3.0) * 0.15, 1)
				n.position = base2
	for sw in swings:
		if is_instance_valid(sw):
			sw.rotation.x = sin(t * 2.1 + sw.position.z) * 0.6
	for f in flags:
		if is_instance_valid(f):
			f.rotation.y = sin(t * 1.7 + f.position.x) * 0.25
			f.rotation.x = sin(t * 3.1 + f.position.z) * 0.05
	for b in blinkers:
		var bn: Node3D = b["node"]
		if not is_instance_valid(bn):
			continue
		var active: bool = bn.get_meta("active", true)
		bn.visible = active and fmod(t + float(b["phase"]), float(b["period"])) < float(b["period"]) * 0.5
	for ct in crane_trolleys:
		var tr: Node3D = ct["node"]
		if is_instance_valid(tr):
			var k := fmod(t * 0.05 + float(ct["phase"]), 1.0)
			var tri := 1.0 - absf(k * 2.0 - 1.0)
			tr.position.x = lerpf(-26.0, 10.0, smoothstep(0.0, 1.0, tri))
