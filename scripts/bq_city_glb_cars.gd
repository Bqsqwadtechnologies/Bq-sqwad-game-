extends RefCounted
class_name BQCityGlbCars
## EVERY CAR DRIVABLE (owner, 24 Dec): the 18 cars baked into landly_city.glb's "ParkedCars" mesh were dead
## scenery. At load we cut their triangles out of that mesh (index rewrite, no Blender) and out of the city
## collision, and park a real vehicle model in each spot in group "bq_parked_props" — so ENTER CAR / the
## tap-to-board button swap it for a driveable BQCityCar like every other parked car (city_interact.gd).
## Car list: data/city_glb_parked_cars.json (made by tools/city_cars/dump_glb_cars.gd).

const DATA := "res://data/city_glb_parked_cars.json"
## The ParkedCars mesh with the cars already cut out (made once by tools/city_cars/bake_trimmed.gd) - loading
## it is ~0 ms instead of cutting 117k triangles on the phone. Missing file -> cut at load (slow path).
const TRIMMED := "res://assets/world/landly_city/models/parked_cars_kept.res"
const K := preload("res://scripts/landly_build_kit.gd")

## The two 6-wheel army trucks on display at the military base (City_0_-1 "military" / "tire" / "car_glass"
## meshes, cabs facing -X). Their triangles are cut at load (256 tris, ~0 ms) and an army pickup you can drive
## parks in each spot. Same keys as the JSON cars: footprint x0..z1, spawn p, yaw, kind.
const MILITARY := [
	{"p": [53.0, 0.08, -44.5], "yaw": -1.5708, "x0": 49.3, "x1": 56.4, "z0": -46.6, "z1": -42.6, "kind": "pickup", "army": true},
	{"p": [53.0, 0.08, -40.5], "yaw": -1.5708, "x0": 49.3, "x1": 56.4, "z0": -42.5, "z1": -38.6, "kind": "pickup", "army": true},
]
const MILITARY_MESHES := ["City_0_-1_military", "City_0_-1_tire", "City_0_-1_car_glass"]

## Cut the given city meshes' triangles inside the footprints (index rewrite); returns removed triangles.
static func _cut_meshes(model: Node, names: Array, boxes: Array) -> int:
	var removed := 0
	for nm in names:
		var mi := model.find_child(String(nm), true, false) as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var xf := mi.transform
		var nd := mi.get_parent()
		while nd != null and nd is Node3D:
			xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		var out := ArrayMesh.new()
		for si in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(verts.size()))
			var keep := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				if _inside(boxes, xf * ((verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0)):
					removed += 1
				else:
					keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
			if keep.is_empty():
				continue
			arr[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(si))
		if out.get_surface_count() == 0:
			mi.visible = false
		else:
			mi.mesh = out
	return removed

static func load_cars() -> Array:
	var f := FileAccess.open(DATA, FileAccess.READ)
	if f == null:
		return []
	var d = JSON.parse_string(f.get_as_text())
	return d.get("cars", []) if d is Dictionary else []

static func _inside(cars: Array, p: Vector3) -> bool:
	if p.y < 0.2:
		return false
	for c in cars:
		if p.x > c["x0"] and p.x < c["x1"] and p.z > c["z0"] and p.z < c["z1"]:
			return true
	return false

## Returns {"tris", "faces", "spawned"}.
static func apply(model: Node, parent: Node3D) -> Dictionary:
	var cars := load_cars()
	var res := {"tris": 0, "faces": 0, "spawned": 0, "army": 0}
	if cars.is_empty() or model == null:
		return res
	var pc := model.find_child("ParkedCars", true, false) as MeshInstance3D
	if pc != null and pc.mesh != null and ResourceLoader.exists(TRIMMED):
		pc.mesh = load(TRIMMED) as Mesh
		res["tris"] = -1   # pre-cut
	elif pc != null and pc.mesh != null:
		var xf := pc.transform
		var nd := pc.get_parent()
		while nd != null and nd is Node3D:
			xf = (nd as Node3D).transform * xf
			nd = nd.get_parent()
		var out := ArrayMesh.new()
		for s in pc.mesh.get_surface_count():
			var arr: Array = pc.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(verts.size()))
			var keep := PackedInt32Array()
			for t in range(0, idx.size(), 3):
				var cen: Vector3 = xf * ((verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0)
				if _inside(cars, cen):
					res["tris"] += 1
				else:
					keep.append(idx[t]); keep.append(idx[t + 1]); keep.append(idx[t + 2])
			if keep.is_empty():
				continue
			arr[Mesh.ARRAY_INDEX] = keep
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			out.surface_set_material(out.get_surface_count() - 1, pc.mesh.surface_get_material(s))
		if out.get_surface_count() == 0:
			pc.visible = false
		else:
			pc.mesh = out
	res["army"] = _cut_meshes(model, MILITARY_MESHES, MILITARY)
	cars = cars + MILITARY
	# collision faces of those cars (the city collision is one concave shape per chunk)
	for n in model.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if not (cs.shape is ConcavePolygonShape3D):
			continue
		var cxf := cs.transform
		var nd2 := cs.get_parent()
		while nd2 != null and nd2 is Node3D:
			cxf = (nd2 as Node3D).transform * cxf
			nd2 = nd2.get_parent()
		var f: PackedVector3Array = (cs.shape as ConcavePolygonShape3D).get_faces()
		var kept := PackedVector3Array()
		var cut := 0
		for t in range(0, f.size(), 3):
			if _inside(cars, cxf * ((f[t] + f[t + 1] + f[t + 2]) / 3.0)):
				cut += 1
			else:
				kept.append(f[t]); kept.append(f[t + 1]); kept.append(f[t + 2])
		if cut > 0:
			var ns := ConcavePolygonShape3D.new()
			ns.set_faces(kept)
			cs.shape = ns
			res["faces"] += cut
	var root := Node3D.new()
	root.name = "CityGlbParkedCars"
	parent.add_child(root)
	for c in cars:
		var packed := K.vehicle_scene(String(c["kind"]))
		if packed == null:
			packed = K.vehicle_scene("sedan")
		if packed == null:
			continue
		var car := packed.instantiate() as Node3D
		var p: Array = c["p"]
		car.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		car.rotation.y = float(c["yaw"])
		root.add_child(car)
		car.add_to_group("bq_parked_props")
		car.set_meta("car_kind", String(c["kind"]))
		if bool(c.get("army", false)):
			car.name = "ArmyPickup"
			car.set_meta("army", true)
			_paint_army(car)
		res["spawned"] += 1
	return res

## Olive-drab paint for the army pickups (overlay keeps the model's own glass/lights readable).
static func _paint_army(car: Node) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.29, 0.33, 0.2, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.85
	for n in car.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_overlay = m
