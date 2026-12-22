extends SceneTree
## Tier 49 "Take Down the Commander": seating (60 per arena, endless arenas, only promoted players), the
## Container Fort with Commander + SP + snipers, shared Commander life across phones, win / places /
## promotion to Tier 48, SP reinforcements, online session switches to the Tier 49 lobby.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

class FakeOnline extends Node:
	signal tier50_event(kind: String, payload: Dictionary)
	var player_id := "p_me"
	var in_room := true
	var tier50_seat := {}
	var sent := []
	func t50_send(kind: String, payload: Dictionary) -> void:
		payload["id"] = player_id
		sent.append([kind, payload])
	func last(kind: String) -> Dictionary:
		for i in range(sent.size() - 1, -1, -1):
			if sent[i][0] == kind: return sent[i][1]
		return {}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# ---------------- seating
	var members := []
	for i in 130:
		members.append({"id": "p%03d" % i, "t": float(i)})
	var seats: Dictionary = BQTier49.settle(members)
	var per_arena := {}
	var per_team := {}
	for id in seats:
		var s: Dictionary = seats[id]
		per_arena[s["arena"]] = int(per_arena.get(s["arena"], 0)) + 1
		var k := "%d-%d" % [s["arena"], s["team"]]
		per_team[k] = int(per_team.get(k, 0)) + 1
	check(per_arena.get(1, 0) == 60 and per_arena.get(2, 0) == 60 and per_arena.get(3, 0) == 10, "130 players: arenas of 60, 60, 10 (%s)" % str(per_arena))
	var max_team := 0
	for k in per_team: max_team = maxi(max_team, int(per_team[k]))
	check(max_team <= 4, "never more than 4 in a team")
	check(String(seats["p000"]["code"]) == "T49-1", "arena codes are T49-n")
	var again: Dictionary = BQTier49.settle(members)
	check(again["p077"] == seats["p077"], "every phone works out the same seats")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_49")
	check(not BQTier49.can_enter(gs), "Tier 49 locked until promoted from Tier 50")
	gs.unlocked_features.append("tier_49")
	check(BQTier49.can_enter(gs), "promoted players can enter Tier 49")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 49
		check(bo._lobby() == "realtime:bq-t49-lobby", "online session uses the Tier 49 lobby")
		bo.live_tier = 50
		check(bo._lobby() == "realtime:bq-t50-lobby", "Tier 50 lobby unchanged")

	# ---------------- mission
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(400, 1, 400); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(-128, -0.5, -330)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier49.seat(1, 4)
	var pl := CharacterBody3D.new(); root.add_child(pl)
	pl.global_position = Vector3(-128, 0, -280)
	await process_frame
	var m := BQTier49Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	check(pl.get_meta("t50_team") == 4, "hero tagged with the team (rivals can hurt, teammates can't)")
	check(m.fort != null and m.fort.get_child_count() > 10, "Container Fort built (%d parts)" % m.fort.get_child_count())
	check(is_instance_valid(m.commander) and m.commander.is_in_group("boss"), "THE COMMANDER stands at his command post")
	check(int(m.commander.get("max_health")) > 1000, "the Commander is tough (%d life)" % int(m.commander.get("max_health")))
	check(m.sp_alive() == 30, "HARD: SP unit of 24 soldiers + 6 snipers (%d)" % m.sp_alive())
	var n0: int = m.sp.size()
	m.spawn_wave()
	check(m.sp.size() == n0 + 6 and m.waves == 1, "HARD: a reinforcement wave of 6 comes through the gate")
	m.enrage(1)
	check(m.enraged == 1 and m.sp.size() == n0 + 12, "HARD: the hurt Commander calls 6 personal guards")
	# my hit is reported to the arena
	m.commander.take_damage(40)
	m.step(0.6)
	check(not on.last("c_hit").is_empty() and float(on.last("c_hit")["pct"]) > 0.0, "my damage on the Commander is sent to the arena")
	# another team's hits reach my Commander
	var before := m.commander_hp_pct()
	on.tier50_event.emit("c_hit", {"id": "p_other", "team": 9, "pct": 30.0})
	check(m.commander_hp_pct() < before - 25.0, "team 10's hits take his life on my phone too (%.0f%% -> %.0f%%)" % [before, m.commander_hp_pct()])
	on.tier50_event.emit("c_hit", {"id": "p_other", "team": 9, "pct": 200.0})
	check(m.commander.get("defeated_state") != true, "remote hits never land the final blow for you")
	# SP reinforcements
	var sp0: Node = m.sp[0]["node"]
	sp0.set("health", 1); sp0.take_damage(9999)
	var cfg := get_root().get_node_or_null("BQLiveConfig")
	for i in 100: m._respawn_sp(0.5)
	check(m.sp[0]["node"] != sp0 and m.sp[0]["node"].get("defeated_state") != true, "a fallen SP soldier is replaced")
	# I land the final blow
	var c0 := int(gs.credits)
	gs.unlocked_features.erase("tier_48")
	m.commander.set("health", 1)
	m.commander.take_damage(9999)
	m.step(0.1)
	check(m.winner_team == 4 and m.finish_place == 1, "final blow: my team wins")
	check(not on.last("c_down").is_empty(), "the arena is told the Commander is down")
	check(int(gs.credits) >= c0 + 20, "winner reward paid (ladder Tier 49 promoted = 20 credits, +%d)" % (int(gs.credits) - c0))
	check("tier_48" in gs.unlocked_features and m.promoted_to_tier48, "promoted to Tier 48")
	# place calculation for the others
	var m2 := BQTier49Mission.new()
	m2.winner_team = 2
	m2.team_damage = {2: 50.0, 7: 30.0, 4: 10.0, 9: 20.0}
	check(m2.place_of(7) == 2 and m2.place_of(9) == 3 and m2.place_of(4) == 4, "places 2+ ranked by damage dealt")
	m2.free()
	gs.unlocked_features.erase("tier_48")
	gs.save_profile()
	print("TIER 49 MISSION: %d failure(s)" % failures)
	quit(failures)
