extends Node3D
class_name OverlordShockwave

## Expanding kinetic ground shockwave emitted by Overlord Vortex.
## Expands from radius 0.5m to 14.0m across 1.8 seconds.
## Airborne heroes (jumping or Star flying) and invulnerable/dashing heroes avoid damage.

@export var max_radius := 14.0
@export var speed := 7.5
@export var damage := 24
@export var knockback_force := 9.0

var current_radius := 0.5
var ring_thickness := 1.2
var has_hit_player := false
var ring_mesh: MeshInstance3D
var ring_material: StandardMaterial3D

func _ready() -> void:
	_create_visuals()

func _create_visuals() -> void:
	ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.4
	torus.outer_radius = 0.6
	torus.rings = 24
	torus.ring_segments = 12
	ring_mesh.mesh = torus
	
	ring_material = StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.albedo_color = Color(1.0, 0.28, 0.05, 0.85)
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_mesh.material_override = ring_material
	
	# Rotate torus to lie flat on the ground plane
	ring_mesh.rotation_degrees = Vector3(90, 0, 0)
	ring_mesh.position = Vector3(0, 0.12, 0)
	add_child(ring_mesh)

func _physics_process(delta: float) -> void:
	current_radius += speed * delta
	var scale_factor := current_radius / 0.5
	ring_mesh.scale = Vector3(scale_factor, scale_factor, 1.0)
	
	# Fade out near maximum distance
	var alpha := clampf(1.0 - (current_radius / max_radius), 0.0, 1.0) * 0.85
	ring_material.albedo_color.a = alpha
	
	if not has_hit_player:
		_check_collision()
		
	if current_radius >= max_radius:
		queue_free()

func _check_collision() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		player = get_tree().get_first_node_in_group("Player") as CharacterBody3D
	if player == null or not is_instance_valid(player):
		return
		
	var flat_player_pos := Vector2(player.global_position.x, player.global_position.z)
	var flat_center := Vector2(global_position.x, global_position.z)
	var distance := flat_player_pos.distance_to(flat_center)
	
	# Check if player is on the shockwave ring perimeter
	if absf(distance - current_radius) <= ring_thickness:
		# Check for jump avoidance (airborne clearance >= 0.8m above floor)
		var is_jumping := not player.is_on_floor() and player.global_position.y - global_position.y >= 0.75
		
		# Check ability immunities
		var ability_sys := player.get_node_or_null("AbilitySystem")
		var is_flying: bool = ability_sys != null and ability_sys.get("flying") == true
		var is_invulnerable: bool = ability_sys != null and ability_sys.get("invulnerable") == true
		var is_hidden: bool = ability_sys != null and ability_sys.get("hidden") == true
		var is_dashing := player.get("dash_timer") != null and float(player.get("dash_timer")) > 0.0
		
		if is_jumping or is_flying or is_invulnerable or is_hidden or is_dashing:
			# Successfully dodged the shockwave!
			return
			
		has_hit_player = true
		if player.has_method("take_damage"):
			# owner rule: one hit never takes more than 1/20 of a hero's health (20 hits to fall)
			var cap := maxi(1, int(ceil(float(player.get("max_health") if "max_health" in player else 100) * 0.05)))
			player.take_damage(mini(damage, cap))
			
		# Apply kinetic impulse
		var push_dir := (player.global_position - global_position)
		push_dir.y = 0.0
		if push_dir.length_squared() > 0.01:
			push_dir = push_dir.normalized()
		else:
			push_dir = Vector3.BACK
		player.velocity += push_dir * knockback_force + Vector3.UP * 4.5
