extends Node
class_name BQHeroPresence
## HERO PRESENCE — the "aura" between fights (owner: presence, not power).
##   • LONG IDLE: a hero left standing settles into their own way of waiting —
##       Ziking crosses his arms / takes a call, EP leans and sips a drink, Goodshina stands
##       arms crossed, Star strikes a power pose, Ella takes a phone call and checks her gun.
##   • NO AURA BUTTONS (owner, 21 Dec 2026: "I never said there should be aura buttons in the game —
##       each character has their intro, which is loaded with aura"). The aura lives in each hero's
##       ENTRANCE (scripts/hero_aura.gd). There is no AURA button, no AURA menu, no pose pop-out
##       (no LEAN / READY / DRINK / ARMS / POWER / GUN CHECK button). The round CONTEXT button only
##       offers real actions: SIT next to a free bench, STAND while seated, plus CityInteract's spots
##       (chairs, bars, cars, doors, people). Moving, jumping or fighting ends a pose straight away.
##   • FINISHER: when the last enemy falls or a boss goes down (BQCombatFeel slow motion), the hero
##       does their own finisher pose in the slow-mo.
## Clips come from tools/aura/presence_clips.py (every hero GLB has them).
## Added to the player by main.gd next to HeroAura.

signal pose_started(pose: String)
signal pose_ended(pose: String)

const IDLE_POSES := {
	"ziking": ["arms_crossed", "phone_call", "lean"],
	"ep": ["lean", "drink", "arms_crossed"],
	"goodshina": ["arms_crossed", "phone_call", "power_pose"],
	"star": ["power_pose", "drink", "lean"],
	"ella": ["phone_call", "arms_crossed", "drink"],
}
const FINISHERS := {
	"ziking": "war_ready", "ep": "power_pose", "goodshina": "power_pose", "star": "power_pose", "ella": "gun_check",
}
const WALL_REACH := 0.9
const LONG_IDLE_SECONDS := 18.0
const BENCH_REACH := 3.0

var player: CharacterBody3D
var hero_id := "ziking"
var pose := ""                 # held pose now playing ("" = none)
var poses_played := 0
var finishers_played := 0
var seated_on: Node3D
var _still := 0.0
var _idle_turn := 0
var _anchor := Vector3.ZERO
var _seat_restore := Vector3.INF

func _ready() -> void:
	player = get_parent() as CharacterBody3D
	var cs := player.get_node_or_null("CharacterSystem") if player != null else null
	if cs != null:
		hero_id = String(cs.get_active_character().get("id", "ziking"))
		cs.character_changed.connect(func(c: Dictionary):
			hero_id = String(c.get("id", hero_id))
			end_pose())
	var feel := get_node_or_null("/root/BQCombatFeel")
	if feel != null and feel.has_signal("slow_motion_started"):
		feel.slow_motion_started.connect(_on_slow_motion)

func _pres() -> Node:
	return player.get_node_or_null("CharacterPresentation") if player != null else null

func _aura() -> Node:
	return player.get_node_or_null("HeroAura") if player != null else null

func _busy() -> bool:
	var a := _aura()
	return player == null or not player.is_physics_processing() or (a != null and bool(a.get("arriving")))

## Plays a presence clip. hold > 0 keeps a looping pose on screen for that long (until the hero moves).
func play_pose(clip: String, hold := 0.0) -> bool:
	if player == null:
		return false
	var p := _pres()
	if p == null or not p.has_method("play_action_animation"):
		return false
	if clip == "sit_crossleg" or clip == "sit":
		if not _sit_on_bench():
			clip = "arms_crossed"
	if not p.play_action_animation(clip, hold if hold > 0.0 else -1.0):
		return false
	pose = clip
	poses_played += 1
	_anchor = player.global_position
	pose_started.emit(clip)
	return true

func end_pose() -> void:
	if pose == "":
		return
	var was := pose
	pose = ""
	if seated_on != null:
		_stand_from_bench()
	var p := _pres()
	if p != null and p.has_method("cancel_action"):
		p.cancel_action()
	pose_ended.emit(was)

func _process(delta: float) -> void:
	_moment_t -= delta
	if _moment_t <= 0.0:
		_moment_t = 0.2
		_update_moment()
	if player == null:
		return
	var p := _pres()
	if pose != "":
		var moved := player.global_position.distance_to(_anchor) > 0.15 and seated_on == null
		var input_move := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down").length() > 0.3 or Input.is_action_pressed("ui_accept")
		var still_playing: bool = p != null and p.has_method("is_action_playing") and bool(p.is_action_playing())
		if moved or (seated_on != null and input_move) or not still_playing:
			end_pose()
		return
	if _busy():
		_still = 0.0
		return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	var abilities := player.get_node_or_null("AbilitySystem")
	var flying: bool = abilities != null and abilities.get("flying") == true
	_still = 0.0 if speed > 0.2 or flying or absf(player.velocity.y) > 3.0 else _still + delta
	if _still >= LONG_IDLE_SECONDS:
		_still = -4.0
		var list: Array = IDLE_POSES.get(hero_id, ["arms_crossed"])
		var clip := String(list[_idle_turn % list.size()])
		_idle_turn += 1
		play_pose(clip, 0.0 if clip == "drink" else 9.0)

func _on_slow_motion(reason: String) -> void:
	if reason != "last enemy" and reason != "boss down":
		return
	if player == null or _busy():
		return
	finishers_played += 1
	var clip := String(FINISHERS.get(hero_id, "power_pose"))
	if hero_id == "ziking":
		var p := _pres()
		if p != null and bool(p.get("sword_drawn")):
			clip = "sword_sheathe"
	await get_tree().create_timer(0.35, true, false, true).timeout
	if is_instance_valid(player) and pose == "":
		play_pose(clip, 1.6 if clip == "power_pose" else 0.0)

# ------------------------------------------------------------------ context moves
var _moment: Dictionary = {}
var _moment_t := 0.0

## True while the hero stands in a mission / objective spot that ACTION completes.
static func zone_active(tree: SceneTree) -> bool:
	if tree == null:
		return false
	for z in tree.get_nodes_in_group("bq_interact_zone"):
		if z.get("player_inside") == true and z.get("completed") != true:
			return true
		if z.get("player_in_range") == true:
			return true
	return false

## What the CONTEXT button offers right now: {label, clip, hold} (or {"label": "STAND", "stand": true}), {} for nothing.
func current_moment() -> Dictionary:
	return _moment

func _update_moment() -> void:
	_moment = {}
	if player == null:
		return
	if pose != "":
		if seated_on != null:
			_moment = {"label": "STAND", "stand": true}
		return
	if _busy() or player.get("defeated_state") == true:
		return
	var abilities := player.get_node_or_null("AbilitySystem")
	if abilities != null and abilities.get("flying") == true:
		return
	if not player.is_on_floor() or player.get("in_vehicle") == true:
		return
	if nearest_bench() != null:
		_moment = {"label": "SIT", "clip": "sit_crossleg", "hold": 30.0}
		return

## A wall or building side right next to the hero (front or either side), chest high.
func _wall_ahead() -> bool:
	var space := player.get_world_3d().direct_space_state if player.is_inside_tree() else null
	if space == null:
		return false
	var from := player.global_position + Vector3(0, 1.1, 0)
	var b := player.global_transform.basis
	for dir in [-b.z, b.x, -b.x, b.z]:
		var d := (dir as Vector3)
		d.y = 0.0
		if d.length() < 0.01:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, from + d.normalized() * WALL_REACH)
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.3 and not (hit["collider"] is CharacterBody3D) and not (hit["collider"] is VehicleBody3D):
			return true
	return false

## CONTEXT button pressed (or E with nothing else here): play the move offered right now.
func do_moment() -> bool:
	var m := _moment
	if m.is_empty():
		return false
	if bool(m.get("stand", false)):
		end_pose()
	else:
		end_pose()
		play_pose(String(m["clip"]), float(m["hold"]))
		_still = -6.0
	_moment_t = 0.0
	_update_moment()
	return true

func _unhandled_input(event: InputEvent) -> void:
	if player == null:
		return
	if event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_E):
		# CityInteract handles its own spots first (it marks the event handled); mission spots too
		var ci := player.get_node_or_null("CityInteract")
		if ci != null and ci.has_method("action_label") and String(ci.action_label()) != "":
			return
		if zone_active(get_tree()):
			return
		if do_moment():
			get_viewport().set_input_as_handled()

# ------------------------------------------------------------------ benches
func nearest_bench() -> Node3D:
	var scene := get_tree().current_scene
	if scene == null or player == null:
		return null
	var best: Node3D
	var best_d := BENCH_REACH
	for n in scene.find_children("BenchSeat*", "Node3D", true, false):
		var d := (n as Node3D).global_position * Vector3(1, 0, 1)
		var dist := d.distance_to(player.global_position * Vector3(1, 0, 1))
		if dist < best_d:
			best_d = dist
			best = n
	return best

func _sit_on_bench() -> bool:
	var seat := nearest_bench()
	if seat == null:
		return false
	seated_on = seat
	_seat_restore = player.global_position
	var top := seat.global_position.y + 0.09
	var mesh := seat as MeshInstance3D
	if mesh != null and mesh.mesh is BoxMesh:
		top = seat.global_position.y + (mesh.mesh as BoxMesh).size.y * 0.5 * seat.global_transform.basis.get_scale().y
	# face away from the backrest (bench front = the seat's +Z unless the back sits there)
	var front := seat.global_transform.basis.z.normalized()
	var back := seat.get_parent().get_node_or_null("BenchBack") as Node3D if seat.get_parent() != null else null
	if back != null and (back.global_position - seat.global_position).dot(front) > 0.0:
		front = -front
	front.y = 0.0
	front = front.normalized()
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	var at := seat.global_position + front * 0.05
	player.global_position = Vector3(at.x, top - _seated_hip_height() + 0.1, at.z)
	player.look_at(player.global_position - front, Vector3.UP)
	return true

## Height of the hips above the feet in the seated clip (fraction of the standing hip height).
func _seated_hip_height() -> float:
	var hips := 0.85
	var p := _pres()
	var root := p.get("visual_root") as Node3D if p != null else null
	if root != null:
		var sk := root.find_children("*", "Skeleton3D", true, false)
		if not sk.is_empty():
			var s := sk[0] as Skeleton3D
			var bi := s.find_bone("hips")
			if bi >= 0:
				hips = (s.global_transform * s.get_bone_global_rest(bi)).origin.y - player.global_position.y
	return hips * 0.56

func _stand_from_bench() -> void:
	var seat := seated_on
	seated_on = null
	if _seat_restore != Vector3.INF:
		var out := _seat_restore
		if is_instance_valid(seat):
			var fwd := -player.global_transform.basis.z
			out = Vector3(player.global_position.x, _seat_restore.y, player.global_position.z) - fwd * 0.6
		player.global_position = out
	_seat_restore = Vector3.INF
	player.set_physics_process(true)

