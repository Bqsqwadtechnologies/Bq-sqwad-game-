extends CharacterBody3D
class_name LandlyHumanNPC
## Landly City citizen: a Blender-rigged model (idle / walk / run / talk / wave / salute / guard / radio /
## point / look_around / clap / sit) that walks back and forth
## along a sidewalk path, pauses now and then, and steps aside for nobody: it waits while the hero
## blocks the way. Standing citizens loop talk, idle or wave and face a given point.
## The old version relied on a navigation mesh that the level never baked, so citizens never moved.

var model: Node3D
var anim: AnimationPlayer
var path: Array = []
var mode := "walk"
var speed := 1.3
var target := 1
var dir_sign := 1
var wait_left := 0.0
var rng := RandomNumberGenerator.new()
var current_anim := ""
var wait_clip := "idle"
## Conversations (scripts/city_interact.gd): "approach" walks up to hold_target, "talk" faces it and
## talks/gestures, "" = back to normal. reached_target turns true when an approach arrives.
var hold_mode := ""
var hold_target: Node3D
var hold_clip := "talk"
var reached_target := false
## Women in Landly City catwalk (owner, 19 Dec: "all the female characters, even NPC, they used to
## catwalk"). Models from tools/city_builder/people_pro.py with female=True.
const FEMALE_MODELS := ["citizen_02", "citizen_04", "citizen_06", "citizen_08", "bodyguard_04", "bodyguard_05", "bodyguard_06"]
var catwalks := false

func hold(mode_name: String, target: Node3D, clip := "talk") -> void:
	hold_mode = mode_name
	hold_target = target
	hold_clip = clip
	reached_target = false
	current_anim = ""

func release() -> void:
	hold_mode = ""
	hold_target = null
	current_anim = ""
	if mode != "walk" or path.size() < 2:
		_play(mode if mode != "walk" else "idle")

func _held(delta: float) -> void:
	if not is_instance_valid(hold_target):
		release()
		return
	var rel := hold_target.global_position - global_position
	rel.y = 0.0
	if hold_mode == "approach" and rel.length() > 1.7:
		global_position += rel.normalized() * minf(speed * 1.25 * delta, rel.length() - 1.6)
		_face(rel, delta)
		_play("walk")
		return
	if hold_mode == "approach":
		hold_mode = "talk"
		reached_target = true
	_face(rel, delta)
	_play(hold_clip if anim != null and anim.has_animation(hold_clip) else "talk")

func _ready() -> void:
	add_to_group("citizens")
	collision_layer = 1
	collision_mask = 0     # moved kinematically along its path; the hero still bumps into it
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	shape.shape = cap
	shape.position = Vector3(0, 0.85, 0)
	add_child(shape)
	var packed := get_meta("npc_model", null) as PackedScene
	if packed != null:
		model = packed.instantiate()
		add_child(model)
		var players := model.find_children("*", "AnimationPlayer", true, false)
		anim = players[0] as AnimationPlayer if not players.is_empty() else null
		if anim != null:
			for a in anim.get_animation_list():
				anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
			if packed.resource_path.get_file().get_basename() in FEMALE_MODELS:
				catwalks = BQCatwalk.build(anim)
			# don't march in lock-step: start each person's loop at a different point
			if anim.has_animation("idle"):
				anim.play("idle")
				anim.seek(rng.randf_range(0.0, anim.get_animation("idle").length), true)
			# far / off-screen citizens pose less often (scripts/bq_crowd_anim_lod.gd)
			BQCrowdAnimLOD.track(anim)
	path = get_meta("npc_path", [])
	mode = String(get_meta("npc_mode", "walk"))
	speed = float(get_meta("npc_speed", 1.3))
	rng.seed = int(get_meta("npc_seed", 0)) * 7919 + 13
	if has_meta("npc_face"):
		var p: Vector3 = get_meta("npc_face")
		_face(p - global_position, 1.0)
	if mode != "walk" or path.size() < 2:
		_play(mode if mode != "walk" else "idle")
	else:
		_play("walk")
		# start part-way along so the crowd is spread out
		var a: Vector3 = path[0]
		var b: Vector3 = path[1]
		global_position = a.lerp(b, rng.randf_range(0.0, 0.8))

func _play(name: String) -> void:
	if name == "walk" and catwalks:
		name = "catwalk"
	if anim == null or current_anim == name or not anim.has_animation(name):
		return
	current_anim = name
	anim.play(name, 0.25)
	anim.speed_scale = (speed / 1.3) if name in ["walk", "catwalk"] else 1.0

func _physics_process(delta: float) -> void:
	if hold_mode != "":
		_held(delta)
		return
	if mode != "walk" or path.size() < 2:
		return
	if wait_left > 0.0:
		wait_left -= delta
		_play(wait_clip if anim != null and anim.has_animation(wait_clip) else "idle")
		return
	var goal: Vector3 = path[target]
	var to_goal := goal - global_position
	to_goal.y = 0.0
	if to_goal.length() < 0.3:
		# reached the end of the path: turn around, sometimes stop for a moment
		if target == path.size() - 1:
			dir_sign = -1
		elif target == 0:
			dir_sign = 1
		target = clampi(target + dir_sign, 0, path.size() - 1)
		if rng.randf() < 0.6:
			wait_left = rng.randf_range(1.5, 4.0)
			wait_clip = ["idle", "look_around", "idle", "radio" if name.contains("olice") else "idle"][rng.randi() % 4]
		return
	var dir := to_goal.normalized()
	# wait while the hero stands right in front
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		var rel := player.global_position - global_position
		rel.y = 0.0
		if rel.length() < 1.4 and rel.normalized().dot(dir) > 0.5:
			_play("idle")
			_face(rel, delta)
			return
	global_position += dir * minf(speed * delta, to_goal.length())
	_face(dir, delta)
	_play("walk")

func _face(d: Vector3, delta: float) -> void:
	if d.length_squared() < 0.0001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), minf(1.0, delta * 8.0))
