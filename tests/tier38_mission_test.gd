extends SceneTree
## Tier 38 "Skyfall": seating/lock, 4 orbiting airships, AA gun flak (reload, 4 hits = down, arena sync without
## double count), drop-pods, flagship lowers + cable boarding + fall-off, Queen wing storm, bombing runs, promotion.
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
	var seats: Dictionary = BQTier38.settle(members)
	check(String(seats["p000"]["code"]) == "T38-1" and String(seats["p060"]["code"]) == "T38-2", "arena codes T38-n")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_38")
	check(not BQTier38.can_enter(gs), "Tier 38 locked until promoted from Tier 39")
	gs.unlocked_features.append("tier_38")
	check(BQTier38.can_enter(gs), "promoted players can enter")
	var cfg := get_root().get_node("BQLiveConfig")
	check(float(cfg.tier_value(38, "tier_health", 0)) > float(cfg.tier_value(39, "tier_health", 9)) and float(cfg.tier_value(38, "tier_damage", 0)) > float(cfg.tier_value(39, "tier_damage", 9)), "Tier 38 enemies tougher than Tier 39")
	check(BQLadder.TOP_TIER <= 38, "ladder reaches Tier 38")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 38
		check(bo._lobby() == "realtime:bq-t38-lobby", "Tier 38 lobby")
		bo.live_tier = 50
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(900, 1, 900); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(0, -0.5, 0)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier38.seat(1, 5)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier38Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	for s in m.ships: s["pod_t"] = 9999.0
	check(m.ships.size() == 4 and m.ships_up() == 4 and m.guns.size() == 5, "4 airships in the sky, 5 AA guns")
	var p0: Vector3 = m.ship_pos(m.ships[0])
	m.step(2.0)
	check(m.ship_pos(m.ships[0]).distance_to(p0) > 3.0 and absf(m.ship_pos(m.ships[0]).y - 62.0) < 0.1, "airships orbit the city at 62 m")
	pl.set("max_health", 9000); pl.set("health", 9000)
	pl.global_position = m.guns[0]["pos"] + Vector3(0, 0.6, 0)
	var t0 := float(m.team_points.get(5, 0))
	m.step(0.05)
	for k in 6: m.step(0.25)
	pl.set("health", int(pl.get("health")) - 100)
	m.step(0.25)
	check(m.channel_id != "" and m.channel_t < 0.3, "a hit restarts manning the gun")
	for k in 20: m.step(0.25)
	var si := -1
	for i in 4:
		if int(m.ships[i]["hull"]) == 3: si = i
	check(si >= 0 and float(m.team_points.get(5, 0)) - t0 >= 60 and not on.last("s_hit").is_empty(), "4 s: FLAK hits the nearest airship +60 (arena told)")
	check(float(m.guns[0]["cool"]) > 15.0 and m.channel_id == "", "the gun reloads 20 s")
	# arena hits: the same report twice counts once
	var h := int(m.ships[si]["hull"])
	on.tier50_event.emit("s_hit", {"id": "x", "ship": si, "team": 8, "hull": h})
	on.tier50_event.emit("s_hit", {"id": "y", "ship": si, "team": 8, "hull": h})
	check(int(m.ships[si]["hull"]) == h - 1, "the same hit from two phones counts once")
	on.tier50_event.emit("s_hit", {"id": "z", "ship": si, "team": 8, "hull": h - 1})
	on.tier50_event.emit("s_hit", {"id": "w", "ship": si, "team": 8, "hull": h - 2})
	check(m.ships[si]["down"] and int(m.team_points.get(8, 0)) >= 350, "4th hit: AIRSHIP DOWN, +350 to the team that finished it")
	# drop pod
	var tr0 := m.alive_tag("trooper")
	m.ships[(si + 1) % 4]["pod_t"] = 0.01
	m.step(0.05)
	check(m.alive_tag("trooper") > tr0 and m.shells.size() > 0, "drop-pod: warning ring + trooper squad")
	# two more down -> flagship
	for i in 4:
		if i != si and m.ships_up() > 1:
			m.flak(i, 5, true); m.flak(i, 5, true); m.flak(i, 5, true); m.flak(i, 5, true)
	m.step(0.05)
	check(m.ships_up() == 1 and m.flag_state == "low" and m.queen.size() > 0, "3 airships down: FLAGSHIP comes low with the Queen")
	var qn: Node3D = m.queen["node"]
	check(int(qn.get("max_health")) > 31980, "Queen tougher than Venn (%d)" % int(qn.get("max_health")))
	pl.global_position = m.CABLE + Vector3(0, 0.6, 0)
	m.step(0.05)
	for k in 14: m.step(0.25)
	check(m.boarded and pl.global_position.y > 65.0, "3 s on the cable: ON THE FLAGSHIP DECK")
	m.queen["node"].global_position = pl.global_position + Vector3(0, 0, 4)
	var s0 := m.shells.size()
	qn.set("health", int(int(qn.get("max_health")) * 0.7))
	m.step(0.05)
	check(m.shells.size() >= s0 + 5, "Queen phase: WING STORM, 5 rings on the deck")
	pl.global_position = Vector3(0, 0.6, 0)
	m.step(0.05)
	check(not m.boarded, "fall off the deck: back on the street")
	var p2 := float(m.team_points.get(5, 0))
	_kill(qn); m.step(0.05)
	check(m.flag_state == "sunk" and float(m.team_points.get(5, 0)) - p2 >= 1600, "Queen down: +1600")
	var pa := float(m.team_points.get(5, 0))
	m.time_left = m.match_seconds - 601.0
	m.step(0.05)
	check(m.bombed and absf(float(m.team_points.get(5, 0)) - pa * 0.95) < 2.0, "minute 10: 1 airship left bombs the city, every team -5 %")
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 3000
	check(m.rent_heli()["ok"] and int(gs.bq_coins) == 3000 - 950, "coin helicopter (950)")
	gs.bq_coins = k0
	m.team_points = {5: 9000.0, 8: 900.0}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.promoted and int(gs.credits) >= c0 + 130, "first place promoted (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_37")
	gs.unlocked_features.erase("tier_38")
	gs.save_profile()
	print("TIER 38 MISSION: %d failure(s)" % failures)
	quit(failures)
