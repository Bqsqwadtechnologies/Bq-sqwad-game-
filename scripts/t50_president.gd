extends Node3D
class_name BQT50President
## A TIER 50 PRESIDENT you can see and hit: rigged business model (idle / walk / run / sit / wave),
## 100 % life on the one damage table (BQDamage, life "president" = goes down fast), a hitbox so shots
## and powers really land, and the escort walk "in the middle of the team, like the movies":
## the president walks inside the ring the team makes (scripts/tier50_mission.gd picks the spot).
## Hits on another team's president are sent to the phone that runs it (on_hit callback).

const MODEL := "res://assets/world/landly_city/models/people/business_01.glb"
const LOOPS := ["idle", "walk", "run", "sit", "look_around", "guard"]

var team := -1
var health := 100.0
var max_health := 100.0
var anim: AnimationPlayer
var model: Node3D
var tag: Label3D
var on_hit: Callable          # func(pct: float, kind: String) set by the mission
var riding := false
var defeated_state := false
var _last := Vector3.ZERO
var _clip := ""
var _lock := 0.0
var _flash := 0.0

func setup(t: int, mine: bool) -> void:
	team = t
	name = "President_T%d" % (t + 1)
	set_meta("t50_team", t)
	set_meta("life_kind", "president")
	if ResourceLoader.exists(MODEL):
		var packed := load(MODEL) as PackedScene
		if packed != null:
			model = packed.instantiate() as Node3D
			model.name = "Model"
			add_child(model)
			var aps := model.find_children("*", "AnimationPlayer", true, false)
			anim = aps[0] if not aps.is_empty() else null
			if anim != null:
				for a in anim.get_animation_list():
					if String(a) in LOOPS:
						anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	tag = Label3D.new()
	tag.name = "Tag"
	tag.position = Vector3(0, 2.3, 0)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.font_size = 40
	tag.outline_size = 10
	add_child(tag)
	# hitbox: shots, powers and blasts find him (and BQTeams.bullet tests the cylinder too)
	var hb := StaticBody3D.new()
	hb.name = "Hitbox"
	hb.collision_layer = 4
	hb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0, 0.9, 0)
	hb.add_child(cs)
	add_child(hb)
	set_mine(mine)
	play("idle")

## Your own president is never a target for you; everybody else's is (group "enemies").
func set_mine(mine: bool) -> void:
	if mine and is_in_group("enemies"):
		remove_from_group("enemies")
	elif not mine and not is_in_group("enemies"):
		add_to_group("enemies")
	if tag != null:
		tag.modulate = Color(0.4, 1.0, 0.5) if mine else Color(1.0, 0.85, 0.3)

func set_label(text: String) -> void:
	if tag != null:
		tag.text = text

func play(c: String, blend := 0.2) -> void:
	if anim == null or c == _clip or not anim.has_animation(c):
		return
	if _lock > 0.0:
		return
	_clip = c
	anim.play(c, blend)

func act(c: String, seconds := 1.2) -> void:
	if anim == null or not anim.has_animation(c):
		return
	_clip = c
	anim.play(c, 0.15)
	_lock = seconds

func set_riding(on: bool) -> void:
	riding = on
	visible = not on
	if not on:
		_last = global_position

func _process(delta: float) -> void:
	_lock = maxf(0.0, _lock - delta)
	if _flash > 0.0:
		_flash -= delta
		if tag != null:
			tag.modulate.a = 0.4 if int(_flash * 20.0) % 2 == 0 else 1.0
	if riding or defeated_state or delta <= 0.0:
		_last = global_position
		return
	var v := global_position - _last
	v.y = 0.0
	var spd := v.length() / delta
	if spd > 0.2:
		rotation.y = lerp_angle(rotation.y, atan2(v.x, v.z), minf(1.0, delta * 10.0))
	_last = global_position
	if spd > 5.0:
		play("run")
	elif spd > 0.6:
		play("walk")
	else:
		play("look_around" if int(Time.get_ticks_msec() / 6000) % 3 == 0 else "idle")

# ---------------------------------------------------------------- hits (one damage table)
func take_damage(amount: int) -> void:
	take_damage_typed(amount, "ballistic")

func take_damage_typed(amount: int, kind := "ballistic") -> void:
	if defeated_state or health <= 0.0 or riding or not visible:
		return   # in a car the car body takes the shots (BQCityCar.take_body_damage)
	var pct := BQDamage.percent(float(amount), "president", kind)
	hit_percent(pct, kind)

func hit_percent(pct: float, kind := "ballistic") -> void:
	_flash = 0.35
	if on_hit.is_valid():
		on_hit.call(pct, kind)

func apply_control(_t: float) -> void:
	act("look_around", 1.0)

func apply_suppression(_t: float, _by = null) -> void:
	pass
