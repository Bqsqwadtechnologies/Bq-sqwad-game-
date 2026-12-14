extends SceneTree
## Career progress survives a restart: finished missions, unlocked content and the active hero are saved and loaded back.
var failures: Array[String] = []
func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gs := root.get_node("BQGameState")
	gs.completed_missions.clear()
	gs.unlocked_features.clear()
	gs.selected_mission_index = 0
	gs.set_active_character("star")
	gs.mark_mission_complete(0, 6)
	gs.mark_mission_complete(1, 6)
	_check(gs.is_mission_complete(0) and gs.is_mission_complete(1), "finished missions are recorded")
	_check(gs.selected_mission_index == 2, "career moves on to the next mission (%d)" % gs.selected_mission_index)
	_check("mission_3" in gs.unlocked_features, "the next mission is unlocked")
	# simulate a new session
	gs.completed_missions.clear()
	gs.unlocked_features.clear()
	gs.selected_mission_index = 0
	gs.active_character_id = "ziking"
	gs.load_profile()
	_check(Array(gs.completed_missions) == [0, 1], "finished missions come back after restart (%s)" % str(gs.completed_missions))
	_check(gs.selected_mission_index == 2, "career resumes at mission 3 after restart")
	_check("mission_3" in gs.unlocked_features, "unlocked content comes back after restart")
	_check(gs.active_character_id == "star", "active hero comes back after restart (%s)" % gs.active_character_id)
	gs.completed_missions.clear(); gs.unlocked_features.clear(); gs.selected_mission_index = 0; gs.set_active_character("ziking")
	print("RESULT: %d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
