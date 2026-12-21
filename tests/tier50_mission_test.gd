extends SceneTree
## Tier 50 mission: escort walks the president to their gate, the team boards the jet, START ENGINE
## flies out = win; a president taken down fails the team and restarts it; hunters' shots and time bombs
## reach the escort phone; Ella gets her own jet; the online session seats players and shows red dots.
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
	var heroes := {}
	func remote_heroes() -> Dictionary: return heroes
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
	var T = load("res://scripts/live_tier50.gd")
	var Mission = load("res://scripts/tier50_mission.gd")
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	# ---------------- escort team 3 -> gate 3
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = T._seat(1, 2)
	var pl := CharacterBody3D.new(); root.add_child(pl)
	pl.global_position = Vector3(0, 0, 200)
	var m = Mission.new(); root.add_child(m); m.setup(pl, on)
	m.step(0.1)
	check(m.state == "escort" and m.owns_president, "escort: my phone runs our president")
	check(m.presidents.has(2) and m.presidents[2]["node"].get_node_or_null("Model") != null, "president has a real 3D model")
	check(m.last_notice.contains("GATE 3"), "briefing tells you your gate")
	for i in 30: m.step(0.1)
	check(m.presidents[2]["node"].global_position.distance_to(pl.global_position) < 4.0, "president follows the escort")
	check(not on.last("pres").is_empty(), "president position is sent to the arena")
	# a hunter's shot reaches us
	on.tier50_event.emit("hit", {"team": 2, "pct": 30.0, "by": 8})
	check(is_equal_approx(m.pres_hp, 70.0), "hunter shot takes 30 %% of our president's life (%.0f %%)" % m.pres_hp)
	# walk to gate 3
	pl.global_position = m.gate_pos(3) + Vector3(2, 0, 0)
	for i in 5: m.step(0.1)
	check(m.state == "boarding" and m.jet != null, "at gate 3 the jet is waiting")
	check(not on.last("boarding").is_empty(), "the team is told we're boarding")
	check(not m.can_start_engine(), "engine locked until aboard")
	pl.global_position = m._door(m.jet)
	m.step(0.1)
	check(m.boarded and not pl.visible, "walk to the jet door = aboard")
	check(m.can_start_engine(), "whole team (1/1) aboard: START ENGINE unlocks")
	check(m.start_engine() and m.state == "flying", "START ENGINE: wheels up")
	for i in 130: m.step(0.1)
	check(m.state == "won" and m.wins == 1, "flown out with the president = mission complete")
	check(not on.last("won").is_empty(), "win is told to the arena")
	for i in 70: m.step(0.1)
	check(m.state == "escort" and pl.visible and is_equal_approx(m.pres_hp, 100.0), "next round starts fresh at 100 %")
	# president taken down -> fail and restart from the beginning
	pl.global_position = Vector3(50, 0, 150)
	m.step(0.1)
	on.tier50_event.emit("hit", {"team": 2, "d": 1000.0, "by": 9})
	check(m.state == "failed" and on.last("down").get("by", -1) == 9, "president down: team fails, arena told who did it")
	for i in 70: m.step(0.1)
	check(m.state == "escort" and pl.global_position.distance_to(m.start_pos) < 0.1, "failed team starts again from the beginning")
	# time bomb on our car
	pl.set("in_vehicle", true)
	m.step(0.1)
	on.tier50_event.emit("bomb", {"p": [pl.global_position.x, 0, pl.global_position.z], "at": Time.get_unix_time_from_system() + 0.3, "by": 11})
	check(m.last_notice.contains("TIME BOMB"), "escort warned about a bomb on the car")
	await create_timer(0.5).timeout
	m.step(0.1)
	check(m.pres_hp <= 0.1 and m.state == "failed", "bomb blows up the president's car (%.0f %%)" % m.pres_hp)
	# ---------------- hunter team 9
	var on2 := FakeOnline.new(); on2.player_id = "p_hunter"; root.add_child(on2)
	on2.tier50_seat = T._seat(1, 8)
	var hp := CharacterBody3D.new(); root.add_child(hp)
	hp.global_position = Vector3(500, 0, 500)
	var h = Mission.new(); root.add_child(h); h.setup(hp, on2)
	check(h.state == "hunt" and h.last_notice.contains("RED DOT"), "hunter briefed")
	on2.tier50_event.emit("pres", {"team": 1, "p": [500, 0, 490], "hp": 100, "car": false, "st": "escort"})
	check(h.presidents.has(1), "hunter sees another team's president")
	check(h.try_attack(12.0) and int(on2.last("hit")["team"]) == 1, "hunter shot in front -> hit sent to that president's team")
	hp.rotation.y = PI   # turn away
	await create_timer(0.3).timeout
	h.step(0.3)
	check(not h.try_attack(12.0), "no hit when facing away")
	on2.tier50_event.emit("pres", {"team": 1, "p": [500, 0, 497], "hp": 100, "car": true, "st": "escort"})
	check(h.can_plant() and h.plant_bomb() and not on2.last("bomb").is_empty(), "next to the president's car: PLANT BOMB")
	on2.tier50_event.emit("pres", {"team": 3, "p": [334, 0, -200], "hp": 100, "car": false, "st": "escort"})
	h.step(2.0)
	check(h.last_notice.contains("TEAM 4") and h.last_notice.contains("AIRPORT"), "hunters told when an escort nears the airport")
	on2.tier50_event.emit("down", {"team": 1, "by": 8})
	check(h.kills == 1, "hunter team credited with the takedown")
	# ---------------- Ella flies her own jet
	var on3 := FakeOnline.new(); on3.player_id = "p_ella"; root.add_child(on3)
	on3.tier50_seat = T._seat(2, 0)
	var ep := CharacterBody3D.new(); root.add_child(ep)
	var cs := Node.new(); cs.name = "CharacterSystem"
	var gd := GDScript.new(); gd.source_code = "extends Node\nfunc get_active_character() -> Dictionary:\n\treturn {\"id\": \"ella\"}\n"; gd.reload()
	cs.set_script(gd); ep.add_child(cs)
	var e = Mission.new(); root.add_child(e); e.setup(ep, on3)
	ep.global_position = e.gate_pos(1)
	e.step(0.1)
	check(e.state == "boarding" and e.ella_jet != null, "Ella gets her own jet ELLA ONE")
	# remote red dot
	var R = load("res://scripts/remote_player.gd")
	var r = R.new(); root.add_child(r)
	r.set_team(9, 2)
	check(r.red_dot != null and r.red_dot.visible, "hunters carry a red dot")
	r.set_team(2, 2)
	check(not r.red_dot.visible, "teammates have no red dot")
	# session seating helpers
	var members := {}
	var S = load("res://scripts/online_session.gd")
	S.apply_t50_presence(members, {"a": {"metas": [{"t": 1.0, "arena": 1, "team": 3}]}}, true)
	check(members.has("a") and int(members["a"]["team"]) == 3, "session reads Tier 50 lobby presence")
	print("TIER50 MISSION: %d failure(s)" % failures)
	quit(failures)
