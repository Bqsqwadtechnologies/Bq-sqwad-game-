extends Node3D
## Another player's hero in Landly City during online play: their real 3D model, smoothly following the
## positions and animations their game sends. Hidden while Goodshina is in Disappearance.

const PRESENTATION := preload("res://scripts/character_presentation.gd")

var hero := ""
var model: Node3D
var anim: AnimationPlayer
var target_pos := Vector3.ZERO
var target_yaw := 0.0
var _has_pos := false
var _last_seen := 0.0
var _action_until := 0.0
var name_label: Label3D
## Tier 50: team (-1 = not in Tier 50), in a car, and the RED DOT every hunter carries over their head.
var team := -1
var in_car := false
var red_dot: MeshInstance3D
## TIER 50 PvP (one damage table, BQDamage): a rival is in group "enemies" — every weapon, power, guard
## and car gun can hit them. Hits are worked out here as a PERCENT of their life and sent to their phone
## ("phit" hero, "chit" car, "ghit" guard, "pctl" control), which applies them. 100 % life for everyone.
var pid := ""
var hostile := false
var health := 100.0
var max_health := 100.0
var defeated_state := false
var last_hit_principal_ms := 0
var hitbox: StaticBody3D
var car_vis: Node3D
var car_model := ""
var car_life := 100.0
var guard_nodes: Array = []
var _guard_states: Array = []
var _pending := {}            # kind -> accumulated percent, sent every SEND_EVERY
var _send_t := 0.0
const SEND_EVERY := 0.12
const GUARD_SHOW_M := 80.0
const VEHICLES := "res://assets/world/landly_city/models/vehicles/"
const GUARD_MODELS := ["bodyguard_01", "bodyguard_04", "bodyguard_02", "bodyguard_05"]

func _ready() -> void:
    name_label = Label3D.new()
    name_label.position = Vector3(0, 2.05, 0)
    name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    name_label.font_size = 42
    name_label.outline_size = 10
    name_label.modulate = Color(1.0, 0.9, 0.4)
    name_label.no_depth_test = true
    add_child(name_label)
    hitbox = StaticBody3D.new()
    hitbox.name = "Hitbox"
    hitbox.collision_layer = 4
    hitbox.collision_mask = 0
    var cs := CollisionShape3D.new()
    var cap := CapsuleShape3D.new()
    cap.radius = 0.4
    cap.height = 1.8
    cs.shape = cap
    cs.position = Vector3(0, 0.9, 0)
    hitbox.add_child(cs)
    add_child(hitbox)

func apply_state(s: Dictionary) -> void:
    _last_seen = Time.get_ticks_msec() / 1000.0
    if pid == "" and s.has("id"):
        pid = String(s["id"])
    var h := String(s.get("h", "ziking"))
    if h != hero:
        _load_hero(h)
    var p: Array = s.get("p", [0, 0, 0])
    target_pos = Vector3(float(p[0]), float(p[1]), float(p[2]))
    target_yaw = float(s.get("r", 0.0))
    if not _has_pos:
        global_position = target_pos
        rotation.y = target_yaw
        _has_pos = true
    name_label.text = String(s.get("n", "Hero"))
    visible = not bool(s.get("hid", false))
    in_car = bool(s.get("car", false))
    health = clampf(float(s.get("hp", 100)), 0.0, 100.0)
    defeated_state = health <= 0.0
    set_meta("life_kind", hero if hero != "" else "ziking")
    var veh = s.get("veh", null)
    if typeof(veh) == TYPE_DICTIONARY and int(veh.get("s", 0)) == 0:
        _show_car(veh)
    else:
        _hide_car()
    _apply_ride(veh)
    var g = s.get("g", [])
    _guard_states = g if typeof(g) == TYPE_ARRAY else []
    var a := String(s.get("a", ""))
    if anim != null and not a.is_empty() and anim.has_animation(a) and Time.get_ticks_msec() / 1000.0 > _action_until:
        if anim.current_animation != a:
            anim.play(a, 0.15)

## SHARED ONLINE CARS: they sit in someone's car (veh.rid = that driver's id, veh.s = seat, veh.o = offset
## from the car in the car's own frame) — drawn in that seat of the car on this phone.
var ride_pid := ""
var ride_seat := -1
var ride_offset := Vector3.ZERO
var ride_car: Node3D
func _apply_ride(veh) -> void:
    if typeof(veh) == TYPE_DICTIONARY and String(veh.get("rid", "")) != "" and int(veh.get("s", 0)) > 0:
        ride_pid = String(veh["rid"])
        ride_seat = int(veh["s"])
        var o = veh.get("o", [])
        ride_offset = Vector3(float(o[0]), float(o[1]), float(o[2])) if typeof(o) == TYPE_ARRAY and o.size() == 3 else Vector3.ZERO
    elif ride_pid != "":
        BQSharedRide.leave_ride(self)
        ride_pid = ""
        ride_seat = -1

func play_action(action: String) -> void:
    remote_power_fx(action)
    if anim == null:
        return
    var key := String(PRESENTATION.ABILITY_ACTIONS.get(action, ""))
    if key.is_empty():
        return
    for clip in PRESENTATION.ACTION_CLIPS.get(key, [key]):
        if anim.has_animation(clip):
            anim.play(clip, 0.08)
            _action_until = Time.get_ticks_msec() / 1000.0 + anim.get_animation(clip).length
            return

func _load_hero(h: String) -> void:
    hero = h
    if model != null:
        model.queue_free()
        model = null
        anim = null
    var path := String(PRESENTATION.MODEL_PATHS.get(h, ""))
    if path.is_empty() or not ResourceLoader.exists(path):
        return
    _hero_path = path
    _try_hero()

## ANTI-HANG: a friend's hero model (tens of MB) loads on a background thread; the game keeps drawing and
## the model pops in when it is ready (it used to freeze every phone in the room when someone joined).
var _hero_path := ""
func _try_hero() -> void:
    var packed := packed_async(_hero_path)
    if packed == null:
        return
    _hero_path = ""
    model = packed.instantiate() as Node3D
    add_child(model)
    anim = _find_anim(model)
    if anim != null:
        for n in anim.get_animation_list():
            if String(n) in PRESENTATION.LOOPING_CLIPS:
                anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR

## A PackedScene now if it is loaded, else starts loading it on a thread and returns null (ask again later).
static func packed_async(path: String) -> PackedScene:
    if path == "":
        return null
    if ResourceLoader.has_cached(path):
        return ResourceLoader.load(path) as PackedScene
    match ResourceLoader.load_threaded_get_status(path):
        ResourceLoader.THREAD_LOAD_LOADED:
            return ResourceLoader.load_threaded_get(path) as PackedScene
        ResourceLoader.THREAD_LOAD_IN_PROGRESS:
            return null
        ResourceLoader.THREAD_LOAD_FAILED:
            return null
    ResourceLoader.load_threaded_request(path, "PackedScene", true)
    return null

func _find_anim(n: Node) -> AnimationPlayer:
    if n is AnimationPlayer:
        return n
    for c in n.get_children():
        var f := _find_anim(c)
        if f != null:
            return f
    return null

func _process(delta: float) -> void:
    if _hero_path != "":
        _try_hero()
    if not _has_pos:
        return
    global_position = global_position.lerp(target_pos, minf(1.0, delta * 10.0))
    if global_position.distance_to(target_pos) > 12.0:
        global_position = target_pos  # teleports and respawns snap straight there
    rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 10.0))
    # a player whose game stopped sending for 8 s has gone
    if Time.get_ticks_msec() / 1000.0 - _last_seen > 8.0:
        _free_guards()
        queue_free()
        return
    _sync_guards(delta)
    BQSharedRide.place_rider(self)
    _send_t -= delta
    if _send_t <= 0.0 and not _pending.is_empty():
        _send_t = SEND_EVERY
        _flush()

## Tier 50 look: hunters (teams 6-15) wear a glowing RED DOT; your own teammates' names are green,
## rival escorts blue, everyone else white.
func set_team(t: int, my_team: int) -> void:
    if t == team and red_dot != null:
        return
    team = t
    var hunter := t >= 5
    if red_dot == null:
        red_dot = MeshInstance3D.new()
        red_dot.name = "RedDot"
        var sm := SphereMesh.new()
        sm.radius = 0.16
        sm.height = 0.32
        red_dot.mesh = sm
        var mat := StandardMaterial3D.new()
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        mat.albedo_color = Color(1.0, 0.05, 0.05)
        mat.emission_enabled = true
        mat.emission = Color(1.0, 0.0, 0.0)
        mat.emission_energy_multiplier = 3.0
        mat.no_depth_test = true
        red_dot.material_override = mat
        red_dot.position = Vector3(0, 2.4, 0)
        add_child(red_dot)
    red_dot.visible = t >= 0 and hunter
    set_meta("t50_team", t)
    hostile = t >= 0 and my_team >= 0 and t != my_team
    if hostile and not is_in_group("enemies"):
        add_to_group("enemies")
    elif not hostile and is_in_group("enemies"):
        remove_from_group("enemies")
    for gn in guard_nodes:
        if is_instance_valid(gn):
            _guard_groups(gn)
    if t < 0:
        name_label.modulate = Color(1.0, 0.9, 0.4)
    elif t == my_team:
        name_label.modulate = Color(0.35, 1.0, 0.45)
    elif hunter:
        name_label.modulate = Color(1.0, 0.45, 0.4)
    else:
        name_label.modulate = Color(0.45, 0.75, 1.0)

# ------------------------------------------------------------------ Tier 50 PvP hits
func _online() -> Node:
    return get_node_or_null("/root/BQOnline")

func take_damage(amount: int) -> void:
    take_damage_typed(amount, "ballistic")

func take_damage_typed(amount: int, kind := "ballistic") -> void:
    if not hostile or defeated_state or amount <= 0:
        return
    if in_car and car_vis != null:
        take_body_damage(amount, kind)
        return
    # Only this phone's hero / guards can hit a remote proxy here: a kit that didn't name the attacker
    # (star_kit / ziking_kit call take_damage directly) is the local hero.
    var who := BQDamage.attacker
    if who == "":
        who = BQDamage.kind_of(get_tree().get_first_node_in_group("player"))
    var pct := BQDamage.percent(float(amount), hero if hero != "" else "ziking", kind, who)
    health = maxf(0.0, health - pct)        # shown at once; their phone confirms in the next state
    _queue("phit", pct)

## Shots that land in their car body dent THEIR car (their phone runs it).
func take_body_damage(amount: int, kind := "ballistic") -> void:
    if not hostile or amount <= 0:
        return
    if not in_car:
        take_damage_typed(amount, kind)
        return
    var pct := BQDamage.bomb_percent("car") if kind == "bomb" else BQDamage.percent(float(amount), "armoured_car" if hero == "ella" else "car", kind)
    car_life = maxf(0.0, car_life - pct)
    _queue("chit", pct)

func apply_control(t: float) -> void:
    if hostile:
        var o := _online()
        if o != null and o.has_method("t50_send"):
            o.t50_send("pctl", {"to": pid, "t": t})

func apply_suppression(_t: float, _by = null) -> void:
    pass

func _is_engaged() -> bool:
    return hostile

func _queue(kind: String, pct: float) -> void:
    _pending[kind] = float(_pending.get(kind, 0.0)) + pct
    if _send_t <= 0.0:
        _send_t = SEND_EVERY
        _flush()

func _flush() -> void:
    var o := _online()
    for k in _pending:
        if o != null and o.has_method("t50_send"):
            o.t50_send(String(k), {"to": pid, "pct": snappedf(float(_pending[k]), 0.01), "by": int(o.tier50_seat.get("team", -1)) if o.get("tier50_seat") != null else -1})
    _pending.clear()

# ------------------------------------------------------------------ their car
func _show_car(veh: Dictionary) -> void:
    var m := String(veh.get("m", "suv"))
    if car_vis == null or not is_instance_valid(car_vis) or m != car_model:
        _hide_car()
        var path := VEHICLES + m + ".glb"
        if not ResourceLoader.exists(path):
            return
        var packed := packed_async(path)
        if packed == null:
            return   # loading on a thread: drawn with their next packet (8 a second)
        car_model = m
        # SHARED ONLINE CARS: their car is a real BQCityCar in "remote" mode (it never drives itself here;
        # it follows their phone). Team mates walk up to a door and RIDE WITH them (4 seats, seat 0 = driver).
        var car := BQCityCar.new()
        car.name = "Car"
        car.top_level = true    # moves on its own; hits on it still reach this remote (car_of / damageable)
        add_child(car)
        car.setup(packed, "SQUAD CAR", "remote", 0)
        car.mode = "remote"
        car.remote_owner = self
        car.set_meta("model_id", m)
        car.set_meta("remote_pid", pid)
        car.remove_from_group("bq_city_cars")
        car.add_to_group("bq_remote_cars")
        car.take_seat(0, self)
        car_vis = car
    var p: Array = veh.get("p", [global_position.x, global_position.y, global_position.z])
    car_vis.set_meta("goal", Vector3(float(p[0]), float(p[1]), float(p[2])))
    car_vis.set_meta("yaw", float(veh.get("r", rotation.y)))
    car_life = float(veh.get("cl", 100.0))
    if not car_vis.has_meta("placed"):
        car_vis.set_meta("placed", true)
        car_vis.global_position = car_vis.get_meta("goal")
        car_vis.rotation.y = car_vis.get_meta("yaw")

func _hide_car() -> void:
    if car_vis != null and is_instance_valid(car_vis):
        BQSharedRide.eject_local_rider(self, car_vis)
        car_vis.queue_free()
    car_vis = null
    car_model = ""

func _exit_tree() -> void:
    if car_vis != null and is_instance_valid(car_vis):
        BQSharedRide.eject_local_rider(self, car_vis)
    BQSharedRide.leave_ride(self)
    _free_guards()

# ------------------------------------------------------------------ their bodyguards
func _sync_guards(delta: float) -> void:
    if car_vis != null and is_instance_valid(car_vis) and car_vis.has_meta("goal"):
        var before := car_vis.global_position
        car_vis.global_position = before.lerp(car_vis.get_meta("goal"), minf(1.0, delta * 10.0))
        car_vis.rotation.y = lerp_angle(car_vis.rotation.y, float(car_vis.get_meta("yaw")), minf(1.0, delta * 10.0))
        if car_vis is BQCityCar and delta > 0.0:   # wheels turn, the rider's camera swings behind a moving car
            (car_vis as BQCityCar).speed = lerpf((car_vis as BQCityCar).speed, before.distance_to(car_vis.global_position) / delta, 0.2)
    var me := get_viewport().get_camera_3d() if get_viewport() != null else null
    var near := me == null or me.global_position.distance_to(global_position) < GUARD_SHOW_M
    var want := _guard_states.size() if near else 0
    while guard_nodes.size() > want:
        var g = guard_nodes.pop_back()
        if is_instance_valid(g):
            g.queue_free()
    while guard_nodes.size() < want:
        var gn := _make_guard(guard_nodes.size())
        if gn == null:
            break
        guard_nodes.append(gn)
    for i in guard_nodes.size():
        var g: Node3D = guard_nodes[i]
        var st: Array = _guard_states[i]
        if not is_instance_valid(g) or st.size() < 6:
            continue
        var goal := Vector3(float(st[0]), float(st[1]), float(st[2]))
        var moved := g.global_position.distance_to(goal)
        g.global_position = goal if moved > 12.0 else g.global_position.lerp(goal, minf(1.0, delta * 10.0))
        g.rotation.y = lerp_angle(g.rotation.y, float(st[3]), minf(1.0, delta * 10.0))
        g.visible = bool(st[5])
        g.set("health", int(round(float(st[4]) / 100.0 * BQEllaGuard.MAX_HEALTH)))
        g.set("defeated_state", float(st[4]) <= 0.0)
        if g.has_method("play"):
            g.call("play", "down" if float(st[4]) <= 0.0 else ("run_armed" if moved > 1.2 else ("walk_armed" if moved > 0.15 else "idle_armed")))

func _make_guard(i: int) -> Node3D:
    var packed := packed_async("res://assets/world/landly_city/models/people/%s.glb" % GUARD_MODELS[i % GUARD_MODELS.size()])
    if packed == null:
        return null
    var g: BQEllaGuard = load("res://scripts/ella_guard.gd").new()
    g.name = "Guard_%d" % i
    g.setup(packed, i)
    g.set_meta("remote_owner", pid)
    var idx := i
    g.set_meta("on_hit", func(pct: float):
        var o := _online()
        if hostile and o != null and o.has_method("t50_send"):
            o.t50_send("ghit", {"to": pid, "i": idx, "pct": snappedf(pct, 0.01)}))
    _guard_groups(g)
    if get_parent() != null:
        get_parent().add_child(g)
    else:
        add_child(g)
    if not _guard_states.is_empty():
        var st: Array = _guard_states[mini(i, _guard_states.size() - 1)]
        g.global_position = Vector3(float(st[0]), float(st[1]), float(st[2]))
    return g

func _guard_groups(g: Node) -> void:
    g.set_meta("t50_team", team)
    if hostile and not g.is_in_group("enemies"):
        g.add_to_group("enemies")
    elif not hostile and g.is_in_group("enemies"):
        g.remove_from_group("enemies")

func _free_guards() -> void:
    for g in guard_nodes:
        if is_instance_valid(g):
            g.queue_free()
    guard_nodes.clear()


## ONLINE POWER EFFECTS: when a friend uses a power, my screen draws a light version of the same effect on
## their hero (no camera shake, no damage — their own phone does the hit). PHONE-SAFE: only heroes within
## 45 m of my camera, at most one effect every 0.25 s per friend, and skipped while BQPerfGuard has cut
## resolution hard (slow phone).
const FX_RANGE := 45.0
var _fx_next := 0.0

func fx_allowed() -> bool:
    if not is_inside_tree() or not visible:
        return false
    var now := Time.get_ticks_msec() / 1000.0
    if now < _fx_next:
        return false
    var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
    if cam != null and cam.global_position.distance_to(global_position) > FX_RANGE:
        return false
    var guard := get_node_or_null("/root/BQPerfGuard")
    if guard != null and "scale" in guard and float(guard.scale) < 0.6:
        return false
    _fx_next = now + 0.25
    return true

## Which effect a power name draws ("" = none). Static so tests can check the mapping without a scene.
static func fx_kind(action: String, who: String) -> String:
    match action:
        "Energy Burst": return "star_burst"
        "Star Nova": return "star_nova"
        "Enhanced Speed": return "star_speed"
        "Hand Energy": return "star_hand"
        "Speed Burst": return "ep_speed"
        "Electric Surge": return "ep_surge"
        "Blade Shot", "Blade Throw": return "ep_blade"
        "Yellow Electric Strike": return "gs_zap"
        "Disappearance": return "gs_vanish"
        "Reappear": return "gs_reappear"
        "Teleport": return "gs_reappear"
        "Punch", "Rapid Strike", "Sword Cut", "Sword Heavy", "Fire", "Fire — miss": return ""
    if action.ends_with("no target") or action.is_empty():
        return ""
    return "burst" if not who.is_empty() else ""

func remote_power_fx(action: String) -> void:
    var kind := fx_kind(action, hero)
    if kind.is_empty() or not fx_allowed():
        return
    var c := global_position + Vector3.UP * 1.1
    var fwd := -global_transform.basis.z
    match kind:
        "star_burst":
            BQStarFX.flare(self, c, Color(1.0, 0.35, 0.75), 2.0, 0.4, 8.0, 3.0)
            BQStarFX.ring(self, global_position, Color(1.0, 0.35, 0.75), 6.0, 0.5)
            BQStarFX.sparks(self, c, Color(1.0, 0.35, 0.75), 40, 12.0, 0.6, 0.12, -3.0)
        "star_nova":
            BQStarFX.flare(self, c, Color(1.0, 0.85, 0.4), 3.0, 0.5, 4.0, 3.5)
            BQStarFX.ring(self, global_position, Color(1.0, 0.5, 0.8), 10.0, 0.6)
            BQStarFX.ring(self, global_position, Color(1.0, 0.85, 0.4), 6.0, 0.45)
            BQStarFX.sparks(self, c, Color(1.0, 0.6, 0.85), 60, 16.0, 0.7, 0.14, -2.0)
            BQStarFX.light_flash(self, c, Color(1.0, 0.6, 0.85), 8.0, 14.0, 0.4)
        "star_speed":
            BQStarFX.ring(self, global_position, Color(1.0, 0.35, 0.75), 2.5, 0.35)
            BQStarFX.sparks(self, global_position + Vector3.UP * 0.4, Color(1.0, 0.35, 0.75), 24, 6.0, 0.4, 0.12, -2.0, 60.0, -fwd)
        "star_hand":
            BQStarFX.bolt(self, c + fwd * 0.5, c + fwd * 14.0, Color(1.0, 0.4, 0.8), 0.25)
        "ep_speed":
            BQEPFX.zap(self, global_position + Vector3.UP * 0.5, 0.8)
            BQStarFX.sparks(self, global_position + Vector3.UP * 0.4, Color(0.3, 0.9, 1.0), 24, 6.0, 0.4, 0.1, -2.0, 60.0, -fwd)
        "ep_surge":
            BQEPFX.surge(self, 8.0, [])
        "ep_blade":
            BQEPFX.arc(self, c + fwd * 0.6, c + fwd * 10.0, 0.16)
        "gs_zap":
            BQGoodshinaFX.arc(self, c + fwd * 0.5, c + fwd * 9.0)
            BQGoodshinaFX.zap(self, c + fwd * 9.0, 0.9)
        "gs_vanish":
            BQGoodshinaFX.vanish(self)
        "gs_reappear":
            BQGoodshinaFX.reappear(self)
        _:
            BQHeroFX.burst(self, c, BQHeroFX.pal(hero), 0.6)
