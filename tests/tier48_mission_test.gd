extends SceneTree
## Tier 48 "Gold Rush": seating, trucks + crates, robbers / police / helicopters, the side war, gold take /
## Container Fort with Commander + SP + snipers, shared Commander life across phones, win / places /
## promotion to Tier 48, SP reinforcements, online session switches to the Tier 49 lobby.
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

func _run() -> void:
	var members := []
	for i in 70:
		members.append({"id": "p%03d" % i, "t": float(i)})
	var seats: Dictionary = BQTier48.settle(members)
	check(String(seats["p000"]["code"]) == "T48-1" and String(seats["p065"]["code"]) == "T48-2", "arena codes T48-n, 60 per arena")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_48")
	check(not BQTier48.can_enter(gs), "Tier 48 locked until promoted from Tier 49")
	gs.unlocked_features.append("tier_48")
	check(BQTier48.can_enter(gs), "promoted players can enter Tier 48")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 48
		check(bo._lobby() == "realtime:bq-t48-lobby", "online session uses the Tier 48 lobby")
		bo.live_tier = 50

	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(500, 1, 500); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(215, -0.5, 8)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier48.seat(1, 3)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate() if ResourceLoader.exists("res://scenes/player.tscn") else CharacterBody3D.new()
	root.add_child(pl)
	await process_frame
	var m := BQTier48Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	await physics_frame
	check(pl.get_meta("t50_team") == 3, "hero tagged with the team")
	check(m.trucks.size() == 5 and m.crates.size() == 20, "5 armoured trucks with 20 gold crates")
	check(m.alive_of(m.robbers) == 5 * 6 + 16 + 6, "HARD: robbers: 30 truck guards, 16 street crew, 6 roof snipers (%d)" % m.alive_of(m.robbers))
	check(m.alive_of(m.police) == 16, "HARD: 16 police + army officers")
	check(is_instance_valid(m.lieutenant) and m.lieutenant.is_in_group("boss"), "Viper Lieutenant at the vault")
	check(m.gunship != null and m.gunship.is_in_group("enemies") and m.police_heli != null, "robber gunship + police helicopter flying")
	check(m.zone.find_child("PoliceRoadblock_1", true, false) != null, "police roadblocks on the zone entries")
	check(m.van.is_in_group("map_markers") and m.trucks[0]["node"].is_in_group("map_markers"), "van + gold trucks show on the map")
	check(pl.global_position.distance_to(m.van_spot) < 8.0, "hero starts at the team getaway van")
	# the gold is guarded
	check(not m.can_take(0), "truck gold can't be taken while its guards stand")
	for s in m.robbers:
		if int(s["truck"]) == 0:
			s["node"].set("health", 1); s["node"].take_damage(9999)
	m.step(0.1)
	check(m.can_take(0), "guards down -> the truck's gold is free")
	check(int(m.team_points.get(3, 0)) == 60, "6 robbers killed = 60 points (%d)" % int(m.team_points.get(3, 0)))
	m.step(1.1)
	check(not on.last("g_pts").is_empty(), "kill points are sent to the arena")
	# truck 2 gets away when only one guard is left
	var g := 0
	for s in m.robbers:
		if int(s["truck"]) == 1 and g < 5:
			s["node"].set("health", 1); s["node"].take_damage(9999); g += 1
	var tp0: Vector3 = m.trucks[1]["node"].global_position
	for i in 20: m.step(0.25)
	check(m.trucks[1]["escape"] and m.trucks[1]["node"].global_position.distance_to(tp0) > 5.0, "last guard left: the gold truck drives off")
	check(m.trucks[1]["node"].global_position.distance_to(m.crates[4]["node"].global_position) < 6.0, "its gold goes with it")
	# take -> carry slower -> bank
	pl.global_position = m.crates[0]["node"].global_position
	m.step(0.1)
	check(m.carrying == 0 and not on.last("g_take").is_empty(), "walking onto a crate picks it up and tells the arena")
	check(is_equal_approx(float(pl.get_meta("carry_speed", 1.0)), 0.7), "carrying gold slows the hero")
	pl.global_position = m.van_spot + Vector3(1, 0.5, 0)
	m.step(0.1)
	check(m.carrying == -1 and m.crates[0]["state"] == "banked" and int(m.team_gold.get(3, 0)) == 1, "gold banked at the getaway van")
	check(not pl.has_meta("carry_speed"), "full speed again after banking")
	# die while carrying -> drops
	pl.global_position = m.crates[1]["node"].global_position
	m.step(0.1)
	pl.set("defeated_state", true)
	m.step(0.1)
	check(m.carrying == -1 and m.crates[1]["state"] == "ground" and not on.last("g_drop").is_empty(), "dying with gold drops it")
	check(m.crates[1]["node"].is_in_group("map_markers"), "dropped gold shows on the map")
	pl.set("defeated_state", false)
	# remote
	on.tier50_event.emit("g_take", {"id": "p_x", "crate": 2, "team": 9})
	check(m.crates[2]["state"] == "taken" and not m.can_take(2), "another team's grab hides that crate")
	on.tier50_event.emit("g_bank", {"id": "p_x", "crate": 2, "team": 9})
	on.tier50_event.emit("g_pts", {"id": "p_x", "team": 9, "pts": 500})
	check(int(m.team_points.get(9, 0)) == 600, "remote bank + kill points counted for team 10")
	check(m.place_of(9) == 1 and m.place_of(3) == 2, "places by points")
	# side war
	var r_before := m.alive_of(m.robbers)
	var p0: Node = m.police[0]["node"]
	var r_near: Node = null
	for s in m.robbers:
		if m._alive(s["node"]): r_near = s["node"]; break
	p0.global_position = r_near.global_position + Vector3(3, 0, 0)
	var hp0 := int(r_near.get("health"))
	m.side_war()
	check(int(r_near.get("health")) < hp0, "police shoot robbers (side war)")
	var pts_before := int(m.team_points.get(3, 0))
	r_near.set("health", 1)
	m.side_war()
	m.step(0.1)
	check(int(m.team_points.get(3, 0)) == pts_before, "side-war kills are nobody's points")
	# helicopter
	m.gunship.take_damage(999999)
	m.step(0.1)
	check(m.my_kills["heli"] == 1, "shooting down the gunship scores")
	for i in 100: m._tick_helis(1.0)
	check(not m.gunship.defeated_state, "gunship comes back after 90 s")
	# coin helicopter rental (owner 22 Dec: coins buy vehicles inside the game)
	var k_save := int(gs.bq_coins)
	gs.bq_coins = 100
	var rr: Dictionary = m.rent_heli()
	check(not rr["ok"] and rr["reason"] == "not_enough_coins", "renting a helicopter without enough BQ Coins is refused")
	gs.bq_coins = 1000
	rr = m.rent_heli()
	check(rr["ok"] and int(gs.bq_coins) == 1000 - m.heli_rent_price(), "helicopter rented for %d BQ Coins" % m.heli_rent_price())
	check(is_instance_valid(m.rented_heli) and m.rented_heli.is_in_group("flyable_helis") and m.rented_heli.is_in_group("map_markers"), "rented helicopter is flyable and on the map")
	check(m.rented_heli.global_position.distance_to(m.van_spot) < 30.0, "it waits on a pad by the team van")
	check(not on.last("g_heli").is_empty(), "team is told about the helicopter")
	check(not m.rent_heli()["ok"], "one rented helicopter at a time")
	var gi := -1
	for i in m.crates.size():
		if m.can_take(i): gi = i; break
	if gi >= 0:
		pl.global_position = m.crates[gi]["node"].global_position
		m.step(0.1)
		check(m.carrying >= 0, "picked up a crate to fly out")
		var banked0 := int(m.team_gold.get(3, 0))
		m.rented_heli.pilot = pl
		m.rented_heli.mode = "parked"
		m.rented_heli.height_above_ground = 0.0
		m.rented_heli.global_position = m.van_spot + Vector3(12, 0, 0)
		pl.global_position = m.rented_heli.global_position + Vector3(0, 1, 0)
		m.step(0.1)
		check(m.carrying == -1 and int(m.team_gold.get(3, 0)) == banked0 + 1, "landing the helicopter by the van banks the gold on board")
		m.rented_heli.pilot = null
	gs.bq_coins = k_save
	# finish
	gs.unlocked_features.erase("tier_47")
	m.team_points = {3: 900, 9: 600, 1: 100}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.finish_place == 1, "time up: ranked by points")
	check(m.promoted_to_tier47 and int(gs.credits) >= c0 + 30, "top place promoted (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_47")
	gs.unlocked_features.erase("tier_48")
	gs.save_profile()
	print("TIER 48 MISSION: %d failure(s)" % failures)
	quit(failures)
