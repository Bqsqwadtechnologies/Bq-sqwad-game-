extends Node
class_name BQCrowdAnimLOD
## CROWD ANIMATION LOD (25 Dec). The idle city had ~373 citizen AnimationPlayers all posing their skeletons every
## frame, 260 of them more than 150 m away: about 8-12 ms of the ~27 ms empty-city frame (tools/ai/profile_engine.gd).
## Citizens register here (LandlyHumanNPC._ready). Near the camera and on screen they animate every frame as before;
## further away / off screen they switch to manual mode and are advanced every Nth frame with the time they missed
## (staggered, so the work is spread evenly). Clips, blends, positions and signals stay correct - only the pose
## update rate drops where nobody can see the difference.
const NEAR := 45.0          # full rate inside this (and on screen)
const MID := 110.0          # every MID_STEP frames
const MID_STEP := 3
const FAR_STEP := 10        # beyond MID or off screen
const OFFSCREEN_FULL := 18.0  # off-screen people closer than this still animate fully (camera turns fast)
const RECHECK := 8          # distance re-checked over this many frames (1/8 of the crowd per frame)
const HIDE := 240.0         # citizen meshes stop drawing past this (a few pixels, even in the sniper scope); fade 15 m
const HIDDEN_STEP := 30     # and their pose is only caught up twice a second

var _players: Array[AnimationPlayer] = []
var _step: PackedInt32Array = PackedInt32Array()
var _acc: PackedFloat32Array = PackedFloat32Array()
var _frame := 0
var full_rate := 0          # last count, for tests / profiling
var reduced := 0

static var _inst: BQCrowdAnimLOD

static func of(tree: SceneTree) -> BQCrowdAnimLOD:
	if tree == null: return null
	if is_instance_valid(_inst) and not _inst.is_queued_for_deletion(): return _inst
	_inst = BQCrowdAnimLOD.new()
	_inst.name = "BQCrowdAnimLOD"
	_inst.process_priority = 100
	tree.root.add_child.call_deferred(_inst)
	return _inst

static func track(player: AnimationPlayer) -> void:
	if player == null or not player.is_inside_tree(): return
	var m := of(player.get_tree())
	if m != null: m.add(player)
	var host := player.get_parent()
	while host != null and not (host is LandlyHumanNPC): host = host.get_parent()
	if host != null:
		for g in host.find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			if gi.visibility_range_end <= 0.0 or gi.visibility_range_end > HIDE:
				gi.visibility_range_end = HIDE
				gi.visibility_range_end_margin = 15.0
				gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

func add(player: AnimationPlayer) -> void:
	if player in _players: return
	_players.append(player)
	_step.append(1)
	_acc.append(0.0)

func _process(delta: float) -> void:
	_frame += 1
	var cam := get_viewport().get_camera_3d()
	var i := 0
	var fr := 0
	var rd := 0
	while i < _players.size():
		var p := _players[i]
		if not is_instance_valid(p) or not p.is_inside_tree():
			_players.remove_at(i); _step.remove_at(i); _acc.remove_at(i)
			continue
		if cam != null and (i + _frame) % RECHECK == 0:
			_step[i] = _rate_for(p, cam)
		var s := _step[i]
		if s <= 1:
			if p.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE:
				p.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
				if _acc[i] > 0.0: p.advance(_acc[i])
				_acc[i] = 0.0
			fr += 1
		else:
			if p.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
				p.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			_acc[i] += delta
			if (i + _frame) % s == 0 and p.process_mode != Node.PROCESS_MODE_DISABLED and p.can_process():
				p.advance(_acc[i])
				_acc[i] = 0.0
			rd += 1
		i += 1
	full_rate = fr
	reduced = rd

func _rate_for(p: AnimationPlayer, cam: Camera3D) -> int:
	var host := p.get_parent()
	while host != null and not (host is Node3D): host = host.get_parent()
	if host == null: return 1
	var pos := (host as Node3D).global_position + Vector3(0, 1.0, 0)
	var d := pos.distance_to(cam.global_position)
	if d < OFFSCREEN_FULL: return 1
	if d > HIDE: return HIDDEN_STEP
	var seen := cam.is_position_in_frustum(pos)
	if not seen or d > MID: return FAR_STEP
	if d > NEAR: return MID_STEP
	return 1
