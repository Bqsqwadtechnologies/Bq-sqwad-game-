extends Node3D
class_name BQEPBladeProjectile
## One of EP's electric blades in flight. It leaves his hand spinning flat, homes in on its target,
## and on impact shocks the enemy (electric damage, a short stun and a lightning burst).
## Hits are found with a ray from last frame's position to this frame's, so fast blades never pass through.

const SPEED := 34.0
const TURN_RATE := 9.0
const LIFETIME := 1.8
const SPIN := 34.0

var velocity := Vector3.ZERO
var target: Node3D
var damage := 28
var stun := 0.6
var shooter: Node3D
var abilities: Node
var color := Color(0.2, 0.6, 1.0)
var life := LIFETIME
var _spinner: Node3D
var _arc_timer := 0.0
var _trail: Array = []
var _light: OmniLight3D

func setup(from: Vector3, direction: Vector3, aim: Node3D, dmg: int, owner_body: Node3D, ability_system: Node) -> void:
    velocity = direction.normalized() * SPEED
    target = aim
    damage = dmg
    shooter = owner_body
    abilities = ability_system
    global_position = from

func _ready() -> void:
    var model := BQEPGearModels.build_blade(1.15)
    add_child(model)
    _spinner = model.get_node("Spinner")
    _light = OmniLight3D.new()
    _light.light_color = color
    _light.light_energy = 1.6
    _light.omni_range = 3.0
    add_child(_light)
    BQEPFX.blade_trail(self)

func _physics_process(delta: float) -> void:
    life -= delta
    if life <= 0.0:
        _fizzle()
        return
    if target != null and is_instance_valid(target) and target.is_inside_tree():
        var aim := target.global_position + Vector3.UP * 1.0
        var want := (aim - global_position).normalized() * SPEED
        velocity = velocity.lerp(want, minf(1.0, TURN_RATE * delta))
    var from := global_position
    var to := from + velocity * delta
    var world := get_world_3d()
    if world != null:
        var q := PhysicsRayQueryParameters3D.create(from, to)
        if shooter != null and shooter is CollisionObject3D:
            q.exclude = [(shooter as CollisionObject3D).get_rid()]
        var hit := world.direct_space_state.intersect_ray(q)
        if not hit.is_empty():
            global_position = hit.position
            var c := hit.collider as Node
            if c != null and c.has_method("take_damage") and not c.is_in_group("player"):
                _strike(c)
            else:
                _fizzle()
            return
        # forgiving proximity hit on the homing target
        if target != null and is_instance_valid(target) and to.distance_to(target.global_position + Vector3.UP) < 0.9:
            global_position = to
            _strike(target)
            return
    global_position = to
    if _spinner != null:
        _spinner.rotation.y += SPIN * delta
        # lean the disc slightly into its flight like a thrown blade
        _spinner.rotation.z = 0.25
    if velocity.length() > 0.1:
        look_at(global_position + velocity, Vector3.UP)
    _arc_timer -= delta
    if _arc_timer <= 0.0:
        _arc_timer = 0.035
        _drop_trail()

func _drop_trail() -> void:
    var host := get_parent()
    if host == null:
        return
    var spark := MeshInstance3D.new()
    var m := SphereMesh.new()
    m.radius = 0.09
    m.height = 0.18
    m.radial_segments = 6
    m.rings = 3
    spark.mesh = m
    spark.material_override = BQEPGearModels.glow(color, 3.0, 0.6)
    spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    host.add_child(spark)
    spark.global_position = global_position + Vector3(randf_range(-0.05, 0.05), randf_range(-0.05, 0.05), randf_range(-0.05, 0.05))
    var tw := spark.create_tween()
    tw.set_parallel(true)
    tw.tween_property(spark, "scale", Vector3.ONE * 0.1, 0.22)
    tw.tween_property(spark, "transparency", 1.0, 0.22)
    tw.chain().tween_callback(spark.queue_free)

func _strike(c: Node) -> void:
    if abilities != null and abilities.has_method("_deal"):
        abilities._deal(c, damage, "electric")
    elif c.has_method("take_damage"):
        c.take_damage(damage)
    if c.has_method("apply_control"):
        c.apply_control(stun)
    if abilities != null and abilities.has_method("_spawn_lightning") and c is Node3D:
        var p: Vector3 = (c as Node3D).global_position
        for i in 3:
            var a := randf() * TAU
            abilities._spawn_lightning(p + Vector3(cos(a) * 0.9, 2.2, sin(a) * 0.9), p + Vector3(0, 0.6, 0), Color(0.55, 0.85, 1.0), 5)
    if abilities != null and abilities.has_method("_spawn_fx_at"):
        abilities._spawn_fx_at(global_position, color, 0.9)
    BQEPFX.zap(self, global_position, 0.9)
    var audio := get_node_or_null("/root/BQGameAudio")
    if audio != null and audio.has_method("play_sfx"):
        audio.play_sfx("hit")
    queue_free()

func _fizzle() -> void:
    if abilities != null and abilities.has_method("_spawn_fx_at"):
        abilities._spawn_fx_at(global_position, color, 0.35)
    queue_free()
