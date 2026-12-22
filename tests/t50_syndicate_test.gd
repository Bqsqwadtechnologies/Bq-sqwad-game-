extends SceneTree
## Tier 50 HARD MODE: the Red Viper Syndicate. Road blocks appear on the escort's road, the airport siege
## appears near the airport, hit squads drop in, gunmen near the president wear his life down (half in a car),
## far gunmen sleep, siege gunmen come back, a restart rebuilds the road.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

class FakeOnline extends Node:
	signal tier50_event(kind: String, payload: Dictionary)
	signal tier50_seated(seat: Dictionary)
	var player_id := "p_me"
	var tier50_seat := {}
	var sent := []
	func remote_heroes() -> Dictionary: return {}
	func t50_send(kind: String, payload: Dictionary) -> void:
		payload["id"] = player_id
		sent.append([kind, payload])

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var T = load("res://scripts/live_tier50.gd")
	var Mission = load("res://scripts/tier50_mission.gd")
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = T._seat(1, 1)
	var pl := CharacterBody3D.new(); root.add_child(pl); pl.add_to_group("player")
	pl.global_position = Vector3(0, 0, 200)
	var m = Mission.new(); root.add_child(m); m.setup(pl, on)
	var s: BQT50Syndicate = m.syndicate
	check(s != null, "Tier 50 has the Red Viper Syndicate")
	check(s.ambushes.size() == 6, "6 road blocks on the escort's road (%d)" % s.ambushes.size())
	check(s.alive() == 0, "nobody spawned far away (phone-safe)")
	var gp: Vector3 = m.gate_pos(2)
	var on_road := true
	for a in s.ambushes:
		var p: Vector3 = a["pos"]
		var t := clampf((p - pl.global_position).dot(gp - pl.global_position) / (gp - pl.global_position).length_squared(), 0, 1)
		var c: Vector3 = pl.global_position.lerp(gp, t)
		if Vector2(p.x - c.x, p.z - c.z).length() > 20.0: on_road = false
	check(on_road, "every road block sits on the road between start and gate")
	# walk to the first road block
	pl.global_position = s.ambushes[0]["pos"] + Vector3(0, 0, 30)
	m.step(0.1)
	check(s.ambushes[0]["spawned"] and s._count("ambush0") == 6, "near road block 1 its squad of 6 appears (%d)" % s._count("ambush0"))
	var tough := true
	for e in s.men:
		if int(e["node"].get("max_health")) <= 0: tough = false
	check(tough, "Syndicate gunmen have life")
	# pressure on the president
	var pr: Node3D = m.presidents[1]["node"]
	pr.global_position = s.men[0]["node"].global_position
	var foot := s.pressure_on(pr.global_position, false)
	var car := s.pressure_on(pr.global_position, true)
	check(foot > 0.0 and is_equal_approx(car, foot * 0.5), "gunmen near the president hurt him (%.2f %%/s, %.2f in a car)" % [foot, car])
	var hp0: float = m.pres_hp
	for i in 20: m.step(0.1)
	check(m.pres_hp < hp0, "the president loses life with Vipers next to him (%.1f -> %.1f)" % [hp0, m.pres_hp])
	# clear road block 1
	for e in s.men:
		e["node"].set("defeated_state", true)
	m.step(0.1)
	check(s.ambushes[0]["cleared"] and s.cleared() >= 1, "killing the squad clears road block 1")
	check(s.kills >= 6, "kills are counted (%d)" % s.kills)
	check(m.objective_text().contains("ROADBLOCKS %d/6" % s.cleared()), "the objective shows road blocks: " + m.objective_text())
	# airport siege
	pl.global_position = m.AIRPORT + Vector3(0, 0, 150)
	m.step(0.1)
	check(s.siege_spawned and s._count("siege") >= 28 + 15 + 6, "near the airport: siege ring + 3 per gate + 6 roof snipers (%d)" % s._count("siege"))
	# hit squad
	s._squad_t = 0.0
	m.step(0.1)
	check(s._count("squad") == 5, "a hit squad of 5 drops in (%d)" % s._count("squad"))
	# far gunmen sleep
	pl.global_position = Vector3(-600, 0, 600)
	s._wake_t = 0.0
	m.step(0.1)
	var sleeping := 0
	for e in s.men:
		if is_instance_valid(e["node"]) and e["node"].process_mode == Node.PROCESS_MODE_DISABLED: sleeping += 1
	check(sleeping >= 40, "gunmen far from my hero sleep (%d)" % sleeping)
	# siege respawn
	var sg = null
	for e in s.men:
		if e["group"] == "siege": sg = e; break
	var before := s._count("siege")
	sg["node"].set("defeated_state", true)
	for i in 3: s.step(15.0)
	check(s._count("siege") == before, "a fallen siege gunman comes back (%d / %d)" % [s._count("siege"), before])
	# restart rebuilds
	m._restart()
	check(s.men.is_empty() and s.ambushes.size() == 6 and not s.siege_spawned, "restart: fresh road blocks, army cleared")
	# hunters: no road blocks, but the siege + squads
	var on2 := FakeOnline.new(); root.add_child(on2); on2.player_id = "p_h"
	on2.tier50_seat = T._seat(1, 8)
	var pl2 := CharacterBody3D.new(); root.add_child(pl2); pl2.global_position = Vector3(10, 0, 210)
	var h = Mission.new(); root.add_child(h); h.setup(pl2, on2)
	check(h.syndicate.ambushes.is_empty(), "hunters get no road blocks")
	check(h.story_text().contains("Red Viper"), "hunter story card warns about the Red Viper army")
	check(m.story_text().contains("RED VIPER"), "escort story card tells the Syndicate story")
	print("T50 SYNDICATE: %d failure(s)" % failures)
	quit(failures)
