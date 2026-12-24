extends SceneTree
## Tier 35 "Crown of Landly": seating/lock, Act 1 gates (guarded, hit restarts, arena sync), Act 2 lifts up/down to
## 4 lieutenant halls + their tricks, Act 3 7-phase Sovereign gaining every old power, doom -30 %, crowned.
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

func _alive(n) -> bool:
	return n != null and is_instance_valid(n) and n.get("defeated_state") != true

func _kill(n: Node) -> void:
	if _alive(n):
		n.set("health", 1)
		n.take_damage(99999)

func _run() -> void:
	var members := []
	for i in 61:
		members.append({"id": "p%03d" % i, "t": float(i)})
	var seats: Dictionary = BQTier35.settle(members)
	check(String(seats["p000"]["code"]) == "T35-1" and String(seats["p060"]["code"]) == "T35-2", "arena codes T35-n")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_35")
	check(not BQTier35.can_enter(gs), "Tier 35 locked until promoted from Tier 36")
	gs.unlocked_features.append("tier_35")
	check(BQTier35.can_enter(gs), "promoted players can enter")
	var cfg := get_root().get_node("BQLiveConfig")
	check(float(cfg.tier_value(35, "tier_health", 0)) > float(cfg.tier_value(36, "tier_health", 9)) and float(cfg.tier_value(35, "tier_damage", 0)) > float(cfg.tier_value(36, "tier_damage", 9)), "Tier 35 enemies tougher than Tier 36")
	check(BQLadder.TOP_TIER == 35, "ladder top is Tier 35")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 35
		check(bo._lobby() == "realtime:bq-t35-lobby", "Tier 35 lobby")
		bo.live_tier = 50
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var we := WorldEnvironment.new(); we.environment = Environment.new(); root.add_child(we)
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(900, 1, 900); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(300, -0.5, 72)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier35.seat(1, 5)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier35Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	check(m.act == 1 and m.gates.size() == 3 and m.alive_tag("gate") == 21, "Act 1: 3 gates, 7 guards each")
	pl.set("max_health", 9000); pl.set("health", 9000)
	var g0: Vector3 = m.gates[0]["pos"]
	pl.global_position = g0 + Vector3(0, 0.6, 0)
	for k in 6: m.step(0.25)
	check(m.channel_id == "", "guarded gate: no charge")
	for f in m.foes:
		if f["tag"] == "gate" and _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(g0) < 30.0: _kill(f["node"])
	m.step(0.05)
	for k in 8: m.step(0.25)
	pl.set("health", int(pl.get("health")) - 100)
	m.step(0.25)
	check(m.channel_id != "" and m.channel_t < 0.3, "a hit restarts the charge")
	var p0 := float(m.team_points.get(5, 0))
	for k in 24: m.step(0.25)
	check(m.gates[0]["blown"] and float(m.team_points.get(5, 0)) - p0 >= 300 and not on.last("c_gate").is_empty(), "5 s: GATE BLOWN +300 (arena told)")
	on.tier50_event.emit("c_gate", {"id": "a", "gate": 1, "team": 8})
	on.tier50_event.emit("c_gate", {"id": "b", "gate": 2, "team": 8})
	check(m.act == 2 and int(m.team_points.get(8, 0)) >= 600, "rival blew gates 2+3: ACT 2 opens")
	check(m.halls.size() == 4 and _alive(m.halls[0]["boss"]["node"]), "4 lieutenants in their halls")
	pl.global_position = m.halls[0]["pad"] + Vector3(0, 0.6, 0)
	m.step(0.05)
	for k in 10: m.step(0.25)
	check(m.in_hall == 0 and pl.global_position.y > 20.0, "2 s on the lift pad: up in the Road Warden's hall (no stairs)")
	var s0 := m.shells.size()
	m.halls[0]["t"] = 0.01
	m.step(0.05)
	check(m.shells.size() > s0, "Road Warden: RAM ring on you")
	pl.global_position = m.halls[0]["down_pad"] + Vector3(0, 1.0, 0)
	m.step(0.05)
	for k in 10: m.step(0.25)
	check(m.in_hall == -1 and pl.global_position.y < 5.0, "lift down to the plaza")
	m.use_power(m.halls[1]["boss"], "fog")
	check(we.environment.fog_enabled, "Fog Admiral: fog rolls in")
	var c0 := m.clouds.size()
	m.use_power(m.halls[2]["boss"], "poison")
	check(m.clouds.size() == c0 + 1, "Plague Doctor: poison cloud")
	var l0 := float(m.team_points.get(5, 0))
	_kill(m.halls[0]["boss"]["node"]); _kill(m.halls[1]["boss"]["node"]); _kill(m.halls[2]["boss"]["node"])
	m.step(0.05); m.step(0.05)
	check(m.lieutenants_down() == 3 and float(m.team_points.get(5, 0)) - l0 >= 1500, "3 lieutenants: +500 each")
	check(m.sov_state == "out" and m.act == 3, "ACT 3: THE SOVEREIGN")
	var sn: Node = m.sov["node"]
	check(int(sn.get("max_health")) > 47040, "Sovereign is the toughest yet (%d)" % int(sn.get("max_health")))
	pl.global_position = Vector3(300, 0.6, 72)
	var want := ["ram", "fog", "poison", "storm", "mirror", "sentence"]
	var r := [0.8, 0.65, 0.5, 0.36, 0.22, 0.1]
	for k in 6:
		sn.set("health", int(int(sn.get("max_health")) * r[k])); m.step(0.05)
	check(m.sov_powers == want, "6 phase changes: he gains ram, fog, poison, storm, mirror, sentence")
	check(m.blackout_t > 0.0, "sentence: maps blacked out")
	var pa := float(m.team_points.get(5, 0))
	m.time_left = m.match_seconds - 841.0
	m.step(0.05)
	check(m.doomed and absf(float(m.team_points.get(5, 0)) - pa * 0.7) < 3.0, "minute 14, Sovereign on the throne: every team -30 %")
	var p2 := float(m.team_points.get(5, 0))
	_kill(sn); m.step(0.05)
	check(m.sov_state == "dead" and float(m.team_points.get(5, 0)) - p2 >= 2500 and not we.environment.fog_enabled, "Sovereign down: +2500, fog lifts")
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 3000
	check(m.rent_heli()["ok"] and int(gs.bq_coins) == 3000 - 1100, "coin helicopter (1100)")
	gs.bq_coins = k0
	m.team_points = {5: 99000.0, 8: 900.0}
	var cr := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.finish_place == 1 and int(gs.credits) >= cr + 50, "first place crowned (+%d credits)" % (int(gs.credits) - cr))
	gs.unlocked_features.erase("tier_34")
	gs.unlocked_features.erase("tier_35")
	gs.save_profile()
	print("TIER 35 MISSION: %d failure(s)" % failures)
	quit(failures)
