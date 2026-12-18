extends Area3D
class_name LandlyObjectiveMarker

## Holographic interactive objective beacon for Landly City missions.
## Provides glowing beacon pillar, floating rotating diamond, ground rings,
## distance-aware interaction prompts, and activation celebration effects.

signal activated(marker_position: Vector3)

@export var beacon_color := Color(0.18, 0.85, 1.0, 0.85)
@export var accent_color := Color(1.0, 0.82, 0.22, 0.95)
@export var interaction_radius := 4.5
@export var prompt_text := "INVESTIGATE SIGNAL"

var player_in_range := false
var is_active := true
var pulse_time := 0.0

var beam_mesh: MeshInstance3D
var diamond_mesh: MeshInstance3D
var ground_ring: MeshInstance3D
var prompt_label: Label3D
var beacon_light: OmniLight3D

func _ready() -> void:
	add_to_group("bq_interact_zone")   # the CONTEXT button pops out as ACTION here
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = interaction_radius
	col.shape = sphere
	add_child(col)

	_build_visuals()

func _build_visuals() -> void:
	# 1. Vertical holographic light beam (semi-transparent emissive cylinder)
	beam_mesh = MeshInstance3D.new()
	beam_mesh.name = "BeaconBeam"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.45
	cylinder.bottom_radius = 0.75
	cylinder.height = 14.0
	beam_mesh.mesh = cylinder
	beam_mesh.position = Vector3(0, 7.0, 0)
	
	var beam_mat := StandardMaterial3D.new()
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(beacon_color.r, beacon_color.g, beacon_color.b, 0.25)
	beam_mat.emission_enabled = true
	beam_mat.emission = beacon_color
	beam_mat.emission_energy_multiplier = 2.2
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mesh.material_override = beam_mat
	add_child(beam_mesh)

	# 2. Floating holographic diamond / chevron
	diamond_mesh = MeshInstance3D.new()
	diamond_mesh.name = "BeaconDiamond"
	var prism := BoxMesh.new()
	prism.size = Vector3(0.7, 0.7, 0.7)
	diamond_mesh.mesh = prism
	diamond_mesh.position = Vector3(0, 2.2, 0)
	diamond_mesh.rotation = Vector3(PI * 0.25, 0, PI * 0.25)

	var diamond_mat := StandardMaterial3D.new()
	diamond_mat.albedo_color = accent_color
	diamond_mat.emission_enabled = true
	diamond_mat.emission = accent_color
	diamond_mat.emission_energy_multiplier = 4.0
	diamond_mat.roughness = 0.2
	diamond_mesh.material_override = diamond_mat
	add_child(diamond_mesh)

	# 3. Ground holographic pulse ring
	ground_ring = MeshInstance3D.new()
	ground_ring.name = "GroundRing"
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 2.6
	ring_mesh.bottom_radius = 2.6
	ring_mesh.height = 0.04
	ground_ring.mesh = ring_mesh
	ground_ring.position = Vector3(0, 0.05, 0)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(beacon_color.r, beacon_color.g, beacon_color.b, 0.6)
	ring_mat.emission_enabled = true
	ring_mat.emission = beacon_color
	ring_mat.emission_energy_multiplier = 3.0
	ground_ring.material_override = ring_mat
	add_child(ground_ring)

	# 4. Billboard 3D Interaction Prompt
	prompt_label = Label3D.new()
	prompt_label.name = "PromptLabel"
	prompt_label.text = "◆ OBJECTIVE AHEAD"
	prompt_label.font_size = 28
	prompt_label.outline_size = 8
	prompt_label.outline_modulate = Color(0.02, 0.08, 0.14, 0.95)
	prompt_label.modulate = Color(0.9, 0.98, 1.0)
	prompt_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	prompt_label.position = Vector3(0, 3.4, 0)
	prompt_label.no_depth_test = true
	add_child(prompt_label)

	# 5. Local point light
	beacon_light = OmniLight3D.new()
	beacon_light.name = "BeaconLight"
	beacon_light.light_color = beacon_color
	beacon_light.light_energy = 1.8
	beacon_light.omni_range = 9.0
	beacon_light.omni_attenuation = 1.5
	beacon_light.position = Vector3(0, 1.8, 0)
	add_child(beacon_light)

func _process(delta: float) -> void:
	if not is_active:
		return

	pulse_time += delta

	# Animate floating diamond (hovering + dual-axis spin)
	if diamond_mesh != null:
		diamond_mesh.position.y = 2.2 + sin(pulse_time * 2.5) * 0.22
		diamond_mesh.rotate_y(delta * 1.6)

	# Animate ground ring pulsing scale
	if ground_ring != null:
		var scale_factor := 1.0 + sin(pulse_time * 3.0) * 0.18
		ground_ring.scale = Vector3(scale_factor, 1.0, scale_factor)

	# Distance-sensitive prompt text
	var player := _find_player()
	if player != null:
		var dist := global_position.distance_to(player.global_position)
		if player_in_range or dist <= interaction_radius:
			var is_mobile := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
			var key_hint := "[TAP ACTION]" if is_mobile else "[E]"
			prompt_label.text = "%s  %s" % [key_hint, prompt_text]
			prompt_label.modulate = accent_color
			prompt_label.font_size = 32
		else:
			prompt_label.text = "◆ OBJECTIVE  [%dm]" % int(dist)
			prompt_label.modulate = Color(0.82, 0.94, 1.0, 0.85)
			prompt_label.font_size = 24

	# Listen for interact input
	if player_in_range and Input.is_action_just_pressed("interact"):
		trigger_interaction()

func trigger_interaction() -> void:
	if not is_active:
		return
	var ms := _get_mission_system()
	if ms != null and ms.has_method("marker_can_complete") and not ms.marker_can_complete():
		return   # gang still standing / checkpoints left
	is_active = false
	activated.emit(global_position)

	# Visual celebration flash
	var tween := create_tween()
	if beacon_light != null:
		tween.tween_property(beacon_light, "light_energy", 6.0, 0.15)
		tween.tween_property(beacon_light, "light_energy", 0.0, 0.5)
	if diamond_mesh != null:
		tween.parallel().tween_property(diamond_mesh, "scale", Vector3(2.4, 2.4, 2.4), 0.25)
		tween.parallel().tween_property(diamond_mesh, "position:y", 4.5, 0.35)
	if prompt_label != null:
		prompt_label.text = "✔ OBJECTIVE COMPLETE!"
		prompt_label.modulate = Color(0.35, 1.0, 0.45)

	await tween.finished
	_on_completion_finished()

func _on_completion_finished() -> void:
	var mission_system := _get_mission_system()
	if mission_system != null:
		mission_system.complete_current_mission()

func set_marker_position(new_pos: Vector3, new_prompt: String = "INVESTIGATE SIGNAL") -> void:
	global_position = new_pos
	prompt_text = new_prompt
	is_active = true
	if diamond_mesh != null:
		diamond_mesh.scale = Vector3.ONE
		diamond_mesh.position.y = 2.2
	if beacon_light != null:
		beacon_light.light_energy = 1.8
	if prompt_label != null:
		prompt_label.text = "◆ OBJECTIVE AHEAD"
		prompt_label.modulate = Color(0.9, 0.98, 1.0)

func _get_mission_system() -> Node:
	var root := get_tree().current_scene
	if root == null:
		return null
	return root.get_node_or_null("MissionSystem")

func _find_player() -> Node3D:
	var root := get_tree().current_scene
	if root == null:
		return null
	return root.get_node_or_null("Player") as Node3D

func _on_body_entered(body: Node3D) -> void:
	if body.name == "Player" or body.is_in_group("player"):
		player_in_range = true

func _on_body_exited(body: Node3D) -> void:
	if body.name == "Player" or body.is_in_group("player"):
		player_in_range = false
