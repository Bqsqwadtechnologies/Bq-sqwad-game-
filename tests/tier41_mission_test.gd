extends SceneTree
## Tier 41 "Iron Convoy": seating/lock, 6 trucks circle the ring road (same plan on every phone), riders ride then
## jump down, killing riders or wrecking a truck halts it, cut cargo (hit restarts), warhead/decoy+ambush,
## delivery -> EMP blackout + end cut, Rook arrives (minute 6 or 2 warheads), rams, phases, coin car + heli, promotion.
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

func _first(m, cargo: String) -> int:
	for t in m.trucks:
		if t["cargo"] == cargo and t["state"] == "moving":
			return int(t["i"])
	return -1

func _run() -> void:
	var members := []
	for i in 61:
		members.append({"id": "p%03d" % i, "t": float(i)})
	var seats: Dictionary = BQTier41.settle(members)
	check(String(seats["p000"]["code"]) == "T41-1" and String(seats["p060"]["code"]) == "T41-2", "arena codes T41-n")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_41")
	check(not BQTier41.can_enter(gs), "Tier 41 locked until promoted from Tier 42")
	gs.unlocked_features.append("tier_41")
	check(BQTier41.can_enter(gs), "promoted players can enter")
	var cfg := get_root().get_node("BQLiveConfig")
	check(float(cfg.tier_value(41, "tier_health", 0)) > float(cfg.tier_value(42, "tier_health", 9)) and float(cfg.tier_value(41, "tier_damage", 0)) > float(cfg.tier_value(42, "tier_damage", 9)), "Tier 41 enemies tougher than Tier 42")
	check(BQLadder.TOP_TIER <= 41, "ladder reaches Tier 41")
	var p1: Array = BQTier41Mission.cargo_plan("T41-1")
	var p1b: Array = BQTier41Mission.cargo_plan("T41-1")
	check(p1 == p1b and p1.count("warhead") == 3 and p1.count("decoy") == 3, "3 warheads + 3 decoys, same plan on every phone of the arena")
	var differs := false
	for k in range(2, 12):
		if BQTier41Mission.cargo_plan("T41-%d" % k) != p1:
			differs = true
	check(differs, "other arenas hide the warheads in other trucks")
	var a: Array = BQTier41Mission.route_at(0.0)
	var b: Array = BQTier41Mission.route_at(BQTier41Mission.perimeter() + 0.0)
	check((a[0] as Vector3).distance_to(b[0]) < 0.01 and (BQTier41Mission.route_at(306.0)[0] as Vector3).distance_to(Vector3(153, 0, -153)) < 0.01, "convoy route is the closed Landly Ring Road")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 41
		check(bo._lobby() == "realtime:bq-t41-lobby", "Tier 41 lobby")
		bo.live_tier = 50
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(900, 1, 900); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(0, -0.5, 0)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier41.seat(1, 5)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier41Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	check(m.trucks.size() == 6 and m.moving() == 6, "6 armoured convoy trucks on the move")
	check(m.alive_tag("rider") == 24 and m.alive_tag("sniper") == 8, "4 riders per truck + 8 overpass snipers")
	check(m.trucks[0]["node"] is BQCityCar and (m.trucks[0]["node"] as BQCityCar).armoured, "trucks are real armoured vehicles")
	pl.set("max_health", 9000); pl.set("health", 9000)
	pl.global_position = Vector3(0, 0.6, 0)
	var s0 := m.truck_pos(0)
	for k in 8: m.step(0.25)
	check(m.truck_pos(0).distance_to(s0) > 15.0, "the convoy never stops (%.0f m in 2 s)" % m.truck_pos(0).distance_to(s0))
	var r0 = m.trucks[0]["riders"][0]
	check(not r0.get_meta("dismounted", false) and (r0 as Node3D).global_position.distance_to(m.truck_pos(0)) < 4.0, "riders ride on the truck roof")
	var w := _first(m, "warhead")
	pl.global_position = m.truck_pos(w) + Vector3(0, 0.6, 6)
	m.step(0.05)
	check(m.trucks[w]["riders"][0].get_meta("dismounted", false), "riders jump down when a hero comes close")
	for r in m.trucks[w]["riders"]:
		_kill(r)
	m.step(0.05)
	check(m.trucks[w]["state"] == "halted", "all riders down: the truck is HALTED")
	pl.global_position = m.truck_pos(w) + Vector3(1.5, 0.6, 0)
	for k in 8: m.step(0.25)
	pl.set("health", int(pl.get("health")) - 100)
	m.step(0.25)
	check(m.channel_id != "" and m.channel_t < 0.3, "a hit restarts cutting the cargo")
	var p0 := float(m.team_points.get(5, 0))
	for k in 26: m.step(0.25)
	check(m.trucks[w]["state"] == "secured" and float(m.team_points.get(5, 0)) - p0 >= 300 and not on.last("c_cut").is_empty(), "6 s: WARHEAD SECURED +300 (arena told)")
	var d := _first(m, "decoy")
	(m.trucks[d]["node"] as BQCityCar).apply_body_percent(200.0)
	m.step(0.05)
	check(m.trucks[d]["state"] == "halted", "wrecking a truck halts it too")
	pl.global_position = m.truck_pos(d) + Vector3(1.5, 0.6, 0)
	for k in m.trucks[d]["riders"].size():
		_kill(m.trucks[d]["riders"][k])
	var amb0 := m.alive_tag("ambush")
	for k in 26: m.step(0.25)
	check(m.trucks[d]["state"] == "cut" and m.alive_tag("ambush") - amb0 == 8, "DECOY! an 8-man ambush bursts out")
	var w2 := _first(m, "warhead")
	on.tier50_event.emit("c_cut", {"id": "x", "truck": w2, "team": 8})
	check(m.trucks[w2]["state"] == "secured" and int(m.team_points.get(8, 0)) >= 300, "another phone's cut shows here and scores them")
	m.step(0.05)
	check(m.rook_state == "hunting", "2 warheads secured: ROOK THE ROAD KING arrives")
	var rk: Node = m.rook["node"]
	check(int(rk.get("max_health")) > 18000, "Rook is tougher than Marrok (%d)" % int(rk.get("max_health")))
	pl.global_position = (rk as Node3D).global_position + Vector3(8, 0.6, 0)
	m.ram_t = 1.0
	m.step(0.05)
	check(m.ram_armed and m.shells.size() >= 1, "Rook marks his charge with a red ring")
	var tgt := m.ram_target
	for k in 6: m.step(0.25)
	check((rk as Node3D).global_position.distance_to(tgt) < 3.0, "...and crashes through it")
	var i0 := m.ram_interval()
	rk.set("health", int(int(rk.get("max_health")) * 0.7))
	m.step(0.05)
	check(int(m.rook["done"]) == 1 and m.ram_interval() < i0, "phase 2: he rams faster")
	var w3 := _first(m, "warhead")
	m.trucks[w3]["s"] = float(m.trucks[w3]["s0"]) + 3.0 * BQTier41Mission.perimeter() - 0.5
	m.step(0.25)
	check(m.trucks[w3]["state"] == "delivered" and m.delivered == 1 and m.blackout_t > 100.0, "last warhead finishes its laps: EMP BLACKOUT")
	var copy := m.team_points.duplicate()
	var pa := float(m.team_points.get(5, 0))
	m._on_finish()
	check(absf(float(m.team_points.get(5, 0)) - pa * 0.92) < 1.0, "end: every team -8 % per delivered warhead")
	m.team_points = copy
	m.delivered = 0
	var p2 := float(m.team_points.get(5, 0))
	_kill(rk)
	m.step(0.05)
	check(m.rook_state == "dead" and float(m.team_points.get(5, 0)) - p2 >= 1200.0, "Rook down: +1200")
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 3000
	pl.global_position = m.start_spot + Vector3(2, 0.6, 0)
	var rc: Dictionary = m.rent_car()
	check(rc["ok"] and int(gs.bq_coins) == 3000 - 250 and rc["car"] is BQCityCar, "BQ Coins buy an interceptor car (250)")
	check(m.rent_heli()["ok"] and int(gs.bq_coins) == 3000 - 250 - 800, "coin helicopter (800)")
	gs.bq_coins = k0
	m.team_points = {5: 9000.0, 8: 900.0}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.promoted and int(gs.credits) >= c0 + 100, "first place promoted (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_40")
	gs.unlocked_features.erase("tier_41")
	gs.save_profile()
	print("TIER 41 MISSION: %d failure(s)" % failures)
	quit(failures)
