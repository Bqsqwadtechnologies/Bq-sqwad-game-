extends SceneTree
## Tier 42 "Warlord's Dawn": seating/lock, 3 artillery batteries + barrage, plant charge (guards first, hit
## restarts) + fuse, landing waves grow, Marrok lands when the guns fall, 7-phase boss with artillery rings,
## DOOM (-20 % if Marrok stands at the end), events, coin heli, promotion, tougher than Tier 43.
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

func _clear(m, at: Vector3, r := 16.0) -> void:
	for f in m.foes:
		if _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(at) < r:
			_kill(f["node"])

func _run() -> void:
	var members := []
	for i in 61:
		members.append({"id": "p%03d" % i, "t": float(i)})
	var seats: Dictionary = BQTier42.settle(members)
	check(String(seats["p000"]["code"]) == "T42-1" and String(seats["p060"]["code"]) == "T42-2", "arena codes T42-n")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_42")
	check(not BQTier42.can_enter(gs), "Tier 42 locked until promoted from Tier 43")
	gs.unlocked_features.append("tier_42")
	check(BQTier42.can_enter(gs), "promoted players can enter")
	var cfg := get_root().get_node("BQLiveConfig")
	check(float(cfg.tier_value(42, "tier_health", 0)) > float(cfg.tier_value(43, "tier_health", 9)) and float(cfg.tier_value(42, "tier_damage", 0)) > float(cfg.tier_value(43, "tier_damage", 9)), "Tier 42 enemies tougher than Tier 43")
	check(BQLadder.TOP_TIER <= 42, "ladder reaches Tier 42")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 42
		check(bo._lobby() == "realtime:bq-t42-lobby", "Tier 42 lobby")
		bo.live_tier = 50
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(900, 1, 900); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(-100, -0.5, -200)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier42.seat(1, 5)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier42Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	check(m.batteries.size() == 3 and m.batteries_firing() == 3, "3 artillery batteries firing")
	check(m.alive_tag("legion") == 21 and m.alive_tag("sniper") == 8, "7 Legionnaires per battery + 8 waterfront snipers")
	pl.set("max_health", 8000); pl.set("health", 8000)
	pl.global_position = m.start_spot + Vector3(2, 0.6, 0)
	m.barrage_t = 0.01
	m.step(0.05)
	check(m.shells.size() == 3, "barrage: one shell per standing battery hunts you")
	var h0 := int(pl.get("health"))
	# shells scatter +-6 m around you at random (a dodge is possible) - put one right on the hero so the
	# check does not depend on the random spread
	if not m.shells.is_empty(): m.shells[0]["pos"] = pl.global_position
	for k in 20: m.step(0.25)
	check(int(pl.get("health")) < h0 and m.shells.is_empty(), "the shells land and hurt")
	m.barrage_t = 999.0
	# plant on battery 0
	var b0: Vector3 = m.batteries[0]["pos"]
	pl.global_position = b0 + Vector3(0.5, 0.6, -1.6)
	for k in 8: m.step(0.25)
	check(m.channel_id == "", "can't plant while the Legion guard the battery")
	_clear(m, b0)
	m.step(0.05)
	for k in 16: m.step(0.25)
	pl.set("health", int(pl.get("health")) - 100)
	m.step(0.25)
	check(m.channel_id != "" and m.channel_t < 0.3, "a hit restarts the plant")
	var p0 := float(m.team_points.get(5, 0))
	for k in 34: m.step(0.25)
	check(m.batteries[0]["state"] == "planted" and float(m.team_points.get(5, 0)) - p0 >= 250 and not on.last("a_plant").is_empty(), "8 s: CHARGE PLANTED +250 (arena told)")
	pl.global_position = m.start_spot + Vector3(2, 0.6, 0)
	for k in 24: m.step(0.25)
	check(m.batteries[0]["state"] == "destroyed" and m.batteries_firing() == 2, "5 s fuse: battery destroyed")
	# rival plants another
	on.tier50_event.emit("a_plant", {"id": "x", "bat": 1, "team": 8})
	check(m.batteries[1]["state"] == "planted" and int(m.team_points.get(8, 0)) >= 250, "another phone's charge shows here and scores them")
	# waves
	m.wave_t = 0.01
	m.step(0.05)
	var w1 := m.alive_tag("legion")
	m.wave_t = 0.01
	m.step(0.05)
	check(m.wave == 2 and m.alive_tag("legion") - w1 == 13, "landing waves grow (10, 13 ...)")
	check(m.marrok_state == "at_sea", "Marrok waits at sea while guns still fire")
	for k in 24: m.step(0.25)
	m.blow(2, 8)
	m.step(0.05)
	check(m.batteries_firing() == 0 and m.marrok_state == "ashore", "all guns down: GENERAL MARROK COMES ASHORE")
	var mk: Node = m.marrok["node"]
	check(int(mk.get("max_health")) > int(10800 * 1.2), "Marrok is the biggest war boss yet (%d)" % int(mk.get("max_health")))
	var s0 := m.shells.size()
	mk.set("health", int(int(mk.get("max_health")) * 0.8))
	m.step(0.05)
	check(int(m.marrok["done"]) == 1 and m.shells.size() >= s0 + 5, "phase 2: IRON SKIN, guards and an artillery ring around him")
	# DOOM
	var p1 := float(m.team_points.get(5, 0))
	var copy := m.team_points.duplicate()
	m._on_finish()
	check(m.landly_fell and absf(float(m.team_points.get(5, 0)) - p1 * 0.8) < 1.0, "DOOM: Marrok standing at the end = every team -20 %")
	m.team_points = copy
	m.landly_fell = false
	var p2 := float(m.team_points.get(5, 0))
	_kill(mk)
	m.step(0.05)
	check(m.marrok_state == "dead" and float(m.team_points.get(5, 0)) - p2 >= 1000.0, "Marrok down: +1000")
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 3000
	check(m.rent_heli()["ok"] and int(gs.bq_coins) == 3000 - 750, "coin helicopter (750)")
	gs.bq_coins = k0
	m.team_points = {5: 8000.0, 8: 900.0}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and not m.landly_fell and m.promoted and int(gs.credits) >= c0 + 90, "Landly saved, first place promoted (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_41")
	gs.unlocked_features.erase("tier_42")
	gs.save_profile()
	print("TIER 42 MISSION: %d failure(s)" % failures)
	quit(failures)
