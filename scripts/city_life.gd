extends Node
class_name BQCityLife

## High-performance, object-pooled ambient traffic and pedestrian system for Landly City.
## Uses pre-allocated entity pools, distance-based visibility culling (LOD),
## and zero-allocation route cycling to prevent memory fragmentation during long sessions.

const HUMAN_NPC := preload("res://scripts/landly_human_npc.gd")

const ROAD_Y := 0.28
const VEHICLE_POOL_SIZE := 10
const PEDESTRIAN_POOL_SIZE := 12
const CULL_DISTANCE := 75.0
const CULL_DISTANCE_SQ := CULL_DISTANCE * CULL_DISTANCE

var population_root: Node3D
var traffic_root: Node3D
var pedestrian_root: Node3D

var vehicle_pool: Array[Dictionary] = []
var pedestrian_pool: Array[Node3D] = []
var player_ref: Node3D

# Static routes across Landly City (pre-allocated)
const ROUTES := [
	[Vector3(-62.0, 0.42, 2.4), Vector3(62.0, 0.42, 2.4)],
	[Vector3(62.0, 0.42, -2.4), Vector3(-62.0, 0.42, -2.4)],
	[Vector3(2.4, 0.42, -62.0), Vector3(2.4, 0.42, 62.0)],
	[Vector3(-2.4, 0.42, 62.0), Vector3(-2.4, 0.42, -62.0)],
	[Vector3(-55.0, 0.42, -28.0), Vector3(55.0, 0.42, -28.0)],
	[Vector3(55.0, 0.42, -33.0), Vector3(-55.0, 0.42, -33.0)]
]

const CAR_COLORS := [
	Color(0.08, 0.16, 0.25),
	Color(0.24, 0.24, 0.26),
	Color(0.12, 0.28, 0.22),
	Color(0.38, 0.15, 0.12),
	Color(0.20, 0.20, 0.24),
	Color(0.85, 0.70, 0.15)
]

func build(parent: Node3D) -> void:
	population_root = Node3D.new()
	population_root.name = "LandlyCityPopulation"
	parent.add_child(population_root)

	_init_vehicle_pool()
	_init_pedestrian_pool()

func _exit_tree() -> void:
	vehicle_pool.clear()
	pedestrian_pool.clear()

func _init_vehicle_pool() -> void:
	traffic_root = Node3D.new()
	traffic_root.name = "PooledTraffic"
	population_root.add_child(traffic_root)

	for i in range(VEHICLE_POOL_SIZE):
		var route_idx := i % ROUTES.size()
		var route: Array = ROUTES[route_idx]
		var start_a: Vector3 = route[0]
		var end_b: Vector3 = route[1]
		var car_color: Color = CAR_COLORS[i % CAR_COLORS.size()]

		var car := Node3D.new()
		car.name = "VehiclePool_%02d" % i
		traffic_root.add_child(car)

		# Chassis & Cabin
		_add_mesh_box(car, Vector3(0, 0.38, 0), Vector3(1.7, 0.58, 3.2), _material(car_color, 0.35, 0.6), "Chassis")
		_add_mesh_box(car, Vector3(0, 0.78, -0.15), Vector3(1.3, 0.42, 1.55), _material(Color(0.04, 0.08, 0.12), 0.15, 0.9), "Cabin")

		# Emissive Headlights (White/Cyan)
		var head_mat := StandardMaterial3D.new()
		head_mat.albedo_color = Color(0.9, 0.98, 1.0)
		head_mat.emission_enabled = true
		head_mat.emission = Color(0.75, 0.95, 1.0)
		head_mat.emission_energy_multiplier = 3.5
		_add_mesh_box(car, Vector3(0, 0.42, -1.61), Vector3(1.35, 0.12, 0.06), head_mat, "Headlights")

		# Emissive Taillights (Red)
		var tail_mat := StandardMaterial3D.new()
		tail_mat.albedo_color = Color(0.9, 0.1, 0.08)
		tail_mat.emission_enabled = true
		tail_mat.emission = Color(1.0, 0.12, 0.08)
		tail_mat.emission_energy_multiplier = 3.0
		_add_mesh_box(car, Vector3(0, 0.42, 1.61), Vector3(1.35, 0.1, 0.06), tail_mat, "Taillights")

		var initial_progress := float(i) / float(VEHICLE_POOL_SIZE)
		car.position = start_a.lerp(end_b, initial_progress)

		var dir := (end_b - start_a).normalized()
		if dir.length_squared() > 0.01:
			car.rotation.y = atan2(dir.x, dir.z)

		vehicle_pool.append({
			"node": car,
			"route_index": route_idx,
			"progress": initial_progress,
			"speed": 0.022 + float(i % 3) * 0.005,
			"rotation_y": atan2(dir.x, dir.z)
		})

func _init_pedestrian_pool() -> void:
	pedestrian_root = Node3D.new()
	pedestrian_root.name = "PooledPedestrians"
	population_root.add_child(pedestrian_root)

	var spawn_waypoints := [
		Vector3(12.0, ROAD_Y, -24.0), Vector3(22.0, ROAD_Y, -24.0), Vector3(32.0, ROAD_Y, -24.0),
		Vector3(-12.0, ROAD_Y, -24.0), Vector3(-22.0, ROAD_Y, -24.0), Vector3(-32.0, ROAD_Y, -24.0),
		Vector3(8.0, ROAD_Y, 24.0), Vector3(-8.0, ROAD_Y, 24.0), Vector3(14.0, ROAD_Y, 32.0),
		Vector3(-14.0, ROAD_Y, 32.0), Vector3(8.5, ROAD_Y, -8.0), Vector3(-8.5, ROAD_Y, 8.0)
	]

	var roles := ["CITIZEN", "COMMUTER", "SHOPPER", "OFFICER", "WORKER", "RESIDENT"]

	for i in range(PEDESTRIAN_POOL_SIZE):
		var person := CharacterBody3D.new()
		person.name = "PedestrianPool_%02d" % i
		person.position = spawn_waypoints[i % spawn_waypoints.size()]
		person.set_script(HUMAN_NPC)
		person.set_meta("npc_role", roles[i % roles.size()])
		person.set_meta("npc_variant", i)
		person.set_meta("npc_speed", 1.1 + float(i % 4) * 0.12)
		person.set_meta("npc_avoidance", false)

		var next_pt: Vector3 = spawn_waypoints[(i + 1) % spawn_waypoints.size()]
		person.set_meta("npc_destinations", [spawn_waypoints[i % spawn_waypoints.size()], next_pt])

		pedestrian_root.add_child(person)
		pedestrian_pool.append(person)

func _process(delta: float) -> void:
	if player_ref == null or not is_instance_valid(player_ref):
		player_ref = get_tree().current_scene.get_node_or_null("Player")
	var player_pos := player_ref.global_position if player_ref != null else Vector3.ZERO

	# 1. Update and distance-cull vehicle pool
	for v in vehicle_pool:
		var car: Node3D = v["node"]
		if not is_instance_valid(car):
			continue

		# Distance-based LOD visibility culling
		var dist_sq := car.global_position.distance_squared_to(player_pos)
		var should_be_visible := dist_sq <= CULL_DISTANCE_SQ
		if car.visible != should_be_visible:
			car.visible = should_be_visible

		var progress: float = v["progress"]
		var speed: float = v["speed"]
		var route_idx: int = v["route_index"]
		var route: Array = ROUTES[route_idx]
		var a: Vector3 = route[0]
		var b: Vector3 = route[1]

		progress += delta * speed
		# Lightweight zero-allocation route recycle
		if progress >= 1.0:
			progress = 0.0
			route_idx = (route_idx + 1) % ROUTES.size()
			v["route_index"] = route_idx
			route = ROUTES[route_idx]
			a = route[0]
			b = route[1]
			var dir := (b - a).normalized()
			v["rotation_y"] = atan2(dir.x, dir.z)

		v["progress"] = progress
		car.position = a.lerp(b, progress)
		car.rotation.y = v["rotation_y"]

	# 2. Distance-cull pedestrian pool
	for ped in pedestrian_pool:
		if not is_instance_valid(ped):
			continue
		var dist_sq := ped.global_position.distance_squared_to(player_pos)
		var should_be_visible := dist_sq <= CULL_DISTANCE_SQ
		if ped.visible != should_be_visible:
			ped.visible = should_be_visible
			ped.set_process(should_be_visible)
			ped.set_physics_process(should_be_visible)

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
