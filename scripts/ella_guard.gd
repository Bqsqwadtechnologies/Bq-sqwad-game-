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

func setup(packed: PackedScene, i: int) -> void:
	index = i
	var model := packed.instantiate()
	add_child(model)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	anim = players[0] if not players.is_empty() else null
	if anim != null:
		for a in anim.get_animation_list():
			if a in LOOPS:
				anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	muzzle = model.find_child("Muzzle", true, false) as Node3D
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
	if defeated_state or amount <= 0 or not visible:
		return
	health = maxi(0, health - amount)
	if health == 0:
		defeated_state = true
		down_time = DOWN_TIME
		lock_time = 0.0
		act("down")
		lock_time = DOWN_TIME
	elif lock_time <= 0.0:
		act("hurt")

func take_damage_typed(amount: int, _type: String) -> void:
	take_damage(amount)

func is_active() -> bool:
	return visible and not defeated_state and role != "ride"
