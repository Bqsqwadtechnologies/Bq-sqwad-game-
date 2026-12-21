extends SceneTree
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gs := preload("res://scripts/game_state.gd").new()
	get_root().add_child(gs)

	# 1. Ziking is free and starter unlocked
	check(gs.is_hero_unlocked("ziking"), "Ziking is unlocked from the start")
	check(BQPriceList.credits("hero_ziking") == 0, "Ziking price is 0 credits")

	# 2. Goodshina costs 5000 credits
	check(BQPriceList.credits("hero_goodshina") == 5000, "Goodshina costs 5000 credits")
	check(not gs.is_hero_unlocked("goodshina"), "Goodshina starts locked")
	gs.credits = 1000
	var res := gs.unlock_hero("goodshina")
	check(not res["ok"] and res["reason"] == "not_enough_credits", "cannot unlock Goodshina without enough credits")
	gs.credits = 6000
	res = gs.unlock_hero("goodshina")
	check(res["ok"] and gs.is_hero_unlocked("goodshina"), "Goodshina unlocked after paying 5000 credits")
	check(gs.credits == 1000, "5000 credits deducted correctly")

	# 3. EP costs 7500 credits
	check(BQPriceList.credits("hero_ep") == 7500, "EP costs 7500 credits")
	check(not gs.is_hero_unlocked("ep"), "EP starts locked")
	gs.credits = 8000
	res = gs.unlock_hero("ep")
	check(res["ok"] and gs.is_hero_unlocked("ep"), "EP unlocked after paying 7500 credits")
	check(gs.credits == 500, "7500 credits deducted correctly")

	# 4. Star $10 IAP, Ella $25 IAP
	check(BQPriceList.usd("hero_star") == 10.0, "Star price is $10 IAP")
	check(BQPriceList.usd("hero_ella") == 25.0, "Ella price is $25 IAP")

	# 5. Agent hires
	gs.credits = 5000
	res = gs.hire_agent("hire_agent_bomber")
	check(res["ok"] and int(gs.hired_agents.get("bomber", 0)) == 2, "Bomber agent hired for 2 games (200 credits)")
	check(gs.credits == 4800, "200 credits spent on bomber")

	res = gs.hire_agent("hire_agent_sniper")
	check(res["ok"] and int(gs.hired_agents.get("sniper", 0)) == 2, "Sniper agent hired for 2 games (400 credits)")
	check(gs.credits == 4400, "400 credits spent on sniper")

	res = gs.hire_agent("hire_convoy_5games")
	check(res["ok"] and int(gs.hired_agents.get("convoy", 0)) == 5, "Convoy escort hired for 5 games (3000 credits)")
	check(gs.credits == 1400, "3000 credits spent on convoy")

	res = gs.hire_agent("hire_guard_2games")
	check(res["ok"] and int(gs.hired_agents.get("guards", 0)) == 2, "Guard hired for 2 games (50 credits)")
	check(gs.credits == 1350, "50 credits spent on 2-game guard")

	# 6. Countdown consumption
	gs.consume_agent_game()
	check(int(gs.hired_agents["bomber"]) == 1, "bomber countdown decremented by 1")
	check(int(gs.hired_agents["convoy"]) == 4, "convoy countdown decremented by 1")
	gs.consume_agent_game()
	check(int(gs.hired_agents["bomber"]) == 0, "bomber expired after 2 games")

	gs.free()
	print("HERO UNLOCK: %d failure(s)" % failures)
	quit(failures)
