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
const GUARD_MODELS := ["res://assets/world/landly_city/models/people/bodyguard_01.glb", "res://assets/world/landly_city/models/people/bodyguard_02.glb"]
const SHOP_SCRIPT := preload("res://scripts/bodyguard_shop.gd")
# behind-left, behind-right, then the flanks of a diamond for the elite detail (hero space, +Z = facing)
const GUARD_OFFSETS := [Vector3(-1.4, 0, -1.6), Vector3(1.4, 0, -1.6), Vector3(-2.3, 0, 0.6), Vector3(2.3, 0, 0.6)]
const GUARD_RANGE := 15.0
const GUARD_DAMAGE := 7
const ARRIVAL_HOVER := 9.0

var player: CharacterBody3D
var guards: Array = []
var _arriving := false
var _heli: Node3D
var _last_id := ""
var shop: CanvasLayer

func _ready() -> void:
    player = get_parent() as CharacterBody3D
    var system := player.get_node_or_null("CharacterSystem") if player != null else null
    if system != null:
        system.character_changed.connect(_on_character_changed)
        _on_character_changed.call_deferred(system.get_active_character())
    var state := _state()
    if state != null and state.has_signal("bodyguards_changed"):
        state.bodyguards_changed.connect(_on_bodyguards_changed)

func _state() -> Node:
    return get_node_or_null("/root/BQGameState")

func hired_count() -> int:
    var state := _state()
    if state == null or not state.has_method("get_bodyguard_count"):
        return 0
    return mini(int(state.get_bodyguard_count()), GUARD_OFFSETS.size())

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
        return
    if not _in_city():
        return
    _show_shop(true)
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
    count = mini(count, GUARD_OFFSETS.size())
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
    await t1.finished
    if not _alive():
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
    for i in range(guards.size(), mini(count, GUARD_OFFSETS.size())):
        var packed := load(GUARD_MODELS[i % GUARD_MODELS.size()]) as PackedScene
        if packed == null:
            continue
        var g := Node3D.new()
        g.name = "EllaBodyguard_%d" % (i + 1)
        g.add_to_group("bodyguards")
        var model := packed.instantiate()
        g.add_child(model)
        var players := model.find_children("*", "AnimationPlayer", true, false)
        var ap: AnimationPlayer = players[0] if not players.is_empty() else null
        if ap != null:
            for a in ap.get_animation_list():
                if a in ["idle", "walk", "run", "guard", "radio", "look_around"]:
                    ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
        g.set_meta("anim", ap)
        g.set_meta("clip", "")
        g.set_meta("shot", 0.0)
        scene.add_child(g)
        g.global_position = _guard_goal(i)
        guards.append(g)

func _exit_tree() -> void:
    if is_instance_valid(player) and not player.is_physics_processing():
        player.set_physics_process(true)
        player.visible = true

func _dismiss() -> void:
    for g in guards:
        if is_instance_valid(g):
            g.queue_free()
    guards.clear()

func _guard_goal(i: int) -> Vector3:
    var b := player.global_transform.basis
    var off: Vector3 = GUARD_OFFSETS[i % GUARD_OFFSETS.size()]
    var p := player.global_position + b.x.normalized() * off.x + b.z.normalized() * off.z
    p.y = player.global_position.y
    return p

func _play(g: Node3D, clip: String) -> void:
    var ap: AnimationPlayer = g.get_meta("anim")
    if ap == null or String(g.get_meta("clip")) == clip or not ap.has_animation(clip):
        return
    g.set_meta("clip", clip)
    ap.play(clip, 0.25)

func _physics_process(delta: float) -> void:
    if guards.is_empty() or _arriving or player == null:
        return
    var state := _state()
    if state != null and state.has_method("consume_bodyguard_time"):
        state.consume_bodyguard_time(delta)
        if guards.is_empty():
            return
    var enemies := get_node_or_null("/root/BQEnemySystem")
    var threat: Node3D = null
    if enemies != null and enemies.has_method("find_nearest_enemy"):
        threat = enemies.find_nearest_enemy(player.global_position, GUARD_RANGE)
    var flying: bool = player.get_node_or_null("AbilitySystem") != null and player.get_node("AbilitySystem").get("flying") == true
    for i in guards.size():
        var g: Node3D = guards[i]
        if not is_instance_valid(g):
            continue
        var goal := _guard_goal(i)
        var to := goal - g.global_position
        to.y = 0.0
        var dist := to.length()
        if dist > 25.0 or flying:
            g.global_position = goal   # catch up after teleports / long jumps
            dist = 0.0
        var speed := 0.0
        if dist > 0.35:
            speed = clampf(dist * 2.2, 1.4, 9.0)
            g.global_position += to.normalized() * minf(speed * delta, dist)
        g.global_position.y = lerpf(g.global_position.y, player.global_position.y, minf(1.0, delta * 8.0))
        var look_dir := to if speed > 0.0 else player.global_transform.basis.z
        if threat != null and is_instance_valid(threat):
            look_dir = threat.global_position - g.global_position
        look_dir.y = 0.0
        if look_dir.length_squared() > 0.001:
            g.rotation.y = lerp_angle(g.rotation.y, atan2(look_dir.x, look_dir.z), minf(1.0, delta * 8.0))
        if threat != null and is_instance_valid(threat):
            _play(g, "point" if speed < 0.5 else ("run" if speed > 4.0 else "walk"))
            var shot := float(g.get_meta("shot")) - delta
            if shot <= 0.0:
                shot = 1.1 + 0.2 * i
                _guard_shoot(g, threat)
            g.set_meta("shot", shot)
        elif speed > 4.0:
            _play(g, "run")
        elif speed > 0.0:
            _play(g, "walk")
        else:
            _play(g, "guard" if i == 0 else ("radio" if int(Time.get_ticks_msec() / 6000) % 3 == 0 else "guard"))

func _guard_shoot(g: Node3D, target: Node3D) -> void:
    if not target.has_method("take_damage"):
        return
    var from := g.global_position + Vector3.UP * 1.4 + g.global_transform.basis.z * 0.5
    var to := target.global_position + Vector3.UP * 1.0
    var abilities := player.get_node_or_null("AbilitySystem")
    if abilities != null and abilities.has_method("_spawn_tracer"):
        abilities._spawn_tracer(from, to, Color(1.0, 0.75, 0.3))
    if target.has_method("take_damage_typed"):
        target.take_damage_typed(GUARD_DAMAGE, "kinetic")
    else:
        target.take_damage(GUARD_DAMAGE)
