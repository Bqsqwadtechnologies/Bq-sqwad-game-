extends Node
class_name BQCharacterPresentation

const CHARACTER_STYLES := {
    "ziking": {"primary": Color(0.035, 0.08, 0.16), "accent": Color(0.08, 0.55, 1.0), "silhouette": Color(0.20, 0.25, 0.32)},
    "star": {"primary": Color(0.20, 0.035, 0.12), "accent": Color(1.0, 0.16, 0.55), "silhouette": Color(0.35, 0.08, 0.22)},
    "ella": {"primary": Color(0.035, 0.15, 0.20), "accent": Color(0.12, 0.85, 0.95), "silhouette": Color(0.08, 0.25, 0.30)},
    "ep": {"primary": Color(0.035, 0.08, 0.20), "accent": Color(0.15, 0.58, 1.0), "silhouette": Color(0.10, 0.18, 0.34)},
    "goodshina": {"primary": Color(0.13, 0.11, 0.025), "accent": Color(1.0, 0.78, 0.06), "silhouette": Color(0.25, 0.22, 0.05)}
}

const MODEL_PATHS := {
    "ziking": "res://assets/characters/ziking/ziking.glb",
    "star": "res://assets/characters/star/star.glb",
    "ella": "res://assets/characters/ella/ella.glb",
    "ep": "res://assets/characters/ep/ep.glb",
    "goodshina": "res://assets/characters/goodshina/goodshina.glb"
}

@onready var character_system: BQCharacterSystem = get_parent().get_node_or_null("CharacterSystem") as BQCharacterSystem
@onready var body: MeshInstance3D = get_parent().get_node_or_null("Body") as MeshInstance3D
@onready var head: MeshInstance3D = get_parent().get_node_or_null("Head") as MeshInstance3D

var visual_root: Node3D
var imported_model: Node3D
var animation_player: AnimationPlayer
var talk_requested := false
var _last_animation := ""
var _action_until_msec := 0
var _holding_defeat := false
var _last_health := -1
var _last_max_health := -1

# Clips that repeat; glTF files import every clip as play-once, so loops are set here.
const LOOPING_CLIPS := ["idle", "walk", "catwalk", "run", "speed_run", "sprint", "talk", "breath", "stand", "fly", "fly_forward",
    "rope_descend", "sword_idle", "crouch_idle", "crouch_walk", "climb", "dance", "strafe_left", "strafe_right", "sit",
    # presence ("aura") loops — tools/aura/presence_clips.py
    "sit_crossleg", "lean", "phone_call", "arms_crossed", "power_pose",
    # swimming — tools/aura/presence_clips.py (scripts/swimming.gd tips the hero flat for the crawl)
    "swim", "tread_water", "drive", "hang", "pistol_run", "run_armed", "idle_armed", "climb_ladder"]
# What each gameplay action asks for, best clip first. Characters without a clip fall back down the list.
const ACTION_CLIPS := {
    "attack": ["attack", "rapid_strike", "punch", "strike", "combat"],
    "blade_shot": ["blade_shot", "energy_blade", "attack"],
    "speed_burst": ["speed_burst", "dash", "dodge"],
    "electric_surge": ["electric_surge", "electric", "attack"],
    "power": ["power", "cast", "attack"],
    "energy_burst": ["energy_burst", "power", "attack"],
    "star_laser": ["star_laser", "energy_burst", "power", "attack"],
    "starfall": ["starfall", "star_nova", "power", "attack"],
    "hand_energy": ["power", "energy_burst", "attack"],
    "jump_attack": ["jump_attack", "kick", "attack"],
    "star_nova": ["star_nova", "electric_surge", "power", "attack"],
    "takeoff": ["takeoff", "jump"],
    "fire": ["shoot", "fire", "blade_shot", "attack"],
    "dodge": ["dodge", "dash", "roll"],
    "hit": ["hurt", "hit"],
    "hurt": ["hurt", "hit"],
    "defeat": ["defeat", "death", "die"],
    "victory": ["victory", "celebrate", "cheer"],
    "electric_strike": ["electric_strike", "electric_surge", "power", "attack"],
    "vanish": ["vanish", "power", "attack"],
    "teleport": ["teleport", "dodge", "dash"],
    "thunder_storm": ["thunder_storm", "star_nova", "power", "attack"],
    "kick": ["kick", "attack"],
    "tech_construct": ["tech_construct", "power", "attack"],
    "ring_teleport": ["ring_teleport", "teleport", "dodge"],
    "systems_override": ["systems_override", "hack", "power"],
    "drone_command": ["drone_command", "point_command", "power"],
    "tech_overdrive": ["tech_overdrive", "power", "attack"],
    "hero_landing": ["hero_landing", "jump"],
    "rope_descend": ["rope_descend", "fly", "jump"],
    "heli_exit": ["heli_exit", "jump"],
    "salute": ["salute", "wave"],
    "wave": ["wave", "salute"],
    "interact": ["interact", "pick_up"],
    "car_enter": ["car_enter", "interact", "pick_up"],
    "point_command": ["point_command", "drone_command"],
    "idle_variant": ["idle_scan", "idle_confident", "look_around"],
    "control": ["control", "power", "attack"],
    "control_guard": ["control_guard", "block", "power"],
    "command_wave": ["command_wave", "power", "attack"],
    "sword_attack": ["sword_attack", "attack"],
    "sword_heavy": ["sword_heavy", "sword_attack", "attack"],
    "sword_draw": ["sword_draw"],
    "sword_sheathe": ["sword_sheathe"],
    # ROOFTOP RUNNING (BQParkour)
    "climb": ["climb", "rope_descend", "fly", "jump"],
    "hang": ["hang", "rope_descend", "idle"],
    "vault": ["vault", "hero_landing", "jump"],
    "roll": ["roll", "dodge", "dash", "hero_landing"],
    # PRESENCE ("aura") — every hero has these since tools/aura/presence_clips.py
    "gun_check": ["gun_check", "aim", "idle_confident"],
    "war_ready": ["war_ready", "gun_check", "neck_crack"],
    "neck_crack": ["neck_crack", "war_ready"],
    "drink": ["drink", "interact"],
    "phone_call": ["phone_call", "talk"],
    "lean": ["lean", "arms_crossed", "idle_confident"],
    "arms_crossed": ["arms_crossed", "idle_confident"],
    "power_pose": ["power_pose", "idle_confident", "victory"],
    "look_around": ["look_around", "idle_scan"],
    "sit_crossleg": ["sit_crossleg", "sit"],
    "sit": ["sit", "sit_crossleg"]
}
# Ability names emitted by BQAbilitySystem mapped to actions.
const ABILITY_ACTIONS := {
    "Blade Shot": "blade_shot",
    "Blade Throw": "blade_shot",
    "Punch": "attack",
    "Rapid Strike": "attack",
    "Speed Burst": "speed_burst",
    "Electric Surge": "electric_surge",
    "Energy Burst": "energy_burst",
    "Enhanced Speed": "speed_burst",
    "Star Nova": "star_nova",
    "Flight ON": "takeoff",
    "Yellow Electric Strike": "electric_strike",
    "Disappearance": "vanish",
    "Reappear": "vanish",
    "Teleport": "teleport",
    "Tech Construct": "tech_construct",
    "Ring Teleport": "ring_teleport",
    "Systems Override": "systems_override",
    "Drone Support": "drone_command",
    "Control": "control",
    "Control Guard": "control_guard",
    "Sword Cut": "sword_attack",
    "Sword Heavy": "sword_heavy",
    "Fire": "fire",
    "Fire — miss": "fire",
    "Command Shockwave": "command_wave",
    "Thunder Storm": "thunder_storm",
    "Nova Flare": "power",
    "Tech Overdrive": "tech_overdrive",
    "Star Laser": "star_laser",
    "Star Laser — miss": "star_laser",
    "Starfall Landing": "starfall",
    "Starfall": "starfall",
    "Hand Energy": "hand_energy",
    "Sword Cut — miss": "sword_attack",
    "Sword Heavy — miss": "sword_heavy"
}

func _ready() -> void:
    if character_system == null:
        return
    character_system.character_changed.connect(_on_character_changed)
    _connect_gameplay_signals()
    _on_character_changed(character_system.get_active_character())

func _connect_gameplay_signals() -> void:
    var actor := get_parent()
    if actor.has_signal("dashed"):
        actor.dashed.connect(func() -> void: play_action_animation("dodge"))
    if actor.has_signal("health_changed"):
        actor.health_changed.connect(_on_health_changed)
    if actor.has_signal("defeated"):
        actor.defeated.connect(func() -> void: play_action_animation("defeat"))
    if actor.has_signal("respawned"):
        actor.respawned.connect(_on_respawned)
    var combat := actor.get_node_or_null("CombatSystem")
    if combat != null and combat.has_signal("attack_started"):
        combat.attack_started.connect(func() -> void: play_action_animation("attack"))
    var missions := actor.get_parent().get_node_or_null("MissionSystem") if actor.get_parent() != null else null
    if missions != null and missions.has_signal("mission_completed"):
        missions.mission_completed.connect(func(_a = null, _b = null, _c = null) -> void: play_action_animation("victory"))
    var abilities := actor.get_node_or_null("AbilitySystem")
    if abilities != null and abilities.has_signal("ability_used"):
        abilities.ability_used.connect(_on_ability_used)
    if abilities != null and abilities.has_signal("weapon_changed"):
        abilities.weapon_changed.connect(_on_weapon_changed)

func _on_ability_used(ability_name: String) -> void:
    if ability_name.begins_with("Weapon:") or ability_name == "Flight OFF":
        return
    # A power used with nobody in range still shows the move (the player pressed the button).
    var key := ability_name.trim_suffix(" — no target").trim_suffix(" — miss")
    if ability_name.ends_with("no target") and not ABILITY_ACTIONS.has(key):
        return
    play_action_animation(String(ABILITY_ACTIONS.get(key, ABILITY_ACTIONS.get(ability_name, "power"))))

## Ziking's Ash Steel Sword: in his fist while it is the selected weapon, otherwise sheathed on his back.
const SWORD_HAND_NODE := "Ziking_Sword_Hand"
const SWORD_BACK_NODE := "Ziking_Sword_Back"
var sword_drawn := false

func _sword_selected() -> bool:
    var abilities := get_parent().get_node_or_null("AbilitySystem")
    return abilities != null and abilities.has_method("is_sword_drawn") and abilities.is_sword_drawn()

func _on_weapon_changed(_weapon_name: String) -> void:
    var want := _sword_selected()
    if want == sword_drawn or imported_model == null or not is_instance_valid(imported_model):
        sword_drawn = want
        _apply_sword_visibility()
        return
    sword_drawn = want
    if play_action_animation("sword_draw" if want else "sword_sheathe"):
        # the hand reaches the hilt over his shoulder about a quarter of a second in
        get_tree().create_timer(0.25).timeout.connect(_apply_sword_visibility)
    else:
        _apply_sword_visibility()

func _apply_sword_visibility() -> void:
    if imported_model == null or not is_instance_valid(imported_model):
        return
    var hand := imported_model.find_child(SWORD_HAND_NODE, true, false) as Node3D
    var back := imported_model.find_child(SWORD_BACK_NODE, true, false) as Node3D
    if hand != null:
        hand.visible = sword_drawn
    if back != null:
        back.visible = not sword_drawn

func has_sword_model() -> bool:
    return imported_model != null and is_instance_valid(imported_model) and imported_model.find_child(SWORD_HAND_NODE, true, false) != null

func is_hand_sword_visible() -> bool:
    if imported_model == null or not is_instance_valid(imported_model):
        return false
    var hand := imported_model.find_child(SWORD_HAND_NODE, true, false) as Node3D
    return hand != null and hand.visible

func _on_health_changed(current: int, maximum: int) -> void:
    # Only real damage counts; switching hero changes maximum health and must not look like a hit.
    if _last_health >= 0 and maximum == _last_max_health and current < _last_health and current > 0:
        play_action_animation("hurt")
    _last_health = current
    _last_max_health = maximum

func _on_respawned() -> void:
    _holding_defeat = false
    _action_until_msec = 0
    _last_animation = ""

func _process(_delta: float) -> void:
    if imported_model == null or not is_instance_valid(imported_model):
        return
    var actor := get_parent() as CharacterBody3D
    if actor == null:
        return

    if _holding_defeat or Time.get_ticks_msec() < _action_until_msec:
        return
    var desired := "idle"
    var ground_speed := Vector2(actor.velocity.x, actor.velocity.z).length()
    _air_time = 0.0 if actor.is_on_floor() else _air_time + _delta
    var abilities := actor.get_node_or_null("AbilitySystem")
    var flying: bool = abilities != null and abilities.get("flying") == true
    var swim := actor.get_node_or_null("Swimming")
    if swim != null and swim.swimming:
        _play_best_animation("swim" if ground_speed > 0.6 else "tread_water")
        return
    if talk_requested:
        desired = "talk"
    elif flying:
        desired = "fly_forward" if ground_speed > 1.5 else "fly"
    elif _air_time > 0.16 or (not actor.is_on_floor() and actor.velocity.y > 1.5):
        desired = "jump"   # a real jump or fall (not every little bump in the road)
    else:
        desired = gait_for_speed(ground_speed)
    # Standing still for a while: heroes with idle variations (Ella scans her surroundings, strikes a
    # confident pose) play one now and then instead of looping the same breath forever.
    if desired == "idle" and sword_drawn and animation_player != null and animation_player.has_animation("sword_idle"):
        desired = "sword_idle"
    if desired == "idle":
        _idle_time += _delta
        if _idle_time > 9.0:
            _idle_time = 0.0
            if play_action_animation("idle_variant", 4.0):
                return
    else:
        _idle_time = 0.0
    _play_best_animation(desired)
    _sync_feet(desired, ground_speed)

var _idle_time := 0.0
var _air_time := 0.0
## How fast each clip's feet actually travel (m/s), measured from the skeleton when the hero loads.
var clip_speed := {"walk": 1.6, "run": 4.6, "sprint": 7.5}

## WALK LIKE A PERSON: pick walk / run / sprint by how fast the hero really moves, then play the clip at
## the speed where the feet stay planted on the ground (no sliding, no "being pushed").
func gait_for_speed(ground_speed: float) -> String:
    if ground_speed < 0.25:
        return "idle"
    var walk_top: float = float(clip_speed["walk"]) * 1.45
    var run_top: float = float(clip_speed["run"]) * 1.35
    if ground_speed <= walk_top:
        return "walk"
    if ground_speed <= run_top:
        return "run"
    if ground_speed >= 14.0:
        return "speed_run"   # real super speed (EP / Star speed powers) — the arms-back blur run
    return "sprint"

func _sync_feet(gait: String, ground_speed: float) -> void:
    if animation_player == null:
        return
    if clip_speed.has(gait):
        animation_player.speed_scale = clampf(ground_speed / maxf(0.5, float(clip_speed[gait])), 0.6, 1.8)
    else:
        animation_player.speed_scale = 1.0

## Measures how far a foot travels in one cycle of a clip: body speed = 2 x foot sweep / cycle time.
func _measure_clip_speeds() -> void:
    if animation_player == null or imported_model == null:
        return
    var skel: Skeleton3D = null
    for n in imported_model.find_children("*", "Skeleton3D", true, false):
        skel = n
        break
    if skel == null:
        return
    var foot := -1
    for i in skel.get_bone_count():
        var bn := skel.get_bone_name(i).to_lower()
        if bn.contains("foot") or bn.contains("ankle"):
            foot = i
            break
    if foot < 0:
        return
    var keep := animation_player.current_animation
    for gait in clip_speed.keys():
        var cands := ["walk"] if gait == "walk" else (["run"] if gait == "run" else ["sprint", "run"])
        var clip := _find_clip(cands)
        if clip.is_empty():
            continue
        var length := animation_player.get_animation(clip).length
        animation_player.play(clip)
        var lo := INF
        var hi := -INF
        for k in 16:
            animation_player.seek(length * k / 16.0, true)
            var z := skel.get_bone_global_pose(foot).origin.z * skel.global_transform.basis.get_scale().z
            lo = minf(lo, z)
            hi = maxf(hi, z)
        var sp := 2.0 * (hi - lo) / maxf(0.2, length)
        if sp > 0.6 and sp < 12.0:
            clip_speed[gait] = sp
    # walking must always be slower than running
    clip_speed["run"] = maxf(clip_speed["run"], clip_speed["walk"] * 1.6)
    clip_speed["sprint"] = maxf(clip_speed["sprint"], clip_speed["run"] * 1.3)
    if not keep.is_empty():
        animation_player.play(keep)
var _attack_combo := 0

func _on_character_changed(character: Dictionary) -> void:
    var id := String(character.get("id", "ziking"))
    var style: Dictionary = CHARACTER_STYLES.get(id, CHARACTER_STYLES["ziking"])
    if visual_root != null and is_instance_valid(visual_root):
        visual_root.queue_free()
    if imported_model != null and is_instance_valid(imported_model):
        imported_model.queue_free()
    imported_model = null
    animation_player = null
    _last_animation = ""

    var path := String(MODEL_PATHS.get(id, ""))
    if not path.is_empty() and ResourceLoader.exists(path):
        var packed := load(path) as PackedScene
        if packed != null:
            imported_model = packed.instantiate() as Node3D
            if imported_model != null:
                imported_model.name = "ImportedCharacterModel"
                imported_model.position = Vector3.ZERO
                get_parent().add_child.call_deferred(imported_model)
                if body != null:
                    body.visible = false
                if head != null:
                    head.visible = false
                animation_player = _find_animation_player(imported_model)
                sword_drawn = _sword_selected()
                _apply_sword_visibility()
                _configure_loops()
                if BQCatwalk.wants_catwalk(id):
                    BQCatwalk.build(animation_player)
                _play_best_animation("idle")
                (func(): _measure_clip_speeds(); _last_animation = ""; _play_best_animation("idle")).call_deferred()
                # hands no longer meet in front of the body while idling / walking / running (owner, 19 Dec 2026)
                for sk in imported_model.find_children("*", "Skeleton3D", true, false):
                    if (sk as Skeleton3D).get_bone_count() > 8:
                        preload("res://scripts/bq_arm_spread.gd").attach(sk as Skeleton3D, animation_player)
                        break
                return

    # Keep the existing procedural visual as a safe fallback until a real GLB is supplied.
    if body != null:
        body.visible = false
    if head != null:
        head.visible = false
    visual_root = Node3D.new()
    visual_root.name = "CharacterVisual"
    get_parent().add_child(visual_root)
    _build_humanoid(style, id)

func _find_animation_player(root: Node) -> AnimationPlayer:
    if root is AnimationPlayer:
        return root as AnimationPlayer
    for child in root.get_children():
        var found := _find_animation_player(child)
        if found != null:
            return found
    return null

func _configure_loops() -> void:
    if animation_player == null:
        return
    for animation_name in animation_player.get_animation_list():
        var lower := String(animation_name).to_lower()
        var animation := animation_player.get_animation(animation_name)
        for loop_name in LOOPING_CLIPS:
            if lower == loop_name or lower.ends_with("_" + loop_name) or lower.begins_with(loop_name + "_"):
                if lower != "speed_burst":
                    animation.loop_mode = Animation.LOOP_LINEAR

func _find_clip(candidates: Array) -> String:
    var animations := animation_player.get_animation_list()
    for candidate in candidates:
        for animation_name in animations:
            if String(animation_name).to_lower() == candidate:
                return animation_name
    for candidate in candidates:
        for animation_name in animations:
            if String(animation_name).to_lower().contains(candidate):
                return animation_name
    return ""

func _play_best_animation(intent: String) -> void:
    if animation_player == null or not is_instance_valid(animation_player):
        return
    var animations := animation_player.get_animation_list()
    if animations.is_empty():
        return
    var candidates: Array[String] = []
    match intent:
        "idle":
            candidates = ["idle", "stand", "breath"]
        "walk":
            candidates = ["catwalk", "walk", "walking", "move"]
        "run":
            candidates = ["run", "running", "sprint"]
        "speed_run":
            candidates = ["speed_run", "sprint", "run", "running"]
        "sprint":
            # OWNER FIX (19 Dec 2026): "speed_run" is the super-speed burst clip (arms swept back / crossed);
            # used for normal sprinting it made every hero run "with hands tied". Only the SPEED power plays it.
            candidates = ["sprint", "run", "running"]
        "jump":
            candidates = ["jump", "fall", "air"]
        "fly":
            candidates = ["fly", "jump"]
        "fly_forward":
            candidates = ["fly_forward", "fly", "jump"]
        "talk":
            candidates = ["talk", "speaking", "gesture", "idle"]
        "attack":
            candidates = ["attack", "punch", "strike", "combat"]
        _:
            candidates = [intent]
    var found := _find_clip(candidates)
    if not found.is_empty():
        if _last_animation != found:
            animation_player.play(found, 0.15)
            _last_animation = found
        return
    # If the GLB uses unfamiliar clip names, leave its default/first clip usable.
    if _last_animation.is_empty():
        animation_player.play(animations[0])
        _last_animation = animations[0]

func set_talking(active: bool) -> void:
    talk_requested = active
    if active:
        _play_best_animation("talk")

## Ends a held action (e.g. a presence pose) so walking/running clips take over again at once.
func cancel_action() -> void:
    if _holding_defeat:
        return
    _action_until_msec = 0
    _last_animation = ""

func is_action_playing() -> bool:
    return Time.get_ticks_msec() < _action_until_msec

func play_action_animation(action: String, hold_seconds := -1.0) -> bool:
    # Gameplay systems request a one-shot by its meaning; it plays to the end before movement clips resume.
    # hold_seconds > 0 keeps a looping clip (e.g. rope_descend) on screen for that long instead.
    var key := action.to_lower()
    # Melee combo: heroes with a kick clip alternate punch, punch, kick.
    if key == "attack" and animation_player != null and is_instance_valid(animation_player) and animation_player.has_animation("kick"):
        _attack_combo = (_attack_combo + 1) % 3
        if _attack_combo == 0:
            key = "kick"
    if animation_player == null or not is_instance_valid(animation_player) or _holding_defeat:
        return false
    animation_player.speed_scale = 1.0   # actions play at their own speed (only walking is foot-synced)
    var found := _find_clip(ACTION_CLIPS.get(key, [key]))
    if found.is_empty():
        return false
    animation_player.stop()
    animation_player.play(found, 0.08)
    _last_animation = found
    var length := animation_player.get_animation(found).length
    if hold_seconds > 0.0:
        length = hold_seconds
    _action_until_msec = Time.get_ticks_msec() + int(length * 1000.0)
    if key == "defeat":
        _holding_defeat = true
    return true

func _build_humanoid(style: Dictionary, id: String) -> void:
    var primary: Color = style["primary"]
    var accent: Color = style["accent"]
    var silhouette: Color = style["silhouette"]

    _part("Torso", Vector3(0, 1.15, 0), Vector3(0.82, 1.05, 0.42), primary)
    _part("Head", Vector3(0, 2.0, 0), Vector3(0.52, 0.58, 0.52), silhouette)
    _part("LeftArm", Vector3(-0.57, 1.2, 0), Vector3(0.22, 0.9, 0.24), primary)
    _part("RightArm", Vector3(0.57, 1.2, 0), Vector3(0.22, 0.9, 0.24), primary)
    _part("LeftLeg", Vector3(-0.23, 0.43, 0), Vector3(0.28, 0.82, 0.30), silhouette)
    _part("RightLeg", Vector3(0.23, 0.43, 0), Vector3(0.28, 0.82, 0.30), silhouette)
    _part("ChestCore", Vector3(0, 1.25, -0.24), Vector3(0.38, 0.32, 0.06), accent, true)

    match id:
        "ziking":
            _part("EquipmentLeft", Vector3(0.78, 0.95, -0.15), Vector3(0.10, 0.48, 0.10), accent, true)
            _part("EquipmentRight", Vector3(-0.78, 1.05, -0.12), Vector3(0.12, 0.42, 0.12), silhouette)
        "star":
            _part("Mask", Vector3(0, 2.0, -0.29), Vector3(0.48, 0.25, 0.08), primary, true)
            _part("FlightCore", Vector3(0, 1.55, 0.20), Vector3(0.22, 0.55, 0.12), accent, true)
        "ella":
            _part("TechRing", Vector3(0.72, 1.1, -0.18), Vector3(0.34, 0.34, 0.08), accent, true)
            _part("TechCore", Vector3(0, 1.45, -0.26), Vector3(0.25, 0.25, 0.06), accent, true)
        "ep":
            _part("LeftGlove", Vector3(-0.7, 0.9, -0.15), Vector3(0.30, 0.25, 0.38), accent, true)
            _part("RightGlove", Vector3(0.7, 0.9, -0.15), Vector3(0.30, 0.25, 0.38), accent, true)
        "goodshina":
            _part("StealthCore", Vector3(0, 1.48, -0.26), Vector3(0.28, 0.22, 0.06), accent, true)

func _part(part_name: String, position: Vector3, size: Vector3, color: Color, emissive := false) -> void:
    var mesh := MeshInstance3D.new()
    mesh.name = part_name
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box
    mesh.position = position
    mesh.material_override = _material(color, emissive)
    visual_root.add_child(mesh)

func _material(color: Color, emissive: bool) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.52
    if emissive:
        material.emission_enabled = true
        material.emission = color
        material.emission_energy_multiplier = 1.8
    return material

## Goodshina's Disappearance: her own model fades to a faint yellow shimmer so the player can still steer her;
## other players and enemies cannot see or target her. Restores the original materials when she reappears.
var _stealth_on := false
func set_stealth(on: bool) -> void:
    _stealth_on = on
    var root: Node = imported_model if imported_model != null and is_instance_valid(imported_model) else visual_root
    if root == null:
        return
    _apply_stealth(root, on)

func is_stealthed() -> bool:
    return _stealth_on

func _apply_stealth(node: Node, on: bool) -> void:
    if node is MeshInstance3D:
        var mi := node as MeshInstance3D
        if mi.mesh != null:
            for i in mi.mesh.get_surface_count():
                if on:
                    var base := mi.get_active_material(i)
                    var m: StandardMaterial3D
                    if base is StandardMaterial3D:
                        m = (base as StandardMaterial3D).duplicate() as StandardMaterial3D
                    else:
                        m = StandardMaterial3D.new()
                    m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
                    m.albedo_color = Color(1.0, 0.92, 0.55, 0.18)
                    m.emission_enabled = true
                    m.emission = Color(1.0, 0.78, 0.08)
                    m.emission_energy_multiplier = 0.35
                    m.cull_mode = BaseMaterial3D.CULL_BACK
                    mi.set_surface_override_material(i, m)
                else:
                    mi.set_surface_override_material(i, null)
    for c in node.get_children():
        _apply_stealth(c, on)
