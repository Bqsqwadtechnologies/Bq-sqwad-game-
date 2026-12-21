extends CharacterBody3D
class_name BQOverlordVortex

## Overlord Vortex — Playable 3-Stage Boss Fight in the Tactical Arena.
## Phase 1: Kinetic Assault (Ground shockwaves, jump/fly dodge)
## Phase 2: Bastion Shield & Dual Plasma Barrage (EMP/Control shield break, staggered window)
## Phase 3: Core Meltdown Frenzy (Overheat vulnerability window, 3x damage punishing)

signal health_changed(current: int, max_val: int)
signal shield_state_changed(active: bool, current: float, max_val: float)
signal phase_changed(phase: int, phase_name: String)
signal core_vulnerable_changed(is_vulnerable: bool, duration: float)
signal telegraph_warning(text: String, warning_type: String)
signal defeated

const SHOCKWAVE_SCENE := preload("res://scripts/overlord_shockwave.gd")
const MORTAR_SCENE := preload("res://scripts/overlord_plasma_mortar.gd")

@export var max_health := 1200
@export var move_speed := 3.6
@export var arena_center := Vector3(-36.0, 0.0, -36.0)
@export var arena_radius := 12.0
## How far outside the arena edge the hero can be before the boss stops attacking.
@export var engage_margin := 6.0

var health := 1200
var phase := 1
var shield_active := false
var shield_hp := 0.0
var shield_max := 250.0
var core_exposed := false
var staggered := false
var defeated_state := false

var action_timer := 0.0
var stagger_timer := 0.0
var target_player: CharacterBody3D

# Mech Visual Components
var chassis: Node3D
var torso_mesh: MeshInstance3D
var core_mesh: MeshInstance3D
var core_mat: StandardMaterial3D
var shield_mesh: MeshInstance3D
var shield_mat: StandardMaterial3D
var left_cannon: MeshInstance3D
var right_cannon: MeshInstance3D
## Real rigged villain body (owner: no block / capsule villains). The old mech primitives stay as hidden
## "drivers" for the tweens; the model is what the player sees.
const VILLAIN_MODEL := "res://assets/world/landly_city/models/enemies/thug_boss_01.glb"
const VILLAIN_SCALE := 2.2
var villain: Node3D
var vanim: AnimationPlayer
var _vclip := ""
var _vlock := 0.0

func _ready() -> void:
	health = max_health
	add_to_group("enemies")
	add_to_group("boss")
	_build_visuals()
	_update_target()
	health_changed.emit(health, max_health)

func _update_target() -> void:
	target_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if target_player == null:
		target_player = get_tree().get_first_node_in_group("Player") as CharacterBody3D

func _build_visuals() -> void:
	chassis = Node3D.new()
	chassis.name = "MechChassis"
	add_child(chassis)
	
	# Heavy Obsidian Torso
	torso_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.4, 2.2, 1.8)
	torso_mesh.mesh = box
	var torso_mat := StandardMaterial3D.new()
	torso_mat.albedo_color = Color(0.08, 0.09, 0.12)
	torso_mat.metallic = 0.85
	torso_mat.roughness = 0.3
	torso_mesh.material_override = torso_mat
	torso_mesh.position = Vector3(0, 2.6, 0)
	chassis.add_child(torso_mesh)
	
	# Pulsing Crimson Reactor Core (Chest)
	core_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.55
	sphere.height = 1.1
	core_mesh.mesh = sphere
	core_mat = StandardMaterial3D.new()
	core_mat.albedo_color = Color(1.0, 0.12, 0.15)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.15, 0.15)
	core_mat.emission_energy_multiplier = 3.5
	core_mesh.material_override = core_mat
	core_mesh.position = Vector3(0, 2.6, 0.75)
	chassis.add_child(core_mesh)
	
	# Armored Visor Head
	var head := MeshInstance3D.new()
	var head_box := BoxMesh.new()
	head_box.size = Vector3(1.1, 0.8, 1.0)
	head.mesh = head_box
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.12, 0.14, 0.18)
	head_mat.metallic = 0.9
	head.material_override = head_mat
	head.position = Vector3(0, 4.0, 0.2)
	chassis.add_child(head)
	
	# Red Visor Laser Eye
	var eye := MeshInstance3D.new()
	var eye_box := BoxMesh.new()
	eye_box.size = Vector3(0.7, 0.18, 0.12)
	eye.mesh = eye_box
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(1.0, 0.2, 0.2)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.2, 0.2)
	eye_mat.emission_energy_multiplier = 4.0
	eye.material_override = eye_mat
	eye.position = Vector3(0, 4.0, 0.72)
	chassis.add_child(eye)
	
	# Dual Shoulder Plasma Cannons
	left_cannon = _create_cannon(Vector3(-1.6, 3.2, 0.2))
	right_cannon = _create_cannon(Vector3(1.6, 3.2, 0.2))
	chassis.add_child(left_cannon)
	chassis.add_child(right_cannon)
	
	# Heavy Hydraulic Legs
	var leg_left := _create_leg(Vector3(-0.8, 0.75, 0.0))
	var leg_right := _create_leg(Vector3(0.8, 0.75, 0.0))
	chassis.add_child(leg_left)
	chassis.add_child(leg_right)
	
	# Bastion Energy Shield (Visible in Phase 2)
	shield_mesh = MeshInstance3D.new()
	var sh_sphere := SphereMesh.new()
	sh_sphere.radius = 3.2
	sh_sphere.height = 6.4
	shield_mesh.mesh = sh_sphere
	shield_mat = StandardMaterial3D.new()
	shield_mat.albedo_color = Color(0.15, 0.85, 1.0, 0.35)
	shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_mat.emission_enabled = true
	shield_mat.emission = Color(0.2, 0.9, 1.0)
	shield_mat.emission_energy_multiplier = 1.8
	shield_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield_mesh.material_override = shield_mat
	shield_mesh.position = Vector3(0, 2.5, 0)
	shield_mesh.visible = false
	chassis.add_child(shield_mesh)
	
	_dress_villain()

	# Collision Shape for character
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.4
	cap.height = 4.5
	col.shape = cap
	col.position = Vector3(0, 2.25, 0)
	add_child(col)

func _dress_villain() -> void:
	var packed := load(VILLAIN_MODEL) as PackedScene if ResourceLoader.exists(VILLAIN_MODEL) else null
	if packed == null:
		return
	villain = packed.instantiate() as Node3D
	villain.name = "OverlordBody"
	villain.scale = Vector3.ONE * VILLAIN_SCALE
	chassis.add_child(villain)
	for c in chassis.get_children():
		if c is MeshInstance3D and c != core_mesh and c != shield_mesh and c != left_cannon and c != right_cannon:
			(c as MeshInstance3D).visible = false
	# glowing reactor on the chest, plasma cannons on the shoulders
	core_mesh.scale = Vector3.ONE * 0.45
	core_mesh.position = Vector3(0, 2.75, 0.42)
	for cn in [left_cannon, right_cannon]:
		cn.scale = Vector3(0.45, 0.5, 0.45)
	left_cannon.position = Vector3(-0.62, 3.35, 0.05)
	right_cannon.position = Vector3(0.62, 3.35, 0.05)
	var players := villain.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		vanim = players[0] as AnimationPlayer
		for n in ["idle", "idle_armed", "fight_idle", "walk", "run", "walk_armed", "run_armed", "taunt"]:
			if vanim.has_animation(n):
				vanim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_vplay("taunt")

func _vplay(clip: String, one_shot := false) -> void:
	if vanim == null or not vanim.has_animation(clip):
		return
	if not one_shot and (_vlock > 0.0 or _vclip == clip):
		return
	_vclip = clip
	vanim.play(clip, 0.2)
	if one_shot:
		_vlock = vanim.get_animation(clip).length * 0.95

func _drive_villain(delta: float) -> void:
	_vlock = maxf(0.0, _vlock - delta)
	var flat := Vector2(velocity.x, velocity.z).length()
	if defeated_state:
		return
	if staggered:
		_vplay("hurt")
	elif flat > 3.0:
		_vplay("run")
	elif flat > 0.3:
		_vplay("walk")
	else:
		_vplay("fight_idle")

func _create_cannon(pos: Vector3) -> MeshInstance3D:
	var cannon := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.34
	cyl.height = 2.4
	cannon.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.22, 0.28)
	mat.metallic = 0.9
	cannon.material_override = mat
	cannon.rotation_degrees = Vector3(90, 0, 0)
	cannon.position = pos
	return cannon

func _create_leg(pos: Vector3) -> MeshInstance3D:
	var leg := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.65, 1.5, 0.85)
	leg.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.17, 0.2)
	mat.metallic = 0.8
	leg.material_override = mat
	leg.position = pos
	return leg

func _physics_process(delta: float) -> void:
	_drive_villain(delta)
	if defeated_state:
		return
		
	if not is_instance_valid(target_player):
		_update_target()
		
	# Staggered State handling
	if staggered:
		stagger_timer -= delta
		velocity = Vector3.ZERO
		move_and_slide()
		if stagger_timer <= 0.0:
			_recover_from_stagger()
		return
		
	# Only fight while the hero is in or near the Tactical Arena; otherwise walk back to the centre
	# and wait. Without this the boss crossed the whole city and stomped the hero at the spawn.
	if not _player_engaged():
		var home := arena_center - global_position
		home.y = 0.0
		if home.length() > 1.5:
			home = home.normalized()
			velocity.x = home.x * move_speed
			velocity.z = home.z * move_speed
			rotation.y = lerp_angle(rotation.y, atan2(home.x, home.z), min(1.0, delta * 4.0))
		else:
			velocity.x = 0.0
			velocity.z = 0.0
		action_timer = maxf(action_timer, 1.5)
		move_and_slide()
		return

	# Combat AI Decision Loop
	action_timer -= delta
	
	match phase:
		1:
			_process_phase_1(delta)
		2:
			_process_phase_2(delta)
		3:
			_process_phase_3(delta)
	_leash(delta)
	move_and_slide()

func _player_engaged() -> bool:
	if target_player == null or not is_instance_valid(target_player):
		return false
	var flat := Vector2(target_player.global_position.x - arena_center.x, target_player.global_position.z - arena_center.z)
	return flat.length() <= arena_radius + engage_margin

func _leash(delta: float) -> void:
	# Keep the boss inside the arena
	var off := global_position - arena_center
	off.y = 0.0
	if off.length() > arena_radius - 1.0:
		var back := -off.normalized()
		velocity.x = back.x * move_speed
		velocity.z = back.z * move_speed

func _process_phase_1(delta: float) -> void:
	# Kinetic Assault: Moves toward player, periodic shockwave stomp
	if target_player != null:
		var dir := (target_player.global_position - global_position)
		dir.y = 0.0
		var dist := dir.length()
		if dist > 3.5:
			dir = dir.normalized()
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), min(1.0, delta * 5.0))
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			
	if action_timer <= 0.0:
		action_timer = 5.2
		_trigger_shockwave_telegraph()

func _process_phase_2(delta: float) -> void:
	# Bastion Shield & Dual Plasma Barrage: Holds position near arena center, launches mortars
	var center_dir := (arena_center - global_position)
	center_dir.y = 0.0
	if center_dir.length() > 2.0:
		center_dir = center_dir.normalized()
		velocity.x = center_dir.x * (move_speed * 0.7)
		velocity.z = center_dir.z * (move_speed * 0.7)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		
	if target_player != null:
		var look_dir := target_player.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(look_dir.x, look_dir.z), min(1.0, delta * 4.0))
		
	if action_timer <= 0.0:
		action_timer = 5.8
		_trigger_plasma_barrage_telegraph()

func _process_phase_3(delta: float) -> void:
	# Core Meltdown Frenzy: Aggressive pursuit, rapid shockwaves & mortar combos
	if target_player != null:
		var dir := (target_player.global_position - global_position)
		dir.y = 0.0
		var dist := dir.length()
		dir = dir.normalized()
		velocity.x = dir.x * (move_speed * 1.3)
		velocity.z = dir.z * (move_speed * 1.3)
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), min(1.0, delta * 7.0))
		
	if action_timer <= 0.0:
		action_timer = 4.2
		# Alternate shockwave and plasma volley
		if randf() > 0.5:
			_trigger_shockwave_telegraph()
		else:
			_trigger_plasma_barrage_telegraph()

func _trigger_shockwave_telegraph() -> void:
	_vplay("heavy_slash", true)
	telegraph_warning.emit("⚠ INCOMING SHOCKWAVE — JUMP OR FLY!", "shockwave")
	
	# Visual windup telegraph: raising arms & glowing core
	var tween := create_tween()
	tween.tween_property(torso_mesh, "position:y", 3.2, 0.8)
	tween.tween_property(core_mat, "emission_energy_multiplier", 6.0, 0.4)
	await get_tree().create_timer(1.2).timeout
	if defeated_state or not is_instance_valid(self):
		return
		
	# Slam down!
	var slam_tween := create_tween()
	slam_tween.tween_property(torso_mesh, "position:y", 2.4, 0.15)
	slam_tween.tween_property(core_mat, "emission_energy_multiplier", 3.5, 0.2)
	
	# Spawn shockwave ring
	var wave := SHOCKWAVE_SCENE.new()
	get_parent().add_child(wave)
	wave.global_position = global_position

func _trigger_plasma_barrage_telegraph() -> void:
	_vplay("throw", true)
	telegraph_warning.emit("⚠ PLASMA BARRAGE TARGETING YOU — EVADE!", "plasma")
	
	if target_player == null:
		return
		
	# Aim cannons upward
	var tween := create_tween()
	tween.tween_property(left_cannon, "rotation_degrees:x", 120.0, 0.4)
	tween.tween_property(right_cannon, "rotation_degrees:x", 120.0, 0.4)
	
	# Spawn 4 mortar telegraph zones clustered around player's location
	var p_pos := target_player.global_position
	for i in range(4):
		var offset := Vector3(randf_range(-6.0, 6.0), 0, randf_range(-6.0, 6.0))
		var mortar := MORTAR_SCENE.new()
		get_parent().add_child(mortar)
		mortar.global_position = Vector3(p_pos.x + offset.x, 0.05, p_pos.z + offset.z)
		await get_tree().create_timer(0.2).timeout
		
	await get_tree().create_timer(0.8).timeout
	if is_instance_valid(self):
		var reset_tween := create_tween()
		reset_tween.tween_property(left_cannon, "rotation_degrees:x", 90.0, 0.3)
		reset_tween.tween_property(right_cannon, "rotation_degrees:x", 90.0, 0.3)

func take_damage_typed(amount: int, damage_type: String = "normal") -> void:
	if defeated_state or amount <= 0:
		return
		
	# Phase 2 Bastion Shield Interaction
	if phase == 2 and shield_active:
		if damage_type == "electric":
			# Goodshina Yellow Electric Strike: Instant EMP Shield Overload!
			telegraph_warning.emit("⚡ EMP OVERLOAD! SHIELD SHATTERED!", "stagger")
			_shatter_shield("emp")
			return
		elif damage_type == "tech":
			# Ella Tech Construct: 2x Shield Disruption
			shield_hp -= amount * 2.0
		else:
			# Normal weapon attacks absorb into shield
			shield_hp -= amount
			
		shield_state_changed.emit(true, maxf(0.0, shield_hp), shield_max)
		if shield_hp <= 0.0:
			_shatter_shield("damage")
		return
		
	# Vulnerability multiplier during stagger or Phase 3 meltdown
	var final_damage := float(amount)
	if staggered:
		final_damage *= 2.5
	elif phase == 3 and core_exposed:
		final_damage *= 3.0
	elif phase == 3:
		final_damage *= 1.4
		
	# one damage table (BQDamage): a percent of the Overlord's life, at most 8 % a hit
	final_damage = float(BQDamage.enemy_hit_points(final_damage, "overlord_vortex", max_health,
		float(max_health) / BQDamage.life_of("overlord_vortex")))
	health = maxi(0, health - int(final_damage))
	health_changed.emit(health, max_health)
	_flash_hit()
	_check_phase_transitions()
	
	if health == 0:
		_trigger_defeat()

func take_damage(amount: int) -> void:
	take_damage_typed(amount, "normal")

func apply_control(duration: float) -> void:
	# Ziking Telekinesis Ability Hook
	if phase == 2 and shield_active:
		telegraph_warning.emit("⚡ KINETIC OVERLOAD! BASTION SHIELD COLLAPSED!", "stagger")
		_shatter_shield("control")
	elif not staggered and not defeated_state:
		_stagger_boss(duration)

func _shatter_shield(_reason: String) -> void:
	shield_active = false
	shield_mesh.visible = false
	shield_state_changed.emit(false, 0.0, shield_max)
	_stagger_boss(6.0)

func _stagger_boss(duration: float) -> void:
	staggered = true
	core_exposed = true
	stagger_timer = duration
	core_vulnerable_changed.emit(true, duration)
	telegraph_warning.emit("⚡ STAGGERED! CORE EXPOSED (2.5x DAMAGE)!", "stagger")
	
	# Visual collapse to knee
	var tween := create_tween()
	tween.tween_property(chassis, "position:y", -0.8, 0.35)
	tween.tween_property(core_mat, "emission_energy_multiplier", 7.0, 0.2)

func _recover_from_stagger() -> void:
	staggered = false
	core_exposed = false
	core_vulnerable_changed.emit(false, 0.0)
	var tween := create_tween()
	tween.tween_property(chassis, "position:y", 0.0, 0.4)
	tween.tween_property(core_mat, "emission_energy_multiplier", 3.5, 0.2)
	
	# If still in Phase 2, shield reboots after 5 seconds
	if phase == 2:
		await get_tree().create_timer(5.0).timeout
		if phase == 2 and not defeated_state and is_instance_valid(self):
			_activate_bastion_shield()

func _check_phase_transitions() -> void:
	if phase == 1 and health <= 840:
		_enter_phase_2()
	elif phase == 2 and health <= 420:
		_enter_phase_3()

func _enter_phase_2() -> void:
	phase = 2
	phase_changed.emit(2, "BASTION SHIELD & DUAL PLASMA BARRAGE")
	_activate_bastion_shield()

func _activate_bastion_shield() -> void:
	shield_active = true
	shield_hp = shield_max
	shield_mesh.visible = true
	shield_state_changed.emit(true, shield_hp, shield_max)
	telegraph_warning.emit("⚡ BASTION SHIELD ACTIVE! BREAK WITH EMP OR CONTROL!", "shield")

func _enter_phase_3() -> void:
	phase = 3
	shield_active = false
	shield_mesh.visible = false
	shield_state_changed.emit(false, 0.0, shield_max)
	phase_changed.emit(3, "CORE MELTDOWN FRENZY")
	telegraph_warning.emit("🔥 CRITICAL OVERHEAT! CORE EXPOSED — MASSIVE DAMAGE WINDOW!", "overheat")
	core_exposed = true
	core_vulnerable_changed.emit(true, 999.0)
	core_mat.emission = Color(1.0, 0.8, 0.1)
	core_mat.emission_energy_multiplier = 6.0

func _flash_hit() -> void:
	var tween := create_tween()
	tween.tween_property(torso_mesh.material_override, "albedo_color", Color(0.8, 0.2, 0.2), 0.08)
	tween.tween_property(torso_mesh.material_override, "albedo_color", Color(0.08, 0.09, 0.12), 0.12)

func _trigger_defeat() -> void:
	_vplay("down", true)
	defeated_state = true
	velocity = Vector3.ZERO
	defeated.emit()
	
	# Give 600 XP reward to player progression
	var progression := get_tree().get_first_node_in_group("progression")
	if progression == null:
		var root := get_tree().current_scene
		if root != null:
			progression = root.get_node_or_null("ProgressionSystem")
	if progression != null and progression.has_method("add_xp"):
		progression.add_xp(600)
		
	# Spectacular defeat explosion tween
	var tween := create_tween()
	tween.tween_property(core_mesh, "scale", Vector3(2.5, 2.5, 2.5), 1.2)
	tween.tween_property(core_mat, "emission_energy_multiplier", 12.0, 1.2)
	tween.chain().tween_property(chassis, "scale", Vector3.ZERO, 0.4)
	tween.chain().tween_callback(queue_free)
