extends SceneTree
## Tier 40 "Harbour of Ghosts": seating/lock, fog on, 3 yachts + crews, crack safe (crew first, hit restarts) -> key,
## flares burn fog off, maze waves grow, frogmen, Silt boards on first key, jumps ship each phase, sub torpedoes,
## last key aborts the launch, missile doom -15 %, coin heli, promotion, tougher than Tier 41.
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

func _clear(m, at: Vector3, r := 18.0) -> void:
	for f in m.foes:
		if _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(at) < r:
			_kill(f["node"])

func _run() -> void:
	var members := []
	for i in 61:
		members.append({"id": "p%03d" % i, "t": float(i)})
	var seats: Dictionary = BQTier40.settle(members)
	check(String(seats["p000"]["code"]) == "T40-1" and String(seats["p060"]["code"]) == "T40-2", "arena codes T40-n")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_40")
	check(not BQTier40.can_enter(gs), "Tier 40 locked until promoted from Tier 41")
	gs.unlocked_features.append("tier_40")
	check(BQTier40.can_enter(gs), "promoted players can enter")
	var cfg := get_root().get_node("BQLiveConfig")
	check(float(cfg.tier_value(40, "tier_health", 0)) > float(cfg.tier_value(41, "tier_health", 9)) and float(cfg.tier_value(40, "tier_damage", 0)) > float(cfg.tier_value(41, "tier_damage", 9)), "Tier 40 enemies tougher than Tier 41")
	check(BQLadder.TOP_TIER <= 40, "ladder reaches Tier 40")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 40
		check(bo._lobby() == "realtime:bq-t40-lobby", "Tier 40 lobby")
		bo.live_tier = 50
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var we := WorldEnvironment.new(); we.environment = Environment.new(); root.add_child(we)
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(900, 1, 900); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(-100, -3.5, -250)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier40.seat(1, 5)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier40Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	check(we.environment.fog_enabled and we.environment.fog_density > 0.03, "night fog swallows the docks")
	check(m.yachts.size() == 3 and m.keys_taken() == 0, "3 smuggler yachts, 3 launch keys")
	check(m.alive_tag("crew") == 21 and m.alive_tag("sniper") == 8, "7 crew per yacht + 8 crane snipers")
	pl.set("max_health", 9000); pl.set("health", 9000)
	var y0: Vector3 = m.yachts[0]["pos"]
	pl.global_position = y0 + Vector3(0, 0.6, 4.0)
	for k in 8: m.step(0.25)
	check(m.channel_id == "", "can't crack the safe while the crew is aboard")
	_clear(m, y0)
	m.step(0.05)
	for k in 12: m.step(0.25)
	pl.set("health", int(pl.get("health")) - 100)
	m.step(0.25)
	check(m.channel_id != "" and m.channel_t < 0.3, "a hit restarts the safe")
	var p0 := float(m.team_points.get(5, 0))
	for k in 30: m.step(0.25)
	check(m.yachts[0]["state"] == "taken" and float(m.team_points.get(5, 0)) - p0 >= 280 and not on.last("h_key").is_empty(), "7 s: LAUNCH KEY +280 (arena told)")
	m.step(0.05)
	check(m.silt_state == "aboard", "first key taken: CAPTAIN SILT boards her flagship")
	var sl: Node = m.silt["node"]
	check(int(sl.get("max_health")) > 22440, "Silt is tougher than Rook (%d)" % int(sl.get("max_health")))
	# flare
	pl.global_position = m.flares[0]["pos"] + Vector3(0, 0.6, 0)
	m.diver_t = 999.0
	for k in 18: m.step(0.25)
	check(m.clear_t > 50.0 and not we.environment.fog_enabled, "lighthouse flare: the fog burns off for 60 s")
	m.clear_t = 0.01
	m.step(0.05)
	check(we.environment.fog_enabled, "...then the fog rolls back")
	# waves + divers
	m.wave_t = 0.01
	m.step(0.05)
	var w1 := m.alive_tag("smuggler")
	m.wave_t = 0.01
	m.step(0.05)
	check(m.wave == 2 and m.alive_tag("smuggler") - w1 == 10, "container maze gangs grow (8, 10 ...)")
	var d0 := m.alive_tag("diver")
	m.diver_t = 0.01
	m.step(0.05)
	check(m.alive_tag("diver") - d0 == 4, "frogmen climb out at the quay")
	# Silt jumps ship
	var before: Vector3 = (sl as Node3D).global_position
	sl.set("health", int(int(sl.get("max_health")) * 0.7))
	m.step(0.05)
	check(m.silt_ship == 1 and (sl as Node3D).global_position.distance_to(m.yachts[1]["pos"]) < 4.0 and before.distance_to((sl as Node3D).global_position) > 20.0, "phase 2: Silt JUMPS SHIP to the next yacht")
	sl.set("health", int(int(sl.get("max_health")) * 0.45)); m.step(0.05)
	sl.set("health", int(int(sl.get("max_health")) * 0.2)); m.step(0.05)
	check(m.sub_up, "last phase: the SUBMARINE SURFACES")
	var s0 := m.shells.size()
	m.torpedo_t = 0.01
	m.step(0.05)
	check(m.shells.size() >= s0 + 6, "torpedo line of 6 blasts along the quay")
	# rival takes key 1, I take key 2 -> abort
	on.tier50_event.emit("h_key", {"id": "x", "yacht": 1, "team": 8})
	check(m.yachts[1]["state"] == "taken" and int(m.team_points.get(8, 0)) >= 280, "another phone's key shows here and scores them")
	var y2: Vector3 = m.yachts[2]["pos"]
	_clear(m, y2, 22.0)
	pl.global_position = y2 + Vector3(0, 0.6, 4.0)
	var p1 := float(m.team_points.get(5, 0))
	m.step(0.05)
	for k in 32: m.step(0.25)
	check(m.aborted and float(m.team_points.get(5, 0)) - p1 >= 480, "last key: LAUNCH ABORTED +280 +200")
	# doom in another run of the numbers
	var copy := m.team_points.duplicate()
	m.aborted = false
	var pa := float(m.team_points.get(5, 0))
	m.time_left = m.match_seconds - 721.0
	m.step(0.05)
	check(m.launched and absf(float(m.team_points.get(5, 0)) - pa * 0.85) < 2.0, "keys not all taken by minute 12: missile hits, every team -15 %")
	m.team_points = copy
	m.launched = false
	m.aborted = true
	var p2 := float(m.team_points.get(5, 0))
	_kill(sl)
	m.step(0.05)
	check(m.silt_state == "dead" and float(m.team_points.get(5, 0)) - p2 >= 1400.0, "Silt down: +1400")
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 3000
	check(m.rent_heli()["ok"] and int(gs.bq_coins) == 3000 - 850, "coin helicopter (850)")
	gs.bq_coins = k0
	m.team_points = {5: 9000.0, 8: 900.0}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.promoted and int(gs.credits) >= c0 + 110 and not we.environment.fog_enabled, "first place promoted (+%d credits), fog lifted" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_39")
	gs.unlocked_features.erase("tier_40")
	gs.save_profile()
	print("TIER 40 MISSION: %d failure(s)" % failures)
	quit(failures)
