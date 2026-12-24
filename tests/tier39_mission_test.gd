extends SceneTree
## Tier 39 "Red Quarantine": seating/lock, biolab dose, clinic needs clearing, cure (hit restarts) + arena event,
## poison clouds grow/hurt/burnt by cures, outbreak meter + fall -20 %, waves, Venn release + 4 mutations, promotion.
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

func _clear(m, at: Vector3, r := 20.0) -> void:
	for f in m.foes:
		if _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(at) < r:
			_kill(f["node"])

func _run() -> void:
	var members := []
	for i in 61:
		members.append({"id": "p%03d" % i, "t": float(i)})
	var seats: Dictionary = BQTier39.settle(members)
	check(String(seats["p000"]["code"]) == "T39-1" and String(seats["p060"]["code"]) == "T39-2", "arena codes T39-n")
	var gs := get_root().get_node("BQGameState")
	gs.unlocked_features.erase("tier_39")
	check(not BQTier39.can_enter(gs), "Tier 39 locked until promoted from Tier 40")
	gs.unlocked_features.append("tier_39")
	check(BQTier39.can_enter(gs), "promoted players can enter")
	var cfg := get_root().get_node("BQLiveConfig")
	check(float(cfg.tier_value(39, "tier_health", 0)) > float(cfg.tier_value(40, "tier_health", 9)) and float(cfg.tier_value(39, "tier_damage", 0)) > float(cfg.tier_value(40, "tier_damage", 9)), "Tier 39 enemies tougher than Tier 40")
	check(BQLadder.TOP_TIER <= 39, "ladder reaches Tier 39")
	var bo := get_root().get_node_or_null("BQOnline")
	if bo != null:
		bo.live_tier = 39
		check(bo._lobby() == "realtime:bq-t39-lobby", "Tier 39 lobby")
		bo.live_tier = 50
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(900, 1, 900); cs.shape = bx; fb.add_child(cs); root.add_child(fb)
	fb.global_position = Vector3(0, -0.5, 0)
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = BQTier39.seat(1, 5)
	var pl := (load("res://scenes/player.tscn") as PackedScene).instantiate()
	root.add_child(pl)
	await process_frame
	await physics_frame
	var m := BQTier39Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	m.cloud_t = 9999.0
	m.wave_t = 9999.0
	check(m.clinics.size() == 4 and m.alive_tag("infected") == 24 and m.alive_tag("sniper") == 8, "4 clinics with 6 infected each, 8 snipers")
	pl.set("max_health", 9000); pl.set("health", 9000)
	pl.global_position = m.clinics[0]["pos"] + Vector3(0, 0.6, 0)
	_clear(m, m.clinics[0]["pos"])
	for k in 10: m.step(0.25)
	check(m.channel_id == "", "no dose: can't cure")
	pl.global_position = m.BIOLAB + Vector3(0, 0.6, 0)
	var p0 := float(m.team_points.get(5, 0))
	for k in 16: m.step(0.25)
	check(m.carrying and float(m.team_points.get(5, 0)) - p0 >= 40, "3 s at the biolab: carrying antidote +40")
	pl.global_position = m.clinics[1]["pos"] + Vector3(0, 0.6, 0)
	for k in 10: m.step(0.25)
	check(m.channel_id == "", "infected still at the clinic: can't cure")
	pl.global_position = m.clinics[0]["pos"] + Vector3(0, 0.6, 0)
	m.step(0.05)
	for k in 8: m.step(0.25)
	pl.set("health", int(pl.get("health")) - 100)
	m.step(0.25)
	check(m.channel_id != "" and m.channel_t < 0.3, "a hit restarts the cure")
	# a cloud here, to be burnt by the cure
	var c := m.add_cloud(m.clinics[0]["pos"] + Vector3(10, 0, 0))
	m.outbreak = 40.0
	var p1 := float(m.team_points.get(5, 0))
	for k in 26: m.step(0.25)
	check(m.clinics[0]["cured"] and not m.carrying and float(m.team_points.get(5, 0)) - p1 >= 260 and not on.last("q_cure").is_empty(), "5 s: CLINIC CURED +260, dose used, arena told")
	check(m.clouds.is_empty() and m.outbreak < 30.0, "a cure burns nearby poison and cuts the outbreak 15 %")
	# poison
	pl.global_position = Vector3(60, 0.6, 60)
	var cl := m.add_cloud(Vector3(60, 0, 60))
	var h0 := int(pl.get("health"))
	for k in 8: m.step(0.25)
	check(int(pl.get("health")) < h0 - 20, "standing in a poison cloud hurts")
	var r0 := float(cl["r"])
	m.step(1.0)
	check(float(cl["r"]) > r0, "the cloud keeps growing")
	m.cloud_t = 0.01
	var n0 := m.clouds.size()
	m.step(0.05)
	check(m.clouds.size() == n0 + 1, "every 55 s a new cloud starts near you")
	# outbreak wave
	m.wave_t = 0.01
	var i0 := m.alive_tag("infected")
	var o0 := m.outbreak
	m.step(0.05)
	check(m.alive_tag("infected") - i0 == 8 and m.outbreak >= o0 + 3.9, "outbreak wave: 8 infected at a sick clinic, +4 %")
	# rival cure
	on.tier50_event.emit("q_cure", {"id": "x", "clinic": 2, "team": 8})
	check(m.clinics[2]["cured"] and int(m.team_points.get(8, 0)) >= 260, "another phone's cure shows here and scores them")
	m.step(0.05)
	check(m.venn_state == "out", "2 clinics cured: DR. VENN leaves the biolab")
	var vn: Node3D = m.venn["node"]
	check(int(vn.get("max_health")) > 27360, "Venn tougher than Silt (%d)" % int(vn.get("max_health")))
	vn.set("health", int(int(vn.get("max_health")) * 0.75)); m.step(0.05)
	check(m.mutation == 1 and float(m.venn["skin_t"]) > 10.0, "mutation 1: ARMOUR (skin x2 time)")
	var sp0 := float(vn.get("move_speed"))
	vn.set("health", int(int(vn.get("max_health")) * 0.55)); m.step(0.05)
	check(m.mutation == 2 and float(vn.get("move_speed")) > sp0 * 1.7, "mutation 2: SPEED")
	vn.set("health", int(int(vn.get("max_health")) * 0.35)); m.step(0.05)
	check(m.mutation == 3 and m.spawns.size() == 2 and _alive(m.spawns[0]["node"]), "mutation 3: SPLITS into two spawns")
	vn.set("health", int(int(vn.get("max_health")) * 0.15)); m.step(0.05)
	check(m.mutation == 4 and vn.scale.x > 1.6, "mutation 4: GIANT")
	var p2 := float(m.team_points.get(5, 0))
	_kill(m.spawns[0]["node"]); _kill(vn); m.step(0.05)
	check(m.venn_state == "dead" and float(m.team_points.get(5, 0)) - p2 >= 1800, "Venn +1500, spawn +300")
	# fall
	var pa := float(m.team_points.get(5, 0))
	m.outbreak = 99.99
	m.step(0.5)
	check(m.fallen and absf(float(m.team_points.get(5, 0)) - pa * 0.8) < 2.0, "outbreak 100 %: CITY FALLS, every team -20 %")
	check(m.in_poison(Vector3(500, 0, 500)), "fallen city: poison everywhere")
	var k0 := int(gs.bq_coins)
	gs.bq_coins = 3000
	check(m.rent_heli()["ok"] and int(gs.bq_coins) == 3000 - 900, "coin helicopter (900)")
	gs.bq_coins = k0
	m.team_points = {5: 9000.0, 8: 900.0}
	var c0 := int(gs.credits)
	m.time_left = 0.01
	m.step(0.1)
	check(m.state == "done" and m.promoted and int(gs.credits) >= c0 + 120, "first place promoted (+%d credits)" % (int(gs.credits) - c0))
	gs.unlocked_features.erase("tier_38")
	gs.unlocked_features.erase("tier_39")
	gs.save_profile()
	print("TIER 39 MISSION: %d failure(s)" % failures)
	quit(failures)
