extends Node3D
class_name BQEllaGuard
## One of Ella's armed bodyguards (model from tools/city_builder/guards_pro.py).
## Movement and orders come from BQEllaEntourage; this node owns the guard's health, animation and gun.
## Guards can be shot (enemies that are suppressed may turn on them). At 0 HP a guard goes down and gets
## back up after DOWN_TIME seconds at half health.
const MAX_HEALTH := 140
const DOWN_TIME := 9.0
const LOOPS := ["idle", "walk", "run", "guard", "radio", "look_around", "idle_armed", "aim", "walk_armed", "run_armed",
	"crouch_aim", "escort_run", "cover_ella", "sit_ride"]

var anim: AnimationPlayer
var clip := ""
var health := MAX_HEALTH
var defeated_state := false
var shot_timer := 0.0
var lock_time := 0.0          # a one-shot clip (open_door, stop, push, hurt, get_up) is playing
var down_time := 0.0
var role := "follow"          # follow | door | block | board | ride | hold | rear
var order_point := Vector3.ZERO
var order_node: Node3D
var muzzle: Node3D
var index := 0
var loadout := {}
var gun: Node3D
var shield: Node3D
var shield_up := false
var shield_blocks := 0          # bullets the shield stopped (tests / HUD)
var ready_for_war := false
var catwalks := false           # female guards (bodyguard_04/05/06) catwalk when there is no threat
const FEMALE_GUARD_MODELS := ["bodyguard_04", "bodyguard_05", "bodyguard_06"]      # finished the "crack the gun" ritual after arriving

func setup(packed: PackedScene, i: int, loadout_override := {}) -> void:
	index = i
	var model := packed.instantiate()
	add_child(model)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	anim = players[0] if not players.is_empty() else null
	if anim != null:
		for a in anim.get_animation_list():
			if a in LOOPS:
				anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	if packed.resource_path.get_file().get_basename() in FEMALE_GUARD_MODELS:
		catwalks = BQCatwalk.build(anim)
		if catwalks:
			anim.get_animation("catwalk").loop_mode = Animation.LOOP_LINEAR
	muzzle = model.find_child("Muzzle", true, false) as Node3D
	loadout = loadout_override if not loadout_override.is_empty() else BQGuardLoadout.for_index(i)
	_arm(model)
	add_to_group("bodyguards")
	add_to_group("ella_guards")

func play(name: String, blend := 0.2) -> void:
	if anim == null or clip == name or not anim.has_animation(name):
		return
	if lock_time > 0.0 and not name in ["hurt", "down"]:
		return
	clip = name
	anim.play(name, blend)

## Plays a non-looping action and keeps it from being interrupted by movement clips.
func act(name: String) -> void:
	if anim == null or not anim.has_animation(name):
		return
	clip = name
	anim.play(name, 0.15)
	lock_time = anim.get_animation(name).length * 0.95

func tick(delta: float) -> void:
	shot_timer -= delta
	lock_time = maxf(0.0, lock_time - delta)
	if defeated_state:
		down_time -= delta
		if down_time <= 0.0:
			defeated_state = false
			health = MAX_HEALTH / 2
			lock_time = 0.0
			act("get_up")

func muzzle_position() -> Vector3:
	if muzzle != null and is_instance_valid(muzzle):
		return muzzle.global_position
	return global_position + Vector3.UP * 1.35 + global_transform.basis.z * 0.7

func take_damage(amount: int) -> void:
	take_damage_typed(amount, "ballistic")

## One damage table (BQDamage): the hit takes a percent of a bodyguard's life (life "bodyguard").
func take_damage_typed(amount: int, kind: String) -> void:
	if amount <= 0:
		return
	hit_percent(BQDamage.percent(float(amount), "bodyguard", kind))

func hit_percent(pct: float) -> void:
	if defeated_state or pct <= 0.0 or not visible:
		return
	if has_meta("remote_owner") and has_meta("on_hit"):
		(get_meta("on_hit") as Callable).call(pct)   # another phone's guard: the hit goes to that phone
		return
	var amount := maxi(1, int(ceil(pct / 100.0 * MAX_HEALTH)))
	health = maxi(0, health - amount)
	if health == 0:
		defeated_state = true
		down_time = DOWN_TIME
		lock_time = 0.0
		act("down")
		lock_time = DOWN_TIME
	elif lock_time <= 0.0:
		act("hurt")

func is_active() -> bool:
	return visible and not defeated_state and role != "ride"

## Real gun in the right hand (replaces the built-in forearm gear), riot shield on the left arm for the
## shield bearers.
func _arm(model: Node) -> void:
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk := sks[0] as Skeleton3D
	var r := BQHeroArsenal._hand_bone(sk, true)
	if r >= 0:
		for n in model.find_children("*gear_forearm*", "", true, false):
			(n as Node3D).visible = false
		var att := BoneAttachment3D.new()
		att.name = "GuardGunHand"
		att.bone_name = sk.get_bone_name(r)
		sk.add_child(att)
		gun = BQGuardLoadout.build_gun(String(loadout.get("gun", "pistol")))
		att.add_child(gun)
		gun.transform = BQGrip.local_grip(sk, r)   # in the palm, not on the wrist
		muzzle = gun.get_node("Muzzle") as Node3D
	if loadout.get("shield", false):
		# held by the guard's body (not a bone) so the shield wall stays steady whatever clip plays
		shield = BQGuardLoadout.build_shield(self)
		add_child(shield)
		_place_shield(false)

## Shield carried at the side while walking; raised in front of the chest when a fight starts.
func _place_shield(up: bool) -> void:
	if shield == null:
		return
	shield_up = up
	# up: square in front of the chest; down: carried at the left side, edge forward
	shield.transform = Transform3D(Basis.IDENTITY, Vector3(0.05, 1.05, 0.5)) if up \
		else Transform3D(Basis(Vector3.UP, -1.35), Vector3(0.42, 0.78, 0.1))

func raise_shield(up: bool) -> void:
	if shield != null and up != shield_up:
		_place_shield(up)

## Enemy bullet hit the shield: sparks + metal clang.
func on_shield_hit(at: Vector3) -> void:
	shield_blocks += 1
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null:
		sfx.call("play", "hit_metal", at)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.8, 0.4)
	l.light_energy = 3.0
	l.omni_range = 1.5
	get_tree().current_scene.add_child(l)
	l.global_position = at
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.15)
	tw.tween_callback(l.queue_free)

## Arrival ritual (owner: "they'll be cracking it, arranging it, ready for war"): the gun is checked
## (raised to the eye), the action is racked with a metal click, then the guard settles into the
## armed stance. Each guard does it a little differently.
func crack_gun() -> void:
	if gun == null:
		ready_for_war = true
		return
	act("aim")
	lock_time = 1.5
	var g0 := gun.transform
	var tw := gun.create_tween()
	tw.tween_interval(0.25 + 0.1 * (index % 3))
	# rack: pull back + tilt, snap forward
	tw.tween_property(gun, "transform", g0.rotated_local(Vector3.FORWARD, 0.5).translated_local(Vector3(0, -0.06, 0)), 0.12)
	tw.tween_callback(func():
		var sfx := get_node_or_null("/root/BQSfx")
		if sfx != null:
			sfx.call("play", "hit_metal", global_position + Vector3.UP * 1.3, -6.0))
	tw.tween_property(gun, "transform", g0, 0.08)
	tw.tween_interval(0.35)
	if index % 2 == 1:
		# second check: tilt the gun to look at the side, then back
		tw.tween_property(gun, "transform", g0.rotated_local(Vector3.UP, 0.9), 0.2)
		tw.tween_property(gun, "transform", g0, 0.2)
	tw.tween_callback(func():
		ready_for_war = true
		lock_time = 0.0
		play("idle_armed"))
