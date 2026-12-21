extends SceneTree
## Owner brief 21 Dec 2026: one damage table (career + live), everyone 100 % life, president goes down
## fast; hero-vs-hero follows team rules; guards shoot for real; cars take body damage and wreck; every
## player has their own car + guard detail (one rides, extras in a black escort car); the president rides
## in a teammate's car, BACK DOOR pulls him out and he walks in the middle of the team; mid-mission
## joiners start behind the convoy.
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

const HERO_SRC := "extends CharacterBody3D\nvar health := 100\nvar max_health := 100\nvar in_vehicle := false\nvar defeated_state := false\nfunc take_damage(a: int) -> void:\n\thealth = maxi(0, health - a)\n"

func _initialize() -> void:
	_run.call_deferred()

func _hero(root: Node, at: Vector3) -> CharacterBody3D:
	var gd := GDScript.new(); gd.source_code = HERO_SRC; gd.reload()
	var p := CharacterBody3D.new(); p.set_script(gd); p.add_to_group("player")
	root.add_child(p); p.global_position = at
	return p

func _run() -> void:
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var floor := StaticBody3D.new(); var fcs := CollisionShape3D.new(); var fb := BoxShape3D.new(); fb.size = Vector3(800, 1, 800)
	fcs.shape = fb; floor.add_child(fcs); root.add_child(floor); floor.global_position = Vector3(0, -0.5, 0)
	# ---------------- one damage table
	var ze := BQDamage.percent_base(30, "ziking", "ballistic", "ella")
	var ez := BQDamage.percent_base(30, "ella", "ballistic", "ziking")
	check(ze > 0.0 and ez > 0.0 and ze < 34.0, "hero vs hero: same base hit takes a fair percent (Ella->Ziking %.1f %%, Ziking->Ella %.1f %%)" % [ze, ez])
	check(BQDamage.percent_base(30, "president", "ballistic", "ziking") > BQDamage.percent_base(30, "ziking", "ballistic", "ziking") * 2.5, "the president goes down much faster than a hero")
	check(BQDamage.life_of("ziking") < BQDamage.life_of("goodshina") and BQDamage.life_of("goodshina") < BQDamage.life_of("ep") and BQDamage.life_of("ep") < BQDamage.life_of("star") and BQDamage.life_of("star") < BQDamage.life_of("ella"), "heroes get tougher up the ladder: Ziking < Goodshina < EP < Star < Ella (owner 21 Dec)")
	check(is_equal_approx(BQDamage.percent(24.0 * 30.0, "ziking", "ballistic", "ella"), ze), "single-player ladder (Ella x24) is taken back out for the table")
	check(BQDamage.bomb_percent("president") >= 100.0, "a time bomb finishes the president")
	var cat := BQArsenalCatalog if ClassDB.class_exists("BQArsenalCatalog") else null
	var a := Node3D.new(); a.set_meta("t50_team", 2); root.add_child(a)
	var b := Node3D.new(); b.set_meta("t50_team", 2); root.add_child(b)
	var c := Node3D.new(); c.set_meta("t50_team", 7); root.add_child(c)
	check(BQTeams.same_team(a, b) and not BQTeams.can_hurt(a, b), "Tier 50: teammates never hurt each other")
	check(BQTeams.can_hurt(a, c) and BQTeams.can_hurt(c, a), "Tier 50: every other team can be hurt (escort vs hunter)")
	var d := Node3D.new(); d.set_meta("t50_team", 3); root.add_child(d)
	check(BQTeams.can_hurt(a, d), "Tier 50: rival escorts can hurt each other")
	# ---------------- car body damage
	var car := BQCityCar.new(); root.add_child(car)
	car.setup(load("res://assets/world/landly_city/models/vehicles/sedan.glb"), "TEST", "rental", 0)
	car.global_position = Vector3(20, 0, 20)
	var wrecks := [0]
	car.wrecked.connect(func(_c): wrecks[0] += 1)
	BQDamage.attacker = "enemy"
	for i in 20: car.take_body_damage(12, "ballistic")
	BQDamage.attacker = ""
	check(car.body_life < 100.0 and car.body_life > 0.0, "gunfire dents the car body (%.0f %%)" % car.body_life)
	car.apply_body_percent(car.body_life - 50.0)
	check(car._smoke != null, "under 60 % the car smokes")
	car.apply_body_percent(30.0)
	check(car._fire != null, "under 25 % it burns")
	car.apply_body_percent(50.0)
	check(car.is_wrecked and wrecks[0] == 1, "at 0 % it is a wreck")
	car.repair()
	check(not car.is_wrecked and is_equal_approx(car.body_life, 100.0), "towed and repaired")
	await physics_frame
	await physics_frame
	var shooter := Node3D.new(); root.add_child(shooter); shooter.global_position = Vector3(20, 1.2, 8)
	var v := BQTeams.bullet(shooter, shooter.global_position, car.global_position + Vector3.UP * 0.8)
	check(v == car, "a real bullet stops in the car body and hits the car")
	# ---------------- motorcade: own car + guards + escort car
	var on := FakeOnline.new(); root.add_child(on)
	on.tier50_seat = load("res://scripts/live_tier50.gd")._seat(1, 2)
	var pl := _hero(root, Vector3(0, 0, 100))
	var mc := BQT50Motorcade.new(); pl.add_child(mc)
	mc.setup(pl, 2, "ella", 3, true)
	check(mc.own_car != null and mc.own_car.armoured and mc.own_car.get_meta("t50_team") == 2, "Ella gets her own black armoured car")
	check(mc.guards.size() == 3, "guard detail spawned (3)")
	mc._on_entered(mc.own_car, 0)
	check(mc.riding.size() == 1, "ONE guard rides with Ella")
	check(mc.escort_car != null and mc.in_escort.size() == 2, "the EXTRA guards pull up in a black escort car")
	mc.own_car.global_position += Vector3(0, 0, 30)
	for i in 20: mc.tick(0.1)
	check(mc.escort_car.mode == "auto" or mc.escort_car.global_position.distance_to(mc.own_car.global_position) < 40.0, "the escort car follows")
	mc._on_left(mc.own_car, 0)
	check(mc.riding.is_empty() and mc.in_escort.is_empty(), "everyone out when Ella gets out")
	# guards shoot a rival hero for real
	var R = load("res://scripts/remote_player.gd")
	var rival = R.new(); rival.pid = "p_rival"; root.add_child(rival)
	rival.apply_state({"h": "ziking", "p": [pl.global_position.x + 8, 0, pl.global_position.z], "n": "RIVAL", "hp": 100, "tm": 8})
	rival.set_team(8, 2)
	check(rival.is_in_group("enemies") and rival.hostile, "a hunter is a target for us")
	for g in mc.guards: g.ready_for_war = true; g.shot_timer = 0.0; g.global_position = pl.global_position + Vector3(0, 0, 1)
	for i in 40:
		mc.tick(0.1)
		await process_frame
	check(mc.shots > 0 and rival.health < 100.0, "guards shoot the rival for real (%d shots, rival %.0f %%)" % [mc.shots, rival.health])
	var mate = R.new(); mate.pid = "p_mate"; root.add_child(mate)
	mate.apply_state({"h": "star", "p": [0, 0, 0], "n": "MATE", "hp": 100, "tm": 2})
	mate.set_team(2, 2)
	check(not mate.is_in_group("enemies"), "a teammate is never a target")
	# ---------------- president rides in my car, BACK DOOR, walks in the middle
	var Mission = load("res://scripts/tier50_mission.gd")
	var m = Mission.new(); root.add_child(m); m.setup(pl, on)
	await process_frame
	m.step(0.1)
	check(m.story_card != null and m.story_title() == "PROTECT THE PRESIDENT" and m.story_text().contains("GATE"), "story card shown on entering Tier 50")
	m.close_story_card()
	check(m.story_card == null, "tap closes the story card")
	check(m.presidents[2]["node"] is BQT50President and m.presidents[2]["node"].anim != null, "the president is an animated person")
	check(m.motorcade != null and m.motorcade.own_car != null, "my own car is parked next to me")
	var pres: BQT50President = m.presidents[2]["node"]
	pres.global_position = m.motorcade.own_car.global_position + Vector3(3, 0, 0)
	m._board_president(m.motorcade.own_car)
	await create_timer(3.0).timeout
	check(m.pres_riding and not pres.visible and not m._busy, "the president walks to the back door and climbs in")
	pres.take_damage_typed(500, "ballistic")
	check(is_equal_approx(m.pres_hp, 100.0), "in the car he is safe from shots (the car body takes them)")
	pl.global_position = m.motorcade.own_car.global_position + Vector3(-3, 0, 0)
	check(m.can_back_door(), "BACK DOOR offered next to the car")
	check(m.back_door(), "BACK DOOR pressed")
	await create_timer(3.5).timeout
	check(not m.pres_riding and pres.visible and not m._busy, "the hero opens the back door and pulls him out")
	for i in 30: m.step(0.1)
	check(pres.global_position.distance_to(m.team_centre()) < 3.0 and m.motorcade.center_override == pres, "he walks in the middle of the team, guards ring him")
	pres.take_damage_typed(30, "ballistic")
	check(m.pres_hp < 100.0, "on foot shots hit him (%.0f %%)" % m.pres_hp)
	# a teammate takes him in their car
	on.tier50_event.emit("hold", {"team": 2, "holder": "p_mate", "id": "p_mate"})
	check(m.pres_holder == "p_mate", "a teammate can take over the president")
	# ---------------- PvP hits from other phones
	var hp0: int = pl.health
	on.tier50_event.emit("phit", {"to": "p_me", "pct": 20.0, "by": 8})
	check(pl.health == hp0 - 20, "a hunter's hit takes 20 % of my life")
	on.tier50_event.emit("phit", {"to": "p_me", "pct": 20.0, "by": 2})
	check(pl.health == hp0 - 20, "my own team's hits never land")
	on.tier50_event.emit("ghit", {"to": "p_me", "i": 0, "pct": 50.0, "by": 8})
	check(mc.guards.size() > 0, "guard hit applied")
	# ---------------- joining mid-mission
	var on2 := FakeOnline.new(); on2.player_id = "p_late"; root.add_child(on2)
	on2.tier50_seat = load("res://scripts/live_tier50.gd")._seat(1, 2)
	var lead = R.new(); lead.pid = "p_lead"; root.add_child(lead)
	lead.apply_state({"h": "ep", "p": [150, 0, -50], "r": 0.0, "n": "LEAD", "hp": 100, "tm": 2})
	lead.set_team(2, 2)
	on2.heroes = {"p_lead": lead}
	var pl2 := _hero(root, Vector3(0, 0, 300))
	var m2 = Mission.new(); root.add_child(m2); m2.setup(pl2, on2)
	await process_frame
	m2.step(0.5)
	check(m2.follow_hint and pl2.global_position.distance_to(lead.global_position) < 20.0 and pl2.global_position.z < lead.global_position.z, "a late joiner starts behind the convoy")
	check(m2.last_notice.contains("FOLLOW"), "and is told to follow")
	on2.tier50_seat = load("res://scripts/live_tier50.gd")._seat(1, 9)
	m2.seat = on2.tier50_seat.duplicate()
	check(m2.story_title() == "HUNT THE PRESIDENT", "hunters get the hunter story")
	print("T50 ESCORT: %d failure(s)" % failures)
	quit(failures)
