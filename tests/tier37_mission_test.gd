extends SceneTree
## Tier 37 "Mirror Sqwad": seating/lock, 5 chrome mirrors with copied powers (shield/speed/storm/blink/guards),
## adapt every 2 min, shards (hold 2 s), Prime armour by missing shards, power theft per phase, mirror tax, promotion.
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
	var seats: Dictionary = BQTier37.settle(members)
	check(String(seats["p000"]["code"]) == "T37-1" and String(seats["p060"]["code"]) == "T37-2", "arena codes T37-n")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_37")
	check(not BQTier37.can_enter(gs), "Tier 37 locked until promoted from Tier 38")
	gs.unlocked_features.append("tier_37")
	check(BQTier37.can_enter(gs), "promoted players can enter")
	var cfg := get_root().get_node("BQLiveConfig")
	check(float(cfg.tier_value(37, "tier_health", 0)) > float(cfg.tier_value(38, "tier_health", 9)) and float(cfg.tier_value(37, "tier_damage", 0)) > float(cfg.tier_value(38, "tier_damage", 9)), "Tier 37 enemies tougher than Tier 38")
	check(BQLadder.TOP_TIER <= 37, "ladder reaches Tier 37")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 37
		check(bo._lobby() == "realtime:bq-t37-lobby", "Tier 37 lobby")
		bo.live_tier = 50
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(900, 1, 900); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(0, -0.5, 0)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier37.seat(1, 5)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier37Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	check(m.mirrors.size() == 5 and m.mirrors_up() == 5 and m.alive_tag("reflection") == 25, "5 mirrors, 5 reflections each")
	var ep: Node = m.mirrors[1]["boss"]["node"]
	check(float(ep.get("move_speed")) > 5.0, "Mirror EP: SPEED x2 (%.1f)" % float(ep.get("move_speed")))
	pl.set("max_health", 9000); pl.set("health", 9000)
	# Ziking shield
	var zk: Dictionary = m.mirrors[0]["boss"]
	m.use_power(zk, "shield")
	check(float((zk["node"] as Node).get_meta("tier_health")) > 25.0 and float(zk["skin_t"]) > 3.0, "Mirror Ziking: SHIELD")
	# storm near me
	var gd: Dictionary = m.mirrors[2]["boss"]
	pl.global_position = (gd["node"] as Node3D).global_position + Vector3(10, 0.6, 0)
	var s0 := m.shells.size()
	m.use_power(gd, "storm")
	check(m.shells.size() == s0 + 3, "Mirror Goodshina: STORM, 3 rings on you")
	var st: Dictionary = m.mirrors[3]["boss"]
	pl.global_position = (st["node"] as Node3D).global_position + Vector3(25, 0.6, 0)
	m.use_power(st, "blink")
	check((st["node"] as Node3D).global_position.distance_to(pl.global_position) < 4.0, "Mirror Star: BLINKS behind you")
	var g0 := m.alive_tag("boss_guard")
	m.use_power(m.mirrors[4]["boss"], "guards")
	check(m.alive_tag("boss_guard") == g0 + 2, "Mirror Ella: two bodyguards")
	# adapt
	m.adapt_t = 0.01
	m.step(0.05)
	check(float(ep.get_meta("tier_damage")) > float(cfg.tier_value(37, "tier_damage", 0)) * 1.15 * 1.14, "mirrors adapt: +15 % damage every 2 min")
	# break Ziking: shard
	_kill(zk["node"]); m.step(0.05)
	check(not m.mirrors[0]["shard"].is_empty() and int(m.kills.get("mirror", 0)) == 1, "broken mirror drops a SHARD (+400 for the break)")
	pl.global_position = m.mirrors[0]["shard"]["pos"] + Vector3(0, 0.6, 0)
	var p0 := float(m.team_points.get(5, 0))
	m.step(0.05)
	for k in 10: m.step(0.25)
	check(m.shards == 1 and float(m.team_points.get(5, 0)) - p0 >= 120, "2 s on the shard: +120")
	_kill(m.mirrors[1]["boss"]["node"]); _kill(m.mirrors[2]["boss"]["node"]); m.step(0.05)
	m.step(0.05)
	check(m.prime_state == "out", "3 mirrors broken: THE PRIME MIRROR arrives")
	var pn: Node = m.prime["node"]
	check(int(pn.get("max_health")) > 36960, "Prime tougher than the Queen (%d)" % int(pn.get("max_health")))
	var a1 := float(pn.get_meta("tier_health"))
	m.shards = 4
	m.step(0.05)
	check(float(pn.get_meta("tier_health")) < a1 * 0.6, "every shard you hold cracks his armour")
	pn.set("health", int(int(pn.get("max_health")) * 0.7)); m.step(0.05)
	check(m.prime_powers.size() == 1 and m.prime_powers[0] == "shield", "phase 2: steals the first broken mirror's power")
	pn.set("health", int(int(pn.get("max_health")) * 0.45)); m.step(0.05)
	check(m.prime_powers.size() == 2 and float(pn.get("move_speed")) > 5.0, "phase 3: steals SPEED too")
	var pa := float(m.team_points.get(5, 0))
	m.time_left = m.match_seconds - 661.0
	m.step(0.05)
	check(m.taxed and absf(float(m.team_points.get(5, 0)) - pa * 0.92) < 2.0, "minute 11: 2 mirrors left = MIRROR TAX -8 %")
	var p2 := float(m.team_points.get(5, 0))
	_kill(pn); m.step(0.05)
	check(m.prime_state == "dead" and float(m.team_points.get(5, 0)) - p2 >= 1800, "Prime down: +1800")
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 3000
	check(m.rent_heli()["ok"] and int(gs.bq_coins) == 3000 - 1000, "coin helicopter (1000)")
	gs.bq_coins = k0
	m.team_points = {5: 9000.0, 8: 900.0}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.promoted and int(gs.credits) >= c0 + 140, "first place promoted (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_36")
	gs.unlocked_features.erase("tier_37")
	gs.save_profile()
	print("TIER 37 MISSION: %d failure(s)" % failures)
	quit(failures)
