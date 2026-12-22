extends SceneTree
## Tier 45 "King of Landly": seating, 5 zones (roof on top of a tall block), guards before the first capture,
## capture alone for 5 s, contested zones, income every second (same on every phone), rival recapture,
## final-2-minute double roof, coin helicopter rental, ranking + crown + promotion.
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
	var seats: Dictionary = BQTier45.settle(members)
	check(String(seats["p000"]["code"]) == "T45-1" and String(seats["p065"]["code"]) == "T45-2", "arena codes T45-n, 60 per arena")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_45")
	check(not BQTier45.can_enter(gs), "Tier 45 locked until promoted from Tier 46")
	gs.unlocked_features.append("tier_45")
	check(BQTier45.can_enter(gs), "promoted players can enter Tier 45")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 45
		check(bo._lobby() == "realtime:bq-t45-lobby", "online session uses the Tier 45 lobby")
		bo.live_tier = 50

	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(1400, 1, 1400); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(100, -0.5, -50)
	# a 60 m tower where the roof zone goes
	var tw := StaticBody3D.new(); var tcs := CollisionShape3D.new(); var tbx := BoxShape3D.new()
	tbx.size = Vector3(20, 60, 20); tcs.shape = tbx; tw.add_child(tcs); root.add_child(tw)
	tw.global_position = Vector3(-110, 30, 24)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier45.seat(1, 4)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier45Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	await physics_frame
	check(m.zones.size() == 5, "5 capture zones")
	check(m.zones[4]["roof"] and float(m.zones[4]["pos"].y) > 55.0, "the Tower roof zone sits on the roof (y %.0f)" % float(m.zones[4]["pos"].y))
	check(m.alive_of(m.mob) == 30, "HARD: 6 Landly Mob fighters per zone")
	check(m.zones[0]["node"].is_in_group("map_markers"), "zones on the map")
	# guarded zone
	pl.global_position = m.zones[2]["pos"] + Vector3(1, 0.6, 0)
	for i in 30: m.step(0.25)
	check(int(m.zones[2]["owner"]) == -1 and m.zone_guarded(2), "a zone's Mob must be cleared before the first capture")
	for s in m.mob:
		if int(s["zone"]) == 2: _kill(s["node"])
	m.step(0.1)
	check(m.my_kills["mob"] == 6 and int(m.team_points.get(4, 0)) == 60, "+10 per Mob fighter")
	for i in 22: m.step(0.25)
	check(int(m.zones[2]["owner"]) == 4 and not on.last("z_own").is_empty(), "alone 5 s in the zone = CAPTURED (arena told)")
	check(int(m.team_points.get(4, 0)) >= 80, "capture bonus +50")
	var p0 := float(m.team_points.get(4, 0))
	pl.global_position = m.start_spot + Vector3(2, 0.6, 0)
	for i in 40: m.step(0.25)   # 10 s away
	check(absf(float(m.team_points.get(4, 0)) - p0 - 20.0) < 1.0, "owned zone pays 2 points a second while you're away (%.1f)" % (float(m.team_points.get(4, 0)) - p0))
	# contested: a rival heartbeat inside stops income
	var p1 := float(m.team_points.get(4, 0))
	for i in 8:
		on.tier50_event.emit("z_in", {"id": "p_x", "zone": 2, "team": 9})
		m.step(0.25)
	pl.global_position = m.zones[2]["pos"] + Vector3(1, 0.6, 0)
	for i in 8:
		on.tier50_event.emit("z_in", {"id": "p_x", "zone": 2, "team": 9})
		m.step(0.25)
	check(m.contested(2) and float(m.team_points.get(4, 0)) - p1 < 6.0, "two teams inside = contested, no income")
	# rival recapture
	on.tier50_event.emit("z_own", {"id": "p_x", "zone": 2, "team": 9})
	check(int(m.zones[2]["owner"]) == 9, "a rival's capture changes the owner on my phone")
	pl.global_position = m.start_spot + Vector3(2, 0.6, 0)
	for i in 12: m.step(0.25)
	var t9 := float(m.team_points.get(9, 0))
	for i in 20: m.step(0.25)
	check(float(m.team_points.get(9, 0)) - t9 > 9.0, "their zone pays them on my phone too")
	# roof doubles at the end
	check(is_equal_approx(m.zone_pps(4), 3.0), "roof pays 3/s")
	m.time_left = 100.0
	check(is_equal_approx(m.zone_pps(4), 6.0) and is_equal_approx(m.zone_pps(0), 2.0), "final 2 minutes: roof pays double")
	m.time_left = 800.0
	# roof capture from the air (hero standing on the roof)
	for s in m.mob:
		if int(s["zone"]) == 4: _kill(s["node"])
	m.step(0.1)
	pl.global_position = m.zones[4]["pos"] + Vector3(1, 1.0, 0)
	for i in 22: m.step(0.25)
	check(int(m.zones[4]["owner"]) == 4, "Tower roof captured from on top of the tower")
	# coin helicopter
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 100
	check(not m.rent_heli()["ok"], "helicopter refused without enough BQ Coins")
	gs.bq_coins = 1000
	var rr: Dictionary = m.rent_heli()
	check(rr["ok"] and int(gs.bq_coins) == 400 and m.rented_heli.is_in_group("flyable_helis"), "helicopter rented for 600 BQ Coins")
	gs.bq_coins = k0
	# finish
	gs.unlocked_features.erase("tier_44")
	m.team_points = {4: 900.0, 9: 600.0, 1: 100.0}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.finish_place == 1 and m.crowned, "time up: first place crowned KING OF LANDLY")
	check(m.promoted_to_tier44 and int(gs.credits) >= c0 + 60, "top place promoted (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_44")
	gs.unlocked_features.erase("tier_45")
	gs.save_profile()
	print("TIER 45 MISSION: %d failure(s)" % failures)
	quit(failures)
