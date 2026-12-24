extends Node
class_name BQEllaEntourage
## Ella's arrival and security detail in Landly City.
##
## Selecting Ella in the city brings in her BQ tech helicopter: it flies in, hovers, and she rappels
## down a rope with her two bodyguards, lands with a hero landing, and the helicopter leaves.
## The bodyguards (suits, sunglasses, earpieces) then follow her, stand guard when she stops, and
## return fire at enemies that come close. If she gets far away (ring teleport, a long sprint) they
## catch up.
##
## Hiring: bodyguards are hired with credits from the GUARDS shop (scripts/bodyguard_shop.gd), which
## appears while Ella is in the city. BQGameState holds the contract (squad size + time left); the
## contract clock only runs while the guards are deployed. Hiring mid-mission sends the new guards
## jogging in; when the contract runs out they stand down.

const HELICOPTER_PATH := "res://assets/world/landly_city/models/vehicles/bq_helicopter.glb"
## Six suited agents, men and women alternating (tools/city_builder/guards_pro.py).
const GUARD_MODELS := ["res://assets/world/landly_city/models/people/bodyguard_01.glb", "res://assets/world/landly_city/models/people/bodyguard_04.glb", "res://assets/world/landly_city/models/people/bodyguard_02.glb",
    "res://assets/world/landly_city/models/people/bodyguard_05.glb", "res://assets/world/landly_city/models/people/bodyguard_03.glb", "res://assets/world/landly_city/models/people/bodyguard_06.glb"]
const MELEE_RANGE := 1.9
const MELEE_DAMAGE := 14
const GUARD_SCRIPT := preload("res://scripts/ella_guard.gd")
const OPS_SCRIPT := preload("res://scripts/ella_ops.gd")
const SHOP_SCRIPT := preload("res://scripts/bodyguard_shop.gd")
# behind-left, behind-right, then the flanks of a diamond for the elite detail (hero space, +Z = facing)
const GUARD_OFFSETS := [Vector3(-1.4, 0, -1.6), Vector3(1.4, 0, -1.6), Vector3(-2.3, 0, 0.6), Vector3(2.3, 0, 0.6), Vector3(-1.0, 0, -3.3), Vector3(1.0, 0, -3.3), Vector3(-3.0, 0, -2.4), Vector3(3.0, 0, -2.4)]
# evacuation: a tight ring around Ella
const EVAC_OFFSETS := [Vector3(-0.9, 0, -0.7), Vector3(0.9, 0, -0.7), Vector3(-0.9, 0, 0.9), Vector3(0.9, 0, 0.9), Vector3(0, 0, -1.2), Vector3(0, 0, 1.3), Vector3(-1.6, 0, 0.1), Vector3(1.6, 0, 0.1)]
# Owner (21 Dec): no limit on hired guards. A phone can only draw so many fighting people, so at most
# ON_SCREEN_CAREER (career) / ON_SCREEN_LIVE (live arenas, up to 60 players) walk with Ella; the rest are
# RESERVES: when a guard goes down, a fresh reserve runs in from behind and takes his place.
const ON_SCREEN_CAREER := 8
const ON_SCREEN_LIVE := 3
const RESERVE_DELAY := 2.5
const THREAT_MEMORY_MS := 8000
const SUPPRESS_TIME := 2.5
const EVAC_HEALTH := 0.4
const GUARD_RANGE := 15.0
const GUARD_DAMAGE := 9
const ARRIVAL_HOVER := 9.0

var player: CharacterBody3D
var guards: Array = []
var _arriving := false
var _heli: Node3D
var _last_id := ""
var shop: CanvasLayer
var ops: Node
var evacuating := false
var _evac_quiet := 0.0
var _regen := 0.0
var _decoy_cd := 0.0
var _last_attacker: Node3D
var reserves_used := 0          # reserves that already replaced a fallen guard this deployment
var _reserve_timer := 0.0
var _spawn_serial := 0

func _ready() -> void:
    add_to_group("bq_protectors")
    player = get_parent() as CharacterBody3D
    if player != null and player.get_node_or_null("AgentSquad") == null:
        var squad := BQAgentSquad.new()
        squad.name = "AgentSquad"
        player.add_child.call_deferred(squad)   # hired sniper / bomber / convoy agents, for every hero
    ops = OPS_SCRIPT.new()
    ops.name = "EllaOps"
    add_child(ops)
    var system := player.get_node_or_null("CharacterSystem") if player != null else null
    if system != null:
        system.character_changed.connect(_on_character_changed)
        _on_character_changed.call_deferred(system.get_active_character())
    var state := _state()
    if state != null and state.has_signal("bodyguards_changed"):
        state.bodyguards_changed.connect(_on_bodyguards_changed)

func _state() -> Node:
    return get_node_or_null("/root/BQGameState")

## All guards Ella has paid for (no limit).
func total_hired() -> int:
    var state := _state()
    if state == null or not state.has_method("get_bodyguard_count"):
        return 0
    return int(state.get_bodyguard_count())

func on_screen_limit() -> int:
    var o := get_node_or_null("/root/BQOnline")
    var live: bool = o != null and bool(o.get("in_room"))
    return mini(ON_SCREEN_LIVE if live else ON_SCREEN_CAREER, GUARD_OFFSETS.size())

## Guards walking with Ella right now.
func hired_count() -> int:
    return mini(total_hired(), on_screen_limit())

## Paid guards waiting to step in.
func reserves_left() -> int:
    return maxi(0, total_hired() - hired_count() - reserves_used)

func _in_city() -> bool:
    var scene := get_tree().current_scene
    return scene != null and scene.get_node_or_null("LandlyCity") != null and player.is_inside_tree()

func bodyguards_available() -> bool:
    return hired_count() > 0

func _on_character_changed(character: Dictionary) -> void:
    var id := String(character.get("id", ""))
    if id == _last_id:
        return
    _last_id = id
    if id != "ella":
        _dismiss()
        _show_shop(false)
        if ops != null: ops.set_enabled(false)
        return
    if not _in_city():
        return
    _show_shop(true)
    if ops != null: ops.set_enabled(true)
    if bodyguards_available():
        _spawn_guards(hired_count())
    start_arrival()

func _show_shop(on: bool) -> void:
    if on and shop == null:
        shop = SHOP_SCRIPT.new()
        shop.name = "BodyguardShop"
        add_child(shop)
    if shop != null:
        shop.visible = on
        if not on and shop.has_method("close"):
            shop.close()

## Contract bought or ended: bring in the new guards on foot, or stand the extras down.
func _on_bodyguards_changed(count: int, _seconds_left: float) -> void:
    if _last_id != "ella" or player == null or not _in_city():
        return
    reserves_used = 0
    count = mini(count, on_screen_limit())
    while guards.size() > count:
        var g = guards.pop_back()
        if is_instance_valid(g):
            g.queue_free()
    if guards.size() < count:
        var first_new := guards.size()
        _spawn_guards(count)
        if not _arriving:
            var back := -player.global_transform.basis.z.normalized()
            for i in range(first_new, guards.size()):
                var g: Node3D = guards[i]
                g.global_position = _guard_goal(i) + back * 14.0 + player.global_transform.basis.x * (i - 1.5) * 2.0

# ------------------------------------------------------------------ helicopter arrival
func start_arrival() -> void:
    if _arriving or player == null:
        return
    var packed := load(HELICOPTER_PATH) as PackedScene
    if packed == null:
        return
    _arriving = true
    var scene := get_tree().current_scene
    _heli = packed.instantiate() as Node3D
    _heli.name = "EllaHelicopter"
    scene.add_child(_heli)
    var ground := player.global_position
    var facing := player.global_transform.basis.z
    facing.y = 0.0
    facing = facing.normalized() if facing.length_squared() > 0.01 else Vector3.FORWARD
    var hover := ground + Vector3.UP * ARRIVAL_HOVER - Vector3(1.05, 1.0, 0.3)
    _heli.global_position = hover - facing * 40.0 + Vector3.UP * 14.0
    _heli.look_at(_heli.global_position + facing, Vector3.UP, true)
    # Ella rides the rope: hide control, park her at the door.
    player.set_physics_process(false)
    player.velocity = Vector3.ZERO
    var pres := player.get_node_or_null("CharacterPresentation")
    var rope := _make_rope()
    var t0 := create_tween()
    t0.tween_property(_heli, "global_position", hover, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    for g in guards:
        (g as Node3D).visible = false
    player.global_position = hover + Vector3(1.05, 1.0, 0.3)
    player.visible = false
    await t0.finished
    if not _alive():
        _abort_arrival(ground, rope)
        return
    # rappel down
    player.visible = true
    if pres != null and pres.has_method("play_action_animation"):
        pres.play_action_animation("rope_descend", 2.2)
    rope.visible = true
    var top := player.global_position
    _rope = rope
    _rope_top = top
    _rope_ground = ground
    var t1 := create_tween()
    t1.tween_method(_rope_step, top.y, ground.y, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    # bodyguards follow her down one after the other
    for i in guards.size():
        var g: Node3D = guards[i]
        var land := _guard_goal(i)
        g.global_position = Vector3(land.x, top.y, land.z)
        g.visible = true
        var tg := create_tween()
        tg.tween_interval(0.35 + 0.3 * i)
        tg.tween_property(g, "global_position", land, 1.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
        if g is BQEllaGuard:
            tg.tween_callback((g as BQEllaGuard).crack_gun)
    await t1.finished
    if not _alive():
        _abort_arrival(ground, rope)
        return
    if pres != null and pres.has_method("play_action_animation"):
        pres.play_action_animation("hero_landing")
        _land_fx(ground)
    rope.queue_free()
    player.set_physics_process(true)
    # helicopter climbs away
    var t2 := create_tween()
    t2.tween_interval(0.6)
    t2.tween_property(_heli, "global_position", _heli.global_position + Vector3.UP * 25.0 + _heli.global_transform.basis.z * 60.0, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
    t2.tween_callback(_heli.queue_free)
    _arriving = false

## The helicopter went away mid-arrival (shot down, scene change, test cleanup): never leave the hero frozen
## in the air - put her and the guards on the ground and give control back.
func _abort_arrival(ground: Vector3, rope: Node) -> void:
    if is_instance_valid(rope):
        rope.queue_free()
    _rope = null
    _arriving = false
    if not is_instance_valid(player):
        return
    player.global_position = ground
    player.velocity = Vector3.ZERO
    player.visible = true
    player.set_physics_process(true)
    for i in guards.size():
        var g := guards[i] as Node3D
        if is_instance_valid(g):
            g.global_position = _guard_goal(i)
            g.visible = true

var _rope: MeshInstance3D
var _rope_top := Vector3.ZERO
var _rope_ground := Vector3.ZERO

func _rope_step(y: float) -> void:
    if not _alive():
        return
    player.global_position = Vector3(_rope_ground.x, y, _rope_ground.z)
    _update_rope(_rope, _rope_top, player.global_position + Vector3.UP * 1.5)

func _process(delta: float) -> void:
    if _heli != null and is_instance_valid(_heli):
        var main := _heli.get_node_or_null("MainRotor") as Node3D
        if main != null:
            main.rotate_object_local(Vector3.UP, delta * 28.0)
        var tail := _heli.get_node_or_null("TailRotor") as Node3D
        if tail != null:
            tail.rotate_object_local(Vector3.UP, delta * 40.0)

func _alive() -> bool:
    return is_instance_valid(self) and is_inside_tree() and is_instance_valid(player) and is_instance_valid(_heli)

func is_arriving() -> bool:
    return _arriving

func _make_rope() -> MeshInstance3D:
    var rope := MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = 0.02
    cm.bottom_radius = 0.02
    cm.height = 1.0
    rope.mesh = cm
    var m := StandardMaterial3D.new()
    m.albedo_color = Color(0.1, 0.1, 0.1)
    rope.material_override = m
    rope.visible = false
    get_tree().current_scene.add_child(rope)
    return rope

func _update_rope(rope: MeshInstance3D, a: Vector3, b: Vector3) -> void:
    if not is_instance_valid(rope):
        return
    var len := maxf(0.05, a.distance_to(b))
    rope.global_position = (a + b) * 0.5
    rope.scale = Vector3(1, len, 1)

func _land_fx(at: Vector3) -> void:
    var scene := get_tree().current_scene
    var ring := MeshInstance3D.new()
    var tm := TorusMesh.new()
    tm.inner_radius = 0.9
    tm.outer_radius = 1.0
    ring.mesh = tm
    var m := StandardMaterial3D.new()
    m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    m.albedo_color = Color(0.22, 1.0, 0.45)
    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    ring.material_override = m
    scene.add_child(ring)
    ring.global_position = at + Vector3.UP * 0.05
    var tw := ring.create_tween()
    tw.set_parallel(true)
    tw.tween_property(ring, "scale", Vector3(4, 1, 4), 0.45)
    tw.tween_property(ring, "transparency", 1.0, 0.5)
    tw.chain().tween_callback(ring.queue_free)

# ------------------------------------------------------------------ bodyguards
func _spawn_guards(count: int = 2) -> void:
    var scene := get_tree().current_scene
    for i in range(guards.size(), mini(count, on_screen_limit())):
        var g := _new_guard(i)
        if g == null:
            continue
        scene.add_child(g)
        BQTeamMarker.attach(g, true, "bodyguard")
        g.global_position = _guard_goal(i)
        guards.append(g)
        if not _arriving:
            g.crack_gun.call_deferred()

func _new_guard(i: int) -> BQEllaGuard:
    var packed := load(GUARD_MODELS[(i + _spawn_serial) % GUARD_MODELS.size()]) as PackedScene
    if packed == null:
        return null
    var g: BQEllaGuard = GUARD_SCRIPT.new()
    _spawn_serial += 1
    g.name = "EllaBodyguard_%d_%d" % [i + 1, _spawn_serial]
    g.setup(packed, i)
    return g

## A guard is down and Ella still has paid reserves: a fresh guard runs in from behind, cracks his gun
## and takes the same place in the formation (the fallen one is carried off).
func _replace_fallen(delta: float) -> void:
    if reserves_left() <= 0:
        return
    _reserve_timer -= delta
    if _reserve_timer > 0.0:
        return
    for i in guards.size():
        var g = guards[i]
        if is_instance_valid(g) and (g as BQEllaGuard).defeated_state:
            var fresh := _new_guard(i)
            if fresh == null:
                return
            get_tree().current_scene.add_child(fresh)
            var back := -player.global_transform.basis.z.normalized()
            fresh.global_position = _guard_goal(i) + back * 12.0
            (g as Node).queue_free()
            guards[i] = fresh
            reserves_used += 1
            _reserve_timer = RESERVE_DELAY
            fresh.crack_gun.call_deferred()
            _notify("SECURITY", "Reserve guard moving in — %d reserve%s left" % [reserves_left(), "" if reserves_left() == 1 else "s"])
            return

func _exit_tree() -> void:
    if is_instance_valid(player) and not player.is_physics_processing():
        player.set_physics_process(true)
        player.visible = true

func _dismiss() -> void:
    for g in guards:
        if is_instance_valid(g):
            g.queue_free()
    guards.clear()
    evacuating = false

func _guard_goal(i: int) -> Vector3:
    var b := player.global_transform.basis
    var table: Array = EVAC_OFFSETS if evacuating else GUARD_OFFSETS
    var off: Vector3 = table[i % table.size()]
    var p := player.global_position + b.x.normalized() * off.x + b.z.normalized() * off.z
    p.y = player.global_position.y
    return p

func _play(g: Node3D, clip: String) -> void:
    if g is BQEllaGuard:
        (g as BQEllaGuard).play(clip)

func active_guards() -> Array:
    var out: Array = []
    for g in guards:
        if is_instance_valid(g) and (g as BQEllaGuard).is_active():
            out.append(g)
    return out

# ------------------------------------------------------------------ threats
## Called (group "bq_protectors") by an enemy the moment it hits Ella.
func on_principal_attacked(attacker: Node) -> void:
    if attacker is Node3D:
        _last_attacker = attacker
    if _last_id == "ella" and not guards.is_empty():
        _evac_quiet = 0.0

func guard_range() -> float:
    var state := _state()
    return GUARD_RANGE * (1.6 if state != null and state.has_method("has_tech") and state.has_tech("drone_swarm") else 1.0)

## Anyone coming against Ella: enemies that hit her recently, then enemies engaging her (targeting her and
## close). Citizens and idle patrols are never shot. Attackers come first, nearest first.
func current_threats() -> Array:
    var out: Array = []
    if player == null:
        return out
    var now := Time.get_ticks_msec()
    var r := guard_range()
    var attackers: Array = []
    var engaged: Array = []
    for e in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(e) or not e is Node3D or e.get("defeated_state") == true:
            continue
        var d: float = (e as Node3D).global_position.distance_to(player.global_position)
        var hit_ms = e.get("last_hit_principal_ms")
        if hit_ms != null and now - int(hit_ms) < THREAT_MEMORY_MS and d < r * 2.0:
            attackers.append([d, e])
        elif d < r and e.has_method("_is_engaged") and e._is_engaged():
            engaged.append([d, e])
        elif d < r * 0.6 and e.is_in_group("boss"):
            engaged.append([d, e])
    attackers.sort_custom(func(a, b): return a[0] < b[0])
    engaged.sort_custom(func(a, b): return a[0] < b[0])
    for pair in attackers + engaged:
        out.append(pair[1])
    return out

func evacuate(on := true) -> void:
    evacuating = on
    _evac_quiet = 0.0

func _physics_process(delta: float) -> void:
    if guards.is_empty() or _arriving or player == null:
        return
    var state := _state()
    if state != null and state.has_method("consume_bodyguard_time"):
        state.consume_bodyguard_time(delta)
        if guards.is_empty():
            return
    _replace_fallen(delta)
    var threats := current_threats()
    _support_tech(delta, threats, state)
    # evacuation: Ella hurt while under attack (or ordered) -> tight ring, rear guards hold and suppress
    var hp_frac := float(player.get("health")) / maxf(1.0, float(player.get("max_health")))
    if not threats.is_empty() and hp_frac <= EVAC_HEALTH and not evacuating:
        evacuate(true)
        _notify("SECURITY", "Guards: \"Principal hit — moving her out!\"")
    if evacuating:
        _evac_quiet = 0.0 if not threats.is_empty() else _evac_quiet + delta
        if _evac_quiet > 5.0:
            evacuating = false
    var flying: bool = player.get_node_or_null("AbilitySystem") != null and player.get_node("AbilitySystem").get("flying") == true
    var riding: bool = player.get("in_vehicle") == true
    var rear_count := 2 if evacuating and guards.size() >= 3 else 0
    for i in guards.size():
        var g: BQEllaGuard = guards[i]
        if not is_instance_valid(g):
            continue
        g.tick(delta)
        if g.defeated_state or g.role == "ride":
            continue
        var threat: Node3D = null
        if not threats.is_empty():
            threat = threats[i % threats.size()] if i < threats.size() else threats[0]
        var goal := _guard_goal(i)
        var hold := false
        var is_rear := rear_count > 0 and i >= guards.size() - rear_count and threat != null
        match g.role:
            "door", "block", "board":
                goal = g.order_point
            "hold":
                hold = true
        if is_rear:
            # stand between Ella and the attacker, crouched, firing
            var away := (threat.global_position - player.global_position)
            away.y = 0.0
            goal = player.global_position + away.normalized() * 3.0 + player.global_transform.basis.x * (1.2 if i % 2 == 0 else -1.2)
        if g.role == "block" and is_instance_valid(g.order_node):
            goal = g.order_node.global_position.lerp(g.order_point, 0.35)
        var shielding: bool = g.shield != null and threat != null and is_instance_valid(threat) and g.role == "follow"
        g.raise_shield(shielding)
        if shielding:
            # shield wall: 1.3 m in front of Ella on the line to the attacker (a little apart from each other)
            var line := threat.global_position - player.global_position
            line.y = 0.0
            var side_off := player.global_transform.basis.x * (0.55 if i % 4 == 1 else -0.55)
            goal = player.global_position + line.normalized() * 1.3 + side_off
        var to := goal - g.global_position
        to.y = 0.0
        var dist := to.length()
        if (dist > 25.0 and g.role == "follow") or (flying and g.role == "follow"):
            g.global_position = goal   # catch up after teleports / long jumps
            dist = 0.0
        var speed := 0.0
        if dist > 0.35 and not hold:
            speed = clampf(dist * 2.2, 1.4, 9.5 if evacuating else 9.0)
            g.global_position += to.normalized() * minf(speed * delta, dist)
        g.global_position.y = lerpf(g.global_position.y, player.global_position.y if not riding else g.global_position.y, minf(1.0, delta * 8.0))
        var look_dir := to if speed > 0.0 else player.global_transform.basis.z
        if threat != null and is_instance_valid(threat) and g.role != "door":
            look_dir = threat.global_position - g.global_position
        elif g.role == "block" and is_instance_valid(g.order_node):
            look_dir = g.order_node.global_position - g.global_position
        look_dir.y = 0.0
        if look_dir.length_squared() > 0.001:
            g.rotation.y = lerp_angle(g.rotation.y, atan2(look_dir.x, look_dir.z), minf(1.0, delta * 9.0))
        if g.role in ["door", "block"] and speed < 0.5:
            continue   # ops drives the door / stop / push actions
        if threat != null and is_instance_valid(threat):
            if is_rear and speed < 0.5:
                g.play("crouch_aim")
            elif speed > 4.0:
                g.play("escort_run" if evacuating else "run_armed")
            elif speed > 0.0:
                g.play("walk_armed")
            else:
                g.play("aim")
            if g.shot_timer <= 0.0 and speed < 6.0:
                var rate: float = float(g.loadout.get("rate", 0.8)) if g is BQEllaGuard else 0.8
                g.shot_timer = (rate * 0.7 if evacuating else rate) + 0.12 * i
                if g is BQEllaGuard and g.global_position.distance_to(threat.global_position) < MELEE_RANGE:
                    _guard_strike(g, threat)   # enemy at arm's length: punch / kick instead of shooting
                else:
                    _guard_shoot(g, threat)
        elif speed > 4.0:
            g.play("escort_run" if evacuating else "run_armed")
        elif speed > 0.0:
            # women on the detail catwalk while escorting (owner brief); in a fight they go back to walk_armed
            g.play("catwalk" if g is BQEllaGuard and g.catwalks else "walk_armed")
        else:
            g.play("idle_armed" if i % 2 == 0 else ("signal" if int(Time.get_ticks_msec() / 7000) % 4 == 0 and i == 1 else "idle_armed"))

## Close-quarters fight: jab-cross or front kick, knocks the attacker back.
func _guard_strike(g: BQEllaGuard, target: Node3D) -> void:
    if not BQTeams.can_hurt(g, target):
        return
    g.act("kick" if (g.index + int(Time.get_ticks_msec() / 900)) % 3 == 0 else "punch")
    BQTeams.hurt(target, MELEE_DAMAGE)
    if is_instance_valid(target) and target is CharacterBody3D:
        var push := (target.global_position - g.global_position)
        push.y = 0.0
        (target as CharacterBody3D).velocity += push.normalized() * 4.0

func _guard_shoot(g: Node3D, target: Node3D) -> void:
    if not target.has_method("take_damage"):
        return
    var from: Vector3 = (g as BQEllaGuard).muzzle_position() if g is BQEllaGuard else g.global_position + Vector3.UP * 1.4
    var to := target.global_position + Vector3.UP * 1.0
    var abilities := player.get_node_or_null("AbilitySystem")
    if abilities != null and abilities.has_method("_spawn_tracer"):
        abilities._spawn_tracer(from, to, (g as BQEllaGuard).loadout.get("tracer", Color(1.0, 0.8, 0.35)) if g is BQEllaGuard else Color(1.0, 0.8, 0.35))
    _muzzle_flash(from)
    if g is BQEllaGuard:
        var gg := g as BQEllaGuard
        if gg.lock_time <= 0.0 and gg.clip == "aim":
            gg.act("fire")
    # Real bullet: Ella, the hero and the other guards are never hit; whoever is in the way of an enemy is.
    var victim := BQTeams.bullet(g, from, to)
    if victim == null:
        return
    target = victim as Node3D
    BQTeams.hurt(target, int((g as BQEllaGuard).loadout.get("damage", GUARD_DAMAGE)) if g is BQEllaGuard else GUARD_DAMAGE)
    if is_instance_valid(target) and target.has_method("apply_suppression"):
        var state := _state()
        var t := SUPPRESS_TIME * (2.0 if state != null and state.has_method("has_tech") and state.has_tech("hack_glove") else 1.0)
        target.apply_suppression(t, g)

func _muzzle_flash(at: Vector3) -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var light := OmniLight3D.new()
    light.light_color = Color(1.0, 0.8, 0.4)
    light.light_energy = 3.0
    light.omni_range = 3.0
    scene.add_child(light)
    light.global_position = at
    var tw := light.create_tween()
    tw.tween_property(light, "light_energy", 0.0, 0.08)
    tw.tween_callback(light.queue_free)

## Med-Nano regeneration and the Holo Decoy (Ella's STORE tech).
func _support_tech(delta: float, threats: Array, state: Node) -> void:
    if state == null or not state.has_method("has_tech"):
        return
    _decoy_cd = maxf(0.0, _decoy_cd - delta)
    if threats.is_empty() and state.has_tech("med_nano") and player.has_method("heal"):
        _regen += delta * 2.0
        if _regen >= 1.0:
            player.heal(int(_regen))
            _regen -= int(_regen)
    var hp_frac := float(player.get("health")) / maxf(1.0, float(player.get("max_health")))
    if not threats.is_empty() and hp_frac < 0.3 and _decoy_cd <= 0.0 and state.has_tech("holo_decoy"):
        _decoy_cd = 25.0
        _spawn_decoy(threats)

func _spawn_decoy(threats: Array) -> void:
    var scene := get_tree().current_scene
    var decoy := Node3D.new()
    decoy.name = "EllaHoloDecoy"
    decoy.set_script(load("res://scripts/ella_decoy.gd"))
    scene.add_child(decoy)
    decoy.global_position = player.global_position - player.global_transform.basis.z * 4.0
    for e in threats:
        if is_instance_valid(e):
            e.set("target", decoy)
            if e.has_method("apply_suppression"):
                e.set("suppressed_time", maxf(float(e.get("suppressed_time")), 6.0))
    _notify("HOLO DECOY", "A hologram of Ella draws their fire")

func _notify(title: String, msg: String) -> void:
    var state := _state()
    if state != null:
        state.notification_requested.emit(title, msg)
