extends Node3D
class_name OverlordPlasmaMortar

## Incoming plasma mortar from Overlord Vortex with clear 1.5s telegraph circle.
## Ground decal pulses red before the plasma warhead crashes down and explodes.

@export var blast_radius := 3.2
@export var damage := 22
@export var telegraph_time := 1.5

var timer := 0.0
var exploded := false

var ground_decal: MeshInstance3D
var decal_mat: StandardMaterial3D
var countdown_ring: MeshInstance3D
var projectile: MeshInstance3D

func _ready() -> void:
	_create_telegraph()

func _create_telegraph() -> void:
	# Outer danger zone circle
	ground_decal = MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = blast_radius
	cylinder.bottom_radius = blast_radius
	cylinder.height = 0.04
	ground_decal.mesh = cylinder
	
	decal_mat = StandardMaterial3D.new()
	decal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	decal_mat.albedo_color = Color(1.0, 0.1, 0.15, 0.35)
	decal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ground_decal.material_override = decal_mat
	ground_decal.position = Vector3(0, 0.06, 0)
	add_child(ground_decal)
	
	# Shrinking inner countdown indicator
	countdown_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = blast_radius * 0.95
	torus.outer_radius = blast_radius
	countdown_ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.85, 0.1, 0.9)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	countdown_ring.material_override = ring_mat
	countdown_ring.rotation_degrees = Vector3(90, 0, 0)
	countdown_ring.position = Vector3(0, 0.08, 0)
	add_child(countdown_ring)
	
	# Falling projectile mesh (starts high above)
	projectile = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	projectile.mesh = sphere
	var proj_mat := StandardMaterial3D.new()
	proj_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	proj_mat.albedo_color = Color(1.0, 0.25, 0.1)
	projectile.material_override = proj_mat
	projectile.position = Vector3(0, 25.0, 0)
	add_child(projectile)

func _process(delta: float) -> void:
	if exploded:
		return
		
	timer += delta
	var progress := clampf(timer / telegraph_time, 0.0, 1.0)
	
	# Pulse danger circle
	var pulse := (sin(timer * 12.0) + 1.0) * 0.5
	decal_mat.albedo_color = Color(1.0, 0.1, 0.15, 0.25 + pulse * 0.25)
	
	# Shrink countdown ring
	var current_scale := 1.0 - progress
	countdown_ring.scale = Vector3(current_scale, current_scale, 1.0)
	
	# Drop projectile towards ground
	projectile.position.y = lerpf(25.0, 0.2, progress * progress)
	
	if timer >= telegraph_time:
		_detonate()

func _detonate() -> void:
	exploded = true
	ground_decal.visible = false
	countdown_ring.visible = false
	projectile.visible = false
	
	_spawn_explosion_fx()
	_apply_splash_damage()
	
	await get_tree().create_timer(0.6).timeout
	queue_free()

func _apply_splash_damage() -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player == null:
		player = get_tree().get_first_node_in_group("Player") as CharacterBody3D
	if player == null or not is_instance_valid(player):
		return
		
	var flat_dist := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
	if flat_dist <= blast_radius:
		var ability_sys := player.get_node_or_null("AbilitySystem")
		var is_invulnerable: bool = ability_sys != null and ability_sys.get("invulnerable") == true
		var is_hidden: bool = ability_sys != null and ability_sys.get("hidden") == true
		var is_dashing := player.get("dash_timer") != null and float(player.get("dash_timer")) > 0.0
		
		if is_invulnerable or is_hidden or is_dashing:
			return
			
		if player.has_method("take_damage"):
			# owner rule: one hit never takes more than 1/20 of a hero's health (20 hits to fall)
			var cap := maxi(1, int(ceil(float(player.get("max_health") if "max_health" in player else 100) * 0.05)))
			player.take_damage(mini(damage, cap))
			
		var push := (player.global_position - global_position).normalized()
		player.velocity += push * 8.0 + Vector3.UP * 3.0

func _spawn_explosion_fx() -> void:
	var blast := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = blast_radius * 0.9
	sphere.height = blast_radius * 1.8
	blast.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.45, 0.1, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blast.material_override = mat
	blast.position = Vector3(0, 1.0, 0)
	add_child(blast)
	
	var tween := blast.create_tween()
	tween.set_parallel(true)
	tween.tween_property(blast, "scale", Vector3(1.4, 1.4, 1.4), 0.35)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.4)
	tween.chain().tween_callback(blast.queue_free)
