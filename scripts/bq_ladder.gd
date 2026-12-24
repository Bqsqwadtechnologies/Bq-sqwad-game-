extends RefCounted
class_name BQLadder
## THE LIVE LADDER (owner brief 22 Dec 2026, chat b3af5288): after every live match the 15 teams of an arena
## are ranked by that tier's mission points.
##   top places   -> PROMOTED to the tier above (50 -> 49 -> 48 ...)
##   middle       -> STAY in this tier
##   bottom places, or a team that scored nothing -> RELEGATED to the tier below (49 -> 50, 48 -> 49)
## Tier 50 is the bottom tier: nobody is relegated out of it. Owner numbers: Tier 49 = 4 up / 3 down; with 15 teams that leaves 8 that stay (places 5-12).
## Your FIRST match after a promotion can't relegate you (a "safe" match).
## Rewards are deliberately SMALL in BQ CREDITS (owner: heroes must stay hard to afford) and bigger in
## BQ COINS + XP, and grow with every tier. Everything is in data/live_config.json "ladder"; the live server
## page can override any number without an app update.
const DEFAULT := {
	"50": {"promote": 3, "stay": 12, "relegate": 0,
		"promoted": {"credits": 10, "coins": 60, "xp": 1500}, "stay_reward": {"credits": 5, "coins": 30, "xp": 800}, "relegated": {"credits": 2, "coins": 10, "xp": 300}},
	"49": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 20, "coins": 100, "xp": 2500}, "stay_reward": {"credits": 8, "coins": 50, "xp": 1200}, "relegated": {"credits": 3, "coins": 15, "xp": 400}},
	"48": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 30, "coins": 150, "xp": 3500}, "stay_reward": {"credits": 12, "coins": 70, "xp": 1600}, "relegated": {"credits": 4, "coins": 20, "xp": 500}},
	"47": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 40, "coins": 200, "xp": 4500}, "stay_reward": {"credits": 15, "coins": 90, "xp": 2000}, "relegated": {"credits": 5, "coins": 25, "xp": 600}},
	"46": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 50, "coins": 250, "xp": 5500}, "stay_reward": {"credits": 18, "coins": 110, "xp": 2400}, "relegated": {"credits": 6, "coins": 30, "xp": 700}},
	"45": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 60, "coins": 300, "xp": 6500}, "stay_reward": {"credits": 20, "coins": 130, "xp": 2800}, "relegated": {"credits": 7, "coins": 35, "xp": 800}},
	"44": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 70, "coins": 350, "xp": 7500}, "stay_reward": {"credits": 23, "coins": 150, "xp": 3200}, "relegated": {"credits": 8, "coins": 40, "xp": 900}},
	"43": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 80, "coins": 400, "xp": 8500}, "stay_reward": {"credits": 26, "coins": 170, "xp": 3600}, "relegated": {"credits": 9, "coins": 45, "xp": 1000}},
	"42": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 90, "coins": 450, "xp": 9500}, "stay_reward": {"credits": 30, "coins": 190, "xp": 4000}, "relegated": {"credits": 10, "coins": 50, "xp": 1100}},
	"41": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 100, "coins": 500, "xp": 10500}, "stay_reward": {"credits": 34, "coins": 210, "xp": 4400}, "relegated": {"credits": 11, "coins": 55, "xp": 1200}},
	"40": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 110, "coins": 550, "xp": 11500}, "stay_reward": {"credits": 38, "coins": 230, "xp": 4800}, "relegated": {"credits": 12, "coins": 60, "xp": 1300}},
	"39": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 120, "coins": 600, "xp": 12500}, "stay_reward": {"credits": 40, "coins": 240, "xp": 5200}, "relegated": {"credits": 13, "coins": 65, "xp": 1400}},
	"38": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 130, "coins": 650, "xp": 13500}, "stay_reward": {"credits": 42, "coins": 250, "xp": 5600}, "relegated": {"credits": 14, "coins": 70, "xp": 1500}},
	"37": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 140, "coins": 700, "xp": 14500}, "stay_reward": {"credits": 45, "coins": 260, "xp": 6000}, "relegated": {"credits": 15, "coins": 75, "xp": 1600}},
	"36": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 150, "coins": 750, "xp": 15500}, "stay_reward": {"credits": 48, "coins": 270, "xp": 6400}, "relegated": {"credits": 16, "coins": 80, "xp": 1700}},
	"35": {"promote": 4, "stay": 8, "relegate": 3,
		"promoted": {"credits": 200, "coins": 1000, "xp": 20000}, "stay_reward": {"credits": 50, "coins": 280, "xp": 6800}, "relegated": {"credits": 17, "coins": 85, "xp": 1800}},
}
const TOP_TIER := 35   # highest tier built so far; promotion out of it is kept for when Tier 34 ships

static func rules(tier: int) -> Dictionary:
	var out: Dictionary = DEFAULT.get(str(tier), DEFAULT["49"]).duplicate(true)
	var tree := Engine.get_main_loop() as SceneTree
	var cfg: Node = tree.root.get_node_or_null("BQLiveConfig") if tree != null else null
	if cfg != null and "data" in cfg:
		var l = cfg.data.get("ladder", {})
		if l is Dictionary and l.get(str(tier)) is Dictionary:
			var o: Dictionary = l[str(tier)]
			for k in o:
				out[k] = o[k]
	return out

## Unlock flag of a tier: tier_49, tier_48 ... (Tier 50 is open to everyone).
static func unlock_of(tier: int) -> String:
	return "tier_%d" % tier

## Highest tier this profile may play (50 = nobody promoted yet).
static func current_tier(gs: Node) -> int:
	if gs == null or not ("unlocked_features" in gs):
		return 50
	for t in range(TOP_TIER, 50):
		if unlock_of(t) in gs.unlocked_features:
			return t
	return 50

## Place (1 = best) -> "promoted" | "stay" | "relegated".
## `teams_present` = how many teams really played (an arena that is not full relegates fewer).
## `scored` = false for a team that did nothing (0 points / quit): always relegated where relegation exists.
## `objective_done` = false when the time ran out and nobody finished the mission: nobody is promoted.
static func result_for(tier: int, place: int, teams_present := 15, scored := true, objective_done := true) -> String:
	var r := rules(tier)
	var up := int(r.get("promote", 3))
	var down := int(r.get("relegate", 0))
	if down > 0 and not scored:
		return "relegated"
	if place <= up and objective_done and scored:
		return "promoted"
	# an arena that is not full relegates fewer teams: at least one team always stays
	var n_down := mini(down, maxi(0, teams_present - up - 1))
	if n_down > 0 and place > teams_present - n_down:
		return "relegated"
	return "stay"

## Pays the reward for `result` and moves the profile up / down the ladder. Returns what happened:
## {result, credits, coins, xp, new_tier, safe_used}
static func apply(gs: Node, tier: int, result: String) -> Dictionary:
	var r := rules(tier)
	var key := "stay_reward" if result == "stay" else result
	var pay: Dictionary = r.get(key, {})
	var out := {"result": result, "credits": int(pay.get("credits", 0)), "coins": int(pay.get("coins", 0)), "xp": int(pay.get("xp", 0)), "new_tier": tier, "safe_used": false}
	if gs == null:
		return out
	var stats: Node = gs.get_node_or_null("/root/BQStats") if gs.is_inside_tree() else null
	if stats != null:
		stats.record_tier_result(tier, "stayed" if result == "stay" else result)
	if out["credits"] > 0 and gs.has_method("add_credits"):
		gs.add_credits(out["credits"])
	if out["coins"] > 0 and gs.has_method("add_coins"):
		gs.add_coins(out["coins"])
	# XP through the progression system (register_mission_completion would also pay xp/5 CREDITS — far too many)
	var scene: Node = gs.get_tree().current_scene if gs.is_inside_tree() else null
	var prog: Node = scene.get_node_or_null("ProgressionSystem") if scene != null else null
	if out["xp"] > 0 and prog != null and prog.has_method("add_xp"):
		prog.add_xp(out["xp"])
	if gs.has_method("add_stat"):
		gs.add_stat("live_matches", 1)
	if gs.has_method("consume_agent_game"):
		gs.consume_agent_game()   # hired agents are paid per game
	if not ("unlocked_features" in gs):
		return out
	var feats = gs.unlocked_features
	var safe := "safe_tier_%d" % tier
	if result == "promoted":
		var up_tier := tier - 1
		if unlock_of(up_tier) not in feats:
			feats.append(unlock_of(up_tier))
			if ("safe_tier_%d" % up_tier) not in feats:
				feats.append("safe_tier_%d" % up_tier)   # first match up there can't relegate you
		out["new_tier"] = up_tier
	elif result == "relegated" and tier < 50:
		if safe in feats:
			feats.erase(safe)
			out["safe_used"] = true
			out["result"] = "stay"
		else:
			feats.erase(unlock_of(tier))
			out["new_tier"] = tier + 1
	if result != "relegated":
		feats.erase(safe)   # the safe match is used up by any finished match
	if gs.has_method("save_profile"):
		gs.save_profile()
	return out

## One line for the result banner.
static func describe(tier: int, place: int, got: Dictionary) -> String:
	var head := ""
	match String(got.get("result", "stay")):
		"promoted": head = "★ PROMOTED TO TIER %d!" % (tier - 1)
		"relegated": head = "▼ RELEGATED TO TIER %d" % (tier + 1)
		_: head = "SAFE MATCH — YOU STAY IN TIER %d" % tier if got.get("safe_used", false) else "YOU STAY IN TIER %d" % tier
	return "PLACE #%d  •  %s  •  +%d BQ CREDITS  +%d BQ COINS  +%d XP" % [place, head, int(got["credits"]), int(got["coins"]), int(got["xp"])]
