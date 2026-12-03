extends Node3D

const WORLD_MATERIALS := preload("res://scripts/world_materials.gd")
const MODULAR_BUILDER := preload("res://scripts/landly_modular_builder.gd")
const CITY_LANDMARKS := preload("res://scripts/city_landmarks.gd")
const CITY_PROPS := preload("res://scripts/city_props.gd")
const MISSION_INTERACTION := preload("res://scripts/mission_interaction.gd")
const CITY_EXPANSION := preload("res://scripts/city_expansion.gd")
const CITY_LIFE := preload("res://scripts/city_life.gd")

var city: Node3D
var landmarks: Node3D
var night_mode := false

func _ready() -> void:
	_build_landly_city()
	set_process(true)

func _process(_delta: float) -> void:
	var mission_system := get_node_or_null("MissionSystem")
	var player := get_node_or_null("Player")
	if mission_system != null and player != null:
		mission_system.update_player_position(player.global_position)

func toggle_night_mode() -> void:
	night_mode = not night_mode
	_apply_time_of_day()

func set_night_mode(enabled: bool) -> void:
	night_mode = enabled
	_apply_time_of_day()

func is_night_mode() -> bool:
	return night_mode

func _apply_time_of_day() -> void:
	var environment_node := get_node_or_null("Environment") as WorldEnvironment
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	var fill := get_node_or_null("FillLight") as DirectionalLight3D
	if environment_node == null or sun == null:
		return

	if night_mode:
		environment_node.environment.background_color = Color(0.005, 0.01, 0.025)
		environment_node.environment.ambient_light_color = Color(0.10, 0.14, 0.26)
		environment_node.environment.ambient_light_energy = 0.42
		sun.rotation_degrees = Vector3(-18, -135, 0)
		sun.light_color = Color(0.45, 0.6, 0.95)
		sun.light_energy = 0.3
		if fill != null:
			fill.light_color = Color(0.1, 0.2, 0.4)
			fill.light_energy = 0.15
	else:
		# Cinematic dusk Landly City
		environment_node.environment.background_color = Color(0.08, 0.12, 0.22)
		environment_node.environment.ambient_light_color = Color(0.55, 0.65, 0.82)
		environment_node.environment.ambient_light_energy = 0.95
		sun.rotation_degrees = Vector3(-24, -42, 0)
		sun.light_color = Color(1.0, 0.82, 0.68)
		sun.light_energy = 1.5
		if fill != null:
			fill.light_color = Color(0.35, 0.55, 0.85)
			fill.light_energy = 0.45

func _build_landly_city() -> void:
	city = Node3D.new()
	city.name = "LandlyCity"
	add_child(city)

	# Build high-fidelity modular 3D district (roads, HQ, commercial, arena, streetlamps)
	MODULAR_BUILDER.new().build_district(city)

	# Mount architectural props and photo reference displays
	CITY_PROPS.new().build(city)

	# Gameplay markers and mission zone hooks
	_add_mission_zone(city, Vector3(38, 0.1, 38))
	_add_spawn_marker(city, Vector3(0, 0.1, -34))
	_add_city_districts(city)
	_add_world_markers(city)

	landmarks = Node3D.new()
	landmarks.name = "Landmarks"
	city.add_child(landmarks)
	CITY_LANDMARKS.new().build(landmarks)

	CITY_EXPANSION.new().build(city)
	CITY_LIFE.new().build(city)
	_apply_time_of_day()

func _add_city_districts(parent: Node3D) -> void:
	_add_district_marker(parent, Vector3(-42, 0.14, -44), "NORTH DISTRICT")
	_add_district_marker(parent, Vector3(42, 0.14, -44), "EAST DISTRICT")
	_add_district_marker(parent, Vector3(-42, 0.14, 44), "TRAINING DISTRICT")
	_add_district_marker(parent, Vector3(42, 0.14, 44), "MISSION DISTRICT")

func _add_district_marker(parent: Node3D, position: Vector3, title: String) -> void:
	var root := Node3D.new()
	root.name = title.replace(" ", "")
	root.position = position
	parent.add_child(root)
	_add_box(root, Vector3(0, 1.8, 0), Vector3(0.25, 3.6, 0.25), WORLD_MATERIALS.commercial_facade(), "DistrictPost")
	var label := Label3D.new()
	label.text = title
	label.font_size = 28
	label.outline_size = 7
	label.position = Vector3(0, 3.7, 0)
	label.modulate = Color(0.55, 0.85, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(label)

func _add_world_markers(parent: Node3D) -> void:
	_add_marker(parent, Vector3(0, 0.16, -34), "SPAWN")
	_add_marker(parent, Vector3(-38, 0.16, 38), "TRAINING")
	_add_marker(parent, Vector3(38, 0.16, 38), "MISSION")
	_add_marker(parent, Vector3(0, 0.16, 42), "HQ")

func _add_marker(parent: Node3D, position: Vector3, title: String) -> void:
	var root := Node3D.new()
	root.name = title + "Marker"
	root.position = position
	parent.add_child(root)
	_add_box(root, Vector3.ZERO, Vector3(4.0, 0.08, 1.0), WORLD_MATERIALS.hq_accent_metal(), title + "Pad")
	var label := Label3D.new()
	label.text = title
	label.font_size = 24
	label.outline_size = 6
	label.position = Vector3(0, 0.4, 0)
	label.modulate = Color(0.65, 0.9, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(label)

func _add_mission_zone(parent: Node3D, position: Vector3) -> void:
	var interaction := Area3D.new()
	interaction.name = "SignalInteraction"
	interaction.position = position + Vector3(0, 1.2, 0)
	interaction.collision_layer = 0
	interaction.collision_mask = 1
	interaction.set_script(MISSION_INTERACTION)
	parent.add_child(interaction)
	var collision := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 4.0
	collision.shape = shape
	interaction.add_child(collision)

func _add_spawn_marker(parent: Node3D, position: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "SafeSpawn"
	parent.add_child(body)
	_add_box(body, position, Vector3(8, 0.12, 8), WORLD_MATERIALS.spawn_pad(), "Safe Spawn")

func _add_box(parent: Node3D, position: Vector3, size: Vector3, mat: Material, label: String) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = position
	mesh.material_override = mat
	mesh.name = label
	parent.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = position
	parent.add_child(collision)
