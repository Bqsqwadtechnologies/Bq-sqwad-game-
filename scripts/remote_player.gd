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

func _ready() -> void:
    name_label = Label3D.new()
    name_label.position = Vector3(0, 2.05, 0)
    name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    name_label.font_size = 42
    name_label.outline_size = 10
    name_label.modulate = Color(1.0, 0.9, 0.4)
    name_label.no_depth_test = true
    add_child(name_label)

func apply_state(s: Dictionary) -> void:
    _last_seen = Time.get_ticks_msec() / 1000.0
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
    var a := String(s.get("a", ""))
    if anim != null and not a.is_empty() and anim.has_animation(a) and Time.get_ticks_msec() / 1000.0 > _action_until:
        if anim.current_animation != a:
            anim.play(a, 0.15)

func play_action(action: String) -> void:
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
    var packed := load(path) as PackedScene
    if packed == null:
        return
    model = packed.instantiate() as Node3D
    add_child(model)
    anim = _find_anim(model)
    if anim != null:
        for n in anim.get_animation_list():
            if String(n) in PRESENTATION.LOOPING_CLIPS:
                anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR

func _find_anim(n: Node) -> AnimationPlayer:
    if n is AnimationPlayer:
        return n
    for c in n.get_children():
        var f := _find_anim(c)
        if f != null:
            return f
    return null

func _process(delta: float) -> void:
    if not _has_pos:
        return
    global_position = global_position.lerp(target_pos, minf(1.0, delta * 10.0))
    if global_position.distance_to(target_pos) > 12.0:
        global_position = target_pos  # teleports and respawns snap straight there
    rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 10.0))
    # a player whose game stopped sending for 8 s has gone
    if Time.get_ticks_msec() / 1000.0 - _last_seen > 8.0:
        queue_free()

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
    if t < 0:
        name_label.modulate = Color(1.0, 0.9, 0.4)
    elif t == my_team:
        name_label.modulate = Color(0.35, 1.0, 0.45)
    elif hunter:
        name_label.modulate = Color(1.0, 0.45, 0.4)
    else:
        name_label.modulate = Color(0.45, 0.75, 1.0)
