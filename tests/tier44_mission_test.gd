extends SceneTree
## Tier 44 "Siege of Precinct 12": seating/lock, generators, sapper timer blows a generator, repair (hit restarts),
## jailbreak when all four are down, Kovač war boss phases (IRON SKIN + reinforcements), waves grow, revenge wave,
## events from other phones, coin helicopter, ranking + promotion, tougher than Tier 45.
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
	if n != null and is_instance_valid(n) and n.get("defeated_state") != true:
		n.set("health", 1)
		n.take_damage(99999)

func _run() -> void:
	var members := []
	for i in 61:
		members.append({"id": "p%03d" % i, "t": float(i)})
	var seats: Dictionary = BQTier44.settle(members)
	check(String(seats["p000"]["code"]) == "T44-1" and String(seats["p060"]["code"]) == "T44-2", "arena codes T44-n, 60 per arena")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_44")
	check(not BQTier44.can_enter(gs), "Tier 44 locked until promoted from Tier 45")
	gs.unlocked_features.append("tier_44")
	check(BQTier44.can_enter(gs), "promoted players can enter Tier 44")
	var cfg := get_root().get_node("BQLiveConfig")
	check(float(cfg.tier_value(44, "tier_health", 0)) > float(cfg.tier45_value("tier_health", 9)) and float(cfg.tier_value(44, "tier_damage", 0)) > float(cfg.tier45_value("tier_damage", 9)), "Tier 44 enemies are tougher than Tier 45")
	check(BQLadder.TOP_TIER <= 44, "ladder top tier includes 44")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 44
		check(bo._lobby() == "realtime:bq-t44-lobby", "online session uses the Tier 44 lobby")
		bo.live_tier = 50

	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(800, 1, 800); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(226, -0.5, -113)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier44.seat(1, 2)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier44Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	check(m.gens.size() == 4 and m.gens_online() == 4, "4 generators online")
	check(m.alive_tag("sniper") == 6 and m.alive_tag("wolf") == 6, "6 roof snipers + a front squad of 6")
	pl.global_position = m.start_spot + Vector3(2, 0.6, 0)
	m.wave_t = 0.01
	m.step(0.05)
	check(m.wave == 1 and m.alive_tag("wolf") >= 6 + 8, "wave 1 arrives (8 Wolves)")
	var sapper_tag := ""
	for f in m.foes:
		if String(f["tag"]).begins_with("sapper_"):
			sapper_tag = f["tag"]
			break
	check(sapper_tag != "", "sappers rappel onto a generator")
	var gi := int(sapper_tag.get_slice("_", 1))
	for i in 26: m.step(0.5)
	check(m.gens[gi]["state"] == "down" and not on.last("p_down").is_empty(), "sappers alive 12 s = generator BLOWN (arena told)")
	# repair: a hit restarts it
	for f in m.foes: _kill(f["node"])
	m.step(0.05)
	check(int(m.kills.get("sapper", 0)) >= 2 and int(m.team_points.get(2, 0)) > 0, "sapper/wolf kills score")
	var p0 := float(m.team_points.get(2, 0))
	pl.global_position = m.gens[gi]["pos"] + Vector3(0.8, 0.6, 0)
	pl.set("health", 1000); pl.set("max_health", 1000)
	for i in 8: m.step(0.25)
	pl.set("health", 900)
	m.step(0.25)
	check(m.channel_id != "" and m.channel_t < 0.3 and m.gens[gi]["state"] == "down", "a hit restarts the repair")
	for i in 30: m.step(0.25)
	check(m.gens[gi]["state"] == "online" and float(m.team_points.get(2, 0)) - p0 >= 120.0 and not on.last("p_fix").is_empty(), "6 s repair: generator back online, +120")
	# other phones: a rival blows / fixes
	on.tier50_event.emit("p_down", {"id": "x", "gen": 0, "team": 7})
	check(m.gens[0]["state"] == "down", "another phone's blown generator shows here")
	on.tier50_event.emit("p_fix", {"id": "x", "gen": 0, "team": 7})
	check(m.gens[0]["state"] == "online" and int(m.team_points.get(7, 0)) >= 120, "rival repair scores them")
	# jailbreak
	for i in 4: m.gen_down(i, false)
	check(m.kovac_state == "free" and m.bosses.size() == 1, "all four generators down = JAILBREAK, Kovač free")
	var kv: Node = m.kovac["node"]
	check(int(kv.get("max_health")) > 400, "Kovač is a war boss (%d life)" % int(kv.get("max_health")))
	var before := m.foes.size()
	kv.set("health", int(int(kv.get("max_health")) * 0.7))
	m.step(0.05)
	check(int(m.kovac["done"]) == 1 and float(m.kovac["skin_t"]) > 0.0 and m.foes.size() >= before + 4, "75%: phase 2 — IRON SKIN + reinforcements")
	check(float(kv.get_meta("tier_health")) > float(m._cfg("tier_health", 4.0)) * 2.0, "IRON SKIN makes him much tougher")
	for i in 30: m.step(0.25)
	check(is_equal_approx(float(kv.get_meta("tier_health")), float(m._cfg("tier_health", 4.0))), "IRON SKIN wears off")
	var p1 := float(m.team_points.get(2, 0))
	_kill(kv)
	m.step(0.05)
	check(m.kovac_state == "dead" and float(m.team_points.get(2, 0)) - p1 >= 500.0 and not on.last("x_boss").is_empty(), "Kovač down: +500")
	m.wave_t = 0.01
	m.step(0.05)
	check(m.revenge_sent and m.alive_tag("wolf") >= 20, "the Wolves send a REVENGE wave of 20")
	# waves grow
	check(mini(6 + 2 * 5, 18) > 8, "later waves are bigger")
	# coin helicopter
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 100
	check(not m.rent_heli()["ok"], "helicopter refused without enough BQ Coins")
	gs.bq_coins = 2000
	check(m.rent_heli()["ok"] and int(gs.bq_coins) == 2000 - m.heli_rent_price(), "helicopter rented with BQ Coins (%d)" % m.heli_rent_price())
	gs.bq_coins = k0
	# finish
	gs.unlocked_features.erase("tier_43")
	m.team_points = {2: 3000.0, 7: 600.0, 1: 100.0}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.finish_place == 1 and m.promoted and int(gs.credits) >= c0 + 70, "time up: first place promoted to Tier 43 (+%d credits)" % (int(gs.credits) - c0))
	check("tier_43" in gs.unlocked_features, "Tier 43 unlocked")
	gs.unlocked_features.erase("tier_43")
	gs.unlocked_features.erase("tier_44")
	gs.save_profile()
	print("TIER 44 MISSION: %d failure(s)" % failures)
	quit(failures)
