extends SceneTree
## Live settings: ranks 50 → 1, XP rules, mission tiers, server prices override the price list.
var fails := 0
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _initialize(): _run.call_deferred()
func _run():
	await process_frame
	var cfg := root.get_node("BQLiveConfig")
	var gs := root.get_node("BQGameState")
	var ranks: Array = cfg.ranks()
	_check(ranks.size() == 50, "50 commando ranks")
	_check(int(ranks[0]["level"]) == 50 and int(ranks[-1]["level"]) == 1, "level 50 is the start, level 1 the top")
	_check(String(cfg.rank_for_xp(0)["name"]).begins_with("Amateur Commando"), "new players are Amateur Commando")
	_check(String(cfg.rank_for_xp(10000000)["name"]) == "Supreme Commando", "level 1 is Supreme Commando")
	var mid: Dictionary = cfg.rank_for_xp(5000)
	_check(int(mid["level"]) < 50 and int(mid["next_xp"]) > 5000, "XP climbs the ranks and shows the next target (%s)" % mid["name"])
	_check(cfg.max_tier() == 5 and float(cfg.tier(5)["enemy_health"]) > float(cfg.tier(1)["enemy_health"]), "5 mission tiers, enemies get stronger")
	_check(gs.mission_tier(9999) == 1, "a new mission starts at tier 1")
	gs.clear_mission_tier(9999, 1)
	_check(gs.mission_tier(9999) == 2, "clearing it moves that player's mission to tier 2")
	gs.add_stat("kills", 3, false)
	gs.add_stat("kills", 2, true)
	_check(gs.stat("kills", "career") >= 3 and gs.stat("kills", "live") >= 2, "career and live stats are kept apart")
	cfg.apply_remote({"version": 9, "prices": {"ar_ziking_02": {"price_credits": 777}}, "xp": {"enemy_kill": 99}})
	_check(BQPriceList.credits("ar_ziking_02") == 777, "published server price wins over the built-in list")
	_check(cfg.xp_for("enemy_kill") == 99 and cfg.version == 9, "published XP rules arrive in the game")
	gs.mission_tiers.erase("9999")
	BQPriceList.clear_overrides()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg.CACHE_PATH))
	gs.save_profile()
	print("RESULT: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
