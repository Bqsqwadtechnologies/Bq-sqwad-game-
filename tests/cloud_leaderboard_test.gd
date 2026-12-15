extends SceneTree
## Live check against BQ Sqwad Cloud: the device registers, sends its records and career save, sees itself on the
## global leaderboard, a wrong token is refused, and the cloud save merges back into a fresh profile.
var failures: Array[String] = []
func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _wait(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while not cond.call() and t < secs:
		await create_timer(0.2).timeout
		t += 0.2
	return cond.call()

func _run() -> void:
	await process_frame
	await process_frame
	var cloud := root.get_node("BQCloud")
	var gs := root.get_node("BQGameState")
	# let the device's own start-up cloud restore finish first so it can't land on top of the test profile
	await _wait(func(): return cloud._queue.is_empty() and not cloud._busy, 15.0)
	# a throw-away identity so the test never touches a real player's save
	cloud.player_id = "t" + Crypto.new().generate_random_bytes(5).hex_encode()
	cloud.token = Crypto.new().generate_random_bytes(24).hex_encode()
	cloud.player_name = "BQ Test"
	cloud.registered = false
	gs.progression_level = 1; gs.missions_completed = 0; gs.enemies_defeated = 0; gs.damage_dealt = 0; gs.bq_coins = 0
	gs.completed_missions.assign([0, 1]); gs.unlocked_features.assign(["mission_3"]); gs.active_character_id = "star"; gs.selected_mission_index = 2
	cloud._register()
	_check(await _wait(func(): return cloud.registered, 15.0), "the device registered with the cloud (%s)" % cloud.player_id)
	await _wait(func(): return cloud._queue.is_empty() and not cloud._busy, 15.0)
	var got := [null]
	cloud.leaderboard_loaded.connect(func(m, e, me): got[0] = [m, e, me])
	cloud.fetch_leaderboard("level", 100)
	await _wait(func(): return got[0] != null, 15.0)
	_check(got[0] != null, "the global leaderboard loaded")
	if got[0] != null:
		_check(got[0][1].size() > 0, "the leaderboard has players (%d)" % got[0][1].size())
		_check(not got[0][2].is_empty() and int(got[0][2].get("rank", 0)) > 0, "this player has a rank (%s)" % str(got[0][2]))
	# wrong token is refused
	var refused := [null]
	cloud._call("get_game_career", {"p_player_id": cloud.player_id, "p_player_token": "x".repeat(40)}, func(ok, d): refused[0] = ok)
	await _wait(func(): return refused[0] != null, 15.0)
	_check(refused[0] == false, "someone with the wrong token cannot read or change the save")
	# a fresh profile gets the cloud save back
	gs.completed_missions.clear(); gs.unlocked_features.clear(); gs.selected_mission_index = 0; gs.active_character_id = "ziking"
	var restored := [false]
	cloud.career_restored.connect(func(): restored[0] = true)
	cloud.restore_career()
	await _wait(func(): return restored[0], 15.0)
	_check(Array(gs.completed_missions) == [0, 1], "finished missions come back from the cloud (%s)" % str(gs.completed_missions))
	_check("mission_3" in gs.unlocked_features, "unlocked content comes back from the cloud")
	_check(gs.active_character_id == "star", "active hero comes back from the cloud")
	_check(gs.selected_mission_index == 2, "career resumes at the right mission")
	gs.completed_missions.clear(); gs.unlocked_features.clear(); gs.selected_mission_index = 0; gs.active_character_id = "ziking"; gs.save_profile()
	print("RESULT: %d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
