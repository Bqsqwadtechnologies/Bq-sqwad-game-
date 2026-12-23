extends SceneTree
## Tier 43 "Blackout Protocol": seating/lock, 6 hacked relays with Null squads, reboot (guards first, hit restarts),
## relay income on every phone, Cipher's shield dome (drops at 4 online, comes back), re-hack strike teams,
## drone strikes, Cipher 5-phase boss re-hacks relays, events, coin heli, promotion, tougher than Tier 44.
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

func _clear(m, i: int) -> void:
	for f in m.foes:
		if _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(m.relays[i]["pos"]) < 16.0:
			_kill(f["node"])

func _alive(n) -> bool:
	return n != null and is_instance_valid(n) and n.get("defeated_state") != true

func _reboot(m, pl, i: int) -> void:
	_clear(m, i)
	m.step(0.05)
	pl.global_position = m.relays[i]["pos"] + Vector3(0.8, 0.6, 0)
	for k in 44: m.step(0.25)

func _run() -> void:
	var members := []
	for i in 61:
		members.append({"id": "p%03d" % i, "t": float(i)})
	var seats: Dictionary = BQTier43.settle(members)
	check(String(seats["p000"]["code"]) == "T43-1" and String(seats["p060"]["code"]) == "T43-2", "arena codes T43-n")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_43")
	check(not BQTier43.can_enter(gs), "Tier 43 locked until promoted from Tier 44")
	gs.unlocked_features.append("tier_43")
	check(BQTier43.can_enter(gs), "promoted players can enter")
	var cfg := get_root().get_node("BQLiveConfig")
	check(float(cfg.tier_value(43, "tier_health", 0)) > float(cfg.tier_value(44, "tier_health", 9)) and float(cfg.tier_value(43, "tier_damage", 0)) > float(cfg.tier_value(44, "tier_damage", 9)), "Tier 43 enemies tougher than Tier 44")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 43
		check(bo._lobby() == "realtime:bq-t43-lobby", "Tier 43 lobby")
		bo.live_tier = 50
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(1400, 1, 1400); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(100, -0.5, -100)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier43.seat(1, 3)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier43Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	check(m.relays.size() == 6 and m.relays_online() == 0, "6 relays, all hacked")
	check(m.alive_tag("null") == 30 and m.alive_tag("drone") == 6, "a Null squad of 5 + a drone sniper at every relay")
	check(m.shield_up and float(m.cipher["node"].get_meta("tier_health")) > 100.0, "Cipher behind his shield dome")
	pl.set("max_health", 5000); pl.set("health", 5000)
	pl.global_position = m.relays[2]["pos"] + Vector3(0.8, 0.6, 0)
	for k in 8: m.step(0.25)
	check(m.channel_id == "" and m.relays[2]["state"] == "hacked", "can't reboot while the Null hold the relay")
	_clear(m, 2)
	m.step(0.05)
	for k in 16: m.step(0.25)
	pl.set("health", 4800)
	m.step(0.25)
	check(m.channel_id != "" and m.channel_t < 0.3, "a hit restarts the reboot")
	for k in 44: m.step(0.25)
	check(m.relays[2]["state"] == "online" and int(m.relays[2]["owner"]) == 3 and not on.last("r_on").is_empty(), "10 s at the console: relay REBOOTED (arena told)")
	var p0 := float(m.team_points.get(3, 0))
	pl.global_position = m.start_spot + Vector3(2, 0.6, 0)
	m.strike_t = 999.0
	for k in 40: m.step(0.25)
	check(float(m.team_points.get(3, 0)) - p0 >= 9.5, "an online relay pays 1 point a second")
	# others reboot 3 more -> dome drops
	for i in [0, 1, 4]:
		on.tier50_event.emit("r_on", {"id": "x", "relay": i, "team": 9})
	m.step(0.05)
	check(m.relays_online() == 4 and not m.shield_up, "4 relays online: Cipher's dome DROPS")
	check(int(m.team_points.get(9, 0)) >= 450, "rival reboots score them")
	# re-hack timer
	m.rehack_t = 0.01
	m.step(0.05)
	check(m.relays_online() == 3 and m.shield_up and not on.last("r_hack").is_empty() and m.alive_tag("strike") >= 6, "90 s: a strike team re-hacks the oldest relay and the dome comes back")
	on.tier50_event.emit("r_on", {"id": "x", "relay": 5, "team": 9})
	m.step(0.05)
	check(not m.shield_up, "dome down again")
	# Cipher phase re-hacks two relays
	var cn: Node = m.cipher["node"]
	cn.set("health", int(int(cn.get("max_health")) * 0.75))
	m.step(0.05)
	check(int(m.cipher["done"]) == 1 and m.relays_online() == 2 and m.shield_up, "Cipher phase 2: re-hacks two relays, dome back up")
	# drone strike
	pl.global_position = m.start_spot + Vector3(2, 0.6, 0)
	m.strike_t = 0.01
	var h0 := int(pl.get("health"))
	m.step(0.05)
	check(m.shells.size() == 1, "drone strike marks your position")
	for k in 12: m.step(0.25)
	check(int(pl.get("health")) < h0, "standing in the ring hurts")
	# Cipher down
	for i in [0, 1, 4, 5]:
		if m.relays[i]["state"] == "hacked":
			on.tier50_event.emit("r_on", {"id": "x", "relay": i, "team": 9})
	m.step(0.05)
	var p1 := float(m.team_points.get(3, 0))
	_kill(cn)
	m.step(0.05)
	check(not m._alive(cn) and float(m.team_points.get(3, 0)) - p1 >= 700.0, "Cipher down: +700")
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 3000
	check(m.rent_heli()["ok"] and int(gs.bq_coins) == 3000 - 700, "coin helicopter (700)")
	gs.bq_coins = k0
	gs.unlocked_features.erase("tier_42")
	m.team_points = {3: 5000.0, 9: 900.0}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.promoted and int(gs.credits) >= c0 + 80 and "tier_42" in gs.unlocked_features, "first place promoted to Tier 42 (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_42")
	gs.unlocked_features.erase("tier_43")
	gs.save_profile()
	print("TIER 43 MISSION: %d failure(s)" % failures)
	quit(failures)
