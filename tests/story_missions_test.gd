extends SceneTree
# Career: 13 missions in 4 chapters. Gang missions spawn a real gang and only finish when all are down;
# checkpoint missions move the marker point by point, reset when the clock runs out, and pay XP once.
# Run: godot --headless -s res://tests/story_missions_test.gd

var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	_check(BQMissionCatalog.count() == 13, "career has 13 missions (has %d)" % BQMissionCatalog.count())
	_check(BQMissionCatalog.CHAPTERS.size() == 4, "4 story chapters")
	_check(BQMissionCatalog.opens_chapter(0) and BQMissionCatalog.opens_chapter(3) and BQMissionCatalog.opens_chapter(6) and not BQMissionCatalog.opens_chapter(7) and BQMissionCatalog.opens_chapter(12), "chapters start at missions 1, 4, 7 and 13")
	for i in BQMissionCatalog.count():
		_check(ResourceLoader.exists(BQMissionCatalog.image(i)), "mission %d has a picture" % (i + 1))

	var state := root.get_node("BQGameState")
	state.mission_tiers = {}   # tier 1 (fresh player) for these checks
	state.set_active_character("ziking")
	state.set("selected_mission_index", 6)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(25)
	var scene := current_scene
	var ms := scene.get_node("MissionSystem")
	var player := scene.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)

	# --- mission 7: Street Sweep (gang)
	_check(ms.mission_index == 6 and ms.mission_type() == "squad", "mission 7 is a gang fight")
	_check(ms.squad.size() == 3, "a gang of 3 spawned (%d)" % ms.squad.size())
	_check(not ms.marker_can_complete(), "the marker can't finish it while the gang stands")
	ms.complete_current_mission()
	_check(ms.active_mission and ms.mission_index == 6, "ACTION alone doesn't skip the fight")
	var prog := scene.get_node("ProgressionSystem")
	var gang3: Array = ms.squad.duplicate()
	for k in 2:
		gang3[k].take_damage(100000)
		await _frames(2)
	_check(ms.squad_defeated == 2 and ms.active_mission, "2 of 3 down, mission still running")
	var xp0 := int(prog.total_xp)
	ms._on_gang_member_defeated()   # the last one goes down (counted without enemy XP)
	gang3[2].queue_free()
	await _frames(5)
	_check(ms.squad_defeated == 3, "all 3 gang members counted")
	_check(state.is_mission_complete(6), "mission 7 recorded complete")
	var gained := int(prog.total_xp) - xp0
	_check(gained == 450, "mission XP paid once, not twice (+%d, expected 450)" % gained)

	# --- mission 8: Relay Run (timed checkpoints)
	await create_timer(1.6).timeout
	_check(ms.mission_index == 7 and ms.mission_type() == "patrol", "mission 8 is a checkpoint run")
	var pts: Array = BQMissionCatalog.get_mission(7)["points"]
	ms.update_player_position(pts[0])
	_check(ms.patrol_step == 1, "checkpoint 1 reached")
	ms.complete_current_mission()
	_check(ms.active_mission, "can't finish before the last checkpoint")
	ms.time_left = 0.05
	await _frames(10)
	_check(ms.patrol_step == 0 and ms.time_left > 100.0, "out of time sends you back to checkpoint 1 with a fresh clock")
	ms.update_player_position(pts[0])
	ms.update_player_position(pts[1])
	ms.update_player_position(pts[2])
	_check(ms.objective_reached and ms.marker_can_complete(), "last checkpoint ready to finish")
	ms.complete_current_mission()
	_check(state.is_mission_complete(7), "mission 8 recorded complete")

	# --- reach missions still finish by ACTION
	ms.start_mission(0)
	_check(ms.mission_type() == "reach" and ms.marker_can_complete(), "original missions still finish at the marker")
	ms.start_mission(6)
	var gang: Array = ms.squad.duplicate()
	ms.start_mission(0)
	await _frames(2)
	var left := 0
	for e in gang:
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			left += 1
	_check(left == 0, "leaving a gang mission clears its gang")

	print("\nstory_missions_test: %d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
