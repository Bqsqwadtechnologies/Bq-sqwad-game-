extends Node
class_name BQEPKit
## EP's kit in Landly City: his electric blades, fists, firearms, drones, auras and the EP STORE.
## Lives on the Player. Does nothing while another hero is selected (except the revive offer, which
## works for every hero because coins are shared).
##
## Weapons (WEAPON cycles, FIRE uses):  FISTS (always)  •  BLADES (uses 1 blade per throw)  •  every gun bought.
## Powers bought in the store: Blade Storm (PWR), Electric Surge (SURGE), Rapid Strike (ATTACK),
## Speed Overdrive and Storm Aura. Super Speed is free: hold SPEED to run.

const STORE_SCRIPT := preload("res://scripts/ep_store.gd")
const BLADE_SCRIPT := preload("res://scripts/ep_blade_projectile.gd")
const FISTS := "Fists"
const BLADES := "Electric Blades"
const BLADE_DAMAGE := 28
const BLADE_RATE := 0.12
const FIST_DAMAGE := 20
const FIST_RATE := 0.32
const STORM_BLADES := 8
const STORM_DAMAGE := 32
const AURA_RADIUS := 2.6
const AURA_DAMAGE := 8
const OVERDRIVE_MULTIPLIER := 3.2
## Seconds the REVIVE offer stays up before the hero respawns at base.
var revive_window := 6.0

const BUTTON_HELP := {
    "FIRE": "Uses the selected weapon. BLADES: tap fast to fling spinning electric blades. Guns: hold to shoot.",
    "WEAPON": "Switches weapon: Fists > Blades > each gun you own.",
    "SPEED": "HOLD to run at super speed. Release to slow down.",
    "BLADE": "PWR — Blade Storm: a fan of 8 homing blades (buy in EP STORE).",
    "SURGE": "Electric Surge: a lightning dome that hits and stuns everyone near EP (buy in EP STORE).",
    "ATTACK": "Punch. With Rapid Strike each press is a 5-hit lightning combo.",
    "DASH": "Quick dodge in the direction you are moving.",
    "JUMP": "Jump. Press again in the air for nothing — time it with the run.",
    "ACTION": "Talk / use / interact with what is near you.",
    "SPRINT": "Run faster (not super speed).",
}

var player: CharacterBody3D
var abilities: Node
var store: BQEPStore
var hud: CanvasLayer
var store_button: Button
var help_button: Button
var ammo_panel: PanelContainer
var ammo_icon: Control
var ammo_label: Label
var refill_button: Button
var revive_panel: Control
var revive_label: Label
var revive_button: Button
var help_panel: Control
var help_label: Label
var toast_label: Label
var _toast_time := 0.0
var _seen_actions := {}

var _gun_right: Node3D
var _gun_left: Node3D
var _gun_id := ""
var _twin_left := false
var drones := {}
var _drone_shot := {}
var _aura: Node3D
var _aura_tick := 0.0
var _arc_tick := 0.0
var _ghost_tick := 0.0
var _wake_tick := 0.0
var _revive_left := 0.0
var _last_rate := 0.25

func _ready() -> void:
    player = get_parent() as CharacterBody3D
    abilities = player.get_node_or_null("AbilitySystem") if player != null else null
    call_deferred("_setup")

func _setup() -> void:
    if player == null:
        return
    store = STORE_SCRIPT.new()
    store.name = "EPStore"
    add_child(store)
    _build_hud()
    var s := _state()
    if s != null:
        s.ep_inventory_changed.connect(_on_inventory_changed)
        s.credits_changed.connect(func(_c): _refresh_hud())
    var cs := player.get_node_or_null("CharacterSystem")
    if cs != null:
        cs.character_changed.connect(func(_c): _on_hero_changed())
    if abilities != null and abilities.has_signal("weapon_changed"):
        abilities.weapon_changed.connect(func(_w): _update_hand_gun())
    var combat := player.get_node_or_null("CombatSystem")
    if combat != null and combat.has_signal("attack_started"):
        combat.attack_started.connect(_on_attack_started)
    if player.has_signal("defeated"):
        player.defeated.connect(_on_defeated)
    if player.has_signal("respawned"):
        player.respawned.connect(func(): revive_panel.visible = false)
    _on_hero_changed()

func _state() -> Node:
    return get_node_or_null("/root/BQGameState")

func is_active() -> bool:
    var cs := player.get_node_or_null("CharacterSystem") if player != null else null
    return cs != null and String(cs.get_active_character().get("id", "")) == "ep"

func owns(item_id: String) -> bool:
    var s := _state()
    return s != null and s.ep_owns(item_id)

# ------------------------------------------------------------------ weapons
func weapon_names() -> Array:
    var out: Array = [FISTS, BLADES]
    for g in BQEPCatalog.GUNS:
        if owns(String(g["id"])):
            out.append(String(g["name"]))
    return out

func gun_by_name(weapon_name: String) -> Dictionary:
    for g in BQEPCatalog.GUNS:
        if String(g["name"]) == weapon_name:
            return g
    return {}

func current_weapon() -> String:
    return String(abilities.current_weapon()) if abilities != null else FISTS

## Called by BQAbilitySystem.use_fire while EP is active. Returns the cooldown before the next shot.
func fire() -> float:
    var w := current_weapon()
    if w == BLADES:
        return _throw_blade()
    var g := gun_by_name(w)
    if not g.is_empty():
        return _fire_gun(g)
    return _punch()

func _forward() -> Vector3:
    var f := player.global_transform.basis.z
    f.y = 0.0
    return f.normalized()

func _aim_target(range_m := 40.0) -> Node3D:
    var fwd := _forward()
    var best: Node3D = null
    var best_score := -INF
    for c in abilities._targets_in_radius(player, range_m):
        var off: Vector3 = c.global_position - player.global_position
        off.y = 0.0
        if off.length() < 0.1:
            continue
        var facing := fwd.dot(off.normalized())
        if facing < 0.75:
            continue
        var score := facing * 4.0 - off.length() * 0.08
        if score > best_score:
            best_score = score
            best = c
    return best

func _face(target: Node3D) -> void:
    if target == null:
        return
    var off := target.global_position - player.global_position
    off.y = 0.0
    if off.length() > 0.2:
        player.rotation.y = atan2(off.x, off.z)

func _play(action: String) -> void:
    var pres := player.get_node_or_null("CharacterPresentation")
    if pres != null and pres.has_method("play_action_animation"):
        pres.play_action_animation(action)

func bone_position(bone: String) -> Vector3:
    var pres := player.get_node_or_null("CharacterPresentation")
    var model: Node = pres.get("imported_model") if pres != null else null
    if model != null and is_instance_valid(model):
        for sk in model.find_children("*", "Skeleton3D", true, false):
            var i: int = sk.find_bone(bone)
            if i >= 0:
                return sk.global_transform * sk.get_bone_global_pose(i).origin
    var side := -0.3 if bone.ends_with(".L") else 0.3
    return player.global_position + Vector3.UP * 1.2 + player.global_transform.basis.x * side + _forward() * 0.4

func _host() -> Node:
    var scene := get_tree().current_scene
    return scene if scene != null else player.get_parent()

## BLADES: one spinning electric blade per tap. Out of blades: tell the player, offer a refill, use fists.
func _throw_blade() -> float:
    var s := _state()
    if s == null or not s.ep_use_blade():
        _out_of("blades")
        return _punch()
    var target := _aim_target(40.0)
    _face(target)
    var from := bone_position("hand.R") + _forward() * 0.3
    var dir := _forward()
    if target != null:
        dir = (target.global_position + Vector3.UP - from).normalized()
    spawn_blade(from, dir, target, BLADE_DAMAGE)
    abilities.ability_used.emit("Blade Throw")
    _refresh_hud()
    return BLADE_RATE

func spawn_blade(from: Vector3, dir: Vector3, target: Node3D, damage: int) -> Node3D:
    var b: Node3D = BLADE_SCRIPT.new()
    _host().add_child(b)
    b.setup(from, dir, target, damage, player, abilities)
    return b

func _punch() -> float:
    var target := _aim_target(3.2)
    if target == null:
        for c in abilities._targets_in_radius(player, 2.6):
            target = c
            break
    _face(target)
    var hits := 5 if owns("power_rapid_strike") else 1
    if target != null and target.global_position.distance_to(player.global_position) < 3.4:
        _land_hits(target, hits, FIST_DAMAGE)
    abilities.ability_used.emit("Rapid Strike" if hits > 1 else "Punch")
    return FIST_RATE * (0.7 if hits > 1 else 1.0)

func _land_hits(target: Node3D, hits: int, damage: int) -> void:
    for i in hits:
        if not is_instance_valid(target):
            return
        abilities._deal(target, damage if i == 0 else int(damage * 0.6), "kinetic" if hits == 1 else "electric")
        var p := target.global_position + Vector3(randf_range(-0.3, 0.3), randf_range(0.8, 1.6), randf_range(-0.3, 0.3))
        abilities._spawn_fx_at(p, Color(0.45, 0.8, 1.0) if hits > 1 else Color(1, 0.9, 0.7), 0.35)
        if hits > 1 and i % 2 == 0:
            abilities._spawn_lightning(bone_position("hand.R"), p, Color(0.5, 0.85, 1.0), 3)
        if hits > 1:
            await get_tree().create_timer(0.06).timeout

func _on_attack_started() -> void:
    # Rapid Strike: the ATTACK button's single punch becomes a 5-hit lightning combo.
    if not is_active() or not owns("power_rapid_strike"):
        return
    var target := _aim_target(3.4)
    if target != null:
        _land_hits(target, 4, 12)

func _fire_gun(g: Dictionary) -> float:
    var s := _state()
    var id := String(g["id"])
    var cost := 2 if String(g["kind"]) == "double" else 1
    if s == null or s.ep_gun_ammo(id) <= 0:
        _out_of(id)
        return _punch()
    s.ep_use_ammo(id, mini(cost, s.ep_gun_ammo(id)))
    var color: Color = g["color"]
    var damage := int(g["damage"])
    var reach := float(g["range"])
    var target := _aim_target(reach)
    _face(target)
    var fwd := _forward()
    var muzzle := _muzzle(_gun_right)
    match String(g["kind"]):
        "single", "auto":
            _hitscan(muzzle, _dir_to(muzzle, target, fwd), reach, damage, color)
        "double":
            _twin_left = not _twin_left
            var m := _muzzle(_gun_left) if _twin_left and _gun_left != null else muzzle
            _hitscan(m, _dir_to(m, target, fwd), reach, damage, color)
            if not _twin_left:
                _hitscan(muzzle, _dir_to(muzzle, target, fwd), reach, damage, color)
        "spread":
            var base := _dir_to(muzzle, target, fwd)
            for i in 7:
                _hitscan(muzzle, base.rotated(Vector3.UP, (i - 3) * 0.075), reach, damage, color)
        "rail":
            _rail(muzzle, _dir_to(muzzle, target, fwd), reach, damage, color)
        "launcher":
            _lob_grenade(muzzle, target, fwd, damage, color)
        "chain":
            var first := _hitscan(muzzle, _dir_to(muzzle, target, fwd), reach, damage, color)
            if first != null:
                _chain_from(first, damage, 3)
    if _gun_right != null:
        var barrels := _gun_right.get_node_or_null("Barrels")
        if barrels != null:
            barrels.rotation.z += 0.9
    abilities._spawn_fx_at(muzzle, color, 0.18)
    abilities.ability_used.emit("Fire")
    _refresh_hud()
    return float(g["rate"])

func _muzzle(gun: Node3D) -> Vector3:
    if gun != null and is_instance_valid(gun):
        var m := gun.get_node_or_null("Muzzle") as Node3D
        if m != null:
            return m.global_position
    return bone_position("hand.R") + _forward() * 0.4

func _dir_to(from: Vector3, target: Node3D, fallback: Vector3) -> Vector3:
    if target == null:
        return fallback
    return (target.global_position + Vector3.UP * 1.0 - from).normalized()

func _hitscan(from: Vector3, dir: Vector3, reach: float, damage: int, color: Color) -> Node:
    var to := from + dir * reach
    var q := PhysicsRayQueryParameters3D.create(from, to)
    q.exclude = [player.get_rid()]
    var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
    var end := to
    var victim: Node = null
    if not hit.is_empty():
        end = hit.position
        var c := hit.collider as Node
        if c != null and c.has_method("take_damage") and not c.is_in_group("player"):
            abilities._deal(c, damage, "ballistic")
            victim = c
    abilities._spawn_tracer(from, end, color)
    return victim

func _rail(from: Vector3, dir: Vector3, reach: float, damage: int, color: Color) -> void:
    for c in abilities._targets_in_radius(player, reach):
        var rel: Vector3 = c.global_position + Vector3.UP - from
        var along := rel.dot(dir)
        if along < 0.0 or along > reach:
            continue
        if (rel - dir * along).length() < 1.1:
            abilities._deal(c, damage, "energy")
            abilities._spawn_fx_at(c.global_position + Vector3.UP, color, 0.6)
    for i in 2:
        abilities._spawn_tracer(from, from + dir * reach, color if i == 0 else BQHeroFX.hot(color))

func _chain_from(first: Node, damage: int, jumps: int) -> void:
    var hit_list: Array = [first]
    var current: Node3D = first as Node3D
    for j in jumps:
        if current == null or not is_instance_valid(current):
            return
        var next: Node3D = null
        var best := 7.5
        for c in abilities._targets_in_radius(player, 45.0):
            if hit_list.has(c):
                continue
            var d: float = c.global_position.distance_to(current.global_position)
            if d < best:
                best = d
                next = c
        if next == null:
            return
        abilities._spawn_lightning(current.global_position + Vector3.UP, next.global_position + Vector3.UP, Color(0.55, 0.85, 1.0), 5)
        abilities._deal(next, int(damage * 0.8), "electric")
        hit_list.append(next)
        current = next

func _lob_grenade(from: Vector3, target: Node3D, fwd: Vector3, damage: int, color: Color) -> void:
    var land := player.global_position + fwd * 16.0
    if target != null:
        land = target.global_position
    var g := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.12
    sm.height = 0.24
    g.mesh = sm
    g.material_override = BQEPGearModels.glow(color, 4.0)
    _host().add_child(g)
    g.global_position = from
    var tw := g.create_tween()
    tw.tween_method(func(t: float):
        if is_instance_valid(g):
            g.global_position = from.lerp(land, t) + Vector3.UP * sin(t * PI) * 3.5, 0.0, 1.0, 0.6)
    tw.tween_callback(func():
        if not is_instance_valid(g):
            return
        var p := g.global_position
        g.queue_free()
        for c in abilities._targets_in_radius(player, 60.0):
            if c.global_position.distance_to(p) < 5.0:
                abilities._deal(c, damage, "explosive")
        abilities._spawn_fx_at(p, color, 3.0)
        abilities._spawn_fx_at(p, BQHeroFX.pal("ep", "hot"), 1.4))

func _out_of(item: String) -> void:
    var s := _state()
    if s != null:
        if item == "blades":
            s.notification_requested.emit("OUT OF BLADES", "Tap REFILL for 30 blades, or open EP STORE. Fighting with fists.")
        else:
            s.notification_requested.emit("OUT OF AMMO", "Tap REFILL for more rounds. Fighting with fists.")
    _refresh_hud()

## Blade Storm (PWR). Returns false when EP has not bought it yet (the store opens on it).
func blade_storm() -> bool:
    if not owns("power_blade_storm"):
        locked("power_blade_storm")
        return false
    var fwd := _forward()
    var targets: Array = []
    for c in abilities._targets_in_radius(player, 30.0):
        var off: Vector3 = c.global_position - player.global_position
        off.y = 0.0
        if off.length() > 0.1 and fwd.dot(off.normalized()) > 0.2:
            targets.append(c)
    var from := bone_position("hand.R") + fwd * 0.3
    for i in STORM_BLADES:
        var dir := fwd.rotated(Vector3.UP, (float(i) - (STORM_BLADES - 1) * 0.5) * 0.16)
        var t: Node3D = targets[i % targets.size()] if not targets.is_empty() else null
        spawn_blade(from + Vector3.UP * (0.08 * (i % 3)), dir, t, STORM_DAMAGE)
    BQEPFX.blade_storm(player, from, fwd)
    abilities._spawn_power_fx(player, Color(0.2, 0.6, 1.0), 1.1)
    abilities.ability_used.emit("Blade Shot")
    return true

## Electric Surge (SURGE): bought power. Adds lightning from the sky and a stun on top of the area blast.
func can_surge() -> bool:
    if owns("power_surge"):
        return true
    locked("power_surge")
    return false

func surge_extra() -> void:
    for c in abilities._targets_in_radius(player, 10.0):
        if c.has_method("apply_control"):
            c.apply_control(2.0)
        abilities._spawn_lightning(c.global_position + Vector3(0, 9, 0), c.global_position + Vector3.UP * 0.5, Color(0.5, 0.85, 1.0), 8)

func speed_multiplier() -> float:
    return OVERDRIVE_MULTIPLIER if owns("power_overdrive") else 2.1

func damage_taken_multiplier() -> float:
    return 0.7 if is_active() and owns("power_storm_aura") else 1.0

func locked(item_id: String) -> void:
    var p := BQEPCatalog.power(item_id)
    var s := _state()
    if s != null:
        s.notification_requested.emit("LOCKED: %s" % p.get("name", item_id), "Unlock it in EP STORE for %d coins." % int(p.get("cost", 0)))
    open_store("POWERS", item_id)

func open_store(tab := "", item_id := "") -> void:
    if store != null:
        store.open(tab, item_id)

# ------------------------------------------------------------------ hand guns, drones, aura, speed trail
func _update_hand_gun() -> void:
    var g := gun_by_name(current_weapon()) if is_active() else {}
    var want := String(g.get("id", ""))
    if want == _gun_id:
        return
    _gun_id = want
    for n in [_gun_right, _gun_left]:
        if n != null and is_instance_valid(n):
            n.queue_free()
    _gun_right = null
    _gun_left = null
    if want == "":
        return
    _gun_right = BQEPGearModels.build_gun(String(g["kind"]), g["color"])
    _gun_right.top_level = true
    player.add_child(_gun_right)
    if String(g["kind"]) == "double":
        _gun_left = BQEPGearModels.build_gun("double", g["color"])
        _gun_left.top_level = true
        player.add_child(_gun_left)

func has_hand_gun() -> bool:
    return _gun_right != null and is_instance_valid(_gun_right)

func _process(delta: float) -> void:
    if player == null or hud == null:
        return
    if _toast_time > 0.0:
        _toast_time -= delta
        if _toast_time <= 0.0:
            toast_label.visible = false
    if _revive_left > 0.0:
        _revive_left -= delta
        revive_label.text = "EP IS DOWN" if is_active() else "HERO DOWN"
        revive_label.text += "\nRespawning at base in %d…" % ceili(maxf(0.0, _revive_left))
        if _revive_left <= 0.0:
            revive_panel.visible = false
    var active := is_active()
    if store_button.visible != active:
        _refresh_hud()
    if not active:
        return
    _first_press_hints()
    var basis := player.global_transform.basis.orthonormalized().scaled(Vector3.ONE * 1.35)
    if _gun_right != null and is_instance_valid(_gun_right):
        _gun_right.global_transform = Transform3D(basis, bone_position("hand.R"))
    if _gun_left != null and is_instance_valid(_gun_left):
        _gun_left.global_transform = Transform3D(basis, bone_position("hand.L"))
    if Engine.get_process_frames() % 20 == 0:
        _refresh_hud()

func _physics_process(delta: float) -> void:
    if player == null:
        return
    var active := is_active()
    _update_drones(delta, active)
    _update_aura(delta, active)
    if not active or abilities == null:
        return
    var fast: bool = abilities.is_speed_mode() and Vector2(player.velocity.x, player.velocity.z).length() > 10.0
    if fast:
        _ghost_tick -= delta
        if _ghost_tick <= 0.0:
            _ghost_tick = 0.06
            _spawn_afterimage()
            _spawn_speed_streak()
        if owns("power_overdrive"):
            _wake_tick -= delta
            if _wake_tick <= 0.0:
                _wake_tick = 0.2
                for c in abilities._targets_in_radius(player, 2.0):
                    abilities._deal(c, 15, "electric")
                    abilities._spawn_fx_at(c.global_position + Vector3.UP, Color(0.6, 0.9, 1.0), 0.5)

func _spawn_afterimage() -> void:
    var pres := player.get_node_or_null("CharacterPresentation")
    var model: Node = pres.get("imported_model") if pres != null else null
    if model == null or not is_instance_valid(model):
        return
    var host := _host()
    var ghost_mat := BQEPGearModels.glow(Color(0.25, 0.6, 1.0) if not owns("power_overdrive") else Color(0.7, 0.88, 1.0), 2.2, 0.32)
    for mi in model.find_children("*", "MeshInstance3D", true, false):
        var src := mi as MeshInstance3D
        if src == null or not src.visible:
            continue
        # Freeze the current pose so the ghost stays behind as EP runs on (needs a renderer, so not headless).
        var baked: ArrayMesh = null
        if src.skin != null and DisplayServer.get_name() != "headless":
            baked = src.bake_mesh_from_current_skeleton_pose()
        if baked == null and src.skin != null:
            continue
        var g := MeshInstance3D.new()
        g.mesh = baked if baked != null else src.mesh
        g.material_override = ghost_mat
        g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        host.add_child(g)
        g.global_transform = src.global_transform
        var tw := g.create_tween()
        tw.tween_property(g, "transparency", 1.0, 0.3)
        tw.tween_callback(g.queue_free)

func _spawn_speed_streak() -> void:
    var back := -_forward()
    var a := player.global_position + Vector3(randf_range(-0.4, 0.4), randf_range(0.2, 1.6), randf_range(-0.4, 0.4))
    abilities._spawn_lightning(a, a + back * randf_range(1.5, 3.0) + Vector3(0, randf_range(-0.3, 0.3), 0), Color(0.35, 0.7, 1.0), 4)

func _update_aura(delta: float, active: bool) -> void:
    var want := active and owns("power_storm_aura")
    if not want:
        if _aura != null and is_instance_valid(_aura):
            _aura.queue_free()
        _aura = null
        return
    if _aura == null or not is_instance_valid(_aura):
        _aura = Node3D.new()
        _aura.name = "EPStormAura"
        var shell := MeshInstance3D.new()
        var sm := SphereMesh.new()
        sm.radius = 0.8
        sm.height = 2.2
        shell.mesh = sm
        shell.position = Vector3(0, 0.95, 0)
        shell.material_override = BQEPGearModels.glow(Color(0.2, 0.55, 1.0), 1.8, 0.16)
        shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        _aura.add_child(shell)
        var lamp := OmniLight3D.new()
        lamp.light_color = Color(0.3, 0.6, 1.0)
        lamp.light_energy = 1.2
        lamp.omni_range = 4.0
        lamp.position = Vector3(0, 1.0, 0)
        _aura.add_child(lamp)
        player.add_child(_aura)
    _aura.scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() / 140.0) * 0.05)
    _arc_tick -= delta
    if _arc_tick <= 0.0:
        _arc_tick = 0.28
        var p := player.global_position
        var a := randf() * TAU
        abilities._spawn_lightning(p + Vector3(cos(a) * 0.7, randf_range(0.2, 1.9), sin(a) * 0.7), p + Vector3(cos(a + 1.4) * 0.7, randf_range(0.2, 1.9), sin(a + 1.4) * 0.7), Color(0.4, 0.75, 1.0), 3)
    _aura_tick -= delta
    if _aura_tick <= 0.0:
        _aura_tick = 0.6
        for c in abilities._targets_in_radius(player, AURA_RADIUS):
            abilities._deal(c, AURA_DAMAGE, "electric")
            abilities._spawn_lightning(player.global_position + Vector3.UP, c.global_position + Vector3.UP, Color(0.5, 0.85, 1.0), 4)

func _update_drones(delta: float, active: bool) -> void:
    var s := _state()
    for d in BQEPCatalog.DRONES:
        var id := String(d["id"])
        var flying: bool = active and s != null and s.ep_drone_seconds(id) > 0.0
        var node: Node3D = drones.get(id)
        if not flying:
            if node != null and is_instance_valid(node):
                node.queue_free()
            drones.erase(id)
            continue
        if node == null or not is_instance_valid(node):
            node = BQEPGearModels.build_drone(id)
            _host().add_child(node)
            node.global_position = player.global_position + Vector3(0, 2.4, 0)
            drones[id] = node
            _drone_shot[id] = 0.3
        s.ep_consume_drone_time(id, delta)
        var t := Time.get_ticks_msec() / 1000.0
        var side := 1.0 if id == "drone_gun" else -1.0
        var goal := player.global_position + player.global_transform.basis.x * side * 1.1 + Vector3(0, 2.1 + sin(t * 2.5 + side) * 0.12, 0) - _forward() * 0.4
        node.global_position = node.global_position.lerp(goal, minf(1.0, delta * 5.0))
        for c in node.get_children():
            if String(c.name).begins_with("Rotor"):
                c.rotation.y += delta * 45.0
        var shot := float(_drone_shot.get(id, 0.0)) - delta
        if shot <= 0.0:
            var target := _drone_target(node, 18.0)
            if target != null:
                var aim := target.global_position + Vector3.UP
                node.look_at(aim, Vector3.UP, true)
                if id == "drone_gun":
                    shot = 0.4
                    abilities._spawn_tracer(node.global_position, aim, Color(1.0, 0.6, 0.2))
                    abilities._deal(target, 10, "ballistic")
                else:
                    shot = 0.8
                    spawn_blade(node.global_position + Vector3.DOWN * 0.15, (aim - node.global_position).normalized(), target, 18)
            else:
                shot = 0.25
                node.rotation.y = lerp_angle(node.rotation.y, player.rotation.y, 0.2)
        _drone_shot[id] = shot

func _drone_target(node: Node3D, range_m: float) -> Node3D:
    var enemies := get_node_or_null("/root/BQEnemySystem")
    if enemies != null and enemies.has_method("find_nearest_enemy"):
        var e: Node3D = enemies.find_nearest_enemy(node.global_position, range_m)
        if e != null and is_instance_valid(e):
            return e
    for c in abilities._targets_in_radius(player, range_m):
        if not c.is_in_group("player"):
            return c
    return null

func _on_hero_changed() -> void:
    if not is_active():
        BQEPFX.clear_all(player)
    _gun_id = "~"
    _update_hand_gun()
    _refresh_hud()

func _on_inventory_changed() -> void:
    # a gun bought or ammo added: the weapon list changes, so re-check what EP is holding
    if abilities != null and is_active():
        var list: Array = abilities.get_weapons()
        if not list.has(current_weapon()):
            abilities.select_weapon(0)
    _update_hand_gun()
    _refresh_hud()

# ------------------------------------------------------------------ revive (any hero)
func _on_defeated() -> void:
    # LIFE RULES: no paid revive any more — the hidden extra life (BQLifeRules) is the only second chance.
    return
    var s := _state()
    revive_panel.visible = true
    _revive_left = revive_window
    revive_button.text = "REVIVE HERE  •  %d COINS" % BQEPCatalog.REVIVE_COST
    revive_button.modulate = Color(1, 1, 1) if s != null and int(s.credits) >= BQEPCatalog.REVIVE_COST else Color(0.65, 0.65, 0.65)

func revive_now() -> bool:
    var s := _state()
    if s == null or not bool(player.get("defeated_state")):
        return false
    var r: Dictionary = s.ep_pay_life("life_revive")
    if not r["ok"]:
        revive_label.text = "Not enough coins (need %d more)." % int(r.get("missing", 0))
        return false
    if player.has_method("revive_here"):
        player.revive_here()
    revive_panel.visible = false
    _revive_left = 0.0
    abilities._spawn_power_fx(player, Color(0.3, 1.0, 0.5), 1.4)
    s.notification_requested.emit("REVIVED", "-%d coins  •  back in the fight" % BQEPCatalog.REVIVE_COST)
    return true

func is_revive_offered() -> bool:
    return revive_panel != null and revive_panel.visible

# ------------------------------------------------------------------ HUD
func _style(bg: Color, border: Color, radius := 8) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = bg
    sb.border_color = border
    sb.set_border_width_all(2)
    sb.set_corner_radius_all(radius)
    sb.content_margin_left = 10; sb.content_margin_right = 10
    sb.content_margin_top = 4; sb.content_margin_bottom = 4
    return sb

func _hud_button(text: String, accent: Color) -> Button:
    var b := Button.new()
    b.text = text
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_stylebox_override("normal", _style(Color(0.03, 0.06, 0.12, 0.9), accent))
    b.add_theme_stylebox_override("hover", _style(Color(0.05, 0.1, 0.18, 0.95), accent))
    b.add_theme_stylebox_override("pressed", _style(Color(accent.r * 0.4, accent.g * 0.4, accent.b * 0.4, 0.95), accent))
    b.add_theme_color_override("font_color", accent.lightened(0.3))
    b.add_theme_font_size_override("font_size", 15)
    return b

func _build_hud() -> void:
    hud = CanvasLayer.new()
    hud.name = "EPKitHUD"
    hud.layer = 58
    add_child(hud)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hud.add_child(root)

    store_button = _hud_button("EP STORE", Color(0.3, 0.7, 1.0))
    store_button.name = "EPStoreButton"
    store_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    store_button.position = Vector2(-118, 290)
    store_button.size = Vector2(104, 40)
    store_button.pressed.connect(func(): open_store())
    root.add_child(store_button)
    help_button = _hud_button("? HOW TO", Color(1.0, 0.85, 0.35))
    help_button.name = "EPHelpButton"
    help_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    help_button.position = Vector2(-118, 336)
    help_button.size = Vector2(104, 36)
    help_button.pressed.connect(toggle_help)
    root.add_child(help_button)

    ammo_panel = PanelContainer.new()
    ammo_panel.name = "EPAmmo"
    ammo_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
    ammo_panel.position = Vector2(-150, 84)
    ammo_panel.custom_minimum_size = Vector2(300, 40)
    ammo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ammo_panel.add_theme_stylebox_override("panel", _style(Color(0.02, 0.05, 0.1, 0.82), Color(0.2, 0.55, 1.0), 10))
    root.add_child(ammo_panel)
    var row := HBoxContainer.new()
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.add_theme_constant_override("separation", 8)
    ammo_panel.add_child(row)
    ammo_icon = Control.new()
    ammo_icon.custom_minimum_size = Vector2(30, 30)
    ammo_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ammo_icon.draw.connect(_draw_ammo_icon)
    row.add_child(ammo_icon)
    ammo_label = Label.new()
    ammo_label.add_theme_font_size_override("font_size", 17)
    ammo_label.add_theme_color_override("font_color", Color(0.85, 0.94, 1.0))
    row.add_child(ammo_label)

    refill_button = _hud_button("REFILL", Color(1.0, 0.8, 0.3))
    refill_button.name = "EPRefillButton"
    refill_button.set_anchors_preset(Control.PRESET_CENTER_TOP)
    refill_button.position = Vector2(160, 84)
    refill_button.size = Vector2(190, 40)
    refill_button.visible = false
    refill_button.pressed.connect(refill)
    root.add_child(refill_button)

    toast_label = Label.new()
    toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
    toast_label.position = Vector2(-280, 132)
    toast_label.size = Vector2(560, 50)
    toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD
    toast_label.add_theme_font_size_override("font_size", 15)
    toast_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
    toast_label.add_theme_stylebox_override("normal", _style(Color(0, 0, 0, 0.6), Color(1.0, 0.85, 0.35, 0.6), 8))
    toast_label.visible = false
    root.add_child(toast_label)

    revive_panel = Control.new()
    revive_panel.name = "RevivePanel"
    revive_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    revive_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    revive_panel.visible = false
    revive_panel.add_to_group("bq_modal")
    root.add_child(revive_panel)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    revive_panel.add_child(center)
    var rbox := PanelContainer.new()
    rbox.add_theme_stylebox_override("panel", _style(Color(0.08, 0.02, 0.03, 0.92), Color(1.0, 0.35, 0.35), 14))
    center.add_child(rbox)
    var rcol := VBoxContainer.new()
    rcol.add_theme_constant_override("separation", 10)
    rbox.add_child(rcol)
    revive_label = Label.new()
    revive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    revive_label.add_theme_font_size_override("font_size", 22)
    rcol.add_child(revive_label)
    revive_button = _hud_button("REVIVE HERE", Color(0.35, 1.0, 0.5))
    revive_button.name = "ReviveButton"
    revive_button.custom_minimum_size = Vector2(300, 54)
    revive_button.pressed.connect(revive_now)
    rcol.add_child(revive_button)
    var coins_btn := _hud_button("GET COINS", Color(1.0, 0.84, 0.3))
    coins_btn.name = "ReviveCoinsButton"
    coins_btn.custom_minimum_size = Vector2(300, 44)
    coins_btn.pressed.connect(func(): open_store("CREDITS"))
    rcol.add_child(coins_btn)

    help_panel = PanelContainer.new()
    help_panel.name = "HelpPanel"
    help_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
    help_panel.position = Vector2(20, -170)
    help_panel.custom_minimum_size = Vector2(460, 0)
    help_panel.visible = false
    help_panel.mouse_filter = Control.MOUSE_FILTER_STOP
    help_panel.add_theme_stylebox_override("panel", _style(Color(0.02, 0.04, 0.09, 0.93), Color(1.0, 0.85, 0.35), 12))
    root.add_child(help_panel)
    help_label = Label.new()
    help_label.autowrap_mode = TextServer.AUTOWRAP_WORD
    help_label.custom_minimum_size = Vector2(440, 0)
    help_label.add_theme_font_size_override("font_size", 14)
    help_panel.add_child(help_label)
    _refresh_hud()

func _draw_ammo_icon() -> void:
    # a small three-pronged electric blade, or a bullet for guns
    var c := Vector2(15, 15)
    var col := Color(0.35, 0.75, 1.0)
    if gun_by_name(current_weapon()).is_empty():
        for i in 3:
            var a := TAU * i / 3.0 + Time.get_ticks_msec() / 400.0
            var pts := PackedVector2Array([c, c + Vector2(cos(a), sin(a)) * 13.0, c + Vector2(cos(a + 0.6), sin(a + 0.6)) * 9.0])
            ammo_icon.draw_colored_polygon(pts, col)
        ammo_icon.draw_circle(c, 3.5, Color(0.9, 0.97, 1.0))
    else:
        ammo_icon.draw_rect(Rect2(10, 8, 10, 16), Color(1.0, 0.75, 0.3))
        ammo_icon.draw_circle(Vector2(15, 8), 5.0, Color(1.0, 0.85, 0.5))

func _refresh_hud() -> void:
    if hud == null:
        return
    var active := is_active()
    store_button.visible = active
    help_button.visible = active
    ammo_panel.visible = active
    if not active:
        refill_button.visible = false
        help_panel.visible = false
        return
    var s := _state()
    var w := current_weapon()
    var g := gun_by_name(w)
    var empty := false
    if w == BLADES:
        if s != null and s.ep_has_blade_pass():
            ammo_label.text = "BLADES  ∞   pass %d:%02d" % [s.ep_blade_pass_seconds_left() / 60, s.ep_blade_pass_seconds_left() % 60]
        else:
            var n: int = s.ep_blades if s != null else 0
            ammo_label.text = "BLADES  %s" % BQEPCatalog.format_count(n)
            empty = n <= 0
    elif not g.is_empty():
        var a: int = s.ep_gun_ammo(String(g["id"])) if s != null else 0
        ammo_label.text = "%s  %d" % [g["name"], a]
        empty = a <= 0
    else:
        var n2: int = s.ep_blades if s != null else 0
        ammo_label.text = "FISTS   •   blades %s" % BQEPCatalog.format_count(n2)
    ammo_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4) if empty else Color(0.85, 0.94, 1.0))
    ammo_icon.queue_redraw()
    refill_button.visible = empty
    if empty:
        if w == BLADES:
            var pack := BQEPCatalog.blade_pack(BQEPCatalog.QUICK_REFILL_PACK)
            refill_button.text = "REFILL %d  •  %d" % [int(pack["count"]), int(pack["cost"])]
        else:
            refill_button.text = "AMMO +%d  •  %d" % [int(g["ammo_pack"]), int(g["ammo_cost"])]
    if help_panel.visible:
        _fill_help()

## HUD REFILL: buys the quick blade pack (or ammo for the gun in hand). Short of coins: opens COINS.
func refill() -> bool:
    var s := _state()
    if s == null:
        return false
    var w := current_weapon()
    var r: Dictionary
    if w == BLADES or gun_by_name(w).is_empty():
        r = s.ep_buy_blade_pack(BQEPCatalog.QUICK_REFILL_PACK)
    else:
        r = s.ep_buy_ammo(String(gun_by_name(w)["id"]))
    if not r["ok"] and String(r.get("reason", "")) == "not_enough_credits":
        open_store("CREDITS")
    _refresh_hud()
    return bool(r["ok"])

func toggle_help() -> void:
    help_panel.visible = not help_panel.visible
    if help_panel.visible:
        _fill_help()

func _fill_help() -> void:
    var lines: Array = ["EP — WHAT EACH BUTTON DOES"]
    var keys := {"FIRE": "G / right mouse", "WEAPON": "T", "SPEED": "R (hold)", "BLADE": "Q", "SURGE": "X", "ATTACK": "F", "DASH": "V", "JUMP": "Space", "ACTION": "E", "SPRINT": "Shift"}
    for k in BUTTON_HELP:
        var lock := ""
        if k == "BLADE" and not owns("power_blade_storm"): lock = "  [LOCKED]"
        if k == "SURGE" and not owns("power_surge"): lock = "  [LOCKED]"
        lines.append("%s (%s)%s — %s" % [k, keys[k], lock, BUTTON_HELP[k]])
    lines.append("\nWeapon now: %s.  Tap ? HOW TO again to close." % current_weapon())
    help_label.text = "\n".join(lines)

func show_toast(text: String, seconds := 3.0) -> void:
    toast_label.text = text
    toast_label.visible = true
    _toast_time = seconds

## The first time each button is pressed as EP, a short line explains what it does.
func _first_press_hints() -> void:
    for pair in [["fire", "FIRE"], ["weapon_next", "WEAPON"], ["ability_secondary", "SPEED"], ["ability_primary", "BLADE"], ["ability_ultimate", "SURGE"], ["attack", "ATTACK"]]:
        var action: String = pair[0]
        if _seen_actions.has(action) or not InputMap.has_action(action):
            continue
        if Input.is_action_just_pressed(action):
            _seen_actions[action] = true
            show_toast("%s — %s" % [pair[1], BUTTON_HELP[pair[1]]])
