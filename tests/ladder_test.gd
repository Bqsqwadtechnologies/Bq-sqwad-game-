extends SceneTree
## LIVE LADDER (owner 22 Dec 2026): Tier 49 = 4 up / 7 stay / 3 down, Tier 50 never relegates, a team that
## scored nothing goes down, time up = nobody promoted, the first match after a promotion is safe,
## rewards grow per tier (credits 10 / 20 / 30 when promoted) and relegation takes the tier away.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gs := get_root().get_node("BQGameState")
	for f in ["tier_49", "tier_48", "safe_tier_49", "safe_tier_48"]:
		gs.unlocked_features.erase(f)
	check(BQLadder.current_tier(gs) == 50, "new player starts in Tier 50")
	# Tier 49 places
	var res := []
	for p in range(1, 16):
		res.append(BQLadder.result_for(49, p, 15, true, true))
	check(res.count("promoted") == 4 and res.count("stay") == 8 and res.count("relegated") == 3, "Tier 49: 4 up / 8 stay / 3 down (%s)" % str(res))
	check(res[3] == "promoted" and res[4] == "stay" and res[11] == "stay" and res[12] == "relegated", "place 4 goes up, 5-12 stay, 13 goes down")
	check(BQLadder.result_for(49, 9, 15, false, true) == "relegated", "a team that scored nothing is relegated")
	check(BQLadder.result_for(49, 1, 15, true, false) == "stay", "time up (nobody finished): even 1st is not promoted")
	check(BQLadder.result_for(49, 5, 6, true, true) == "stay" and BQLadder.result_for(49, 6, 6, true, true) == "relegated", "a 6-team arena: 4 up, 1 stays, only 6th goes down")
	check(BQLadder.result_for(50, 15, 15, false, true) == "stay", "Tier 50 is the bottom: nobody relegated")
	check(BQLadder.result_for(48, 4, 15) == "promoted" and BQLadder.result_for(48, 13, 15) == "relegated", "Tier 48 uses the same 4/7/3")
	# rewards and moves
	var c0 := int(gs.credits); var k0 := int(gs.bq_coins)
	var got := BQLadder.apply(gs, 50, "promoted")
	check(int(gs.credits) - c0 == 10 and "tier_49" in gs.unlocked_features, "Tier 50 promoted: +10 credits, Tier 49 unlocked")
	check(int(gs.bq_coins) > k0, "coins paid too (+%d)" % (int(gs.bq_coins) - k0))
	check(BQLadder.current_tier(gs) == 49, "profile now plays Tier 49")
	got = BQLadder.apply(gs, 49, "relegated")
	check(String(got["result"]) == "stay" and got["safe_used"] and "tier_49" in gs.unlocked_features, "first Tier 49 match after promotion is safe")
	got = BQLadder.apply(gs, 49, "relegated")
	check(String(got["result"]) == "relegated" and "tier_49" not in gs.unlocked_features, "next bottom-3 finish relegates to Tier 50")
	gs.unlocked_features.append("tier_49")
	c0 = int(gs.credits)
	got = BQLadder.apply(gs, 49, "promoted")
	check(int(gs.credits) - c0 == 20 and "tier_48" in gs.unlocked_features, "Tier 49 promoted: +20 credits, Tier 48 unlocked")
	c0 = int(gs.credits)
	got = BQLadder.apply(gs, 48, "promoted")
	check(int(gs.credits) - c0 == 30, "Tier 48 promoted: +30 credits")
	c0 = int(gs.credits)
	BQLadder.apply(gs, 48, "stay")
	check(int(gs.credits) - c0 < 30 and int(gs.credits) - c0 > 0, "staying pays less than promotion")
	check(BQLadder.describe(49, 2, {"result": "promoted", "credits": 20, "coins": 100, "xp": 2500}).contains("PROMOTED TO TIER 48"), "result banner text")
	for f in ["tier_49", "tier_48", "tier_47", "safe_tier_49", "safe_tier_48", "safe_tier_47"]:
		gs.unlocked_features.erase(f)
	gs.save_profile()
	print("LADDER: %d failure(s)" % failures)
	quit(failures)
