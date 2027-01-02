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

## --- Gang look & skills (real rigged GLB replaces the old capsule) ---
const GANG_MODELS := {
    "city_guard": ["thug_brawler_01", "thug_brawler_02", "thug_brawler_03"],
    "street_drone": ["thug_gunner_01", "thug_gunner_02"],
    "elite_guard": ["thug_rifle_01", "thug_rifle_02"],
    "boss": ["thug_boss_01"],
}
const GANG_DIR := "res://assets/cast/enemies/"
var model: Node3D
var anim: AnimationPlayer
var muzzle: Node3D
var model_id := ""
## One-shot action clip currently playing (attack, hurt, dodge...) and when it ends.
var action_clip := ""
var action_time := 0.0
var pending_hit_time := -1.0
var pending_hit_damage := 0
var pending_hit_reach := 0.0
var pending_hit_aoe := false
var combo_step := 0
var skill_cooldown := 2.5
var dash_time := 0.0
var dash_dir := Vector3.ZERO
var strafe_sign := 1.0
var burst_left := 0
var burst_timer := 0.0
var taunted := false
# tactics (BQTactics): cover, flanking, reaction time
var cover_point := Vector3.INF
var cover_time := 0.0
var in_cover := false
var peek_time := 0.0
var last_hurt_ms := -100000
var seen_time := 0.0
var _los := false
var _los_cd := 0.0
var _tactic_cd := 0.0
var _flank_cd := 0.0
var flank_ang := 0.0
var _stuck := 0.0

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
    # One damage table (BQDamage, career + live): life by enemy type from data/damage_table.json,
    # times the mission tier (BQLiveConfig): stronger enemies on higher tiers.
    if BQDamage.table()["life"].has(enemy_type):
        max_health = BQDamage.enemy_life(enemy_type, _tier_life())
    elif has_meta("tier_health"):
        max_health = int(round(max_health * float(get_meta("tier_health"))))
    if has_meta("tier_damage"):
        damage = int(round(damage * float(get_meta("tier_damage"))))
    health = max_health
    BQEnemySystem.register_enemy(self)
    add_to_group("enemies")
    target = get_tree().get_first_node_in_group("player") as Node3D
    if target == null:
        target = get_tree().get_first_node_in_group("Player") as Node3D
    _style_visuals()
    _update_status_label()
    strafe_sign = 1.0 if (get_instance_id() % 2) == 0 else -1.0

## PHONE-HANG FIX (25 Dec, tools/ai/profile_tier.gd): a Tier 48 match has 50-75 enemies and their AI was ~20 ms
## of every frame. FAR LOD: an enemy more than LOD_FAR from the hero that is not fighting thinks on 1 physics
## frame in LOD_EVERY (staggered by instance id, with the summed delta) and its animation runs at that rate too
## (AnimationPlayer in manual mode, advanced on its ticks). Anything close, hurt, dashing or stunned = every frame.
const LOD_FAR := 70.0
const LOD_EVERY := 4
var lod_far := false
var _lod_acc := 0.0
var _lod_frame := 0
var _lod_check := 0.0

func _lod_wants_far() -> bool:
    if not is_instance_valid(target) or detection_range >= LOD_FAR or dash_time > 0.0 or control_time_remaining > 0.0 or pending_hit_time >= 0.0 or hit_flash_time > 0.0:
        return false
    return global_position.distance_squared_to(target.global_position) > LOD_FAR * LOD_FAR

func _set_lod(far: bool) -> void:
    if far == lod_far:
        return
    lod_far = far
    _lod_acc = 0.0
    if anim != null and is_instance_valid(anim):
        anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if far else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

func _physics_process(delta: float) -> void:
    if defeated_state:
        if lod_far:
            _set_lod(false)
        return
    _lod_check -= delta
    if _lod_check <= 0.0 or (lod_far and hit_flash_time > 0.0):
        _lod_check = 0.4
        _set_lod(_lod_wants_far())
    if lod_far:
        _lod_acc += delta
        _lod_frame += 1
        if (_lod_frame + get_instance_id()) % LOD_EVERY != 0:
            return
        delta = minf(_lod_acc, 0.25)
        _lod_acc = 0.0
        if anim != null and is_instance_valid(anim):
            anim.advance(delta)
    attack_cooldown = max(0.0, attack_cooldown - delta)
    ranged_cooldown = max(0.0, ranged_cooldown - delta)
    hit_flash_time = max(0.0, hit_flash_time - delta)
    suppressed_time = max(0.0, suppressed_time - delta)
    skill_cooldown = max(0.0, skill_cooldown - delta)
    _tick_actions(delta)
    if not is_instance_valid(target) or (not target.is_in_group("player") and (target.get("defeated_state") == true or not target.visible or suppressed_time <= 0.0)):
        target = get_tree().get_first_node_in_group("player") as Node3D

    if control_time_remaining > 0.0:
        control_time_remaining = max(0.0, control_time_remaining - delta)
        velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 4.0)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 4.0)
        _apply_gravity(delta)
        move_and_slide()
        return

    if dash_time > 0.0:
        dash_time -= delta
        velocity.x = dash_dir.x * move_speed * 3.4
        velocity.z = dash_dir.z * move_speed * 3.4
        _apply_gravity(delta)
        move_and_slide()
        _drive_animation()
        return
    if BQSafeZone.contains(global_position, 2.0):
        # BQ HQ is a safe place: walk straight out, never fight here.
        _safe_time += delta
        var out := BQSafeZone.exit_dir(global_position).rotated(Vector3.UP, _safe_turn)
        velocity.x = out.x * move_speed
        velocity.z = out.z * move_speed
        rotation.y = lerp_angle(rotation.y, atan2(out.x, out.z), min(1.0, delta * 6.0))
        _apply_gravity(delta)
        var before := global_position
        move_and_slide()
        if before.distance_to(global_position) < move_speed * delta * 0.3:
            _safe_turn = wrapf(_safe_turn + 0.9, -PI, PI)   # blocked: try round the obstacle
        if _safe_time > 8.0:
            # still stuck inside: step off to the edge of the plaza
            var edge := BQSafeZone.CENTER + BQSafeZone.exit_dir(global_position) * (BQSafeZone.RADIUS + 4.0)
            global_position = Vector3(edge.x, global_position.y + 0.5, edge.z)
            _safe_time = 0.0
        _drive_animation()
        return
    _safe_time = 0.0
    _safe_turn = 0.0
    var engaged := _is_engaged()
    if engaged != is_in_group("bq_engaged"):
        if engaged:
            add_to_group("bq_engaged")
        else:
            remove_from_group("bq_engaged")
            cover_point = Vector3.INF
            in_cover = false
            seen_time = 0.0
    if engaged:
        if not taunted and model != null:
            taunted = true
            _play_action("taunt", 0.9)
        if behavior.contains("ranged"):
            _ranged_combat(delta)
        else:
            _pursue_target(delta)
    else:
        _patrol(delta)
    _drive_animation()

var _safe_time := 0.0
var _safe_turn := 0.0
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
    if BQSafeZone.contains(target.global_position):
        return false   # nobody is attacked inside BQ HQ
    var spawn = target.get("spawn_position")
    if spawn is Vector3 and Vector2(spawn.x, spawn.z).distance_to(Vector2(target.global_position.x, target.global_position.z)) < SPAWN_SAFE_RADIUS:
        return false
    return true

func _has_line_of_sight() -> bool:
    var space := get_world_3d().direct_space_state
    var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.2, target.global_position + Vector3.UP * 1.0)
    # NOTE: `query.exclude` returns a COPY, so append() on it did nothing: the ray always hit the hero himself
    # and gunmen thought they never had a clear shot (fixed Jan 2027). Build the list, then assign it.
    var ex: Array[RID] = [get_rid()]
    if target is CollisionObject3D:
        ex.append((target as CollisionObject3D).get_rid())
    query.exclude = ex
    return space.intersect_ray(query).is_empty()

func _pursue_target(delta: float) -> void:
    var direction := target.global_position - global_position
    direction.y = 0.0
    var distance := direction.length()
    if distance > 0.1:
        direction = direction.normalized()
    if model != null and skill_cooldown <= 0.0 and distance > melee_reach + 1.0 and distance < 9.0 and _is_busy() == false:
        # Skill: lunge / boss charge — close the gap fast and strike on arrival
        dash_dir = direction
        dash_time = 0.32 if enemy_type != "boss" else 0.45
        rotation.y = atan2(direction.x, direction.z)
        _play_action("lunge", 0.55)
        _queue_hit(0.3 if enemy_type != "boss" else 0.42, int(damage * 1.3), melee_reach + 1.2, false)
        skill_cooldown = 5.0 if enemy_type != "boss" else 4.0
        _apply_gravity(delta)
        move_and_slide()
        return
    # FLANK: squad members take their angle round the hero and come in from there
    _update_flank(delta)
    if flank_ang != 0.0 and distance < 40.0:
        var step := BQTactics.flank_step(global_position, target.global_position, flank_dir, 3.6)
        if step != Vector3.ZERO:
            direction = step
            distance = maxf(distance, melee_reach + 0.6)   # keep running, strike once on his side
    if distance > melee_reach:
        velocity.x = direction.x * move_speed * _speed_factor()
        velocity.z = direction.z * move_speed * _speed_factor()
        rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), min(1.0, delta * 7.0))
    else:
        velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 5.0)
        velocity.z = move_toward(velocity.z, 0.0, move_speed * delta * 5.0)
        if distance > 0.1:
            rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), min(1.0, delta * 10.0))
        if attack_cooldown <= 0.0 and target.has_method("take_damage"):
            if enemy_type == "boss" and skill_cooldown <= 0.0 and model != null:
                # Skill: spinning blade — hits everything around him, twice
                _play_action("spin", 0.9)
                _queue_hit(0.35, damage, 3.6, true)
                skill_cooldown = 6.0
                attack_cooldown = 1.3
            else:
                var combo: Array = ["slash", "slash2", "kick"] if enemy_type != "boss" else ["slash", "heavy_slash", "kick"]
                var clip: String = combo[combo_step % combo.size()]
                combo_step += 1
                var heavy := clip in ["heavy_slash", "kick"]
                _play_action(clip, 0.62 if not heavy else 0.8)
                _queue_hit(0.26 if not heavy else 0.4, damage if not heavy else int(damage * 1.25), melee_reach + 0.5, false)
                attack_cooldown = 1.1
    _apply_gravity(delta)
    move_and_slide()

## flank slot (BQTactics.flank_angle) re-checked every second; the world direction is fixed when the slot
## changes, so the enemy runs to one spot beside / behind the hero instead of circling forever
var flank_dir := Vector3.ZERO
func _update_flank(delta: float) -> void:
    _flank_cd -= delta
    if _flank_cd > 0.0:
        return
    var a := BQTactics.flank_angle(self, target)
    _flank_cd = 1.0 if a != 0.0 else 0.3
    if a != flank_ang or flank_dir == Vector3.ZERO:
        flank_ang = a
        var from_t := global_position - target.global_position
        from_t.y = 0.0
        flank_dir = (from_t.normalized() if from_t.length() > 0.1 else Vector3.BACK).rotated(Vector3.UP, a)

## line of sight to the target, re-checked 4 times a second (one ray)
func _los_now(delta: float) -> bool:
    _los_cd -= delta
    if _los_cd <= 0.0:
        _los_cd = 0.25
        _los = _has_line_of_sight()
    return _los

func _move_dir(dir: Vector3, mult: float) -> void:
    velocity.x = dir.x * move_speed * mult * _speed_factor()
    velocity.z = dir.z * move_speed * mult * _speed_factor()

func _ranged_combat(delta: float) -> void:
    var offset := target.global_position - global_position
    offset.y = 0.0
    var distance := offset.length()
    var s := BQTactics.skill(self)
    var los := _los_now(delta)
    seen_time = seen_time + delta if los else maxf(0.0, seen_time - delta * 0.5)
    _tactic_cd -= delta
    # COVER: just hit, reloading or badly hurt -> find a spot the hero cannot shoot into
    var pressed := Time.get_ticks_msec() - last_hurt_ms < 2500 or ranged_cooldown > 0.9 or health < max_health / 2
    if cover_point == Vector3.INF and pressed and _tactic_cd <= 0.0 and enemy_type != "street_drone" and distance < attack_range + 6.0:
        _tactic_cd = 1.5
        if randf() < BQTactics.cover_chance(s) and BQTactics.take_budget():
            cover_point = BQTactics.find_cover(self, target)
            cover_time = 0.0
            in_cover = false
            _stuck = 0.0
    if cover_point != Vector3.INF:
        cover_time += delta
        var to_c := cover_point - global_position
        to_c.y = 0.0
        if to_c.length() > 0.7 and not in_cover:
            _move_dir(to_c.normalized(), 1.1)
            if is_on_wall():
                _stuck += delta
        else:
            in_cover = true
            if ranged_cooldown <= 0.0 and not los:
                # PEEK: lean out sideways until the hero is in sight, then shoot
                peek_time += delta
                var side := Vector3(offset.z, 0.0, -offset.x).normalized() * strafe_sign
                _move_dir(side, 0.55)
                if peek_time > 2.2:
                    peek_time = 0.0
                    strafe_sign = -strafe_sign
            elif ranged_cooldown > 0.0 and (cover_point - global_position).length() > 0.5:
                _move_dir((cover_point - global_position).normalized(), 0.7)   # back behind cover after shooting
            else:
                velocity.x = 0.0
                velocity.z = 0.0
        if cover_time > 5.0 + 2.0 * s or distance > attack_range + 8.0 or _stuck > 0.8:
            cover_point = Vector3.INF   # break cover and push again
            in_cover = false
    elif distance > attack_range * 0.9 or (not los and distance > 4.0):
        # FLANK: approach on the squad's angle, not all down the same line
        _update_flank(delta)
        var direction := offset.normalized()
        if flank_ang != 0.0:
            var step := BQTactics.flank_step(global_position, target.global_position, flank_dir, attack_range * 0.7)
            if step != Vector3.ZERO:
                direction = step
        _move_dir(direction, 0.65)
    elif enemy_type == "street_drone" and distance > 0.1:
        # Skill: strafe sideways while shooting so he is harder to hit
        var side := Vector3(offset.z, 0.0, -offset.x).normalized() * strafe_sign
        velocity.x = side.x * move_speed * 0.45 * _speed_factor()
        velocity.z = side.z * move_speed * 0.45 * _speed_factor()
        if is_on_wall() or randf() < delta * 0.35:
            strafe_sign = -strafe_sign
    else:
        velocity.x = 0.0
        velocity.z = 0.0
    if burst_left > 0:
        burst_timer -= delta
        if burst_timer <= 0.0:
            burst_left -= 1
            burst_timer = 0.13
            _fire_shot(maxi(1, int((damage - 2) * 0.45)))
    if distance > 0.1:
        rotation.y = lerp_angle(rotation.y, atan2(offset.x, offset.z), min(1.0, delta * 6.0))
    # Only shoot from inside attack range with a clear line of sight (it used to hit through walls from any distance)
    if ranged_cooldown <= 0.0 and distance <= attack_range and seen_time >= BQTactics.reaction_time(s) and _has_line_of_sight() and target.has_method("take_damage"):
        if enemy_type == "elite_guard" and model != null:
            # Skill: three-round burst
            burst_left = 2 if s < 1.2 else 3
            burst_timer = 0.13
            _fire_shot(maxi(1, int((damage - 2) * 0.45)))
            ranged_cooldown = 2.0
        else:
            _fire_shot(max(1, damage - 2))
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

## OWNER RULE (19 Dec 2026): one enemy strike never takes more than 1/20 of a hero's health, so a hero
## survives at least 20 hits from any enemy or boss. Since 21 Dec the strike is a percent of the hero's
## life from the one damage table (BQDamage.enemy_on_hero_points), so tougher heroes last longer.
const HERO_HIT_SHARE := 0.05
static func hero_hit(victim: Node, amount: int) -> int:
    if victim != null and victim.is_in_group("player") and "max_health" in victim:
        return BQDamage.enemy_on_hero_points(victim, float(amount))
    return amount

func _tier_life() -> float:
    return float(get_meta("tier_health")) if has_meta("tier_health") else 1.0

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
    # one damage table: the hit is a percent of this enemy's life (bosses capped per hit)
    if BQDamage.table()["life"].has(enemy_type):
        amount = BQDamage.enemy_hit_points(float(amount), enemy_type, max_health, _tier_life())
    health = max(0, health - amount)
    hit_flash_time = 0.15
    last_hurt_ms = Time.get_ticks_msec()
    var feel := get_node_or_null("/root/BQCombatFeel")
    if feel != null:
        feel.on_enemy_hit(self, amount)
    _update_status_label()
    if health == 0:
        defeated_state = true
        velocity = Vector3.ZERO
        pending_hit_time = -1.0
        BQEnemySystem.report_defeated(self)
        defeated.emit()
        if model != null and anim != null and anim.has_animation("down") and is_inside_tree():
            # Fall down, then disappear — no more instant vanishing
            remove_from_group("enemies")
            collision_layer = 0
            collision_mask = 1
            var st := get_node_or_null("Status") as Node3D
            if st != null: st.visible = false
            anim.play("down", 0.1)
            get_tree().create_timer(2.6).timeout.connect(queue_free)
        else:
            queue_free()
        return
    if model != null and not _is_heavy_action():
        if enemy_type == "street_drone" and skill_cooldown <= 0.0 and randf() < 0.4:
            # Skill: dodge roll out of the line of fire
            _play_action("dodge_l" if strafe_sign < 0.0 else "dodge_r", 0.5)
            dash_dir = global_transform.basis.x * (-strafe_sign)
            dash_time = 0.18
            skill_cooldown = 3.0
        else:
            _play_action("hurt", 0.35)

func _style_visuals() -> void:
    var body := get_node_or_null("Body") as MeshInstance3D
    var choices: Array = GANG_MODELS.get(enemy_type, GANG_MODELS["city_guard"])
    model_id = String(choices[get_instance_id() % choices.size()])
    var path := GANG_DIR + model_id + ".glb"
    if has_meta("model_path") and ResourceLoader.exists(String(get_meta("model_path"))):
        path = String(get_meta("model_path"))   # Tier 48 police / army officers wear their own uniforms
    var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
    if packed == null:
        _style_capsule(body)
        return
    model = packed.instantiate() as Node3D
    model.name = "GangModel"
    # Capsule is 1.8 tall centred on the body origin: feet at -0.9
    model.position = Vector3(0.0, -0.9, 0.0)
    if enemy_type == "boss":
        model.scale = Vector3.ONE * 1.12
    add_child(model)
    if body != null:
        body.visible = false
    var players := model.find_children("*", "AnimationPlayer", true, false)
    if not players.is_empty():
        anim = players[0] as AnimationPlayer
        for clip in ["idle", "idle_armed", "walk", "walk_armed", "run", "run_armed", "fight_idle", "aim"]:
            if anim.has_animation(clip):
                anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
        _loop(_base_clip())
    var mz := model.find_child("Muzzle", true, false)
    if mz == null:
        mz = model.find_child("BladeTip", true, false)
    muzzle = mz as Node3D
    var status := get_node_or_null("Status") as Node3D
    if status != null:
        status.position.y = 1.35 if enemy_type != "boss" else 1.55

func _style_capsule(body: MeshInstance3D) -> void:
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

## ---------------- animation & skill helpers ----------------
func _is_busy() -> bool:
    return action_time > 0.0

func _is_heavy_action() -> bool:
    return action_time > 0.0 and action_clip in ["lunge", "spin", "heavy_slash", "kick", "dodge_l", "dodge_r"]

func _play_action(clip: String, duration: float) -> void:
    if anim == null or not anim.has_animation(clip):
        return
    action_clip = clip
    action_time = duration
    anim.play(clip, 0.08)
    anim.seek(0.0, true)

func _loop(clip: String) -> void:
    if anim == null or not anim.has_animation(clip):
        return
    if anim.current_animation != clip:
        anim.play(clip, 0.2)

func _base_clip() -> String:
    var armed := enemy_type != "city_guard" or model_id != ""
    return "idle_armed" if armed and anim != null and anim.has_animation("idle_armed") else "idle"

func _drive_animation() -> void:
    if anim == null or defeated_state or action_time > 0.0:
        return
    if control_time_remaining > 0.0:
        _loop("hurt" if anim.has_animation("hurt") else _base_clip())
        return
    var speed := Vector2(velocity.x, velocity.z).length()
    var engaged := _is_engaged()
    if speed > move_speed * 0.8:
        _loop("run_armed" if anim.has_animation("run_armed") else "run")
    elif speed > 0.4:
        _loop("walk_armed" if anim.has_animation("walk_armed") else "walk")
    elif engaged and behavior.contains("ranged"):
        _loop("aim")
    elif engaged:
        _loop("fight_idle")
    else:
        _loop(_base_clip())

func _queue_hit(delay: float, amount: int, reach: float, aoe: bool) -> void:
    if model == null:
        # No model (fallback capsule): hit at once, like before
        if is_instance_valid(target) and target.has_method("take_damage"):
            target.take_damage(hero_hit(target, _hit_damage(amount)))
            _report_hit()
        return
    pending_hit_time = delay
    pending_hit_damage = amount
    pending_hit_reach = reach
    pending_hit_aoe = aoe

func _tick_actions(delta: float) -> void:
    action_time = maxf(0.0, action_time - delta)
    if pending_hit_time < 0.0:
        return
    pending_hit_time -= delta
    if pending_hit_time > 0.0:
        return
    pending_hit_time = -1.0
    if not is_instance_valid(target) or not target.has_method("take_damage"):
        return
    var to := target.global_position - global_position
    to.y = 0.0
    # The blow only lands if the hero is really there — side-step it and it misses
    var in_front := pending_hit_aoe or to.length() < 0.6 or global_transform.basis.z.dot(to.normalized()) > 0.25
    var sfx := get_node_or_null("/root/BQSfx")
    if to.length() <= pending_hit_reach and in_front:
        target.take_damage(hero_hit(target, _hit_damage(pending_hit_damage)))
        _report_hit()
        if sfx != null:
            if model_id.begins_with("thug_brawler_01") or model_id == "thug_boss_01":
                sfx.sword_swing(global_position, true)
            sfx.melee_swing(global_position, true)
        if pending_hit_aoe and enemy_type == "boss":
            pending_hit_aoe = false
            _queue_hit(0.3, int(pending_hit_damage * 0.7), pending_hit_reach, false)
    elif sfx != null:
        sfx.melee_swing(global_position, false)

func _fire_shot(amount: int) -> void:
    if not is_instance_valid(target):
        return
    if anim != null and anim.has_animation("fire") and action_time <= 0.0:
        _play_action("fire", 0.18)
    var from := global_position + Vector3.UP * 0.55 + (global_transform.basis.z * 0.5)
    if muzzle != null and is_instance_valid(muzzle):
        from = muzzle.global_position
    var to := target.global_position + Vector3.UP * 0.9
    # AIM SPREAD (BQTactics): worse at range and against a moving hero, tighter on Hard / high tiers
    var tv = target.get("velocity")
    var tspeed: float = Vector2(tv.x, tv.z).length() if tv is Vector3 else 0.0
    var spread := BQTactics.aim_spread(BQTactics.skill(self), from.distance_to(to), tspeed)
    var ang := randf() * TAU
    var rr := sqrt(randf()) * spread
    var right := (to - from).cross(Vector3.UP).normalized()
    to += right * cos(ang) * rr + Vector3.UP * sin(ang) * rr * 0.6
    var sfx := get_node_or_null("/root/BQSfx")
    if sfx != null:
        sfx.weapon_fired("Rifle" if enemy_type == "elite_guard" else "Pistol", from)
    # A real bullet: hits the first person in the line of fire (a bodyguard stepping in front takes it),
    # a wall stops it, other gang members are passed by.
    var victim := BQTeams.bullet(self, from, to, attack_range + 4.0)
    _spawn_tracer(from, (victim as Node3D).global_position + Vector3.UP * 1.0 if victim is Node3D else to)
    if victim != null:
        BQTeams.hurt(victim, hero_hit(victim, _hit_damage(amount)))
        if victim == target:
            _report_hit()

func _spawn_tracer(from: Vector3, to: Vector3) -> void:
    if not is_inside_tree():
        return
    var dist := from.distance_to(to)
    if dist < 0.2:
        return
    var tr := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = Vector3(0.025, 0.025, dist)
    tr.mesh = bm
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = Color(1.0, 0.82, 0.45)
    mat.emission_enabled = true
    mat.emission = Color(1.0, 0.7, 0.3)
    tr.material_override = mat
    var host: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
    host.add_child(tr)
    tr.look_at_from_position((from + to) * 0.5, to, Vector3.UP)
    var flash := OmniLight3D.new()
    flash.light_color = Color(1.0, 0.75, 0.4)
    flash.light_energy = 3.0
    flash.omni_range = 3.0
    tr.add_child(flash)
    flash.position = Vector3(0, 0, dist * 0.5)
    get_tree().create_timer(0.06).timeout.connect(tr.queue_free)

func _update_status_label() -> void:
    var status := get_node_or_null("Status") as Label3D
    if status == null:
        return
    var definition := BQEnemySystem.get_enemy_definition(enemy_type)
    var title := String(definition.get("display_name", enemy_type)).to_upper()
    status.text = title   # life is shown by the bar above the head (BQOverheadHealth)
