extends SceneTree
## Tier 47 "Casino Hostages": seating, rooms / hostages / gunmen / The Dealer, guarded rooms, FREE by standing
## close, escort limit, saving at the ambulance, hostage-hit penalty, going down drops your hostages,
## remote events, gunman respawn only for rooms with hostages, ranking + promotion to Tier 46, home lock.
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
	var seats: Dictionary = BQTier47.settle(members)
	check(String(seats["p000"]["code"]) == "T47-1" and String(seats["p065"]["code"]) == "T47-2", "arena codes T47-n, 60 per arena")
	check(int(seats["p000"]["tier"]) == 47, "seat says tier 47")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_47")
	check(not BQTier47.can_enter(gs), "Tier 47 locked until promoted from Tier 48")
	gs.unlocked_features.append("tier_47")
	check(BQTier47.can_enter(gs), "promoted players can enter Tier 47")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 47
		check(bo._lobby() == "realtime:bq-t47-lobby", "online session uses the Tier 47 lobby")
		bo.live_tier = 50

	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(500, 1, 500); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(355, -0.5, -100)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier47.seat(1, 2)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate() if ResourceLoader.exists("res://scenes/player.tscn") else CharacterBody3D.new()
	root.add_child(pl)
	await process_frame
	var m := BQTier47Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	await physics_frame
	check(pl.get_meta("t50_team") == 2, "hero tagged with the team")
	check(m.rooms.size() == 5 and m.hostages.size() == 20, "5 casino rooms holding 20 hostages")
	check(m.alive_of(m.gunmen) == 5 * 5 + 4, "HARD: 25 room gunmen + 4 roof snipers (%d)" % m.alive_of(m.gunmen))
	check(is_instance_valid(m.dealer) and m.dealer.is_in_group("boss"), "The Dealer guards the High-Roller Bar")
	var h0: Node = m.hostages[0]["node"]
	check(h0.is_in_group("hostages") and h0.is_in_group("no_aim") and not h0.is_in_group("enemies"), "hostages are never enemies or auto-aim targets")
	check(h0.has_method("take_damage") and h0.is_in_group("map_markers"), "hostages can be hit and show on the map")
	check(m.ambulance != null and m.ambulance.is_in_group("map_markers"), "team ambulance on the map")
	# guarded room: can't free
	pl.global_position = (h0 as Node3D).global_position + Vector3(0.6, 0.0, 0.0)
	for i in 12: m.step(0.25)
	check(m.hostages[0]["state"] == "held" and m.room_guarded(0), "a guarded room's hostages can't be freed")
	# clear room 0
	var pts0 := int(m.team_points.get(2, 0))
	for s in m.gunmen:
		if int(s["room"]) == 0: _kill(s["node"])
	m.step(0.1)
	check(not m.room_guarded(0), "room 0 cleared")
	check(int(m.team_points.get(2, 0)) == pts0 + 5 * 15 and m.my_kills["gunman"] == 5, "+15 per gunman")
	# free by standing close
	pl.global_position = (m.hostages[0]["node"] as Node3D).global_position + Vector3(0.6, 0.0, 0.0)
	for i in 10: m.step(0.25)
	check(m.hostages[0]["state"] == "following" and m.following == [0], "standing by a hostage frees them")
	check(not on.last("h_free").is_empty(), "arena told about the freed hostage")
	pl.global_position = (m.hostages[1]["node"] as Node3D).global_position + Vector3(0.6, 0.0, 0.0)
	for i in 10: m.step(0.25)
	pl.global_position = (m.hostages[2]["node"] as Node3D).global_position + Vector3(0.6, 0.0, 0.0)
	for i in 10: m.step(0.25)
	check(m.following.size() == 2 and m.hostages[2]["state"] == "held", "escort limit: 2 hostages at a time")
	# save at the ambulance
	var p1 := int(m.team_points.get(2, 0))
	pl.global_position = m.amb_spot + Vector3(1, 0.5, 0)
	m.step(0.1)
	check(m.following.is_empty() and m.hostages[0]["state"] == "saved" and int(m.team_saved.get(2, 0)) == 2, "2 hostages saved at the ambulance")
	check(int(m.team_points.get(2, 0)) == p1 + 240 and not on.last("h_save").is_empty(), "+120 per saved hostage")
	# hostage hit penalty
	var p2 := int(m.team_points.get(2, 0))
	m.hostages[5]["node"].take_damage(30)
	check(int(m.team_points.get(2, 0)) == p2 - 50 and m.my_hits == 1, "hitting a hostage costs 50 points")
	m.hostages[5]["node"].take_damage(30)
	m.hostages[5]["node"].take_damage(30)
	check(m.hostages[5]["state"] == "lost" and not on.last("h_lost").is_empty(), "3 hits and the hostage is lost")
	# going down drops your hostages where they stand
	pl.global_position = (m.hostages[2]["node"] as Node3D).global_position + Vector3(0.6, 0.0, 0.0)
	for i in 10: m.step(0.25)
	check(m.following == [2], "freed another")
	pl.set("defeated_state", true)
	m.step(0.1)
	check(m.following.is_empty() and m.hostages[2]["state"] == "free" and not on.last("h_drop").is_empty(), "going down leaves the hostage free for anyone")
	pl.set("defeated_state", false)
	check(m.can_free(2), "a free hostage can be led on")
	# remote events
	on.tier50_event.emit("h_free", {"id": "p_x", "h": 3, "team": 9})
	check(m.hostages[3]["state"] == "taken" and not m.can_free(3), "another team's hostage is taken out of play")
	on.tier50_event.emit("h_save", {"id": "p_x", "h": 3, "team": 9})
	on.tier50_event.emit("h_pts", {"id": "p_x", "team": 9, "pts": 300})
	check(int(m.team_points.get(9, 0)) == 420, "remote save + points counted for team 10")
	# respawn only where hostages are still held
	var room0_back := false
	for i in 80: m._respawn(1.0, 1.0)
	for s in m.gunmen:
		if int(s["room"]) == 0 and m._alive(s["node"]): room0_back = true
	check(m.held_in_room(0) == 0 and not room0_back, "an emptied room gets no gunmen back")
	for s in m.gunmen:
		if int(s["room"]) == 1: _kill(s["node"])
	m.step(0.1)
	for i in 80: m._respawn(1.0, 1.0)
	var room1_back := false
	for s in m.gunmen:
		if int(s["room"]) == 1 and m._alive(s["node"]): room1_back = true
	check(room1_back, "a room that still holds hostages gets gunmen back after 75 s")
	# the dealer
	var p3 := int(m.team_points.get(2, 0))
	_kill(m.dealer)
	m.step(0.1)
	check(m.my_kills["dealer"] == 1 and int(m.team_points.get(2, 0)) >= p3 + 90, "The Dealer is worth 90")
	# auto-aim never picks a hostage
	var ab := pl.get_node_or_null("AbilitySystem")
	if ab != null and ab.has_method("_auto_aim_target"):
		for e in get_root().get_tree().get_nodes_in_group("enemies"):
			e.queue_free()
		await process_frame
		var hn := m.hostages[10]["node"] as Node3D
		pl.global_position = hn.global_position + Vector3(0, 0, 3)
		await physics_frame
		check(ab._auto_aim_target(pl, (hn.global_position - pl.global_position).normalized()) != hn, "auto-aim skips hostages")
	# finish
	gs.unlocked_features.erase("tier_46")
	m.team_points = {2: 900, 9: 600, 1: 100}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.finish_place == 1, "time up: ranked by points")
	check(m.promoted_to_tier46 and int(gs.credits) >= c0 + 40, "top place promoted to Tier 46 (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_46")
	gs.unlocked_features.erase("tier_47")
	gs.save_profile()
	print("TIER 47 MISSION: %d failure(s)" % failures)
	quit(failures)
