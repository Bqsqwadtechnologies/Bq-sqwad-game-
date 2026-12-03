extends Node3D

const WORLD_MATERIALS := preload("res://scripts/world_materials.gd")
const MODULAR_BUILDER := preload("res://scripts/landly_modular_builder.gd")
const OBJECTIVE_MARKER := preload("res://scripts/landly_objective_marker.gd")
const CITY_PROPS := preload("res://scripts/city_props.gd")
const CITY_LANDMARKS := preload("res://scripts/city_landmarks.gd")
const CITY_EXPANSION := preload("res://scripts/city_expansion.gd")
const CITY_LIFE := preload("res://scripts/city_life.gd")
const OVERLORD_VORTEX := preload("res://scripts/overlord_vortex.gd")
const BOSS_HUD := preload("res://scripts/boss_hud.gd")

@onready var player: CharacterBody3D = $Player
@onready var sun: DirectionalLight3D = $Sun
@onready var fill_light: DirectionalLight3D = $FillLight
@onready var world_environment: WorldEnvironment = (get_node_or_null("WorldEnvironment") if get_node_or_null("WorldEnvironment") != null else get_node_or_null("Environment")) as WorldEnvironment

var active_marker: LandlyObjectiveMarker
var overlord_boss: BQOverlordVortex
var boss_hud: BQBossHUD

func _ready() -> void:
	_build_landly_city()
	_apply_time_of_day("dusk")

func _physics_process(_delta: float) -> void:
	var mission_system := get_node_or_null("MissionSystem")
	if mission_system != null and player != null:
		mission_system.update_player_position(player.global_position)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		var bench := get_node_or_null("MobileTestBench")
		if bench != null:
			bench.visible = not bench.visible
		else:
			var bench_scene := load("res://scenes/mobile_test_bench.tscn") as PackedScene
			if bench_scene != null:
				var instance := bench_scene.instantiate()
				instance.name = "MobileTestBench"
				add_child(instance)


func _build_landly_city() -> void:
	var city := Node3D.new()
	city.name = "LandlyCity"
	add_child(city)

	# Modular 10m-grid district builder (Roads, HQ Bastion, Commercial Boulevard, Tactical Arena)
	var builder := MODULAR_BUILDER.new()
	builder.build_district(city)

	# Spawn safe pad for player entry
	_add_spawn_marker(city, Vector3(0, 0.05, 0))

	# Interactive 3D Objective Marker for Landly City Missions
	active_marker = OBJECTIVE_MARKER.new()
	active_marker.name = "LandlyObjectiveMarker"
	active_marker.position = Vector3(26.0, 0.1, -26.0)
	add_child(active_marker)

	# Boss HUD overlay
	boss_hud = BOSS_HUD.new()
	boss_hud.name = "BossHUD"
	add_child(boss_hud)

	# Overlord Vortex 3-Stage Boss in Tactical Arena
	overlord_boss = OVERLORD_VORTEX.new()
	overlord_boss.name = "OverlordVortex"
	overlord_boss.position = Vector3(-36.0, 0.1, -36.0)
	city.add_child(overlord_boss)
	boss_hud.connect_boss(overlord_boss)

	# Props and Landmarks
	CITY_PROPS.new().build(city)
	CITY_LANDMARKS.new().build(city)
	CITY_EXPANSION.new().build(city)

	# Active Ambient Population and Cruising Traffic
	var city_life := CITY_LIFE.new()
	city_life.name = "CityLifeManager"
	city.add_child(city_life)
	city_life.build(city)

	# District Identification World Labels
	_add_world_markers(city)

func _apply_time_of_day(time_name: String) -> void:
	if sun == null or world_environment == null:
		return

	var env := world_environment.environment
	if env == null:
		return

	match time_name:
		"dusk":
			sun.light_color = Color(1.0, 0.72, 0.45)
			sun.light_energy = 1.6
			sun.rotation_degrees = Vector3(-18.0, -42.0, 0.0)
			if fill_light != null:
				fill_light.light_color = Color(0.24, 0.48, 0.75)
				fill_light.light_energy = 0.55
			env.background_color = Color(0.08, 0.12, 0.22)
			env.ambient_light_color = Color(0.18, 0.24, 0.38)
			env.ambient_light_energy = 0.95
			env.fog_light_color = Color(0.16, 0.22, 0.34)
			env.fog_density = 0.0035

		"night":
			sun.light_color = Color(0.35, 0.55, 0.85)
			sun.light_energy = 0.4
			sun.rotation_degrees = Vector3(-65.0, -15.0, 0.0)
			if fill_light != null:
				fill_light.light_energy = 0.25
			env.background_color = Color(0.02, 0.04, 0.08)
			env.ambient_light_color = Color(0.06, 0.09, 0.16)
			env.ambient_light_energy = 0.65
			env.fog_light_color = Color(0.04, 0.06, 0.12)
			env.fog_density = 0.005

		"day":
			sun.light_color = Color(1.0, 0.96, 0.88)
			sun.light_energy = 2.4
			sun.rotation_degrees = Vector3(-45.0, -30.0, 0.0)
			if fill_light != null:
				fill_light.light_energy = 0.7
			env.background_color = Color(0.35, 0.55, 0.75)
			env.ambient_light_color = Color(0.4, 0.48, 0.58)
			env.ambient_light_energy = 1.0
			env.fog_light_color = Color(0.4, 0.5, 0.6)
			env.fog_density = 0.002

func _add_world_markers(parent: Node3D) -> void:
	_add_floating_label(parent, Vector3(0, 16.0, 48.0), "BQ SQWAD HQ", Color(0.2, 0.85, 1.0))
	_add_floating_label(parent, Vector3(26.0, 10.0, -26.0), "COMMERCIAL BOULEVARD", Color(1.0, 0.82, 0.25))
	_add_floating_label(parent, Vector3(-36.0, 8.0, -36.0), "TACTICAL ARENA", Color(0.35, 0.95, 0.55))

func _add_floating_label(parent: Node3D, pos: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.name = text.replace(" ", "_") + "_Label"
	label.text = text
	label.position = pos
	label.font_size = 36
	label.outline_size = 8
	label.outline_modulate = Color(0.02, 0.05, 0.08, 0.95)
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	parent.add_child(label)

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
