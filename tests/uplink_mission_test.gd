extends SceneTree
## CAREER MISSION 13 "Break the Jam": plant the uplink, hold the ring while it uploads, three waves attack,
## leaving the ring pauses it, at 100 % the EMP drops every attacker, then XP + BQ credits are paid once.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _initialize() -> void: _run.call_deferred()
func _frames(n: int) -> void:
	for i in n: await physics_frame

func _run() -> void:
	var state := root.get_node("BQGameState")
	state.mission_tiers = {}
	state.set_active_character("ziking")
	state.set("selected_mission_index", 12)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(30)
	var scene := current_scene
	var ms := scene.get_node("MissionSystem")
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var m := BQMissionCatalog.get_mission(12)
	_check(ms.mission_index == 12 and ms.mission_type() == "uplink", "mission 13 is the uplink mission")
	_check(BQMissionCatalog.opens_chapter(12), "it opens Chapter 4")
	var c: Vector3 = m["center"]
	ms.complete_current_mission()
	_check(ms.uplink == null, "ACTION far from the marker does nothing")
	player.global_position = c + Vector3(2, 0.2, 0)
	ms.update_player_position(player.global_position)
	_check(ms.objective_reached, "at the marker: ACTION prompt")
	ms.complete_current_mission()
	_check(ms.uplink != null and ms.active_mission, "ACTION plants the uplink, mission keeps running")
	var u: BQUplinkSetPiece = ms.uplink
	await _frames(10)
	_check(u.wave_index == 1 and u.enemies.size() == 3, "wave 1 arrives (%d fighters)" % u.enemies.size())
	_check(u.progress > 0.0 and u.holding, "uploading while the hero holds the ring (%.3f)" % u.progress)
	# leave the ring: paused
	player.global_position = c + Vector3(20, 0.2, 0)
	await _frames(5)
	var p0 := u.progress
	await _frames(30)
	_check(not u.holding and is_equal_approx(u.progress, p0), "outside the ring the upload pauses")
	_check(String(ms.objective).contains("PAUSED"), "HUD says get back (%s)" % ms.objective)
	player.global_position = c + Vector3(2, 0.2, 0)
	u.progress = 0.72
	await _frames(5)
	_check(u.wave_index == 3, "waves 2 and 3 arrive as the upload climbs")
	var attackers := u.alive_enemies()
	_check(attackers >= 10, "the park fills with attackers (%d)" % attackers)
	var engaged := 0
	for e in u.enemies:
		if is_instance_valid(e) and e.is_in_group("bq_engaged"): engaged += 1
	await _frames(20)
	for e in u.enemies:
		if is_instance_valid(e) and e.is_in_group("bq_engaged"): engaged += 1
	_check(engaged > 0, "attackers engage the hero")
	var xp0 := int(scene.get_node("ProgressionSystem").total_xp)
	var cr0 := int(state.credits)
	u.progress = 0.999
	await _frames(12)
	_check(u.emp_fired, "100 %: the EMP fires")
	await create_timer(2.0).timeout
	_check(u.alive_enemies() == 0, "the EMP knocked out every attacker")
	await create_timer(2.5).timeout
	_check(state.is_mission_complete(12), "mission 13 recorded complete")
	var gxp := int(scene.get_node("ProgressionSystem").total_xp) - xp0
	var gcr := int(state.credits) - cr0
	print("xp +%d  credits +%d" % [gxp, gcr])
	_check(gxp >= 1100, "mission XP paid (+%d)" % gxp)
	_check(gcr >= 260, "BQ credits paid (+%d)" % gcr)
	print("RESULT ", "OK" if failures == 0 else "FAILED (%d)" % failures)
	quit(1 if failures else 0)
