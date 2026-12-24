extends SceneTree
## Tier 36 "Judgment Night": seating/lock, same night order per arena, all 6 events, cash drop sync, bounty (hunters
## for the leader, +25 % for chasers), High Judge sentences fire events, purge -12 %, promotion.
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
	var seats: Dictionary = BQTier36.settle(members)
	check(String(seats["p000"]["code"]) == "T36-1" and String(seats["p060"]["code"]) == "T36-2", "arena codes T36-n")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_36")
	check(not BQTier36.can_enter(gs), "Tier 36 locked until promoted from Tier 37")
	gs.unlocked_features.append("tier_36")
	check(BQTier36.can_enter(gs), "promoted players can enter")
	var cfg := get_root().get_node("BQLiveConfig")
	check(float(cfg.tier_value(36, "tier_health", 0)) > float(cfg.tier_value(37, "tier_health", 9)) and float(cfg.tier_value(36, "tier_damage", 0)) > float(cfg.tier_value(37, "tier_damage", 9)), "Tier 36 enemies tougher than Tier 37")
	check(BQLadder.TOP_TIER <= 36, "ladder reaches Tier 36")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 36
		check(bo._lobby() == "realtime:bq-t36-lobby", "Tier 36 lobby")
		bo.live_tier = 50
	var pa1: Array = BQTier36Mission.night_plan("T36-4")
	var pa2: Array = BQTier36Mission.night_plan("T36-4")
	var pb: Array = BQTier36Mission.night_plan("T36-9")
	var first6 := pa1.slice(0, 6); first6.sort()
	var all6: Array = BQTier36Mission.EVENTS.duplicate(); all6.sort()
	check(pa1 == pa2 and pa1 != pb and first6 == all6, "night order: same in an arena, differs between arenas, every event in each 6")
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(900, 1, 900); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(0, -0.5, 0)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier36.seat(1, 5)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier36Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	m.hunt_t = 9999.0
	check(m.alive_tag("purger") == 28 and m.alive_tag("sniper") == 10, "4 purge squads of 7, 10 snipers")
	pl.set("max_health", 9000); pl.set("health", 9000)
	pl.global_position = Vector3(60, 0.6, 60)
	m.night = ["blackout", "cash", "plague", "pods", "mirror", "oldboss"]
	m.event_t = 0.01; m.step(0.05)
	check(m.last_event == "blackout" and m.blackout_t > 50.0, "event: BLACKOUT 60 s")
	m.blackout_t = 0.01; m.step(0.05)
	m.event_t = 0.01; m.step(0.05)
	check(not m.cash.is_empty(), "event: CASH DROP crate")
	pl.global_position = m.cash["pos"] + Vector3(0, 0.6, 0)
	var p0 := float(m.team_points.get(5, 0))
	m.step(0.05)
	for k in 20: m.step(0.25)
	check(m.cash.is_empty() and float(m.team_points.get(5, 0)) - p0 >= 250 and not on.last("j_cash").is_empty(), "4 s: cash +250 (arena told)")
	pl.global_position = Vector3(60, 0.6, 60)
	m.event_t = 0.01; m.step(0.05)
	check(m.clouds.size() == 2, "event: PLAGUE, 2 clouds")
	var h0 := int(pl.get("health"))
	pl.global_position = m.clouds[0]["pos"] + Vector3(0, 0.6, 0)
	for k in 8: m.step(0.25)
	check(int(pl.get("health")) < h0 - 20, "poison hurts")
	pl.global_position = Vector3(-60, 0.6, -60)
	var t0 := m.alive_tag("trooper")
	m.event_t = 0.01; m.step(0.05)
	check(m.alive_tag("trooper") > t0, "event: DROP-PODS on you")
	var b0 := m.bosses.size()
	m.event_t = 0.01; m.step(0.05)
	check(m.bosses.size() == b0 + 1 and m.bosses[-1]["name"] == "NIGHT MIRROR", "event: MIRROR clone")
	m.event_t = 0.01; m.step(0.05)
	check(String(m.bosses[-1]["name"]).begins_with("ROOK"), "event: OLD BOSS (Rook first)")
	# a rival grabs the next cash first
	m.spawn_cash()
	var n := int(m.cash["n"])
	on.tier50_event.emit("j_cash", {"id": "x", "n": n, "team": 8})
	check(m.cash.is_empty() and int(m.team_points.get(8, 0)) >= 250, "rival grabbed the cash first: gone here, scored them")
	# bounty
	m.team_points = {5: 100.0, 8: 5000.0}
	var f := m.foe("city_guard", Vector3(-60, 0, -40), "BountyTest", "purger", "purger")
	var q0 := float(m.team_points.get(5, 0))
	_kill(f); m.step(0.05)
	check(absf(float(m.team_points.get(5, 0)) - q0 - 26.0 * 1.25) < 1.1, "chasing the bounty: +25 % per kill")
	m.team_points = {5: 9000.0, 8: 500.0}
	m.hunt_t = 0.01
	var hu := m.alive_tag("hunter")
	m.step(0.05)
	check(m.i_have_bounty() and m.alive_tag("hunter") >= hu + 6, "wearing the bounty: hunters come for you")
	m.time_left = m.match_seconds - 541.0
	m.event_t = 9999.0
	m.step(0.05)
	check(m.judge_state == "out", "minute 9: THE HIGH JUDGE")
	var jn: Node = m.judge["node"]
	check(int(jn.get("max_health")) > 41400, "Judge tougher than the Prime Mirror (%d)" % int(jn.get("max_health")))
	var e0 := m.event_i
	jn.set("health", int(int(jn.get("max_health")) * 0.7)); m.step(0.05)
	check(m.event_i == e0 + 1, "Judge phase: SENTENCE fires the next event at once")
	var pa := float(m.team_points.get(5, 0))
	m.time_left = m.match_seconds - 781.0
	m.step(0.05)
	check(m.purged and absf(float(m.team_points.get(5, 0)) - pa * 0.88) < 2.0, "minute 13, Judge standing: PURGE -12 %")
	var p2 := float(m.team_points.get(5, 0))
	_kill(jn); m.step(0.05)
	check(m.judge_state == "dead" and float(m.team_points.get(5, 0)) - p2 >= 2000, "Judge down: +2000")
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 3000
	check(m.rent_heli()["ok"] and int(gs.bq_coins) == 3000 - 1050, "coin helicopter (1050)")
	gs.bq_coins = k0
	m.team_points = {5: 99000.0, 8: 900.0}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.promoted and int(gs.credits) >= c0 + 150, "first place promoted (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_35")
	gs.unlocked_features.erase("tier_36")
	gs.save_profile()
	print("TIER 36 MISSION: %d failure(s)" % failures)
	quit(failures)
