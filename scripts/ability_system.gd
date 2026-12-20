extends Node
class_name BQAbilitySystem

signal ability_used(ability_name: String)
signal power_state_changed(state_name: String, enabled: bool)
signal cooldown_changed(slot: String, remaining: float, duration: float)
signal weapon_changed(weapon_name: String)
signal speed_mode_changed(active: bool)

@export var primary_cooldown := 1.0
@export var secondary_cooldown := 2.5
@export var fire_cooldown := 0.25
@export var ultimate_cooldown := 6.0
@export var fire_range := 40.0
@export var fire_damage := 22

var primary_ready := true
var secondary_ready := true
var fire_ready := true
var ultimate_ready := true
var invulnerable := false
var hidden := false
var flying := false

## Super speed: EP's Speed Burst and Star's Enhanced Speed keep the hero fast for a while and can be re-triggered any time.
@export var speed_mode_duration := 6.0
@export var speed_mode_multiplier := 2.1
var speed_mode_timer := 0.0

## Weapons: every hero carries a sidearm plus their own gear; WEAPON (T, or 1-3) switches, FIRE uses the selected one.
const WEAPON_STATS := {
    "Sidearm": {"damage": 18, "cooldown": 0.22, "range": 40.0, "color": Color(1.0, 0.62, 0.15), "melee": false},
    "Advanced Sidearm": {"damage": 24, "cooldown": 0.2, "range": 45.0, "color": Color(0.35, 0.75, 1.0), "melee": false},
    "Advanced Heavy Weapon": {"damage": 46, "cooldown": 0.75, "range": 60.0, "color": Color(1.0, 0.35, 0.15), "melee": false},
    "Established Firearm Equipment": {"damage": 16, "cooldown": 0.11, "range": 50.0, "color": Color(0.25, 0.7, 1.0), "melee": false},
    "Glove Blades": {"damage": 36, "cooldown": 0.32, "range": 4.5, "color": Color(0.3, 0.8, 1.0), "melee": true},
    "Twin Blades": {"damage": 34, "cooldown": 0.3, "range": 4.5, "color": Color(1.0, 0.3, 0.7), "melee": true},
    "Hand Energy": {"damage": 26, "cooldown": 0.28, "range": 38.0, "color": Color(1.0, 0.3, 0.75), "melee": false},
    "Established Equipment": {"damage": 22, "cooldown": 0.25, "range": 42.0, "color": Color(1.0, 0.85, 0.15), "melee": false},
    "Established Tech Equipment": {"damage": 24, "cooldown": 0.3, "range": 44.0, "color": Color(0.2, 0.9, 1.0), "melee": false},
    # Ella's STORE weapons (BQEllaCatalog) — appear on her weapon wheel once bought
    "Pulse Pistol": {"damage": 26, "cooldown": 0.2, "range": 46.0, "color": Color(0.2, 1.0, 0.5), "melee": false},
    "Arc SMG": {"damage": 14, "cooldown": 0.08, "range": 40.0, "color": Color(0.3, 0.8, 1.0), "melee": false},
    "Rail Carbine": {"damage": 40, "cooldown": 0.42, "range": 70.0, "color": Color(0.6, 0.9, 1.0), "melee": false},
    "Plasma Shotgun": {"damage": 55, "cooldown": 0.7, "range": 16.0, "color": Color(1.0, 0.45, 0.2), "melee": false},
    "EMP Launcher": {"damage": 48, "cooldown": 0.9, "range": 50.0, "color": Color(0.4, 0.6, 1.0), "melee": false},
    "Nano Sniper": {"damage": 90, "cooldown": 1.3, "range": 110.0, "color": Color(0.9, 0.3, 1.0), "melee": false},
    # Ziking's own sword: steel-ash blade with a BQ-blue fuller. FIRE swings it: cut, cut, then a spin slash that hits everyone around him.
    "Ash Steel Sword": {"damage": 38, "cooldown": 0.34, "range": 3.8, "color": Color(0.62, 0.72, 0.85), "melee": true},
    # Every hero carries a rifle and a scoped sniper (SCOPE / V zooms in, FIRE hits the crosshair)
    "BQ Rifle": {"damage": 20, "cooldown": 0.12, "range": 60.0, "color": Color(1.0, 0.8, 0.35), "melee": false},
    "BQ Sniper": {"damage": 120, "cooldown": 1.25, "range": 160.0, "color": Color(0.85, 0.95, 1.0), "melee": false, "scope": true},
    # Own swords for the heroes that had none (same cut, cut, spin combo as Ziking's)
    "Tech Saber": {"damage": 34, "cooldown": 0.32, "range": 3.8, "color": Color(0.2, 1.0, 0.55), "melee": true},
    "Volt Katana": {"damage": 36, "cooldown": 0.33, "range": 3.9, "color": Color(1.0, 0.85, 0.2), "melee": true}
}
const HERO_SWORDS := {"ella": "Tech Saber", "goodshina": "Volt Katana"}
const SHARED_GUNS := ["BQ Rifle", "BQ Sniper"]
const SWORD_WEAPON := "Ash Steel Sword"
const SWORD_COMBO_WINDOW := 1.3     # seconds after a cut that the next press continues the combo
const SWORD_HEAVY_DAMAGE := 62
const SWORD_HEAVY_RADIUS := 3.6
var sword_combo := 0
var _last_sword_msec := -100000
var weapon_index := 0
var _weapons_for: String = ""

func _ready() -> void:
    _ensure_input("weapon_next", [KEY_T])
    _ensure_input("weapon_1", [KEY_1])
    _ensure_input("weapon_2", [KEY_2])
    _ensure_input("weapon_3", [KEY_3])
    _ensure_input("descend", [KEY_Z])
    var system := get_character_system()
    if system != null:
        system.character_changed.connect(func(_c): _on_hero_changed())

static func _ensure_input(action: String, keys: Array) -> void:
    if InputMap.has_action(action):
        return
    InputMap.add_action(action)
    for k in keys:
        var ev := InputEventKey.new()
        ev.physical_keycode = k
        InputMap.action_add_event(action, ev)

func _on_hero_changed() -> void:
    _sfx("hero_selected", [_active_id()])
    weapon_index = 0
    if flying:
        _set_flying(false)
    speed_mode_timer = 0.0
    speed_mode_changed.emit(false)
    BQEPFX.clear_all(get_player())
    if hidden:
        _end_disappearance(false)
    weapon_changed.emit(current_weapon())

func ep_kit() -> Node:
    var kit: Node = get_parent().get_node_or_null("EPKit") if get_parent() != null else null
    return kit if kit != null and kit.has_method("weapon_names") else null

func get_weapons() -> Array:
    # EP's weapons come from his kit: Fists, Electric Blades and every gun bought in EP STORE.
    var kit := ep_kit()
    if kit != null and _active_id() == "ep":
        var ep_list: Array = kit.weapon_names()
        for g in SHARED_GUNS:
            if not ep_list.has(g):
                ep_list.append(g)
        return ep_list
    var system := get_character_system()
    var out: Array = []
    if system != null:
        for w in system.get_active_character().get("weapon_types", []):
            if WEAPON_STATS.has(String(w)) and not out.has(String(w)):
                out.append(String(w))
    if _active_id() == "ella":
        var state := get_node_or_null("/root/BQGameState")
        if state != null and state.has_method("owned_weapons"):
            for w in state.owned_weapons():
                if not out.has(String(w)):
                    out.append(String(w))
    if _active_id() == "ziking":
        out = _ziking_weapons(out)
    if _active_id() == "star":
        if not out.has("Hand Energy"):
            out.insert(0, "Hand Energy")
        # STAR STORE: her equipped sword sits right after Hand Energy
        var st := get_node_or_null("/root/BQGameState")
        if st != null and st.has_method("st_owned_sword_names"):
            var at := 1
            for sw in st.st_owned_sword_names():
                if not out.has(sw):
                    out.insert(at, sw)
                    at += 1
    if HERO_SWORDS.has(_active_id()) and not out.has(HERO_SWORDS[_active_id()]):
        out.insert(mini(1, out.size()), HERO_SWORDS[_active_id()])
    if not out.has("Sidearm") and not out.has("Advanced Sidearm"):
        out.append("Sidearm")
    for g in SHARED_GUNS:
        if not out.has(g):
            out.append(g)
    return out

## Ziking: his equipped ZIKING STORE sword takes the sword slot; bought guns join the wheel.
func _ziking_weapons(base: Array) -> Array:
    var state := get_node_or_null("/root/BQGameState")
    if state == null or not state.has_method("zk_equipped_id"):
        return base
    var sword := BQZikingCatalog.find(state.zk_equipped_id("sword"))
    var out: Array = []
    for w in base:
        if String(w) == SWORD_WEAPON and not sword.is_empty():
            out.append(String(sword["name"]))
        else:
            out.append(w)
    for g in state.zk_owned_guns():
        if not out.has(g):
            out.append(g)
    return out

## True for Ziking's swords and Star's STAR STORE swords: FIRE runs the cut, cut, spin combo.
static func is_ziking_sword(weapon_name: String) -> bool:
    return weapon_name == SWORD_WEAPON or HERO_SWORDS.values().has(weapon_name) or not BQZikingCatalog.sword_by_name(weapon_name).is_empty() \
        or not BQStarCatalog.sword_by_name(weapon_name).is_empty()

func weapon_stats(weapon_name: String) -> Dictionary:
    if WEAPON_STATS.has(weapon_name):
        return WEAPON_STATS[weapon_name]
    var zk := BQZikingCatalog.weapon_stats(weapon_name)
    if not zk.is_empty():
        return zk
    var ss := BQStarCatalog.sword_by_name(weapon_name)
    if not ss.is_empty():
        return {"damage": int(ss["damage"]), "cooldown": float(ss["cooldown"]), "range": float(ss["range"]), "color": ss["glow"], "melee": true}
    return WEAPON_STATS["Sidearm"]

func _ziking_aura_on() -> bool:
    var state := get_node_or_null("/root/BQGameState")
    return _active_id() == "ziking" and state != null and state.has_method("zk_owns") and state.zk_owns("power_commanders_aura")

func current_weapon() -> String:
    var list := get_weapons()
    return String(list[clampi(weapon_index, 0, list.size() - 1)]) if not list.is_empty() else "Sidearm"

func select_weapon(index: int) -> void:
    var list := get_weapons()
    if list.is_empty():
        return
    weapon_index = posmod(index, list.size())
    weapon_changed.emit(current_weapon())
    ability_used.emit("Weapon: " + current_weapon())

func cycle_weapon() -> void:
    select_weapon(weapon_index + 1)

func is_speed_mode() -> bool:
    return speed_mode_timer > 0.0

func speed_multiplier() -> float:
    if speed_mode_timer <= 0.0:
        return 1.0
    var kit := ep_kit()
    if kit != null and _active_id() == "ep":
        return kit.speed_multiplier()
    return speed_mode_multiplier

func start_speed_mode(label: String) -> void:
    var was := speed_mode_timer > 0.0
    speed_mode_timer = speed_mode_duration
    var player := get_player()
    if player != null:
        if _active_id() == "star":
            BQStarFX.speed_trail(player, speed_mode_duration)
        elif _active_id() == "ep":
            BQEPFX.speed_trail(player, 600.0)   # held SPEED can outlast the timer; cleared when speed ends
        else:
            _spawn_power_fx(player, Color(0.2, 0.55, 1.0), 0.9)
        if player.has_method("burst_forward"):
            player.burst_forward(22.0, 0.25)
    if not was:
        speed_mode_changed.emit(true)
    ability_used.emit(label)

func _physics_process(delta: float) -> void:
    _update_drones(delta)
    if disappear_timer > 0.0:
        disappear_timer -= delta
        if disappear_timer <= 0.0:
            _end_disappearance(true)
    if speed_mode_timer > 0.0:
        speed_mode_timer -= delta
        if speed_mode_timer <= 0.0:
            speed_mode_changed.emit(false)
            BQEPFX.clear_all(get_player())
    if Input.is_action_just_pressed("weapon_next"):
        cycle_weapon()
    for i in 3:
        if Input.is_action_just_pressed("weapon_%d" % (i + 1)):
            select_weapon(i)
    # EP: holding SPEED keeps super speed running; letting go ends it shortly after.
    if _active_id() == "ep" and Input.is_action_pressed("ability_secondary") and speed_mode_timer > 0.0:
        speed_mode_timer = maxf(speed_mode_timer, 0.35)
    elif _active_id() == "ep" and Input.is_action_just_released("ability_secondary") and speed_mode_timer > 0.35:
        speed_mode_timer = 0.35
    if Input.is_action_just_pressed("sprint") and _active_id() == "star":
        start_speed_mode("Enhanced Speed")
    if Input.is_action_just_pressed("ability_primary") and primary_ready:
        use_primary()
    if Input.is_action_just_pressed("ability_secondary") and secondary_ready:
        use_secondary()
    if Input.is_action_pressed("fire") and fire_ready:
        use_fire()
    if Input.is_action_just_pressed("ability_ultimate") and ultimate_ready:
        use_ultimate()

func get_character_system() -> BQCharacterSystem:
    return get_parent().get_node_or_null("CharacterSystem") as BQCharacterSystem

func get_player() -> CharacterBody3D:
    return get_parent() as CharacterBody3D

func use_primary() -> void:
    if not primary_ready:
        return
    var system := get_character_system()
    var player := get_player()
    if system == null or player == null:
        return
    var character := system.get_active_character()
    var id := String(character.get("id", "ziking"))
    match id:
        "ziking": _control_target(player, 5.5)
        "goodshina": _yellow_electric_strike(player, BQGoodshinaCatalog.strike_damage(gs_level("gs_up_volt")))
        "star":
            # crowded (3+ enemies within 8 m): Energy Burst hits them all; otherwise an aimed Hand Energy shot
            if _targets_in_radius(player, 8.0).size() >= 3:
                _energy_burst(player, 40)
            else:
                _hand_energy(player, 48)
        "ella": _tech_construct(player, 42)
        "ep":
            var kit := ep_kit()
            if kit != null:
                if not kit.blade_storm():
                    return
            else:
                _blade_shot(player, 50)
    _sfx("hero_power", [id, 0, player.global_position + Vector3.UP])
    _start_cooldown("primary", primary_cooldown)

func use_secondary() -> void:
    # Goodshina can always reappear at once, even while the button is cooling down.
    if hidden and _active_id() == "goodshina":
        _end_disappearance(true)
        return
    if not secondary_ready:
        return
    var system := get_character_system()
    var player := get_player()
    if system == null or player == null:
        return
    var character := system.get_active_character()
    var id := String(character.get("id", "ziking"))
    match id:
        "ziking": _control_guard()
        "goodshina": _toggle_disappearance(player)
        "star": _toggle_flight()
        "ella": _ring_teleport(player)
        "ep": _speed_burst(player)
    _sfx("hero_power", [id, 1, player.global_position + Vector3.UP])
    # EP's super speed can be re-triggered quickly so he keeps running fast.
    _start_cooldown("secondary", 0.5 if id == "ep" else (0.8 if id in ["star", "goodshina"] else secondary_cooldown))

const ULTIMATE_NAMES := {
    "ep": "Electric Surge",
    "ziking": "Command Shockwave",
    "goodshina": "Thunder Storm",
    "star": "Star Nova",
    "ella": "Tech Overdrive"
}

static func ultimate_name_for(id: String) -> String:
    return String(ULTIMATE_NAMES.get(id, "Hero Surge"))

func _active_id() -> String:
    var system := get_character_system()
    if system == null:
        return "ziking"
    return String(system.get_active_character().get("id", "ziking"))

## FIRE: uses the selected weapon (hold to keep firing). Blades strike close; guns and hand energy shoot straight ahead.
func use_fire() -> void:
    if not fire_ready:
        return
    var player := get_player()
    if player == null:
        return
    var kit := ep_kit()
    if kit != null and _active_id() == "ep":
        _sfx("melee_swing", [player.global_position + Vector3.UP, false])
        _start_cooldown("fire", kit.fire())
        return
    var weapon := current_weapon()
    var stats: Dictionary = weapon_stats(weapon)
    var damage := int(stats["damage"])
    var reach := float(stats["range"])
    var color: Color = stats["color"]
    var forward := player.global_transform.basis.z
    forward.y = 0.0
    forward = forward.normalized()
    var hit_enemy := false
    if is_ziking_sword(weapon):
        if _ziking_aura_on():
            damage = int(round(damage * BQZikingCatalog.AURA_SWORD_BONUS))
        var star_kit := get_parent().get_node_or_null("StarKit")
        if _active_id() == "star" and star_kit != null and star_kit.has_method("sword_damage_multiplier"):
            damage = int(round(damage * star_kit.sword_damage_multiplier()))
        _sfx("sword_swing", [player.global_position + Vector3.UP, sword_combo >= 2])
        _sword_swing(player, forward, damage, reach, color)
        _start_cooldown("fire", float(stats["cooldown"]))
        return
    if bool(stats["melee"]):
        var target := _auto_aim_target(player, forward)
        if target != null and target.global_position.distance_to(player.global_position) <= reach + 1.0:
            _deal(target, damage, "blade")
            hit_enemy = true
        _spawn_slash(player, color)
        _sfx("melee_swing", [player.global_position + Vector3.UP, hit_enemy])
        ability_used.emit(weapon if hit_enemy else weapon + " — miss")
        _start_cooldown("fire", float(stats["cooldown"]))
        return
    var origin := player.global_position + Vector3.UP * 1.3 + forward * 0.6
    var target_point := origin + forward * reach
    var scope := get_parent().get_node_or_null("SniperScope")
    var scoped := scope != null and bool(scope.get("scoped")) and bool(stats.get("scope", false))
    if scoped:
        # scoped shot goes exactly where the crosshair is
        var ray: Array = scope.aim_ray()
        origin = ray[0]
        target_point = origin + (ray[1] as Vector3) * reach
    var query := PhysicsRayQueryParameters3D.create(origin, target_point)
    query.exclude = [player.get_rid()]
    var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
    var end_point := target_point
    if not hit.is_empty():
        end_point = hit.position
        var collider := hit.collider as Node
        if collider == null or not collider.has_method("take_damage"):
            collider = _auto_aim_target(player, forward)
        if collider != null and collider.has_method("take_damage"):
            _deal(collider, damage, "ballistic")
            hit_enemy = true
    elif not scoped:
        var assist := _auto_aim_target(player, forward)
        if assist != null:
            end_point = assist.global_position + Vector3.UP
            _deal(assist, damage, "ballistic")
            hit_enemy = true
    _sfx("weapon_fired", [weapon, origin])
    var arsenal := get_parent().get_node_or_null("HeroArsenal")
    if arsenal != null and arsenal.has_method("show_basic_gun"):
        arsenal.show_basic_gun()   # the gun is really in the hand when the hero shoots
    _spawn_tracer(origin, end_point, color)
    ability_used.emit("Fire" if hit_enemy else "Fire — miss")
    _start_cooldown("fire", float(stats["cooldown"]))

## Ziking's sword: presses within SWORD_COMBO_WINDOW chain cut 1, cut 2, then a heavy spin slash around him.
func is_sword_drawn() -> bool:
    return is_ziking_sword(current_weapon())

func _sword_swing(player: CharacterBody3D, forward: Vector3, damage: int, reach: float, color: Color) -> void:
    var now := Time.get_ticks_msec()
    if now - _last_sword_msec > int(SWORD_COMBO_WINDOW * 1000.0):
        sword_combo = 0
    _last_sword_msec = now
    sword_combo += 1
    if sword_combo >= 3:
        sword_combo = 0
        var hits := 0
        # the heavy spin scales with the sword: Ash Steel (38) gives the original 62
        var heavy := maxi(SWORD_HEAVY_DAMAGE, int(round(damage * 1.63)))
        for t in _targets_in_radius(player, SWORD_HEAVY_RADIUS):
            _deal(t, heavy, "blade")
            hits += 1
        _spawn_power_fx(player, color, 1.6)
        _spawn_power_fx(player, Color(0.15, 0.55, 1.0), 0.9)
        _start_cooldown("fire", 0.7)
        ability_used.emit("Sword Heavy" if hits > 0 else "Sword Heavy — miss")
        return
    var target := _auto_aim_target(player, forward)
    if target == null:
        # close enemies slightly off the aim line still get cut
        for t in _targets_in_radius(player, reach + 0.5):
            var off: Vector3 = t.global_position - player.global_position
            off.y = 0.0
            if off.length() > 0.1 and forward.dot(off.normalized()) > 0.5:
                target = t
                break
    var hit := target != null and target.global_position.distance_to(player.global_position) <= reach + 1.0
    if hit:
        _deal(target, damage, "blade")
    _spawn_slash(player, color)
    ability_used.emit("Sword Cut" if hit else "Sword Cut — miss")

func _spawn_slash(player: CharacterBody3D, color: Color) -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var arc := MeshInstance3D.new()
    var mesh := TorusMesh.new()
    mesh.inner_radius = 1.1
    mesh.outer_radius = 1.25
    arc.mesh = mesh
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    mat.emission_enabled = true
    mat.emission = color
    mat.emission_energy_multiplier = 4.0
    arc.material_override = mat
    scene.add_child(arc)
    arc.global_position = player.global_position + Vector3.UP * 1.1 + player.global_transform.basis.z * 1.2
    arc.rotation = Vector3(0.0, player.rotation.y, deg_to_rad(20))
    var tw := arc.create_tween()
    tw.set_parallel(true)
    tw.tween_property(arc, "scale", Vector3.ONE * 1.6, 0.15)
    tw.tween_property(arc, "transparency", 1.0, 0.18)
    tw.chain().tween_callback(arc.queue_free)

## Star — Hand Energy: a pink energy blast from both palms at the nearest enemy ahead, bursting on impact.
func _hand_energy(player: CharacterBody3D, damage: int) -> void:
    var forward := player.global_transform.basis.z
    forward.y = 0.0
    forward = forward.normalized()
    var origin := player.global_position + Vector3.UP * 1.25 + forward * 0.5
    var end_point := origin + forward * 30.0
    var target := _auto_aim_target(player, forward)
    if target != null and target.global_position.distance_to(player.global_position) < 30.0:
        end_point = target.global_position + Vector3.UP
    else:
        var query := PhysicsRayQueryParameters3D.create(origin, end_point)
        query.exclude = [player.get_rid()]
        var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
        if not hit.is_empty():
            end_point = hit.position
    BQStarFX.hand_energy(player, end_point)   # both hands flare, twin curving bolts, burst on impact
    # burst on impact
    var space_state := player.get_world_3d().direct_space_state
    var sphere := SphereShape3D.new()
    sphere.radius = 3.0
    var q := PhysicsShapeQueryParameters3D.new()
    q.shape = sphere
    q.transform = Transform3D(Basis.IDENTITY, end_point)
    q.exclude = [player]
    for h in space_state.intersect_shape(q, 24):
        var c := h.get("collider") as Node
        if c != null and c.has_method("take_damage"):
            _deal(c, damage, "energy")
    ability_used.emit("Energy Burst")

func _spawn_fx_at(point: Vector3, color: Color, scale_amount: float) -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var fx := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.35
    mesh.height = 0.7
    fx.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.emission_enabled = true
    material.emission = color
    material.emission_energy_multiplier = 4.0
    fx.material_override = material
    scene.add_child(fx)
    fx.global_position = point
    fx.scale = Vector3.ONE * scale_amount
    var tween := fx.create_tween()
    tween.set_parallel(true)
    tween.tween_property(fx, "scale", Vector3.ONE * scale_amount * 2.8, 0.25)
    tween.tween_property(fx, "transparency", 1.0, 0.3)
    tween.chain().tween_callback(fx.queue_free)

## ULTIMATE: hero signature move. EP = Electric Surge.
func use_ultimate() -> void:
    if not ultimate_ready:
        return
    var player := get_player()
    if player == null:
        return
    var id := _active_id()
    var kit := ep_kit()
    if id == "ep" and kit != null and not kit.can_surge():
        return
    match id:
        "ep":
            BQEPFX.surge(player, 9.0, _targets_in_radius(player, 9.0))
            _area_damage(player, 70, 9.0, "electric")
            if kit != null:
                kit.surge_extra()
            _spawn_power_fx(player, Color(0.25, 0.75, 1.0), 2.4)
            _spawn_power_fx(player, Color(0.85, 0.95, 1.0), 1.4)
        "ziking":
            _area_damage(player, 60, 8.0, "kinetic")
            for t in _targets_in_radius(player, 8.0):
                if t.has_method("apply_control"):
                    t.apply_control(2.5)
            _spawn_power_fx(player, Color(0.55, 0.6, 0.66), 2.2)
            _spawn_power_fx(player, Color(0.15, 0.55, 1.0), 1.2)
        "goodshina":
            _thunder_storm(player)
        "ella":
            _tech_overdrive(player)
        "star":
            _area_damage(player, 75, 10.0, "energy")
            BQStarFX.star_nova(player, 10.0)
        _:
            _area_damage(player, 55, 8.0, "energy")
            _spawn_power_fx(player, Color(1.0, 0.8, 0.2), 2.0)
    _sfx("hero_power", [id, 2, player.global_position + Vector3.UP])
    ability_used.emit(ultimate_name_for(id))
    _start_cooldown("ultimate", ultimate_cooldown)

func _deal(target: Node, damage: int, damage_type: String) -> void:
    if not BQTeams.can_hurt(get_parent(), target):
        return   # own side (Ella's guards, teammates) is never hurt by the hero
    # Goodshina striking from Disappearance lands an ambush hit for 50% more damage, then she reappears.
    if hidden and _active_id() == "goodshina":
        damage = int(damage * BQGoodshinaCatalog.ambush_multiplier(gs_level("gs_up_vanish")))
        _end_disappearance(true)
    var arsenal := get_parent().get_node_or_null("HeroArsenal") if get_parent() != null else null
    if arsenal != null and arsenal.has_method("damage_multiplier"):
        damage = int(damage * arsenal.damage_multiplier())   # Command Blade / Overdrive Cannon team buff
    damage = int(round(damage * BQHeroPower.ratio(_active_id())))   # hero deadliness ladder (Ziking 1 … Ella 24)
    if target is Node3D:
        _sfx("hit", [(target as Node3D).global_position + Vector3.UP, damage_type])
    if target.has_method("take_damage_typed"):
        target.take_damage_typed(damage, damage_type)
    else:
        target.take_damage(damage)
    var state := get_node_or_null("/root/BQGameState")
    if state != null and state.has_method("register_damage"):
        state.register_damage(damage)

func _targets_in_radius(player: CharacterBody3D, radius: float) -> Array:
    var space_state := player.get_world_3d().direct_space_state
    var sphere := SphereShape3D.new()
    sphere.radius = radius
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = sphere
    query.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP)
    query.exclude = [player]
    var out: Array = []
    for hit in space_state.intersect_shape(query, 256):
        var c := hit.get("collider") as Node3D
        if c != null and c.has_method("take_damage") and not out.has(c):
            out.append(c)
    # The live city is full of buses, people and props: the physics query can fill up with them
    # before it reaches an enemy, so enemies are also looked up directly.
    var centre := player.global_position + Vector3.UP
    for e in get_tree().get_nodes_in_group("enemies"):
        var n := e as Node3D
        if n != null and n != player and n.has_method("take_damage") and not out.has(n) and n.is_inside_tree() \
                and n.global_position.distance_to(centre) <= radius + 0.6:
            out.append(n)
    return out

## Soft aim assist: nearest enemy inside a 20 degree cone ahead.
func _auto_aim_target(player: CharacterBody3D, forward: Vector3) -> Node3D:
    var best: Node3D
    var best_dist := INF
    for c in _targets_in_radius(player, fire_range):
        var offset: Vector3 = c.global_position - player.global_position
        offset.y = 0.0
        if offset.length() < 0.1:
            continue
        if forward.dot(offset.normalized()) < 0.94:
            continue
        if offset.length() < best_dist:
            best_dist = offset.length()
            best = c
    return best

func _spawn_tracer(from: Vector3, to: Vector3, color: Color) -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var length := from.distance_to(to)
    if length < 0.05:
        return
    var tracer := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = 0.03
    mesh.bottom_radius = 0.03
    mesh.height = length
    tracer.mesh = mesh
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = color
    mat.emission_enabled = true
    mat.emission = color
    mat.emission_energy_multiplier = 5.0
    tracer.material_override = mat
    scene.add_child(tracer)
    var mid := (from + to) * 0.5
    var dir := (to - from).normalized()
    var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
    var b := Basis()
    b.y = dir
    b.x = up.cross(dir).normalized()
    b.z = b.x.cross(dir).normalized()
    tracer.global_transform = Transform3D(b, mid)
    var tw := tracer.create_tween()
    tw.tween_property(tracer, "transparency", 1.0, 0.12)
    tw.tween_callback(tracer.queue_free)

func _control_target(player: CharacterBody3D, distance: float) -> void:
    var target := _find_target(player, distance)
    if target != null and target.has_method("apply_control"):
        target.apply_control(3.0)
        _spawn_power_fx(player, Color(0.15, 0.55, 1.0), 1.3)
        ability_used.emit("Control")
    else:
        ability_used.emit("Control — no target")

func _control_guard() -> void:
    invulnerable = true
    power_state_changed.emit("Control Guard", true)
    ability_used.emit("Control Guard")   # announce at the start so the guard animation plays while the shield is up
    var player := get_player()
    if player != null:
        _spawn_power_fx(player, Color(0.15, 0.55, 1.0), 1.1)
    await get_tree().create_timer(3.0).timeout
    if is_instance_valid(self):
        invulnerable = false
        power_state_changed.emit("Control Guard", false)

func _electric_strike(player: CharacterBody3D, damage: int) -> void:
    _area_damage(player, damage, 6.0, "electric")
    _spawn_power_fx(player, Color(1.0, 0.82, 0.08), 1.5)
    ability_used.emit("Yellow Electric Strike")

func _energy_burst(player: CharacterBody3D, damage: int) -> void:
    _area_damage(player, damage, 8.0, "energy")
    BQStarFX.energy_burst(player, 8.0)
    ability_used.emit("Energy Burst")

## Ella — Tech Construct: a pulse of hard light plus a combat drone that orbits her and shoots nearby
## enemies. With two drones already out, the same button runs Systems Override on the nearest enemy.
func _tech_construct(player: CharacterBody3D, damage: int) -> void:
    _prune_drones()
    if ella_drones.size() >= ELLA_MAX_DRONES and _systems_override(player):
        return
    _area_damage(player, damage, 6.0, "tech")
    _spawn_power_fx(player, ELLA_GREEN, 1.3)
    _spawn_tech_hex(player.global_position, 1.6, 0.5)
    _spawn_drone(player, ELLA_DRONE_LIFETIME)
    ability_used.emit("Tech Construct")

func _blade_shot(player: CharacterBody3D, damage: int) -> void:
    _area_damage(player, damage, 12.0, "blade_pierce")
    _spawn_power_fx(player, Color(0.2, 0.55, 1.0), 1.8)
    ability_used.emit("Blade Shot")

# ---------------------------------------------------------------- Goodshina
## Goodshina (Goodness Umogane): Disappearance, Teleportation and Yellow Electricity.
const GOODSHINA_YELLOW := Color(1.0, 0.8, 0.08)
const DISAPPEAR_DURATION := 6.0
const AMBUSH_MULTIPLIER := 1.5
const BLINK_DISTANCE := 9.0
const BLINK_TARGET_RANGE := 14.0
var disappear_timer := 0.0
var blink_ready := true
signal teleported(from_position: Vector3, to_position: Vector3)

## PWR — Yellow Electric Strike: a bolt of yellow lightning from her hand to the nearest enemy ahead,
## jumping on to two more enemies close by. Electric damage also overloads shields (Overlord Vortex).
func _yellow_electric_strike(player: CharacterBody3D, damage: int) -> void:
    var forward := player.global_transform.basis.z
    forward.y = 0.0
    forward = forward.normalized()
    var hand := player.global_position + Vector3.UP * 1.2 + forward * 0.45 - player.global_transform.basis.x * 0.25
    var first := _auto_aim_target(player, forward)
    if first == null:
        first = _find_target(player, 22.0)
    if first == null or first.global_position.distance_to(player.global_position) > 26.0:
        var end_point := hand + forward * 18.0
        var query := PhysicsRayQueryParameters3D.create(hand, end_point)
        query.exclude = [player.get_rid()]
        var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
        if not hit.is_empty():
            end_point = hit.position
        _spawn_lightning(hand, end_point, GOODSHINA_YELLOW)
        _spawn_fx_at(end_point, GOODSHINA_YELLOW, 0.8)
        ability_used.emit("Yellow Electric Strike")
        return
    var hit_list: Array = [first]
    var from := hand
    var current: Node3D = first
    var dmg := damage
    for i in BQGoodshinaCatalog.strike_jumps(gs_level("gs_up_volt")):
        var to := current.global_position + Vector3.UP * 1.0
        _spawn_lightning(from, to, GOODSHINA_YELLOW)
        _spawn_fx_at(to, GOODSHINA_YELLOW, 0.9)
        _deal(current, dmg, "electric")
        if current.has_method("apply_control"):
            current.apply_control(0.8)
        dmg = int(dmg * 0.7)
        from = to
        var next: Node3D = null
        var best := 8.0
        for c in _targets_in_radius(player, 30.0):
            if hit_list.has(c) or not is_instance_valid(c):
                continue
            var d: float = (c as Node3D).global_position.distance_to(current.global_position)
            if d < best:
                best = d
                next = c
        if next == null:
            break
        hit_list.append(next)
        current = next
    ability_used.emit("Yellow Electric Strike")

## SPEC — Disappearance: she fades from sight for 6 seconds. Enemies lose track of her and their attacks miss.
## Press again to reappear early; her first hit from hiding is an ambush for 50% more damage.
func _toggle_disappearance(player: CharacterBody3D) -> void:
    if hidden:
        _end_disappearance(true)
        return
    hidden = true
    disappear_timer = BQGoodshinaCatalog.disappear_seconds(gs_level("gs_up_vanish"))
    _set_stealth_visual(player, true)
    _spawn_power_fx(player, GOODSHINA_YELLOW, 0.8)
    power_state_changed.emit("Disappearance", true)
    ability_used.emit("Disappearance")

func _end_disappearance(with_fx: bool) -> void:
    if not hidden:
        return
    hidden = false
    disappear_timer = 0.0
    var player := get_player()
    if player != null:
        _set_stealth_visual(player, false)
        if with_fx:
            _spawn_fx_at(player.global_position + Vector3.UP * 1.0, GOODSHINA_YELLOW, 0.7)
    power_state_changed.emit("Disappearance", false)
    ability_used.emit("Reappear")

func _set_stealth_visual(player: CharacterBody3D, on: bool) -> void:
    var presentation := player.get_node_or_null("CharacterPresentation")
    if presentation != null and presentation.has_method("set_stealth"):
        presentation.set_stealth(on)
    elif player.has_method("set_character_visibility"):
        player.set_character_visibility(not on)

## Level (0..5) of one of Goodshina's GOODSHINA STORE upgrades.
func gs_level(upgrade_id: String) -> int:
    var state := get_node_or_null("/root/BQGameState")
    return int(state.gs_level(upgrade_id)) if state != null and state.has_method("gs_level") else 0

func is_disappeared() -> bool:
    return hidden

## DASH (BLINK) — Teleportation: she vanishes in a yellow flash and reappears up to 9 m away in the direction
## she is moving, or right behind the nearest enemy ahead. She never lands inside a wall or under the ground.
func teleport_blink() -> bool:
    var player := get_player()
    if player == null or not blink_ready:
        return false
    var space := player.get_world_3d().direct_space_state
    var start := player.global_position
    var dir := player.global_transform.basis.z
    if player.has_method("get_move_direction"):
        var md: Vector3 = player.get_move_direction()
        if md.length_squared() > 0.01:
            dir = md
    dir.y = 0.0
    dir = dir.normalized()
    var dest := start + dir * BQGoodshinaCatalog.blink_distance(gs_level("gs_up_blink"))
    var target := _auto_aim_target(player, dir)
    if target != null and target.global_position.distance_to(start) <= BLINK_TARGET_RANGE:
        var behind := target.global_position - start
        behind.y = 0.0
        dest = target.global_position + behind.normalized() * 1.6
    # stop short of walls
    var eye := Vector3.UP * 1.0
    # only buildings and walls stop her: people and enemies are not obstacles
    var ignore: Array[RID] = [player.get_rid()]
    for n in get_tree().get_nodes_in_group("enemies"):
        if n is CollisionObject3D:
            ignore.append((n as CollisionObject3D).get_rid())
    for n in get_tree().get_nodes_in_group("pedestrians"):
        if n is CollisionObject3D:
            ignore.append((n as CollisionObject3D).get_rid())
    var q := PhysicsRayQueryParameters3D.create(start + eye, dest + eye)
    q.exclude = ignore
    var hit := space.intersect_ray(q)
    if not hit.is_empty():
        var back: Vector3 = (hit.position - (start + eye))
        var dist := maxf(0.0, back.length() - 0.7)
        dest = start + back.normalized() * dist
        dest.y = start.y
    # find the ground under the destination
    var down := PhysicsRayQueryParameters3D.create(dest + Vector3.UP * 3.0, dest + Vector3.DOWN * 6.0)
    down.exclude = ignore
    var g := space.intersect_ray(down)
    if not g.is_empty():
        dest.y = g.position.y
    else:
        dest.y = start.y
    _spawn_fx_at(start + Vector3.UP, GOODSHINA_YELLOW, 0.9)
    _spawn_lightning(start + Vector3.UP * 1.0, dest + Vector3.UP * 1.0, GOODSHINA_YELLOW)
    player.global_position = dest
    player.velocity = Vector3(0.0, 0.0, 0.0)
    if target != null and dest.distance_to(target.global_position) < 2.5:
        var face := target.global_position - dest
        player.rotation.y = atan2(face.x, face.z)
    _spawn_fx_at(dest + Vector3.UP, GOODSHINA_YELLOW, 1.1)
    teleported.emit(start, dest)
    ability_used.emit("Teleport")
    blink_ready = false
    _blink_cooldown()
    return true

func _blink_cooldown() -> void:
    var total := BQGoodshinaCatalog.blink_cooldown(gs_level("gs_up_blink"))
    var remaining := total
    while remaining > 0.0:
        cooldown_changed.emit("blink", remaining, total)
        if not is_inside_tree():
            blink_ready = true
            return
        await get_tree().create_timer(0.1).timeout
        if not is_instance_valid(self):
            return
        remaining -= 0.1
    cooldown_changed.emit("blink", 0.0, total)
    blink_ready = true

## ULTIMATE — Thunder Storm: she calls down yellow lightning. Eight bolts strike enemies within 14 m over
## two seconds (stunning them), then a final shockwave hits everything around her.
func _thunder_storm(player: CharacterBody3D) -> void:
    _spawn_power_fx(player, GOODSHINA_YELLOW, 1.4)
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    var storm_level := gs_level("gs_up_storm")
    for i in BQGoodshinaCatalog.storm_bolts(storm_level):
        if not is_instance_valid(player) or not is_inside_tree():
            return
        var targets := _targets_in_radius(player, BQGoodshinaCatalog.storm_radius(storm_level))
        var point: Vector3
        if not targets.is_empty():
            var t: Node3D = targets[i % targets.size()]
            point = t.global_position
            _deal(t, BQGoodshinaCatalog.storm_bolt_damage(storm_level), "electric")
            if t.has_method("apply_control"):
                t.apply_control(1.5)
        else:
            point = player.global_position + Vector3(rng.randf_range(-10, 10), 0.0, rng.randf_range(-10, 10))
        _spawn_lightning(point + Vector3(rng.randf_range(-2, 2), 26.0, rng.randf_range(-2, 2)), point, GOODSHINA_YELLOW, 10)
        _spawn_fx_at(point + Vector3.UP * 0.3, GOODSHINA_YELLOW, 1.3)
        await get_tree().create_timer(0.25).timeout
    if is_instance_valid(player):
        _area_damage(player, 40, 9.0, "electric")
        _spawn_power_fx(player, GOODSHINA_YELLOW, 2.4)
        _spawn_power_fx(player, Color(1.0, 0.97, 0.75), 1.3)

## A jagged lightning bolt made of short glowing segments, with a flash of light.
func _spawn_lightning(from: Vector3, to: Vector3, color: Color, segments: int = 7) -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    var length := from.distance_to(to)
    var jitter := clampf(length * 0.06, 0.12, 1.2)
    var prev := from
    for i in range(1, segments + 1):
        var t := float(i) / float(segments)
        var p := from.lerp(to, t)
        if i < segments:
            p += Vector3(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter))
        _spawn_tracer(prev, p, color)
        _spawn_tracer(prev, p, Color(1.0, 1.0, 0.85))
        prev = p
    var flash := OmniLight3D.new()
    flash.light_color = color
    flash.light_energy = 6.0
    flash.omni_range = 9.0
    scene.add_child(flash)
    flash.global_position = to + Vector3.UP * 0.5
    var tw := flash.create_tween()
    tw.tween_property(flash, "light_energy", 0.0, 0.25)
    tw.tween_callback(flash.queue_free)

func _toggle_flight() -> void:
    _set_flying(not flying)
    ability_used.emit("Flight %s" % ("ON" if flying else "OFF"))

func _set_flying(value: bool) -> void:
    flying = value
    var player := get_player()
    if flying and player != null:
        player.velocity.y = maxf(player.velocity.y, 6.0)
    if player != null:
        BQStarFX.set_flight(player, flying and _active_id() == "star")
    power_state_changed.emit("Flight", flying)

## Called by the player when Star touches the ground while descending.
func land() -> void:
    if flying:
        _set_flying(false)
        ability_used.emit("Flight OFF")

## Ella — Ring Teleport: opens a green ring where she stands and one up to 12 m ahead (in the
## direction she is steering), then steps through. Walls stop the jump short instead of letting her
## end up inside a building (the old version moved her 8 m straight through anything).
func _ring_teleport(player: CharacterBody3D) -> void:
    var dir := player.global_transform.basis.z
    if player.has_method("get_move_direction"):
        var steer: Vector3 = player.get_move_direction()
        if steer.length_squared() > 0.01:
            dir = steer
    dir.y = 0.0
    dir = dir.normalized() if dir.length_squared() > 0.001 else Vector3.FORWARD
    var from := player.global_position + Vector3.UP * 1.0
    var distance := ELLA_RING_DISTANCE
    var space := player.get_world_3d().direct_space_state
    var q := PhysicsRayQueryParameters3D.create(from, from + dir * (distance + 0.6))
    q.exclude = [player.get_rid()]
    var hit := space.intersect_ray(q)
    if not hit.is_empty():
        distance = maxf(0.0, from.distance_to(hit["position"]) - 0.8)
    var start := player.global_position
    var dest := start + dir * distance
    # land on the ground at the destination
    var down := PhysicsRayQueryParameters3D.create(dest + Vector3.UP * 3.0, dest + Vector3.DOWN * 6.0)
    down.exclude = [player.get_rid()]
    var g := space.intersect_ray(down)
    if not g.is_empty():
        dest.y = float(g["position"].y) + 0.02
    _spawn_ring_portal(start, dir)
    _spawn_ring_portal(dest, dir)
    player.global_position = dest
    player.velocity = Vector3.ZERO
    _spawn_power_fx(player, ELLA_GREEN, 0.9)
    # drones and bodyguards come along
    for d in ella_drones:
        if is_instance_valid(d):
            (d as Node3D).global_position += dest - start
    ability_used.emit("Ring Teleport")

# ------------------------------------------------------------------ Ella's tech kit
const ELLA_GREEN := Color(0.22, 1.0, 0.45)
const ELLA_CYAN := Color(0.2, 0.95, 1.0)
const ELLA_MAX_DRONES := 2
const ELLA_DRONE_LIFETIME := 12.0
const ELLA_RING_DISTANCE := 12.0
var ella_drones: Array = []

func _prune_drones() -> void:
    ella_drones = ella_drones.filter(func(d) -> bool: return is_instance_valid(d))

func drone_count() -> int:
    _prune_drones()
    return ella_drones.size()

func _spawn_drone(player: CharacterBody3D, lifetime: float, bonus := false) -> void:
    var scene := get_tree().current_scene
    var host: Node = scene if scene != null else player.get_parent()
    if host == null:
        return
    _prune_drones()
    if not bonus and ella_drones.size() >= ELLA_MAX_DRONES:
        # replace the oldest so pressing again always refreshes the squad
        var old: Node = ella_drones.pop_front()
        if is_instance_valid(old):
            old.queue_free()
    var drone := Node3D.new()
    drone.name = "EllaDrone"
    var body_mat := StandardMaterial3D.new()
    body_mat.albedo_color = Color(0.06, 0.07, 0.08)
    body_mat.metallic = 0.7
    body_mat.roughness = 0.3
    var glow := StandardMaterial3D.new()
    glow.albedo_color = ELLA_GREEN
    glow.emission_enabled = true
    glow.emission = ELLA_GREEN
    glow.emission_energy_multiplier = 4.0
    var core := MeshInstance3D.new()
    var cm := SphereMesh.new()
    cm.radius = 0.16
    cm.height = 0.18
    core.mesh = cm
    core.material_override = body_mat
    drone.add_child(core)
    var eye := MeshInstance3D.new()
    var em := SphereMesh.new()
    em.radius = 0.055
    em.height = 0.11
    eye.mesh = em
    eye.material_override = glow
    eye.position = Vector3(0, -0.02, 0.14)
    drone.add_child(eye)
    for i in 4:
        var ang := PI * 0.25 + i * PI * 0.5
        var arm := MeshInstance3D.new()
        var am := BoxMesh.new()
        am.size = Vector3(0.3, 0.025, 0.04)
        arm.mesh = am
        arm.material_override = body_mat
        arm.position = Vector3(cos(ang), 0, sin(ang)) * 0.15
        arm.rotation.y = -ang
        drone.add_child(arm)
        var rotor := MeshInstance3D.new()
        var rm := CylinderMesh.new()
        rm.top_radius = 0.1
        rm.bottom_radius = 0.1
        rm.height = 0.01
        rotor.mesh = rm
        rotor.material_override = glow
        rotor.transparency = 0.45
        rotor.position = Vector3(cos(ang), 0.04, sin(ang)) * 0.3 + Vector3(0, 0.04, 0)
        drone.add_child(rotor)
    host.add_child(drone)
    drone.global_position = player.global_position + Vector3(0, 2.2, 0)
    drone.set_meta("life", lifetime)
    drone.set_meta("shot", 0.3)
    drone.set_meta("slot", float(ella_drones.size()))
    ella_drones.append(drone)
    drone.scale = Vector3.ONE * 0.1
    drone.create_tween().tween_property(drone, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK)

func _update_drones(delta: float) -> void:
    if ella_drones.is_empty():
        return
    var player := get_player()
    _prune_drones()
    if player == null or _active_id() != "ella":
        for d in ella_drones:
            d.queue_free()
        ella_drones.clear()
        return
    var t := Time.get_ticks_msec() / 1000.0
    var n := ella_drones.size()
    var enemies := get_node_or_null("/root/BQEnemySystem")
    for i in n:
        var d: Node3D = ella_drones[i]
        var life := float(d.get_meta("life")) - delta
        d.set_meta("life", life)
        if life <= 0.0:
            ella_drones[i] = null
            var tw := d.create_tween()
            tw.tween_property(d, "scale", Vector3.ONE * 0.05, 0.25)
            tw.tween_callback(d.queue_free)
            continue
        var ang := t * 1.6 + TAU * float(i) / float(n)
        var goal := player.global_position + Vector3(cos(ang) * 1.3, 2.0 + sin(t * 3.0 + i) * 0.12, sin(ang) * 1.3)
        d.global_position = d.global_position.lerp(goal, minf(1.0, delta * 6.0))
        for c in d.get_children():
            if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh:
                c.rotation.y += delta * 40.0
        var shot := float(d.get_meta("shot")) - delta
        if shot <= 0.0:
            shot = 0.7
            var target: Node3D = null
            if enemies != null and enemies.has_method("find_nearest_enemy"):
                target = enemies.find_nearest_enemy(player.global_position, 16.0)
            if target == null:
                for c in _targets_in_radius(player, 16.0):
                    if not (c is CharacterBody3D and c.is_in_group("citizens")) and not c.is_in_group("player") and not c.is_in_group("bodyguards"):
                        target = c
                        break
            if target != null and is_instance_valid(target) and target.has_method("take_damage"):
                var aim := target.global_position + Vector3.UP * 1.0
                d.look_at(aim, Vector3.UP, true)
                _spawn_tracer(d.global_position, aim, ELLA_GREEN)
                _deal(target, 9, "tech")
        d.set_meta("shot", shot)
    ella_drones = ella_drones.filter(func(x) -> bool: return x != null and is_instance_valid(x))

## Ella — Systems Override: hack the nearest enemy, freezing its systems and frying it.
func _systems_override(player: CharacterBody3D) -> bool:
    var target: Node3D = null
    var enemies := get_node_or_null("/root/BQEnemySystem")
    if enemies != null and enemies.has_method("find_nearest_enemy"):
        target = enemies.find_nearest_enemy(player.global_position, 18.0)
    if target == null:
        target = _find_target(player, 18.0)
    if target == null or not is_instance_valid(target):
        # nothing to hack in range: the drones dump an EMP pulse around her instead (the OVERRIDE
        # button never does nothing)
        _spawn_tech_hex(player.global_position, 3.0, 0.6)
        _spawn_ring_wave(player.global_position, 7.0)
        for t in _targets_in_radius(player, 7.0):
            if t.has_method("apply_control"):
                t.apply_control(2.0)
        ability_used.emit("Systems Override")
        return true
    var aim := target.global_position + Vector3.UP * 1.0
    for d in ella_drones:
        if is_instance_valid(d):
            _spawn_tracer((d as Node3D).global_position, aim, ELLA_CYAN)
    _spawn_tracer(player.global_position + Vector3.UP * 1.3, aim, ELLA_GREEN)
    if target.has_method("apply_control"):
        target.apply_control(4.0)
    _deal(target, 32, "tech")
    _spawn_tech_hex(target.global_position, 1.2, 0.8)
    ability_used.emit("Systems Override")
    return true

## Ella — Tech Overdrive: a city-block-wide systems crash: three waves of hard light knock out and
## damage everything around her and two extra drones join the fight for a while.
func _tech_overdrive(player: CharacterBody3D) -> void:
    _area_damage(player, 80, 14.0, "tech")
    for t in _targets_in_radius(player, 14.0):
        if t.has_method("apply_control"):
            t.apply_control(3.0)
    _spawn_power_fx(player, ELLA_GREEN, 2.6)
    _spawn_power_fx(player, ELLA_CYAN, 1.5)
    _spawn_tech_hex(player.global_position, 4.5, 1.2)
    var pos := player.global_position
    for k in 3:
        get_tree().create_timer(0.18 * (k + 1)).timeout.connect(func() -> void:
            if is_instance_valid(self) and is_inside_tree():
                _spawn_ring_wave(pos, 14.0 - k * 3.0))
    _spawn_drone(player, 9.0, true)
    _spawn_drone(player, 9.0, true)

func _spawn_ring_portal(at: Vector3, facing: Vector3) -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var ring := MeshInstance3D.new()
    var tm := TorusMesh.new()
    tm.inner_radius = 0.85
    tm.outer_radius = 1.0
    ring.mesh = tm
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = ELLA_GREEN
    m.emission_enabled = true
    m.emission = ELLA_GREEN
    m.emission_energy_multiplier = 5.0
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    ring.material_override = m
    scene.add_child(ring)
    ring.global_position = at + Vector3.UP * 1.0
    # stand the ring upright, facing the travel direction
    ring.look_at(ring.global_position + facing, Vector3.UP)
    ring.rotate_object_local(Vector3.RIGHT, PI * 0.5)
    ring.scale = Vector3.ONE * 0.2
    var tw := ring.create_tween()
    tw.tween_property(ring, "scale", Vector3.ONE * 1.1, 0.18).set_trans(Tween.TRANS_BACK)
    tw.tween_interval(0.25)
    tw.tween_property(ring, "transparency", 1.0, 0.3)
    tw.tween_callback(ring.queue_free)

func _spawn_ring_wave(at: Vector3, radius: float) -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var ring := MeshInstance3D.new()
    var tm := TorusMesh.new()
    tm.inner_radius = 0.92
    tm.outer_radius = 1.0
    ring.mesh = tm
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = ELLA_GREEN
    m.emission_enabled = true
    m.emission = ELLA_GREEN
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    ring.material_override = m
    scene.add_child(ring)
    ring.global_position = at + Vector3.UP * 0.15
    var tw := ring.create_tween()
    tw.set_parallel(true)
    tw.tween_property(ring, "scale", Vector3(radius, 1.0, radius), 0.5)
    tw.tween_property(ring, "transparency", 1.0, 0.55)
    tw.chain().tween_callback(ring.queue_free)

## Translucent hex-grid dome (hard-light construct look).
func _spawn_tech_hex(at: Vector3, radius: float, duration: float) -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var dome := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = radius
    sm.height = radius * 2.0
    sm.radial_segments = 6
    sm.rings = 4
    sm.is_hemisphere = true
    dome.mesh = sm
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = Color(ELLA_GREEN.r, ELLA_GREEN.g, ELLA_GREEN.b, 0.28)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    m.cull_mode = BaseMaterial3D.CULL_DISABLED
    m.emission_enabled = true
    m.emission = ELLA_GREEN
    m.emission_energy_multiplier = 1.5
    dome.material_override = m
    scene.add_child(dome)
    dome.global_position = at
    dome.scale = Vector3.ONE * 0.3
    var tw := dome.create_tween()
    tw.tween_property(dome, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK)
    tw.tween_interval(duration)
    tw.tween_property(dome, "transparency", 1.0, 0.3)
    tw.tween_callback(dome.queue_free)

func _speed_burst(_player: CharacterBody3D) -> void:
    start_speed_mode("Speed Burst")

func _find_target(player: CharacterBody3D, distance: float) -> Node3D:
    var space_state := player.get_world_3d().direct_space_state
    var sphere := SphereShape3D.new()
    sphere.radius = distance
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = sphere
    query.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP)
    query.exclude = [player]
    var hits := space_state.intersect_shape(query, 32)
    var forward := player.global_transform.basis.z
    var best: Node3D
    var best_score := -INF
    for hit in hits:
        var candidate := hit.get("collider") as Node3D
        if candidate == null or not candidate.has_method("take_damage"):
            continue
        var offset := candidate.global_position - player.global_position
        offset.y = 0.0
        if offset.length() < 0.1:
            continue
        var score := forward.dot(offset.normalized()) * 3.0 - offset.length() * 0.1
        if score > best_score:
            best_score = score
            best = candidate
    return best

func _area_damage(player: CharacterBody3D, damage: int, radius: float, damage_type: String = "energy") -> void:
    var space_state := player.get_world_3d().direct_space_state
    var sphere := SphereShape3D.new()
    sphere.radius = radius
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = sphere
    query.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP)
    query.exclude = [player]
    var hits := space_state.intersect_shape(query, 48)
    var state := get_node_or_null("/root/BQGameState")
    damage = int(round(damage * BQHeroPower.ratio(_active_id())))   # hero deadliness ladder
    for hit in hits:
        var target := hit.get("collider") as Node3D
        if target != null:
            if BQTeams.same_team(get_parent(), target):
                continue   # never hurt your own side
            if target.has_method("take_damage_typed"):
                target.take_damage_typed(damage, damage_type)
            elif target.has_method("take_damage"):
                target.take_damage(damage)
            if state != null and state.has_method("register_damage"):
                state.register_damage(damage)

func _spawn_power_fx(player: CharacterBody3D, color: Color, scale_amount: float) -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return

    # Energy orb burst
    var fx := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.35
    mesh.height = 0.7
    fx.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.emission_enabled = true
    material.emission = color
    material.emission_energy_multiplier = 3.5
    fx.material_override = material
    fx.scale = Vector3.ONE * scale_amount
    scene.add_child(fx)  # must be in the tree before setting global_position, or the effect appears at the world origin
    fx.global_position = player.global_position + Vector3.UP * 1.2
    var tween := fx.create_tween()
    tween.set_parallel(true)
    tween.tween_property(fx, "scale", Vector3.ONE * (scale_amount * 2.6), 0.28)
    tween.tween_property(fx, "transparency", 1.0, 0.32)
    tween.chain().tween_callback(fx.queue_free)

    # Expanding tactical shockwave ring along the ground
    var ring := MeshInstance3D.new()
    var ring_mesh := CylinderMesh.new()
    ring_mesh.top_radius = 0.55
    ring_mesh.bottom_radius = 0.55
    ring_mesh.height = 0.04
    ring.mesh = ring_mesh
    var ring_mat := StandardMaterial3D.new()
    ring_mat.albedo_color = color
    ring_mat.emission_enabled = true
    ring_mat.emission = color
    ring_mat.emission_energy_multiplier = 4.0
    ring.material_override = ring_mat
    scene.add_child(ring)
    ring.global_position = player.global_position + Vector3(0, 0.08, 0)
    var ring_tween := ring.create_tween()
    ring_tween.set_parallel(true)
    ring_tween.tween_property(ring, "scale", Vector3(scale_amount * 3.6, 1.0, scale_amount * 3.6), 0.36)
    ring_tween.tween_property(ring, "transparency", 1.0, 0.36)
    ring_tween.chain().tween_callback(ring.queue_free)

func _start_cooldown(kind: String, duration: float) -> void:
    _set_ready(kind, false)
    var remaining := duration
    while remaining > 0.0:
        cooldown_changed.emit(kind, remaining, duration)
        if not is_inside_tree():
            return
        await get_tree().create_timer(0.1).timeout
        if not is_instance_valid(self) or not is_inside_tree():
            return
        remaining -= 0.1
    cooldown_changed.emit(kind, 0.0, duration)
    _set_ready(kind, true)

func _set_ready(kind: String, value: bool) -> void:
    match kind:
        "primary": primary_ready = value
        "secondary": secondary_ready = value
        "fire": fire_ready = value
        "ultimate": ultimate_ready = value

## Real sound effects (BQSfx autoload): guns, swords, powers, hits and hero voices.
func _sfx(method: String, args: Array) -> void:
    var bank := get_node_or_null("/root/BQSfx")
    if bank != null and bank.has_method(method):
        bank.callv(method, args)
