extends Node3D
class_name BQCity
## LANDLY CITY v2 (26 Dec 2026, owner: "rebuild the city with lightweight downloaded 3D, no Blender").
## Built ONLY from free CC0 Kenney kits (assets/city/kenney/**, see LICENSE files there): City Kit
## Commercial / Suburban / Roads / Industrial. No Blender, no custom modelling - the kits are arranged here.
##
## PHONE SAFETY (why this does not hang like the old city):
##  * every model is drawn with MultiMeshInstance3D batches, one batch per (chunk, model) - a whole city
##    block of 9 buildings costs a handful of draw calls, not 9 x nodes;
##  * the city is split into CHUNK x CHUNK m chunks so the camera culls whole chunks, and each batch has a
##    visibility range (props vanish first, buildings last);
##  * collision is plain boxes (one StaticBody3D per chunk), no trimesh collision;
##  * no lights, no particles, no scripts ticking per building; built once at load (~0.3 s headless).
##
## LAYOUT (metres, y up, -Z north): a square grid of 8 m roads at x/z = ±72, ±120, ±168, ±216, ±264.
##  * CENTRAL PARK (|x|,|z| < 68): open lawns, paved cross paths, fountain plaza, pond, trees. The hero
##    spawn, mission points, helicopter pad and taxi / convoy destinations are all here and kept clear.
##  * BOULEVARD (the long blocks that run out from the park): shop fronts + café terraces.
##  * DOWNTOWN (ring around the park): skyscrapers and tall offices.
##  * MIDTOWN (north + south middle): mid-rise commercial blocks with small plazas.
##  * SUBURBS (west): houses with yards, fences and trees.
##  * INDUSTRIAL (east): warehouses, factories, container yards, tanks and a water tower.

const KIT := "res://assets/city/kenney/"
const S := 8.0                     # 1 kit unit = 8 m (a road tile is 8 x 8 m)
const ROADS: Array[float] = [-264.0, -216.0, -168.0, -120.0, -72.0, 72.0, 120.0, 168.0, 216.0, 264.0]
const HALF_ROAD := 4.0
const EDGE := 264.0
const PARK := 68.0
const SIDEWALK := 3.0
const CHUNK := 120.0
## spots that must stay open (spawn, enemies of the main scene, helicopter, taxi / convoy destinations, cars)
const KEEP_CLEAR: Array[Vector3] = [
	Vector3(0, 0, -34), Vector3(30, 0, 32), Vector3(-30, 0, -28), Vector3(34, 0, -26), Vector3(-44, 0, -44),
	Vector3(-36, 0, -36), Vector3(26, 0, -26), Vector3(30, 0, -20), Vector3(0, 0, 42), Vector3(38, 0, 38),
	Vector3(-38, 0, 38), Vector3(-55, 0, 45), Vector3(-58, 0, -42), Vector3(55, 0, -48), Vector3(3.6, 0, -47),
	Vector3(7.6, 0, -27), Vector3(-7.6, 0, -44), Vector3(7.6, 0, -62), Vector3(26, 0, 7.6), Vector3(-7.6, 0, -18),
	Vector3(-26, 0, -7.6), Vector3(-20, 0, -60), Vector3(60, 0, 20), Vector3(20, 0, 60), Vector3(-60, 0, 20),
	Vector3(60, 0, -10)]
const POND := Vector3(46, 0, 4)
const POND_R := Vector2(11.0, 7.0)

const TOWERS := ["commercial/building-skyscraper-a", "commercial/building-skyscraper-b", "commercial/building-skyscraper-c",
	"commercial/building-skyscraper-d", "commercial/building-skyscraper-e"]
const OFFICES := ["commercial/building-l", "commercial/building-m", "commercial/building-n", "commercial/building-i",
	"commercial/building-j", "commercial/building-g", "commercial/building-f"]
const SHOPS := ["commercial/building-a", "commercial/building-b", "commercial/building-c", "commercial/building-d",
	"commercial/building-e", "commercial/building-h", "commercial/building-k", "commercial/building-f", "commercial/building-g"]
const HOUSES := ["suburban/building-type-a", "suburban/building-type-b", "suburban/building-type-c", "suburban/building-type-d",
	"suburban/building-type-e", "suburban/building-type-f", "suburban/building-type-g", "suburban/building-type-h",
	"suburban/building-type-i", "suburban/building-type-j", "suburban/building-type-k", "suburban/building-type-l",
	"suburban/building-type-m", "suburban/building-type-n", "suburban/building-type-o", "suburban/building-type-p",
	"suburban/building-type-q", "suburban/building-type-r", "suburban/building-type-s", "suburban/building-type-t",
	"suburban/building-type-u"]
const FACTORIES := ["industrial/building-a", "industrial/building-b", "industrial/building-c", "industrial/building-e",
	"industrial/building-g", "industrial/building-l", "industrial/building-m", "industrial/building-q",
	"industrial/building-r", "industrial/building-t"]
const CONTAINERS := ["industrial/shipping-container-a", "industrial/shipping-container-b", "industrial/shipping-container-c"]
const TREE := "suburban/tree-large"
const TREE_SMALL := "suburban/tree-small"

## kind of each batch -> [visibility_range_end, casts shadow]
const VIS := {"building": [320.0, true], "road": [420.0, false], "tree": [230.0, true], "prop": [150.0, false]}

var _parts := {}       # model -> Array of [Mesh, Transform3D]
var _aabbs := {}       # model -> AABB in model space (unscaled)
var _batches := {}     # Vector2i chunk -> {model: [kind, Array[Transform3D]]}
var _boxes := {}       # Vector2i chunk -> Array of [Transform3D, Vector3]
var _ground := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var stats := {"buildings": 0, "trees": 0, "props": 0, "road_tiles": 0, "batches": 0, "instances": 0, "boxes": 0, "chunks": 0}
var build_ms := 0

# ======================================================================== public helpers
static func district_at(p: Vector3) -> String:
	var ax := absf(p.x)
	var az := absf(p.z)
	if maxf(ax, az) > EDGE + HALF_ROAD:
		return "outskirts"
	if ax < 72.0 and az < 72.0:
		return "park"
	if ax < 72.0 or az < 72.0:
		return "boulevard"
	if maxf(ax, az) <= 144.0:
		return "downtown"
	if p.x < -144.0:
		return "suburb"
	if p.x > 144.0:
		return "industrial"
	return "midtown"

## true when p is on the asphalt of a road (8 m wide lines)
static func on_road(p: Vector3) -> bool:
	if absf(p.x) > EDGE + HALF_ROAD or absf(p.z) > EDGE + HALF_ROAD:
		return false
	for r in ROADS:
		if absf(p.x - r) <= HALF_ROAD and absf(p.z) <= EDGE + HALF_ROAD:
			return true
		if absf(p.z - r) <= HALF_ROAD and absf(p.x) <= EDGE + HALF_ROAD:
			return true
	return false

# ======================================================================== build
func build() -> void:
	var t0 := Time.get_ticks_msec()
	name = "LandlyCity"
	rng.seed = 26122026
	_ground.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_roads()
	for i in range(ROADS.size() - 1):
		for j in range(ROADS.size() - 1):
			var x0 := ROADS[i] + HALF_ROAD
			var x1 := ROADS[i + 1] - HALF_ROAD
			var z0 := ROADS[j] + HALF_ROAD
			var z1 := ROADS[j + 1] - HALF_ROAD
			_build_cell(x0, x1, z0, z1)
	_build_outskirts()
	_flush()
	build_ms = Time.get_ticks_msec() - t0
	print("[BQCity] built in %d ms: %s" % [build_ms, str(stats)])

# ------------------------------------------------------------------------ roads
func _build_roads() -> void:
	var n := ROADS.size()
	# intersections
	for i in n:
		for j in n:
			var arms: Array[Vector2i] = []
			if i > 0: arms.append(Vector2i(-1, 0))
			if i < n - 1: arms.append(Vector2i(1, 0))
			if j > 0: arms.append(Vector2i(0, -1))
			if j < n - 1: arms.append(Vector2i(0, 1))
			var at := Vector3(ROADS[i], 0, ROADS[j])
			if arms.size() == 4:
				_tile("roads/road-crossroad", at, 0.0)
			elif arms.size() == 3:
				_tile("roads/road-intersection", at, _fit([Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)], arms))
			else:
				_tile("roads/road-bend", at, _fit([Vector2i(-1, 0), Vector2i(0, 1)], arms))
			# traffic lights on two corners of every 4-way crossing (signals face the oncoming lanes)
			if arms.size() >= 3:
				_add("roads/traffic-light", at + Vector3(-5.2, 0, -5.2), PI * 0.25 + PI, S, "prop")
				_add("roads/traffic-light", at + Vector3(5.2, 0, 5.2), PI * 0.25, S, "prop")
	# straights + zebra crossings next to every junction
	for line in ROADS:
		for k in range(n - 1):
			var a := ROADS[k]
			var b := ROADS[k + 1]
			var steps := int(round((b - a) / S))
			for s in range(1, steps):
				var c := a + s * S
				var kind := "roads/road-crossing" if (s == 1 or s == steps - 1) else "roads/road-straight"
				_tile(kind, Vector3(c, 0, line), 0.0)            # east-west road along z = line
				_tile(kind, Vector3(line, 0, c), PI * 0.5)       # north-south road along x = line
				# street lights every 3rd tile, alternating sides, arm over the road
				if s % 3 == 1 and s != 1 and s != steps - 1:
					var side := 1.0 if (s / 3) % 2 == 0 else -1.0
					_add("roads/light-square", Vector3(c, 0, line + side * (HALF_ROAD + 0.6)), 0.0 if side > 0 else PI, S, "prop")
					_add("roads/light-square", Vector3(line + side * (HALF_ROAD + 0.6), 0, c), PI * 0.5 if side > 0 else -PI * 0.5, S, "prop")

func _tile(model: String, at: Vector3, yaw: float) -> void:
	_add_xf(model, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(S, 2.0, S)), at), "road")
	stats["road_tiles"] += 1

## yaw that turns the model's road arms `base` onto `want`
func _fit(base: Array, want: Array) -> float:
	for q in 4:
		var yaw := q * PI * 0.5
		var ok := true
		for a in base:
			var v := Basis(Vector3.UP, yaw) * Vector3(a.x, 0, a.y)
			if not want.has(Vector2i(roundi(v.x), roundi(v.z))):
				ok = false
				break
		if ok:
			return yaw
	return 0.0

# ------------------------------------------------------------------------ blocks
func _build_cell(x0: float, x1: float, z0: float, z1: float) -> void:
	var c := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	var d := district_at(c)
	if d == "park":
		_build_park(x0, x1, z0, z1)
		return
	# kerb / sidewalk slab round the block, then the lot surface
	_slab(x0, x1, z0, z1, 0.05, Color(0.66, 0.66, 0.70))
	var lx0 := x0 + SIDEWALK
	var lx1 := x1 - SIDEWALK
	var lz0 := z0 + SIDEWALK
	var lz1 := z1 - SIDEWALK
	var lot_col := {"suburb": Color(0.42, 0.62, 0.32), "industrial": Color(0.48, 0.48, 0.50),
		"downtown": Color(0.58, 0.58, 0.62), "midtown": Color(0.60, 0.59, 0.60), "boulevard": Color(0.62, 0.60, 0.58)}
	_slab(lx0, lx1, lz0, lz1, 0.06, lot_col.get(d, Color(0.6, 0.6, 0.6)))
	var slot := {"suburb": 17.0, "industrial": 17.0}.get(d, 11.3) as float
	var nx := maxi(1, int((lx1 - lx0) / slot))
	var nz := maxi(1, int((lz1 - lz0) / slot))
	var sx := (lx1 - lx0) / nx
	var sz := (lz1 - lz0) / nz
	for ix in nx:
		for iz in nz:
			var p := Vector3(lx0 + (ix + 0.5) * sx, 0, lz0 + (iz + 0.5) * sz)
			var inner := ix > 0 and ix < nx - 1 and iz > 0 and iz < nz - 1
			# face the nearest street
			var dl := p.x - lx0
			var dr := lx1 - p.x
			var dt := p.z - lz0
			var db := lz1 - p.z
			var m := minf(minf(dl, dr), minf(dt, db))
			var face := Vector3.BACK
			if m == dl: face = Vector3.LEFT
			elif m == dr: face = Vector3.RIGHT
			elif m == dt: face = Vector3.FORWARD
			var yaw := atan2(-face.x, -face.z)   # model front is -Z
			_fill_slot(d, p, Vector2(sx, sz), yaw, inner)
	# sidewalk trees along downtown / boulevard / midtown blocks
	if d in ["downtown", "boulevard", "midtown"]:
		var step := 14.0
		var t := x0 + 7.0
		while t < x1 - 4.0:
			_tree(Vector3(t, 0, z0 + 1.4), 0.8, false)
			_tree(Vector3(t, 0, z1 - 1.4), 0.8, false)
			t += step
	if d == "industrial" and rng.randf() < 0.5:
		_add("roads/dumpster", Vector3(x0 + 2.0, 0, c.z), PI * 0.5, S, "prop", true)

func _fill_slot(d: String, p: Vector3, size: Vector2, yaw: float, inner: bool) -> void:
	var fit := minf(size.x, size.y) - 1.2
	match d:
		"downtown":
			if inner and rng.randf() < 0.35:
				_plaza(p, size)
			else:
				_building(TOWERS if rng.randf() < 0.65 else OFFICES, p, yaw, fit)
		"midtown":
			if inner:
				_plaza(p, size)
			else:
				_building(OFFICES if rng.randf() < 0.35 else SHOPS, p, yaw, fit)
		"boulevard":
			if inner:
				_cafe(p, size)
			else:
				_building(SHOPS if rng.randf() < 0.8 else OFFICES, p, yaw, fit)
		"suburb":
			var h := _building(HOUSES, p + Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.5), yaw, fit - 4.0)
			if h != "":
				var back := Basis(Vector3.UP, yaw) * Vector3(0, 0, 1.0)
				var side := Basis(Vector3.UP, yaw) * Vector3(1.0, 0, 0)
				_tree(p + back * (size.y * 0.5 - 2.2) + side * (size.x * 0.3), 1.0, true)
				_tree(p - side * (size.x * 0.5 - 1.6) - back * (size.y * 0.5 - 2.4), 0.9, true)
				_add("suburban/fence-1x4", p - back * (size.y * 0.5 - 0.6) + side * (size.x * 0.25), yaw, S, "prop")
				_add("suburban/planter", p - back * (size.y * 0.5 - 1.8) - side * (size.x * 0.2), yaw, S, "prop")
		"industrial":
			var r := rng.randf()
			if r < 0.62:
				_building(FACTORIES, p, yaw, fit)
			elif r < 0.85:
				_container_yard(p, yaw)
			else:
				_add("industrial/detail-tank-large", p + Vector3(-3, 0, 0), yaw, 6.0, "building", true)
				_add("industrial/water-tower" if rng.randf() < 0.5 else "industrial/chimney-large", p + Vector3(5, 0, 2), yaw, 6.0, "building", true)

## place a random model from `pool` centred on p (its AABB centre), scaled so it fits `fit` metres
func _building(pool: Array, p: Vector3, yaw: float, fit: float) -> String:
	var model := String(pool[rng.randi() % pool.size()])
	var bb := _aabb(model)
	if bb.size == Vector3.ZERO:
		return ""
	var sc := minf(S, fit / maxf(bb.size.x, bb.size.z))
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc))
	var centre := bb.position + bb.size * 0.5
	var origin := p - basis * Vector3(centre.x, 0, centre.z)
	_add_xf(model, Transform3D(basis, origin), "building")
	_box(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, bb.size.y * sc * 0.5, 0)), Vector3(bb.size.x, bb.size.y, bb.size.z) * sc)
	stats["buildings"] += 1
	return model

func _plaza(p: Vector3, size: Vector2) -> void:
	_slab(p.x - size.x * 0.5 + 0.4, p.x + size.x * 0.5 - 0.4, p.z - size.y * 0.5 + 0.4, p.z + size.y * 0.5 - 0.4, 0.07, Color(0.72, 0.68, 0.62))
	_tree(p + Vector3(-2.5, 0, -2.5), 1.0, true)
	_tree(p + Vector3(2.5, 0, 2.5), 1.0, true)
	_add("suburban/planter", p + Vector3(2.5, 0, -2.5), 0.0, S, "prop")
	_add("suburban/planter", p + Vector3(-2.5, 0, 2.5), 0.0, S, "prop")

func _cafe(p: Vector3, size: Vector2) -> void:
	_slab(p.x - size.x * 0.5 + 0.3, p.x + size.x * 0.5 - 0.3, p.z - size.y * 0.5 + 0.3, p.z + size.y * 0.5 - 0.3, 0.07, Color(0.74, 0.62, 0.50))
	_add("commercial/detail-parasol-a", p + Vector3(-2.4, 0, 0), rng.randf() * TAU, S, "prop")
	_add("commercial/detail-parasol-b", p + Vector3(2.4, 0, 0), rng.randf() * TAU, S, "prop")
	_tree(p + Vector3(0, 0, -size.y * 0.35), 0.9, true)

func _container_yard(p: Vector3, yaw: float) -> void:
	for k in 4:
		var off := Vector3(-4.5 + k * 3.0, 0, 0)
		var layers := 1 + rng.randi() % 3
		for l in layers:
			var m := String(CONTAINERS[rng.randi() % CONTAINERS.size()])
			_add(m, p + Basis(Vector3.UP, yaw) * off + Vector3(0, l * 0.35 * 7.0, 0), yaw, 7.0, "building", l == 0, Vector3(1, layers, 1))

func _tree(p: Vector3, size_mul: float, solid: bool) -> void:
	var sc := S * size_mul * rng.randf_range(0.9, 1.35)
	_add(TREE if rng.randf() < 0.7 else TREE_SMALL, p, rng.randf() * TAU, sc, "tree")
	if solid:
		_box(Transform3D(Basis(), p + Vector3(0, 1.2, 0)), Vector3(0.5, 2.4, 0.5))
	stats["trees"] += 1

# ------------------------------------------------------------------------ central park
func _build_park(x0: float, x1: float, z0: float, z1: float) -> void:
	_slab(x0, x1, z0, z1, 0.04, Color(0.66, 0.66, 0.70))                  # sidewalk ring
	_slab(x0 + 2.5, x1 - 2.5, z0 + 2.5, z1 - 2.5, 0.05, Color(0.36, 0.58, 0.30))   # lawn
	_slab(-4.0, 4.0, z0 + 2.5, z1 - 2.5, 0.06, Color(0.78, 0.72, 0.62))   # north-south promenade
	_slab(x0 + 2.5, x1 - 2.5, -4.0, 4.0, 0.06, Color(0.78, 0.72, 0.62))   # east-west promenade
	_slab(-14.0, 14.0, -14.0, 14.0, 0.065, Color(0.80, 0.76, 0.68))       # fountain plaza
	_fountain()
	_pond()
	var placed := 0
	var tries := 0
	while placed < 150 and tries < 2000:
		tries += 1
		var p := Vector3(rng.randf_range(x0 + 4.0, x1 - 4.0), 0, rng.randf_range(z0 + 4.0, z1 - 4.0))
		if absf(p.x) < 6.0 or absf(p.z) < 6.0 or (absf(p.x) < 17.0 and absf(p.z) < 17.0):
			continue
		if _near_keep_clear(p, 8.0) or _in_pond(p, 3.0):
			continue
		_tree(p, 1.15, true)
		placed += 1
	# lamps along the promenades
	var t := -60.0
	while t <= 60.0:
		if absf(t) > 16.0:
			_add("roads/light-curved", Vector3(4.6, 0, t), PI * 0.5, S, "prop")
			_add("roads/light-curved", Vector3(t, 0, 4.6), 0.0, S, "prop")
		t += 15.0

func _near_keep_clear(p: Vector3, r: float) -> bool:
	for k in KEEP_CLEAR:
		if Vector2(p.x - k.x, p.z - k.z).length() < r:
			return true
	return false

func _in_pond(p: Vector3, margin: float) -> bool:
	var q := Vector2((p.x - POND.x) / (POND_R.x + margin), (p.z - POND.z) / (POND_R.y + margin))
	return q.length() < 1.0

func _fountain() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.82, 0.80, 0.76)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.25, 0.55, 0.78)
	water.metallic_specular = 0.9
	water.roughness = 0.08
	var basin := CylinderMesh.new()
	basin.top_radius = 6.0
	basin.bottom_radius = 6.2
	basin.height = 0.7
	basin.radial_segments = 24
	basin.material = stone
	_mesh_node("FountainBasin", basin, Vector3(0, 0.35, 0))
	var pool := CylinderMesh.new()
	pool.top_radius = 5.5
	pool.bottom_radius = 5.5
	pool.height = 0.1
	pool.radial_segments = 24
	pool.material = water
	_mesh_node("FountainWater", pool, Vector3(0, 0.66, 0))
	var col := CylinderMesh.new()
	col.top_radius = 0.5
	col.bottom_radius = 0.9
	col.height = 3.2
	col.radial_segments = 12
	col.material = stone
	_mesh_node("FountainColumn", col, Vector3(0, 1.6, 0))
	var bowl := CylinderMesh.new()
	bowl.top_radius = 1.9
	bowl.bottom_radius = 0.6
	bowl.height = 0.5
	bowl.radial_segments = 16
	bowl.material = stone
	_mesh_node("FountainBowl", bowl, Vector3(0, 3.1, 0))
	_box(Transform3D(Basis(), Vector3(0, 0.35, 0)), Vector3(10.0, 0.7, 10.0))

func _pond() -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.20, 0.46, 0.66)
	water.metallic_specular = 0.9
	water.roughness = 0.05
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.04
	disc.radial_segments = 32
	disc.material = water
	var n := _mesh_node("Pond", disc, POND + Vector3(0, 0.09, 0))
	n.scale = Vector3(POND_R.x, 1.0, POND_R.y)
	var rim := disc.duplicate() as CylinderMesh
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.55, 0.50, 0.42)
	rim.material = rim_mat
	var r := _mesh_node("PondRim", rim, POND + Vector3(0, 0.07, 0))
	r.scale = Vector3(POND_R.x + 0.8, 1.0, POND_R.y + 0.8)

func _mesh_node(n: String, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.position = at
	add_child(mi)
	return mi

# ------------------------------------------------------------------------ outskirts
func _build_outskirts() -> void:
	# a belt of trees just outside the ring road hides the edge of the world
	var placed := 0
	var tries := 0
	while placed < 110 and tries < 1500:
		tries += 1
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(276.0, 292.0)
		p.x = clampf(p.x, -292.0, 292.0)
		p.z = clampf(p.z, -292.0, 292.0)
		if absf(p.x) < EDGE + 9.0 and absf(p.z) < EDGE + 9.0:
			continue
		_tree(p, 1.4, false)
		placed += 1

# ======================================================================== batching
func _add(model: String, at: Vector3, yaw: float, sc: float, kind: String, solid := false, stretch := Vector3.ONE) -> void:
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc) * stretch)
	_add_xf(model, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), at), kind)
	if kind == "prop":
		stats["props"] += 1
	if solid:
		var bb := _aabb(model)
		var size := bb.size * sc * stretch
		_box(Transform3D(Basis(Vector3.UP, yaw), at + basis * (bb.position + bb.size * 0.5)), size)

func _add_xf(model: String, xf: Transform3D, kind: String) -> void:
	if not _load(model):
		return
	var key := _chunk(xf.origin)
	if not _batches.has(key):
		_batches[key] = {}
	var b: Dictionary = _batches[key]
	if not b.has(model):
		b[model] = [kind, []]
	(b[model][1] as Array).append(xf)

func _box(xf: Transform3D, size: Vector3) -> void:
	var key := _chunk(xf.origin)
	if not _boxes.has(key):
		_boxes[key] = []
	(_boxes[key] as Array).append([xf, size])

func _chunk(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + 300.0) / CHUNK), floori((p.z + 300.0) / CHUNK))

func _slab(x0: float, x1: float, z0: float, z1: float, y: float, col: Color) -> void:
	_ground.set_color(col)
	_ground.set_normal(Vector3.UP)
	for v in [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]:
		_ground.set_color(col)
		_ground.set_normal(Vector3.UP)
		_ground.add_vertex(v)

func _load(model: String) -> bool:
	if _parts.has(model):
		return not (_parts[model] as Array).is_empty()
	var list: Array = []
	var box := AABB()
	var packed := load(KIT + model + ".glb") as PackedScene
	if packed != null:
		var inst := packed.instantiate() as Node3D
		var first := true
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			var xf := Transform3D()
			var n: Node = m
			while n != null and n != inst:
				xf = (n as Node3D).transform * xf
				n = n.get_parent()
			list.append([_tamed(m.mesh), xf])
			var bb := xf * m.mesh.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
		inst.free()
	else:
		push_warning("BQCity: missing model " + model)
	_parts[model] = list
	_aabbs[model] = box
	return not list.is_empty()

## The kits' colour map is very pale; under the game's bright sun it washed out. One shared, slightly darker,
## matte copy of each kit material (cached) keeps the colours readable and adds no draw calls.
var _mats := {}
func _tamed(mesh: Mesh) -> Mesh:
	var out := mesh.duplicate() as Mesh
	for si in out.get_surface_count():
		var src := out.surface_get_material(si)
		if src == null:
			continue
		if not _mats.has(src):
			var m := src.duplicate() as Material
			if m is StandardMaterial3D:
				var sm := m as StandardMaterial3D
				sm.albedo_color = Color(0.80, 0.80, 0.82)
				sm.roughness = 0.9
				sm.metallic_specular = 0.3
			_mats[src] = m
		out.surface_set_material(si, _mats[src])
	return out

func _aabb(model: String) -> AABB:
	_load(model)
	return _aabbs.get(model, AABB())

func _flush() -> void:
	# ground slabs: ONE mesh, one draw call for every pavement, lawn and plaza in the city
	var gmat := StandardMaterial3D.new()
	gmat.vertex_color_use_as_albedo = true
	gmat.roughness = 0.95
	_ground.set_material(gmat)
	var gm := MeshInstance3D.new()
	gm.name = "Pavements"
	gm.mesh = _ground.commit()
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gm)
	for key in _batches:
		var chunk := Node3D.new()
		chunk.name = "Chunk_%d_%d" % [key.x, key.y]
		add_child(chunk)
		stats["chunks"] += 1
		var b: Dictionary = _batches[key]
		for model in b:
			var kind := String(b[model][0])
			var xfs: Array = b[model][1]
			for part in _parts[model]:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = part[0]
				mm.instance_count = xfs.size()
				for i in xfs.size():
					mm.set_instance_transform(i, (xfs[i] as Transform3D) * (part[1] as Transform3D))
				var mmi := MultiMeshInstance3D.new()
				mmi.name = String(model).get_file()
				mmi.multimesh = mm
				var v: Array = VIS[kind]
				mmi.visibility_range_end = float(v[0])
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(v[1]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				chunk.add_child(mmi)
				stats["batches"] += 1
				stats["instances"] += xfs.size()
		if _boxes.has(key):
			var body := StaticBody3D.new()
			body.name = "Solid"
			chunk.add_child(body)
			for bx in _boxes[key]:
				var cs := CollisionShape3D.new()
				var shape := BoxShape3D.new()
				shape.size = bx[1]
				cs.shape = shape
				cs.transform = bx[0]
				body.add_child(cs)
				stats["boxes"] += 1
	# boxes in chunks that have no models (rare)
	for key in _boxes:
		if not _batches.has(key):
			var body := StaticBody3D.new()
			body.name = "Solid_%d_%d" % [key.x, key.y]
			add_child(body)
			for bx in _boxes[key]:
				var cs := CollisionShape3D.new()
				var shape := BoxShape3D.new()
				shape.size = bx[1]
				cs.shape = shape
				cs.transform = bx[0]
				body.add_child(cs)
				stats["boxes"] += 1
