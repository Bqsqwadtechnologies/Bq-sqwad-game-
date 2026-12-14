extends CharacterBody3D

signal defeated

@export var enemy_type := "city_guard"
@export var patrol_radius := 7.0

var health := 100
var max_health := 100
var move_speed := 3.0
var damage := 10
var attack_range := 3.0
var detection_range := 24.0
## Melee enemies must actually reach the hero before hitting (attack_range is for ranged shots)
var melee_reach := 2.6
var behavior := "melee_pursuit"
var origin := Vector3.ZERO
var patrol_time := 0.0
var attack_cooldown := 0.0
var ranged_cooldown := 0.0
var defeated_state := false
var control_time_remaining := 0.0
var target: Node3D
var hit_flash_time := 0.0
## Ella's bodyguards (and her gunship) suppress attackers: slower, weaker hits, and some turn on the guard.
var suppressed_time := 0.0
## Last time this enemy hit Ella (msec) — her guards prioritise whoever is attacking her.
var last_hit_principal_ms := -100000

func _ready() -> void:
    origin = global_position
    var definition := BQEnemySystem.get_enemy_definition(enemy_type)
    if not definition.is_empty():
        max_health = int(definition.get("health", max_health))
        move_speed = float(definition.get("speed", move_speed))
        damage = int(definition.get("damage", damage))
        attack_range = float(definition.get("attack_range", attack_range))
        detection_range = float(definition.get("detection_range", detection_range))
        behavior = String(definition.get("behavior", behavior))
        if not behavior.contains("ranged"):
            melee_reach = minf(attack_range, 3.0)
    health = max_health
    BQEnemySystem.register_enemy(self)
    add_to_group("enemies")
    target = get_tree().get_first_node_in_group("player") as Node3D
    if target == null:
        target = get_tree().get_first_node_in_group("Player") as Node3D
    _style_visuals()
    _update_status_label()

func _physics_process(delta: float) -> void:
    if defeated_state:
        return
    attack_cooldown = max(0.0, attack_cooldown - delta)
    ranged_cooldown = max(0.0, ranged_cooldown - delta)
    hit_flash_time = max(0.0, hit_flash_time - delta)
    suppressed_time = max(0.0, suppressed_time - delta)
    if not is_instance_valid(target) or (not target.is_in_group("player") and (target.get("defeated_state") == true or not target.visible or suppressed_time <= 0.0)):
        target = get_tree().get_first_node_in_group("player") as Node3D

    if control_time_remaining > 0.0:
        control_time_remaining = max(0.0, control_time_remaining - delta)
        velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 4.0)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 4.0)
        _apply_gravity(delta)
        move_and_slide()
        return

    if _is_engaged():
        if behavior.contains("ranged"):
            _ranged_combat(delta)
        else:
            _pursue_target(delta)
    else:
        _patrol(delta)

const SPAWN_SAFE_RADIUS := 14.0
const LEASH_EXTRA := 10.0

## Chase only while the hero is near this enemy's post and outside the safe spawn area,
## so enemies don't follow the hero across the city or attack the moment he spawns.
func _is_engaged() -> bool:
    if target == null or not is_instance_valid(target):
        return false
    if target.get("defeated_state") == true:
        return false
    var abilities := target.get_node_or_null("AbilitySystem")
    if abilities != null and abilities.get("hidden") == true:
        return false
    if global_position.distance_to(target.global_position) > detection_range:
        return false
    if origin.distance_to(target.global_position) > detection_range + LEASH_EXTRA:
        return false
    var spawn = target.get("spawn_position")
    if spawn is Vector3 and Vector2(spawn.x, spawn.z).distance_to(Vector2(target.global_position.x, target.global_position.z)) < SPAWN_SAFE_RADIUS:
        return false
    return true

func _has_line_of_sight() -> bool:
    var space := get_world_3d().direct_space_state
    var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.2, target.global_position + Vector3.UP * 1.0)
    query.exclude = [get_rid()]
    if target is CollisionObject3D:
        query.exclude.append((target as CollisionObject3D).get_rid())
    return space.intersect_ray(query).is_empty()

func _pursue_target(delta: float) -> void:
    var direction := target.global_position - global_position
    direction.y = 0.0
    var distance := direction.length()
    if distance > 0.1:
        direction = direction.normalized()
    if distance > melee_reach:
        velocity.x = direction.x * move_speed * _speed_factor()
        velocity.z = direction.z * move_speed * _speed_factor()
        rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), min(1.0, delta * 7.0))
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 5.0)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 5.0)
        if attack_cooldown <= 0.0 and target.has_method("take_damage"):
            target.take_damage(_hit_damage(damage))
            _report_hit()
            attack_cooldown = 1.1
    _apply_gravity(delta)
    move_and_slide()

func _ranged_combat(delta: float) -> void:
    var offset := target.global_position - global_position
    offset.y = 0.0
    var distance := offset.length()
    if distance > attack_range * 0.9:
        var direction := offset.normalized()
        velocity.x = direction.x * move_speed * 0.65 * _speed_factor()
        velocity.z = direction.z * move_speed * 0.65 * _speed_factor()
    else:
        velocity.x = 0.0
        velocity.z = 0.0
    if distance > 0.1:
        rotation.y = lerp_angle(rotation.y, atan2(offset.x, offset.z), min(1.0, delta * 6.0))
    # Only shoot from inside attack range with a clear line of sight (it used to hit through walls from any distance)
    if ranged_cooldown <= 0.0 and distance <= attack_range and _has_line_of_sight() and target.has_method("take_damage"):
        target.take_damage(_hit_damage(max(1, damage - 2)))
        _report_hit()
        ranged_cooldown = 1.6
    _apply_gravity(delta)
    move_and_slide()

func _patrol(delta: float) -> void:
    patrol_time += delta
    var offset := Vector3(sin(patrol_time * 0.55) * patrol_radius, 0.0, cos(patrol_time * 0.4) * patrol_radius)
    var patrol_target := origin + offset
    var direction := patrol_target - global_position
    direction.y = 0.0
    if direction.length_squared() > 0.25:
        direction = direction.normalized()
        velocity.x = direction.x * move_speed * 0.55
        velocity.z = direction.z * move_speed * 0.55
        rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), min(1.0, delta * 5.0))
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 2.0)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 2.0)
    _apply_gravity(delta)
    move_and_slide()

func _apply_gravity(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= 18.0 * delta
    else:
        velocity.y = 0.0

func _speed_factor() -> float:
    return 0.45 if suppressed_time > 0.0 else 1.0

func _hit_damage(amount: int) -> int:
    return maxi(1, int(round(amount * (0.5 if suppressed_time > 0.0 else 1.0))))

func _report_hit() -> void:
    if is_instance_valid(target) and target.is_in_group("player"):
        last_hit_principal_ms = Time.get_ticks_msec()
        get_tree().call_group("bq_protectors", "on_principal_attacked", self)

## Hit by suppressing fire: weakened for `duration` seconds; may turn on whoever is shooting at it.
func apply_suppression(duration: float, source: Node3D = null) -> void:
    if defeated_state:
        return
    suppressed_time = maxf(suppressed_time, duration)
    if source != null and is_instance_valid(source) and randf() < 0.35:
        target = source

func is_suppressed() -> bool:
    return suppressed_time > 0.0

func apply_control(duration: float = 3.0) -> void:
    control_time_remaining = max(control_time_remaining, duration)

func take_damage(amount: int) -> void:
    if defeated_state or amount <= 0:
        return
    health = max(0, health - amount)
    hit_flash_time = 0.15
    var feel := get_node_or_null("/root/BQCombatFeel")
    if feel != null:
        feel.on_enemy_hit(self, amount)
    _update_status_label()
    if health == 0:
        defeated_state = true
        velocity = Vector3.ZERO
        BQEnemySystem.report_defeated(self)
        defeated.emit()
        queue_free()

func _style_visuals() -> void:
    var body := get_node_or_null("Body") as MeshInstance3D
    if body == null:
        return
    var material := StandardMaterial3D.new()
    var color := Color(0.55, 0.12, 0.14)
    if enemy_type == "street_drone":
        color = Color(0.25, 0.45, 0.55)
    elif enemy_type == "elite_guard":
        color = Color(0.42, 0.10, 0.55)
    elif enemy_type == "boss":
        color = Color(0.55, 0.25, 0.05)
    material.albedo_color = color
    material.roughness = 0.48
    body.material_override = material

func _update_status_label() -> void:
    var status := get_node_or_null("Status") as Label3D
    if status == null:
        return
    var definition := BQEnemySystem.get_enemy_definition(enemy_type)
    var title := String(definition.get("display_name", enemy_type)).to_upper()
    status.text = "%s  %d/%d" % [title, health, max_health]
