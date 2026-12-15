extends SceneTree
# Daily gift calendar (7 days, streak, reset after a missed day, once per day) and achievements
# (unlock from real stats, claim once, stored as cloud-synced unlocks), plus the homepage REWARDS screen.
# Run: godot --headless -s res://tests/rewards_test.gd

var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	await _frames(3)
	var rw := root.get_node("BQRewards")
	var gs := root.get_node("BQGameState")
	rw.streak = 0; rw.best_streak = 0; rw.last_claim_day = -1
	rw.day_override = 1000
	var c0 := int(gs.credits)
	_check(rw.can_claim_daily() and rw.next_daily_index() == 0, "day 1 gift ready")
	rw.claim_daily()
	_check(int(gs.credits) == c0 + 100, "day 1 pays 100 credits")
	_check(not rw.can_claim_daily() and rw.claim_daily().is_empty(), "can't claim twice in a day")
	for d in range(1, 7):
		rw.day_override = 1000 + d
		rw.claim_daily()
	_check(rw.streak == 7 and rw.best_streak == 7, "7-day streak")
	_check(rw.is_reached({"stat": "streak", "target": 7}), "Loyal to Landly reached")
	rw.day_override = 1007
	_check(rw.next_daily_index() == 0, "after day 7 the calendar starts again")
	rw.claim_daily()
	rw.day_override = 1010
	_check(rw.next_daily_index() == 0, "missing days restarts at day 1")

	# achievements
	gs.unlocked_features.erase("ach_first_blood")
	gs.enemies_defeated = 1
	gs.profile_changed.emit()
	var a: Dictionary = rw.ACHIEVEMENTS[0]
	_check(rw.is_reached(a) and not rw.is_claimed("first_blood"), "First Takedown unlocked by a real defeat")
	var c1 := int(gs.credits)
	_check(rw.claim_achievement("first_blood") == 50 and int(gs.credits) == c1 + 50, "claim pays 50 credits")
	_check(rw.claim_achievement("first_blood") == 0, "can't claim twice")
	_check(gs.unlocked_features.has("ach_first_blood"), "claim saved as a cloud-synced unlock")
	gs.enemies_defeated = 0
	_check(rw.claim_achievement("gang_buster") == 0, "locked achievement can't be claimed")
	gs.completed_missions.assign([0, 1, 2])
	_check(rw.stat_value("chapter_0") == 3 and rw.stat_value("chapter_2") == 0, "chapter progress counted")

	# homepage screen
	rw.day_override = 2000
	change_scene_to_file("res://scenes/home_page.tscn")
	await _frames(20)
	var home := current_scene
	home._open_rewards_modal()
	await _frames(3)
	var claim := home.find_child("ClaimDaily", true, false) as Button
	_check(claim != null and not claim.disabled, "REWARDS screen shows a claim button")
	var c2 := int(gs.credits)
	claim.pressed.emit()
	await _frames(3)
	_check(int(gs.credits) > c2, "pressing it pays the gift")
	for n in home.find_children("ClaimDaily", "", true, false):
		print("  claim node: ", n.text, " disabled=", n.disabled, " queued=", n.is_queued_for_deletion())
	var again := home.find_child("ClaimDaily", true, false) as Button
	_check(again != null and again.disabled, "button turns into COME BACK TOMORROW")
	_check(home.find_child("Claim_first_blood", true, false) != null, "achievements listed")

	print("\nrewards_test: %d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
