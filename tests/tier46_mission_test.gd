extends SceneTree
## Tier 46 "Airport Lockdown": seating, 5 gate bombs with countdowns, guards, defuse by standing 8 s, getting hit
## restarts, explosion, hijacked jet: doors open when guards are down, cockpit bonus, take-off escape,
## remote events, ranking + promotion to Tier 45.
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

func _kill(n: Node) -> void:
	n.set("health", 1)
	n.take_damage(99999)

func _run() -> void:
	var members := []
	for i in 70:
		members.append({"id": "p%03d" % i, "t": float(i)})
	var seats: Dictionary = BQTier46.settle(members)
	check(String(seats["p000"]["code"]) == "T46-1" and String(seats["p065"]["code"]) == "T46-2", "arena codes T46-n, 60 per arena")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_46")
	check(not BQTier46.can_enter(gs), "Tier 46 locked until promoted from Tier 47")
	gs.unlocked_features.append("tier_46")
	check(BQTier46.can_enter(gs), "promoted players can enter Tier 46")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 46
		check(bo._lobby() == "realtime:bq-t46-lobby", "online session uses the Tier 46 lobby")
		bo.live_tier = 50

	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(600, 1, 600); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(372, -0.5, -330)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier46.seat(1, 5)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	var m := BQTier46Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	await physics_frame
	check(pl.get_meta("t50_team") == 5, "hero tagged with the team")
	check(m.bombs.size() == 5 and m.bombs_armed() == 5, "5 armed bombs at gates A1-A5")
	check(float(m.bombs[4]["t_left"]) > float(m.bombs[0]["t_left"]), "bomb timers are staggered")
	check(m.alive_of(m.wolves) == 5 * 5 + 4 + 10, "HARD: 25 bomb guards + 4 roof snipers + 10 hijackers (%d)" % m.alive_of(m.wolves))
	check(is_instance_valid(m.voss) and m.voss.is_in_group("boss"), "Colonel Voss at the jet")
	check(m.jet != null and m.jet.is_in_group("map_markers") and m.bombs[0]["node"].is_in_group("map_markers"), "jet and bombs on the map")
	# guarded bomb can't be defused
	pl.global_position = m.bombs[0]["pos"] + Vector3(1.0, 0.6, 0.0)
	for i in 40: m.step(0.25)
	check(m.bombs[0]["state"] == "armed" and not m.can_defuse(0), "a guarded bomb can't be defused")
	var p0 := int(m.team_points.get(5, 0))
	for s in m.wolves:
		if int(s["bomb"]) == 0: _kill(s["node"])
	m.step(0.1)
	check(int(m.team_points.get(5, 0)) == p0 + 75 and m.my_kills["wolf"] == 5, "+15 per Red Wolf")
	# defuse with an interruption
	pl.set("health", 100)
	pl.global_position = m.bombs[0]["pos"] + Vector3(1.0, 0.6, 0.0)
	for i in 20: m.step(0.25)   # 5 s
	check(m.defuse_target == 0 and m.defuse_t > 4.0 and not on.last("b_start").is_empty(), "defusing A1 (arena told)")
	pl.set("health", 80)
	m.step(0.25)
	check(m.defuse_t == 0.0 and m.bombs[0]["state"] == "armed", "getting hit restarts the defuse")
	for i in 42: m.step(0.25)   # 10.5 s (HARD: 10 s defuse)
	check(m.bombs[0]["state"] == "defused" and int(m.team_bombs.get(5, 0)) == 1, "10 s by the bomb = DEFUSED")
	check(not on.last("b_done").is_empty() and not m.bombs[0]["node"].is_in_group("map_markers"), "arena told; marker gone")
	# explosion
	pl.set("health", 100)
	pl.global_position = m.bombs[1]["pos"] + Vector3(4.0, 0.6, 0.0)
	m._last_hp = -1
	m.bombs[1]["t_left"] = 0.1
	m.step(0.2)
	check(m.bombs[1]["state"] == "exploded" and int(pl.get("health")) < 100, "a bomb at 0 explodes and hurts heroes near it")
	# remote
	on.tier50_event.emit("b_done", {"id": "p_x", "bomb": 2, "team": 9})
	check(m.bombs[2]["state"] == "defused" and int(m.team_points.get(9, 0)) == 150, "remote defuse counted for team 10")
	on.tier50_event.emit("b_pts", {"id": "p_x", "team": 9, "pts": 30})
	check(int(m.team_points.get(9, 0)) == 180, "remote kill points")
	# the jet
	pl.global_position = m.jet_door() + Vector3(0, 0.6, 0)
	for i in 30: m.step(0.25)
	check(m.jet_state == "waiting", "jet door stays shut while hijackers live")
	for s in m.wolves:
		if int(s["bomb"]) == -2: _kill(s["node"])
	_kill(m.voss)
	m.step(0.1)
	check(m.jet_state == "open" and m.my_kills["voss"] == 1, "guards + Voss down: the jet door opens")
	var p1 := int(m.team_points.get(5, 0))
	for i in 24: m.step(0.25)
	check(m.jet_state == "taken" and m.jet_team == 5 and int(m.team_points.get(5, 0)) >= p1 + 400, "5 s at the door = COCKPIT TAKEN +400")
	check(not on.last("j_take").is_empty(), "arena told about the cockpit")
	# a second mission where nobody gets the jet: it escapes
	var m2 := BQTier46Mission.new(); root.add_child(m2); m2.setup(pl, null)
	await process_frame
	m2.jet_t = 0.5
	m2.step(1.0)
	check(m2.jet_state == "escaped", "nobody took the cockpit in time: the jet escapes")
	m2.state = "done"
	# finish
	gs.unlocked_features.erase("tier_45")
	m.team_points = {5: 900, 9: 600, 1: 100}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.finish_place == 1, "time up: ranked by points")
	check(m.promoted_to_tier45 and int(gs.credits) >= c0 + 50, "top place promoted to Tier 45 (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_45")
	gs.unlocked_features.erase("tier_46")
	gs.save_profile()
	print("TIER 46 MISSION: %d failure(s)" % failures)
	quit(failures)
