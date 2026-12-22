extends Node
class_name BQHeroAura
## HERO AURA — how each hero carries themselves. Not a power: presence.
##   • ARRIVAL: every hero makes an entrance when they enter Landly City or you switch to them.
##       Ziking    — black car rolls in, he steps out, draws his sword, commands the street
##       EP        — drops out of the sky, lands hard, electricity crackles, speed stance
##       Goodshina — lightning strikes, she appears in the flash, storm in her hands
##       Star      — flies in from the skyline, lands with a burst of starlight
##       Ella      — her helicopter arrival already lives in ella_entourage.gd; she gets the title card
##     Low cinematic camera, black letterbox bars, name + title card. Any key / tap skips.
##   • SIGNATURE MOMENT: stand still for a few seconds and the hero does their own move
##     (Ziking rallies, EP shakes out his speed, Goodshina charges up, Star powers up, Ella strikes a pose).
## Added to the player by main.gd. Headless test runs don't auto-play (tests call play_arrival()).

signal arrival_finished(hero_id: String)

const TITLES := {
	"ziking": ["ZIKING", "THE COMMANDER"],
	"ep": ["EP", "THE SPEEDSTER"],
	"goodshina": ["GOODSHINA", "QUEEN OF THE STORM"],
	"star": ["STAR", "THE SHOOTING STAR"],
	"ella": ["ELLA", "TECH GENIUS • CEO"],
}
const SIGNATURE := {
	"ziking": ["rally", "war_ready", "command_wave", "neck_crack", "gun_check"],
	"ep": ["speed_burst", "neck_crack", "war_ready", "look_around", "victory"],
	"goodshina": ["electric_strike", "look_around", "neck_crack", "war_ready", "victory"],
	"star": ["energy_burst", "war_ready", "look_around", "neck_crack", "victory"],
	"ella": ["idle_confident", "gun_check", "look_around", "salute", "war_ready"],
}
## What each hero does after landing in a MISSION DROP (play_mission_drop)
const DROP_READY := {"ziking": "war_ready", "ep": "neck_crack", "goodshina": "war_ready", "star": "war_ready", "ella": "gun_check"}
const HELI_MODEL := "res://assets/world/landly_city/models/vehicles/bq_helicopter.glb"
const ARRIVAL_SECONDS := 4.6
static var auto_play := DisplayServer.get_name() != "headless"

var player: CharacterBody3D
var hero_id := ""
var arriving := false
var stage := ""                 # current step of the arrival (tests read it)
var arrivals_played := 0
var signatures_played := 0
var _t := 0.0
var _cam: Camera3D
var _prev_cam: Camera3D
var _props: Array[Node] = []
var _ui: CanvasLayer
var _bars: Array[ColorRect] = []
var _title: Label
var _sub: Label
var _events: Array = []          # [time, callable] for this arrival
var _car: Node3D
var _ground := Vector3.ZERO
var _fwd := Vector3.FORWARD
var _idle := 0.0
var _move_tw: Tween
var _last_pos := Vector3.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = get_parent() as CharacterBody3D
	var cs := player.get_node_or_null("CharacterSystem") if player != null else null
	if cs != null:
		hero_id = String(cs.get_active_character().get("id", "ziking"))
		cs.character_changed.connect(_on_character_changed)
	# load the intro's helicopter and car on a background thread now, so the entrance never stalls a frame
	for path in [HELI_MODEL, CAR_MODEL]:
		if ResourceLoader.exists(path):
			ResourceLoader.load_threaded_request(path)
	if auto_play:
		_start_when_clear.call_deferred()
	_hook_missions.call_deferred()

func _start_when_clear() -> void:
	# let the first-visit city flyover finish first
	var fly := get_tree().current_scene.find_child("*Flyover*", true, false) if get_tree().current_scene != null else null
	if fly != null and fly.has_signal("finished") and bool(fly.get("running")):
		await fly.finished
	await get_tree().create_timer(0.4).timeout
	# wait (max 3 s, frames keep drawing) for the background-loaded helicopter / car
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 3000 and is_inside_tree():
		var busy := false
		for path in [HELI_MODEL, CAR_MODEL]:
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				busy = true
		if not busy:
			break
		await get_tree().process_frame
	play_arrival()

func _on_character_changed(character: Dictionary) -> void:
	var id := String(character.get("id", ""))
	if id == hero_id:
		return
	hero_id = id
	if auto_play and not arriving:
		play_arrival.call_deferred()

func _pres() -> Node:
	return player.get_node_or_null("CharacterPresentation") if player != null else null

func _anim(action: String, hold := -1.0) -> void:
	var p := _pres()
	if p != null and p.has_method("play_action_animation"):
		p.play_action_animation(action, hold)

func _model() -> Node3D:
	var p := _pres()
	return p.get("visual_root") as Node3D if p != null else null

# ------------------------------------------------------------------ arrival
func play_arrival() -> void:
	if player == null or arriving or not player.is_inside_tree():
		return
	arriving = true
	arrivals_played += 1
	_t = 0.0
	_events.clear()
	_ground = player.global_position
	_fwd = -player.global_transform.basis.z
	_fwd.y = 0.0
	_fwd = _fwd.normalized() if _fwd.length() > 0.1 else Vector3.FORWARD
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.name = "AuraCamera"
	_cam.fov = 50.0
	get_tree().current_scene.add_child(_cam)
	_props.append(_cam)
	_cam.make_current()
	_hide_hud(true)
	_build_ui()
	_dur = float(ENTRANCE_SECONDS.get(hero_id, ARRIVAL_SECONDS))
	_hand_props.clear()
	if _drop_at != Vector3.INF:
		_dur = ARRIVAL_SECONDS
		_plan_drop()
	else:
		match hero_id:
			"ziking": _plan_ziking()
			"ep": _plan_ep()
			"goodshina": _plan_goodshina()
			"star": _plan_star()
			_: _plan_ella()
	_events.append([2.2, _show_title])
	_events.sort_custom(func(a, b): return a[0] < b[0])
	_place_cam(0.0)

## Owner's 19 Dec brief (docs/source_prompts/owner_brief_2026-12-19_behaviours_bodyguards_pause.txt):
## every hero arrives with their own "ready for war" ritual. Times are real seconds (slow motion safe).
const ENTRANCE_SECONDS := {"ziking": 6.6, "ep": 6.2, "goodshina": 7.0, "star": 7.0, "ella": 5.0}
## Weapons the heroes carry in their entrance (ids from scripts/hero_arsenal_catalog.gd).
const ENTRANCE_WEAPONS := {
	"ziking": ["ar_ziking_01", "ar_ziking_07"],        # hash/ash-steel sword + BQ Blaster
	"ep": ["ar_ep_04", "ar_ep_19"],                    # two pistols — EP never uses a sword
	"goodshina": ["ar_goodshina_05", "ar_goodshina_19"], # yellow lightning sword + yellow gun
	"star": ["ar_star_16", "ar_star_15"],              # two pink swords
	"ella": ["ar_ella_04"],                            # rifle for her gun check
}
const PINK := Color(1.0, 0.3, 0.72)
const VOLT := Color(1.0, 0.86, 0.2)
var _dur := ARRIVAL_SECONDS
var _hand_props := {}            # "r"/"l" -> BoneAttachment3D
var _eye_beams: Array[Node3D] = []
var kisses_played := 0           # tests: the weapon-kiss moment happened

func _posemod() -> BQPoseModifier:
	var m := _model()
	return BQPoseModifier.find_for(m) if m != null else null

func _pose_tween(prop: String, to: float, secs: float) -> void:
	var pm := _posemod()
	if pm == null:
		return
	var tw := pm.create_tween()
	tw.tween_property(pm, prop, to, secs).set_trans(Tween.TRANS_SINE)

func _skel() -> Skeleton3D:
	var p := _pres()
	var m = p.get("imported_model") if p != null else null
	if not (m is Node3D and is_instance_valid(m)):
		return null
	var list := (m as Node3D).find_children("*", "Skeleton3D", true, false)
	return list[0] as Skeleton3D if not list.is_empty() else null

## Puts a weapon from the catalogue in the hero's right ("r") or left ("l") hand, optionally glowing.
func _hand_weapon(item_id: String, side: String, glow := Color(0, 0, 0, 0)) -> void:
	_drop_hand(side)
	var sk := _skel()
	var item := BQArsenalCatalog.find(item_id)
	if sk == null or item.is_empty():
		return
	var idx := BQHeroArsenal._hand_bone(sk, side == "r")
	if idx < 0:
		return
	var att := BoneAttachment3D.new()
	att.name = "EntranceWeapon_" + side
	att.bone_name = sk.get_bone_name(idx)
	sk.add_child(att)
	var model := BQArsenalModels.build(item)
	att.add_child(model)
	var rest := sk.get_bone_global_rest(idx)
	var t: Transform3D = BQGrip.hand_grip(sk, idx)   # in the palm, not on the wrist
	t = t.translated_local(BQArsenalModels.hold_offset(item))
	model.transform = rest.affine_inverse() * t
	if glow.a > 0.0:
		var l := OmniLight3D.new()
		l.light_color = glow
		l.light_energy = 2.6
		l.omni_range = 2.4
		att.add_child(l)
		var lt := l.create_tween().set_loops(8)
		lt.tween_property(l, "light_energy", 4.2, 0.12)
		lt.tween_property(l, "light_energy", 2.0, 0.18)
	_hand_props[side] = att
	_props.append(att)

func _drop_hand(side: String) -> void:
	var old = _hand_props.get(side)
	if old != null and is_instance_valid(old):
		old.queue_free()
	_hand_props.erase(side)

func _sheathe_all() -> void:
	_drop_hand("r")
	_drop_hand("l")
	_sfx("door")

## The kiss: hand(s) lift the weapon to the lips in slow motion (offline), a small sparkle.
func _kiss(both: bool, col: Color) -> void:
	kisses_played += 1
	stage = "kiss"
	_pose_tween("drink", 1.0, 0.35)
	if both:
		_pose_tween("drink_l", 1.0, 0.35)
	var feel := get_node_or_null("/root/BQCombatFeel")
	if feel != null and feel.has_method("slow_motion"):
		feel.slow_motion(0.35, 0.9, "entrance_kiss")
	_events.append([_t + 0.95, func():
		_pose_tween("drink", 0.0, 0.3)
		_pose_tween("drink_l", 0.0, 0.3)
		_flash(col)])
	_events.sort_custom(func(a, b): return a[0] < b[0])

## Gun crack: rack the slide — a sharp metal click, the gun-check clip and a small shake.
func _crack(side := "r") -> void:
	stage = "gun_crack"
	_anim("gun_check")
	_sfx("gun_crack")
	_shake(0.08)

## How far the hero can walk straight ahead from `from` before a wall (buildings are layer 1).
func _clear_dist(from: Vector3, dist: float) -> float:
	var space := player.get_world_3d().direct_space_state if player != null and player.is_inside_tree() else null
	if space == null:
		return dist
	var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP, from + Vector3.UP + _fwd * (dist + 0.8), 1)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return dist
	return maxf(0.0, from.distance_to(Vector3(hit.position.x, from.y, hit.position.z)) - 0.8)

func _catwalk(secs: float, dist: float) -> void:
	stage = "catwalk"
	dist = _clear_dist(_ground, dist)
	var p := _pres()
	if p != null and not p.play_action_animation("catwalk", secs):
		p.play_action_animation("walk", secs)
	var to := _ground + _fwd * dist
	var tw := player.create_tween()
	_move_tw = tw
	tw.tween_property(player, "global_position", to, secs)
	_ground = to

## Star's pink laser eyes while she flies down.
func _laser_eyes(on: bool) -> void:
	for b in _eye_beams:
		if is_instance_valid(b):
			b.queue_free()
	_eye_beams.clear()
	if not on:
		return
	var sk := _skel()
	var head := sk.find_bone("head") if sk != null else -1
	if head < 0 and sk != null:
		for i in sk.get_bone_count():
			if sk.get_bone_name(i).to_lower().contains("head"):
				head = i; break
	var att: Node3D
	if head >= 0:
		var ba := BoneAttachment3D.new()
		ba.bone_name = sk.get_bone_name(head)
		sk.add_child(ba)
		att = ba
	else:
		att = Node3D.new()
		player.add_child(att)
		att.position = Vector3.UP * 1.65
	_eye_beams.append(att)
	_props.append(att)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = PINK
	mat.emission_enabled = true
	mat.emission = PINK
	mat.emission_energy_multiplier = 6.0
	for x in [-0.035, 0.035]:
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.012
		cyl.bottom_radius = 0.03
		cyl.height = 3.5
		cyl.material = mat
		beam.mesh = cyl
		# out of the eyes, forward and down toward the ground she is landing on
		beam.position = Vector3(x, 0.08, 0.1) + Vector3(0, -0.55, 1.65)
		beam.rotation = Vector3(deg_to_rad(70.0), 0, 0)
		att.add_child(beam)
	var glow := OmniLight3D.new()
	glow.light_color = PINK
	glow.light_energy = 2.0
	glow.omni_range = 3.0
	glow.position = Vector3(0, 0.08, 0.15)
	att.add_child(glow)

func _plan_ziking() -> void:
	# black sedan rolls in, he steps out, drags out ONE hash-steel sword and his gun, kisses both,
	# puts them back, then he is ready to fight
	stage = "car_arriving"
	_set_hero_visible(false)
	_car = _make_car()
	get_tree().current_scene.add_child(_car)
	_props.append(_car)
	var side := _fwd.cross(Vector3.UP).normalized()
	_car.global_position = _ground - _fwd * 22.0 + side * 1.8
	_car.look_at(_car.global_position + _fwd, Vector3.UP)
	var stop := _ground + side * 1.8 + _fwd * 0.6
	var tw := _car.create_tween()
	tw.tween_property(_car, "global_position", stop, 1.4).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var w: Array = ENTRANCE_WEAPONS["ziking"]
	_events.append([1.45, func():
		stage = "steps_out"
		_set_hero_visible(true)
		_sfx("door")])
	_events.append([1.75, func():
		stage = "ready"
		_anim("sword_draw")
		_hand_weapon(w[0], "r", Color(0.6, 0.75, 1.0))
		_sfx("blade")])
	_events.append([2.45, func():
		stage = "gun_drawn"
		_hand_weapon(w[1], "l")
		_crack("l")])
	_events.append([3.3, func(): _kiss(true, Color(0.7, 0.8, 1.0))])
	_events.append([4.7, func():
		stage = "sheathe"
		_anim("sword_sheathe")
		_sheathe_all()])
	_events.append([5.4, func():
		stage = "ready_to_fight"
		_anim("war_ready")])

func _plan_ep() -> void:
	# drops in, then runs at full speed, pulls out his two guns, kisses them in slow motion,
	# fires a shot, holsters them and walks on
	stage = "dropping"
	player.global_position = _ground + Vector3.UP * 16.0
	_anim("jump", 1.0)
	var tw := player.create_tween()
	_move_tw = tw
	tw.tween_property(player, "global_position", _ground, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var w: Array = ENTRANCE_WEAPONS["ep"]
	_events.append([0.78, func():
		stage = "landed"
		_impact_ring(Color(0.4, 0.8, 1.0))
		_shake(0.35)
		_sfx("land")])
	_events.append([1.0, func():
		stage = "ready"
		var p := _pres()
		if p != null and not p.play_action_animation("speed_run", 1.6):
			p.play_action_animation("run", 1.6)
		var to := _ground + _fwd * _clear_dist(_ground, 5.0)
		var rt := player.create_tween()
		_move_tw = rt
		rt.tween_property(player, "global_position", to, 1.6)
		_ground = to])
	_events.append([1.5, func():
		stage = "guns_out"
		_hand_weapon(w[0], "r", Color(0.4, 0.8, 1.0))
		_hand_weapon(w[1], "l", Color(0.4, 0.8, 1.0))
		_sfx("gun_crack")])
	_events.append([2.0, func(): _kiss(true, Color(0.5, 0.85, 1.0))])
	_events.append([3.3, func():
		stage = "shoot"
		_anim("fire")
		_sfx("shot")
		var from := player.global_position + Vector3.UP * 1.35 + _fwd * 0.5
		_tracer(from, from + _fwd * 30.0, Color(0.5, 0.85, 1.0))])
	_events.append([4.2, func():
		stage = "holster"
		_sheathe_all()])
	_events.append([4.5, func():
		var p := _pres()
		if p != null:
			p.play_action_animation("walk", 1.5)
		var to := _ground + _fwd * _clear_dist(_ground, 1.5)
		var wt := player.create_tween()
		_move_tw = wt
		wt.tween_property(player, "global_position", to, 1.5)
		_ground = to])

func _plan_goodshina() -> void:
	# lightning strike, she lands with her yellow electric sword glowing: looks at it, turns it, two
	# swings, fixes it back; then her yellow gun — crack, back in the holster; then she catwalks
	stage = "storm_gathers"
	_set_hero_visible(false)
	var w: Array = ENTRANCE_WEAPONS["goodshina"]
	_events.append([0.7, func():
		stage = "lightning"
		_lightning(_ground)
		_flash(Color(0.75, 0.85, 1.0))
		_set_hero_visible(true)
		_anim("hero_landing")
		_shake(0.3)
		_sfx("thunder")])
	_events.append([1.4, func():
		stage = "ready"
		_anim("sword_draw")
		_hand_weapon(w[0], "r", VOLT)
		_sfx("blade")])
	_events.append([2.0, func():
		stage = "admire"
		_anim("look_around")])
	_events.append([2.6, func():
		stage = "swing"
		_anim("sword_attack")
		_sfx("swish")])
	_events.append([3.15, func():
		_anim("sword_attack")
		_sfx("swish")])
	_events.append([3.8, func():
		stage = "sheathe"
		_anim("sword_sheathe")
		_drop_hand("r")])
	_events.append([4.3, func():
		_hand_weapon(w[1], "r", VOLT)
		_crack()])
	_events.append([5.2, func():
		_drop_hand("r")
		_sfx("door")])
	_events.append([5.4, func(): _catwalk(1.5, 2.2)])

func _plan_star() -> void:
	# flies down from the sky with pink laser eyes, one leg up one leg down, draws her two pink
	# swords, kisses them, puts them back, lands — then catwalks to the player
	stage = "flying_in"
	var side := _fwd.cross(Vector3.UP).normalized()
	var from := _ground - _fwd * 18.0 + side * 6.0 + Vector3.UP * 14.0
	player.global_position = from
	player.rotation.y = atan2(-_fwd.x, -_fwd.z)
	_anim("fly_forward", 3.7)
	var w: Array = ENTRANCE_WEAPONS["star"]
	var tw := player.create_tween()
	_move_tw = tw
	tw.tween_property(player, "global_position", _ground + Vector3.UP * 2.5, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(player, "global_position", _ground, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_events.append([0.05, func():
		var pm := _posemod()
		if pm != null:
			pm.pose = "knee_up"
			pm.amount = 1.0
		_laser_eyes(true)])
	_events.append([1.1, func():
		stage = "swords_out"
		_hand_weapon(w[0], "r", PINK)
		_hand_weapon(w[1], "l", PINK)
		_sfx("blade")])
	_events.append([1.8, func(): _kiss(true, PINK)])
	_events.append([3.0, func():
		stage = "sheathe"
		_sheathe_all()])
	_events.append([3.72, func():
		stage = "ready"
		var pm := _posemod()
		if pm != null and pm.pose == "knee_up":
			pm.pose = ""
		_laser_eyes(false)
		_anim("hero_landing")
		_impact_ring(PINK)
		_shake(0.2)
		_sfx("land")])
	_events.append([4.5, func(): _catwalk(2.3, 3.0)])

func _plan_ella() -> void:
	# Ella's helicopter + rope arrival is ella_entourage.gd (bodyguards come out first, guns ready);
	# here she owns the moment once she's down: confident stance, rifle check — crack — ready for war.
	stage = "ready"
	_anim("idle_confident", 1.4)
	_events.append([1.4, func():
		_hand_weapon(String(ENTRANCE_WEAPONS["ella"][0]), "r")
		_crack()])
	_events.append([2.8, func():
		_drop_hand("r")
		_anim("war_ready")])
	_events.append([3.8, func(): _catwalk(1.1, 1.5)])

## A visible bullet: bright streak from the muzzle that fades out.
func _tracer(a: Vector3, b: Vector3, col: Color) -> void:
	var m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.02
	cyl.bottom_radius = 0.02
	cyl.height = a.distance_to(b)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 5.0
	cyl.material = mat
	m.mesh = cyl
	get_tree().current_scene.add_child(m)
	_props.append(m)
	m.global_position = (a + b) * 0.5
	var dir := (b - a).normalized()
	m.global_transform.basis = Basis(Quaternion(Vector3.UP, dir)) if absf(dir.dot(Vector3.UP)) < 0.999 else Basis.IDENTITY
	var tw := m.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)

# ------------------------------------------------------------------ mission drop
## Every new mission: a BQ helicopter carries the hero to the mission area and they drop in —
## hard superhero landing, then their "ready for war" move (gun check, neck crack ...). Tap skips.
var drops_played := 0
var _drop_title := ""
var _drop_at := Vector3.INF
var _last_drop_mission := -1
var _arrival_done_ms := 0

func _hook_missions() -> void:
	var ms := get_tree().current_scene.get_node_or_null("MissionSystem") if get_tree().current_scene != null else null
	if ms != null and ms.has_signal("mission_changed") and not ms.mission_changed.is_connected(_on_mission_changed):
		ms.mission_changed.connect(_on_mission_changed.bind(ms))
		_last_drop_mission = int(ms.get("mission_index"))

func _on_mission_changed(title: String, _objective: String, _xp: int, ms: Node) -> void:
	var idx := int(ms.get("mission_index"))
	if idx == _last_drop_mission or not bool(ms.get("active_mission")):
		return
	_last_drop_mission = idx
	if not auto_play or arriving:
		return
	var missions: Array = ms.get("MISSIONS") if ms.get("MISSIONS") != null else []
	if idx < 0 or idx >= missions.size():
		return
	var center: Vector3 = missions[idx].get("center", player.global_position)
	play_mission_drop.call_deferred(center, title)

## Drops the hero ~9 m short of `center`, on the side they're coming from.
func play_mission_drop(center: Vector3, title := "") -> void:
	if player == null or arriving or not player.is_inside_tree():
		return
	var from := player.global_position - center
	from.y = 0.0
	from = from.normalized() if from.length() > 0.5 else Vector3.BACK
	var spot := center + from * 9.0
	spot.y = _floor_at(spot)
	_drop_at = spot
	_drop_title = title
	drops_played += 1
	player.global_position = spot
	player.look_at(Vector3(center.x, spot.y, center.z), Vector3.UP)
	player.rotate_y(PI)    # models face +Z
	play_arrival()

func _floor_at(p: Vector3) -> float:
	var space := player.get_world_3d().direct_space_state if player != null else null
	if space == null:
		return p.y
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 40.0, p + Vector3.DOWN * 10.0)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else p.y

func _plan_drop() -> void:
	stage = "heli_inbound"
	var heli := _make_heli()
	get_tree().current_scene.add_child(heli)
	_props.append(heli)
	var side := _fwd.cross(Vector3.UP).normalized()
	var hover := _ground + Vector3.UP * 13.0
	heli.global_position = hover - _fwd * 40.0 + side * 8.0 + Vector3.UP * 6.0
	heli.look_at(hover, Vector3.UP)
	var tw := heli.create_tween()
	tw.tween_property(heli, "global_position", hover, 1.1).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.4)
	tw.tween_property(heli, "global_position", hover + _fwd * 50.0 + Vector3.UP * 18.0, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_set_hero_visible(false)
	player.global_position = hover - Vector3.UP * 1.2
	_events.append([1.15, func():
		stage = "dropping"
		_set_hero_visible(true)
		_anim("rope_descend" if hero_id == "ella" else "jump", 0.7)
		var fall := player.create_tween()
		_move_tw = fall
		fall.tween_property(player, "global_position", _ground, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)])
	_events.append([1.78, func():
		stage = "landed"
		_anim("hero_landing")
		_impact_ring(Color(0.35, 0.75, 1.0))
		_shake(0.4)
		_sfx("land")])
	_events.append([2.9, func():
		stage = "ready"
		_anim(String(DROP_READY.get(hero_id, "war_ready")))])

func _make_heli() -> Node3D:
	var holder := Node3D.new()
	holder.name = "DropHelicopter"
	if ResourceLoader.exists(HELI_MODEL):
		var ps := _model_scene(HELI_MODEL)
		if ps != null:
			var m := ps.instantiate() as Node3D
			m.rotation.y = PI
			holder.add_child(m)
			for n in m.find_children("*otor*", "Node3D", true, false):
				var spin := n.create_tween().set_loops()
				spin.tween_property(n, "rotation:y", TAU, 0.18).as_relative()
	var l := SpotLight3D.new()
	l.rotation.x = -PI * 0.5
	l.spot_range = 30.0
	l.spot_angle = 22.0
	l.light_energy = 6.0
	l.light_color = Color(0.85, 0.92, 1.0)
	holder.add_child(l)
	return holder

func _process(delta: float) -> void:
	if arriving:
		var real_dt := delta / maxf(Engine.time_scale, 0.01)
		_t += real_dt
		while not _events.is_empty() and _t >= float(_events[0][0]):
			var ev = _events.pop_front()
			(ev[1] as Callable).call()
		_place_cam(_t)
		var bar_h := clampf(_t / 0.4, 0.0, 1.0) * 70.0
		if _t > _dur - 0.4:
			bar_h = clampf((_dur - _t) / 0.4, 0.0, 1.0) * 70.0
		if _bars.size() == 2:
			_bars[0].size.y = bar_h
			_bars[1].size.y = bar_h
			_bars[1].position.y = _bars[1].get_viewport_rect().size.y - bar_h
		if _t >= _dur:
			finish_arrival()
		return
	# signature moment after standing still
	if player == null or not player.is_physics_processing():
		return
	var moved := player.global_position.distance_to(_last_pos) > 0.05
	_last_pos = player.global_position
	_idle = 0.0 if moved else _idle + delta
	var presence := player.get_node_or_null("HeroPresence")
	if presence != null and BQStr.of(presence.get("pose")) != "":
		_idle = 0.0   # the hero is holding a presence pose (lean, phone call ...)
	if _idle > 7.0:
		_idle = -6.0
		play_signature()

func play_signature() -> void:
	signatures_played += 1
	var list: Array = SIGNATURE.get(hero_id, ["victory"])
	_anim(String(list[signatures_played % list.size()]))

func _place_cam(t: float) -> void:
	if _cam == null:
		return
	var side := _fwd.cross(Vector3.UP).normalized()
	var focus := player.global_position + Vector3.UP * 1.2
	if hero_id == "ziking" and t < 1.45 and is_instance_valid(_car):
		focus = _car.global_position + Vector3.UP * 0.8
	# low hero angle in front, slow orbit + push in
	var a := lerpf(-0.55, 0.45, clampf(t / _dur, 0.0, 1.0))
	var dist := lerpf(6.0, 3.3, clampf(t / _dur, 0.0, 1.0))
	var dir := (-_fwd * cos(a) + side * sin(a)).normalized()   # models face +Z: this is their front
	_cam.global_position = _ground + dir * dist + Vector3.UP * 0.7
	if _cam.global_position.distance_to(focus) > 0.1:
		_cam.look_at(focus, Vector3.UP)

## _input (not _unhandled_input): touch controls swallow taps before _unhandled_input on phones,
## which is why the old intro could not be skipped and felt like the phone hung.
func _input(event: InputEvent) -> void:
	if not arriving or _t < 0.5:
		return
	if (event is InputEventKey and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		finish_arrival()

func finish_arrival() -> void:
	if not arriving:
		return
	arriving = false
	stage = "done"
	_events.clear()
	if _move_tw != null and _move_tw.is_valid():
		_move_tw.kill()
	player.global_position = _ground
	if "velocity" in player:
		player.velocity = Vector3.ZERO   # no leftover fall/run speed carries the hero off the landing spot
	_drop_at = Vector3.INF
	_arrival_done_ms = Time.get_ticks_msec()
	var pm := _posemod()
	if pm != null:
		if pm.pose == "knee_up":
			pm.pose = ""
		pm.drink = 0.0
		pm.drink_l = 0.0
	_eye_beams.clear()
	_hand_props.clear()
	_set_hero_visible(true)
	player.set_physics_process(true)
	player.set_process_unhandled_input(true)
	if is_instance_valid(_prev_cam):
		_prev_cam.make_current()
	for p in _props:
		if is_instance_valid(p):
			p.queue_free()
	_props.clear()
	_hide_hud(false)
	if is_instance_valid(_ui):
		_ui.queue_free()
	_bars.clear()
	_last_pos = player.global_position
	_idle = 0.0
	arrival_finished.emit(hero_id)

# ------------------------------------------------------------------ pieces
var _hidden_layers: Array = []
## Clean cinematic frame: every game HUD layer is hidden during the entrance and comes back after.
func _hide_hud(on: bool) -> void:
	if on:
		_hidden_layers.clear()
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if n == _ui or not (n as CanvasLayer).visible or n.name == "WalletFX":
				continue
			if n.get_parent() == get_tree().root and n.name == "BQCombatFeel":
				continue
			(n as CanvasLayer).visible = false
			_hidden_layers.append(n)
	else:
		for n in _hidden_layers:
			if is_instance_valid(n):
				(n as CanvasLayer).visible = true
		_hidden_layers.clear()

func _set_hero_visible(on: bool) -> void:
	var m := _model()
	if m != null:
		m.visible = on

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 60
	add_child(_ui)
	for i in 2:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.anchor_right = 1.0
		r.size = Vector2(4000, 0)
		_ui.add_child(r)
		_bars.append(r)
	var t: Array = TITLES.get(hero_id, [hero_id.to_upper(), ""])
	if _drop_at != Vector3.INF:
		t = [String(t[0]), ("MISSION DROP • " + _drop_title.to_upper()) if _drop_title != "" else "MISSION DROP"]
	_title = _label(String(t[0]), 78, Color.WHITE)
	_sub = _label(String(t[1]), 26, Color(1.0, 0.84, 0.35))
	_title.modulate.a = 0.0
	_sub.modulate.a = 0.0
	var skip := _label("TAP TO SKIP", 14, Color(1, 1, 1, 0.6))
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.anchor_top = 1.0
	skip.anchor_bottom = 1.0
	skip.offset_left = -170
	skip.offset_top = -50
	skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(l)
	return l

func _show_title() -> void:
	var vs := _ui.get_viewport().get_visible_rect().size
	_title.position = Vector2(70, vs.y - 230)
	_sub.position = Vector2(76, vs.y - 140)
	_title.position.x -= 60
	var tw := _title.create_tween().set_parallel(true)
	tw.tween_property(_title, "modulate:a", 1.0, 0.25)
	tw.tween_property(_title, "position:x", 70.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sub, "modulate:a", 1.0, 0.3).set_delay(0.25)

const CAR_MODEL := "res://assets/world/landly_city/models/ella_fleet/executive_sedan.glb"

func _make_car() -> Node3D:
	if ResourceLoader.exists(CAR_MODEL):
		var ps := _model_scene(CAR_MODEL)
		if ps != null:
			var holder := Node3D.new()
			holder.name = "AuraCar"
			var m := ps.instantiate() as Node3D
			m.rotation.y = CAR_YAW
			holder.add_child(m)
			var l := SpotLight3D.new()
			l.position = Vector3(0, 0.8, -2.6)
			l.spot_range = 18.0
			l.light_energy = 3.0
			holder.add_child(l)
			return holder
	return _make_box_car()

const CAR_YAW := 0.0

func _make_box_car() -> Node3D:
	var root := Node3D.new()
	root.name = "AuraCar"
	var body_m := StandardMaterial3D.new()
	body_m.albedo_color = Color(0.03, 0.03, 0.04)
	body_m.metallic = 0.9
	body_m.roughness = 0.18
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.05, 0.08, 0.12)
	glass.metallic = 0.6
	glass.roughness = 0.05
	_box(root, Vector3(2.0, 0.6, 4.6), Vector3(0, 0.55, 0), body_m)
	_box(root, Vector3(1.8, 0.5, 2.4), Vector3(0, 1.08, 0.2), glass)
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1, 1, 0.95)
	lamp.emission_enabled = true
	lamp.emission = Color(1, 0.97, 0.85)
	lamp.emission_energy_multiplier = 4.0
	for x in [-0.7, 0.7]:
		_box(root, Vector3(0.45, 0.12, 0.05), Vector3(x, 0.62, -2.31), lamp)
	var tyre := StandardMaterial3D.new()
	tyre.albedo_color = Color(0.02, 0.02, 0.02)
	for x in [-0.95, 0.95]:
		for z in [-1.45, 1.45]:
			var w := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.38
			cm.bottom_radius = 0.38
			cm.height = 0.28
			w.mesh = cm
			w.material_override = tyre
			w.rotation.z = PI * 0.5
			w.position = Vector3(x, 0.38, z)
			root.add_child(w)
	var l := SpotLight3D.new()
	l.position = Vector3(0, 0.7, -2.4)
	l.spot_range = 18.0
	l.light_energy = 3.0
	root.add_child(l)
	return root

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	parent.add_child(m)

func _impact_ring(col: Color) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.6
	tm.outer_radius = 0.8
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 3.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	get_tree().current_scene.add_child(ring)
	_props.append(ring)
	ring.global_position = _ground + Vector3.UP * 0.08
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(7, 1, 7), 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.6)

func _lightning(at: Vector3) -> void:
	var bolt := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.25
	cm.height = 40.0
	bolt.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.8, 0.9, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.6, 0.8, 1.0)
	m.emission_energy_multiplier = 8.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bolt.material_override = m
	get_tree().current_scene.add_child(bolt)
	_props.append(bolt)
	bolt.global_position = at + Vector3.UP * 20.0
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 0.85, 1.0)
	light.light_energy = 8.0
	light.omni_range = 25.0
	get_tree().current_scene.add_child(light)
	_props.append(light)
	light.global_position = at + Vector3.UP * 3.0
	var tw := bolt.create_tween()
	tw.tween_interval(0.25)
	tw.tween_callback(func(): bolt.visible = false; light.light_energy = 0.0)
	_impact_ring(Color(0.55, 0.75, 1.0))

func _flash(col: Color) -> void:
	var r := ColorRect.new()
	r.color = col
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, 0.35)
	tw.tween_callback(r.queue_free)

func _shake(s: float) -> void:
	var feel := get_node_or_null("/root/BQCombatFeel")
	if feel != null:
		feel.shake(s, 0.35)

func _sfx(kind: String) -> void:
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx == null:
		return
	var tries := {"door": ["car_door", "door", "interact"], "land": ["land", "hero_landing", "impact"], "thunder": ["thunder", "electric_strike", "impact"],
		"gun_crack": ["hit_metal", "cloth"], "blade": ["sword_draw", "whoosh"], "swish": ["sword_slice", "whoosh"],
		"shot": ["gun_pistol", "laser"]}
	for e in tries.get(kind, [kind]):
		if sfx.call("play", e, _ground) != null:
			return


## The background-loaded scene, or null if it is not ready yet (the intro then uses its light built-in prop
## instead of freezing the phone on a blocking load).
func _model_scene(path: String) -> PackedScene:
	var st := ResourceLoader.load_threaded_get_status(path)
	if st == ResourceLoader.THREAD_LOAD_LOADED:
		return ResourceLoader.load_threaded_get(path) as PackedScene
	if ResourceLoader.has_cached(path):
		return load(path) as PackedScene
	return null
