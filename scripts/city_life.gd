extends Node
class_name BQCityLife

## Lightweight ambient pedestrian and vehicle traffic layer for Landly City.
## Provides moving vehicular traffic with emissive headlights/taillights
## and pedestrian foot traffic along commercial sidewalks and HQ plaza.

const HUMAN_NPC := preload("res://scripts/landly_human_npc.gd")

const ROAD_Y := 0.28

var population_root: Node3D
var traffic_root: Node3D
var rng := RandomNumberGenerator.new()
var walkers: Array[Node3D] = []
var vehicles: Array[Dictionary] = []

func build(parent: Node3D) -> void:
	population_root = Node3D.new()
	population_root.name = "LandlyCityPopulation"
	parent.add_child(population_root)
	rng.seed = 420826

	_build_vehicles()
	_build_pedestrians()

func _build_vehicles() -> void:
	traffic_root = Node3D.new()
	traffic_root.name = "LandlyTraffic"
	population_root.add_child(traffic_root)

	# 5 Two-way traffic corridors across Landly City
	var routes := [
		# Main Boulevard Eastbound (Z = 2.4)
		[Vector3(-62.0, 0.42, 2.4), Vector3(62.0, 0.42, 2.4)],
		# Main Boulevard Westbound (Z = -2.4)
		[Vector3(62.0, 0.42, -2.4), Vector3(-62.0, 0.42, -2.4)],
		# North-South Avenue Northbound (X = 2.4)
		[Vector3(2.4, 0.42, -62.0), Vector3(2.4, 0.42, 62.0)],
		# North-South Avenue Southbound (X = -2.4)
		[Vector3(-2.4, 0.42, 62.0), Vector3(-2.4, 0.42, -62.0)],
		# Commercial Boulevard Access Lane (Z = -28.0)
		[Vector3(-55.0, 0.42, -28.0), Vector3(55.0, 0.42, -28.0)],
		# Commercial Boulevard Return Lane (Z = -33.0)
		[Vector3(55.0, 0.42, -33.0), Vector3(-55.0, 0.42, -33.0)]
	]

	var car_colors := [
		Color(0.08, 0.16, 0.25), # Navy titanium
		Color(0.24, 0.24, 0.26), # Gunmetal
		Color(0.12, 0.28, 0.22), # Cyber teal
		Color(0.38, 0.15, 0.12), # Dark crimson
		Color(0.20, 0.20, 0.24), # Matte slate
		Color(0.85, 0.70, 0.15)  # Gold accent transport
	]

	# 12 lightweight vehicles cruising the lanes
	for i in range(12):
		var route_idx := i % routes.size()
		var route: Array = routes[route_idx]
		var start_a: Vector3 = route[0]
		var end_b: Vector3 = route[1]
		var car_color: Color = car_colors[i % car_colors.size()]

		var car := Node3D.new()
		car.name = "LandlyCar_%02d" % i
		traffic_root.add_child(car)

		# Chassis & Cabin
		_add_mesh_box(car, Vector3(0, 0.38, 0), Vector3(1.7, 0.58, 3.2), _material(car_color, 0.35, 0.6), "Chassis")
		_add_mesh_box(car, Vector3(0, 0.78, -0.15), Vector3(1.3, 0.42, 1.55), _material(Color(0.04, 0.08, 0.12), 0.15, 0.9), "Cabin")
		
		# Emissive Headlights (White/Cyan glow)
		var head_mat := StandardMaterial3D.new()
		head_mat.albedo_color = Color(0.9, 0.98, 1.0)
		head_mat.emission_enabled = true
		head_mat.emission = Color(0.75, 0.95, 1.0)
		head_mat.emission_energy_multiplier = 4.0
		_add_mesh_box(car, Vector3(0, 0.42, -1.61), Vector3(1.35, 0.12, 0.06), head_mat, "Headlights")

		# Emissive Taillights (Red glow)
		var tail_mat := StandardMaterial3D.new()
		tail_mat.albedo_color = Color(0.9, 0.1, 0.08)
		tail_mat.emission_enabled = true
		tail_mat.emission = Color(1.0, 0.12, 0.08)
		tail_mat.emission_energy_multiplier = 3.5
		_add_mesh_box(car, Vector3(0, 0.42, 1.61), Vector3(1.35, 0.1, 0.06), tail_mat, "Taillights")

		# Initial placement with staggered progress
		var initial_progress := float(i) / 12.0
		car.position = start_a.lerp(end_b, initial_progress)

		var dir := (end_b - start_a).normalized()
		if dir.length_squared() > 0.01:
			car.rotation.y = atan2(dir.x, dir.z)

		vehicles.append({
			"node": car,
			"a": start_a,
			"b": end_b,
			"progress": initial_progress,
			"speed": 0.024 + float(i % 3) * 0.005,
			"rotation_y": atan2(dir.x, dir.z)
		})

func _build_pedestrians() -> void:
	var ped_root := Node3D.new()
	ped_root.name = "LandlyPedestrians"
	population_root.add_child(ped_root)

	# Sidewalk waypoints along Commercial Boulevard and HQ Plaza
	var sidewalk_points := [
		# Commercial Boulevard Sidewalk (Front of storefronts)
		Vector3(12.0, ROAD_Y, -24.0),
		Vector3(22.0, ROAD_Y, -24.0),
		Vector3(32.0, ROAD_Y, -24.0),
		Vector3(-12.0, ROAD_Y, -24.0),
		Vector3(-22.0, ROAD_Y, -24.0),
		Vector3(-32.0, ROAD_Y, -24.0),
		# HQ Plaza Walkway
		Vector3(8.0, ROAD_Y, 24.0),
		Vector3(-8.0, ROAD_Y, 24.0),
		Vector3(14.0, ROAD_Y, 32.0),
		Vector3(-14.0, ROAD_Y, 32.0),
		# Main Boulevard Crosswalks
		Vector3(8.5, ROAD_Y, -8.0),
		Vector3(-8.5, ROAD_Y, -8.0),
		Vector3(8.5, ROAD_Y, 8.0),
		Vector3(-8.5, ROAD_Y, 8.0)
	]

	var roles := ["CITIZEN", "COMMUTER", "SHOPPER", "OFFICER", "WORKER", "RESIDENT"]

	for i in range(sidewalk_points.size()):
		var person := CharacterBody3D.new()
		person.name = "Pedestrian_%02d" % i
		person.position = sidewalk_points[i]
		person.set_script(HUMAN_NPC)
		person.set_meta("npc_role", roles[i % roles.size()])
		person.set_meta("npc_variant", i)
		person.set_meta("npc_speed", 1.1 + float(i % 4) * 0.12)
		person.set_meta("npc_avoidance", false) # Avoidance disabled for lightweight civilian performance
		
		# Provide neighboring waypoints
		var next_pt: Vector3 = sidewalk_points[(i + 1) % sidewalk_points.size()]
		person.set_meta("npc_destinations", [sidewalk_points[i], next_pt])
		
		ped_root.add_child(person)
		walkers.append(person)

func _process(delta: float) -> void:
	# Animate vehicle cruising smoothly along designated routes
	for v in vehicles:
		var car: Node3D = v["node"]
		if not is_instance_valid(car):
			continue
		var progress: float = v["progress"]
		var speed: float = v["speed"]
		var a: Vector3 = v["a"]
		var b: Vector3 = v["b"]

		progress = fmod(progress + delta * speed, 1.0)
		v["progress"] = progress
		car.position = a.lerp(b, progress)
		car.rotation.y = v["rotation_y"]

func _add_mesh_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, node_name: String) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	if mat != null:
		mesh_inst.material_override = mat
	parent.add_child(mesh_inst)
	return mesh_inst

func _material(color: Color, roughness: float = 0.5, metallic: float = 0.2) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat
