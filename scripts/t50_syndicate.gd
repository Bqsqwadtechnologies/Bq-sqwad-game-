extends Node
class_name BQT50Syndicate
## TIER 50 HARD MODE (owner 22 Dec 2026: "Tier 50 looks too simple — put many, many men").
## THE RED VIPER SYNDICATE: a hired army that wants every president dead and fights every hero it sees
## (escorts AND hunters — bad people kill bad people too). Runs on each phone for its own player, like the
## gunmen of Tiers 45-48, so it costs no network traffic.
##  • AIRPORT SIEGE: a ring of gunmen round the five gates and the apron, snipers on the terminal roof.
##    Fallen siege gunmen come back, so the airport never goes quiet.
##  • ROUTE AMBUSHES (escorts): road blocks between your start and your gate, each with a barricade and
##    a squad. Every one of them is on your president's road.
##  • HIT SQUADS: every so often a squad drops in ahead of your president (escorts) or next to you (hunters).
##  • THEY SHOOT THE PRESIDENT: on the phone that runs your president, every Syndicate gunman close to him
##    takes a little of his life each second (half in the armoured car). Clear the road or lose him.
## Phone-safe: groups appear only when you come near, and gunmen far from you sleep (no physics, hidden).
## Numbers: live config "tier50" block (the live server page can change them).

const SIEGE_RADIUS := 58.0
const ACTIVE_RANGE := 90.0
const WAKE_CHECK := 0.5

var mission: Node
var player: Node3D
var men: Array = []              # [{node, group, spot, dead_t, respawn, counted}]
var ambushes: Array = []         # [{pos, spawned, cleared}]
var siege_spawned := false
var kills := 0
var _wake_t := 0.0
var _squad_t := 0.0
var _squads := 0
var _barricades: Array = []

static func cfg(key: String, fallback):
	var tree := Engine.get_main_loop() as SceneTree
	var c := tree.root.get_node_or_null("BQLiveConfig") if tree != null else null
	return c.tier50_value(key, fallback) if c != null and c.has_method("tier50_value") else fallback

func setup(m: Node) -> void:
	mission = m
	player = m.player
	reset()

## A fresh run (mission start / restart after a fail or a win): new road blocks on the new road.
func reset() -> void:
	for s in men:
		if is_instance_valid(s["node"]):
			s["node"].queue_free()
	men.clear()
	for b in _barricades:
		if is_instance_valid(b):
			b.queue_free()
	_barricades.clear()
	ambushes.clear()
	siege_spawned = false
	_squads = 0
	_squad_t = float(cfg("hit_squad_first_seconds", 35))
	if mission.is_escort():
		var from: Vector3 = mission.start_pos
		var to: Vector3 = mission.gate_pos(int(mission.seat.get("gate", 1)))
		var n := int(cfg("ambush_points", 6))
		for i in n:
			var f := 0.15 + 0.7 * float(i) / float(maxi(1, n - 1))
			var p := from.lerp(to, f)
			# a little to the side of the straight line, alternating, so they sit on the streets around it
			var side := Vector3(to.z - from.z, 0, from.x - to.x).normalized() * (14.0 if i % 2 == 0 else -14.0)
			ambushes.append({"pos": Vector3(p.x, 0, p.z) + side, "spawned": false, "cleared": false})

func alive() -> int:
	var n := 0
	for s in men:
		if _up(s["node"]):
			n += 1
	return n

func _up(n) -> bool:
	return is_instance_valid(n) and n.get("defeated_state") != true

# ------------------------------------------------------------------ spawning
func _enemy(kind: String, pos: Vector3, nm: String, group: String) -> Node:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.set("enemy_type", kind)
	e.set_meta("tier_health", float(cfg("enemy_health", 2.6)))
	e.set_meta("tier_damage", float(cfg("enemy_damage", 1.9)))
	e.name = nm
	e.add_to_group("t50_syndicate")
	e.set_meta("faction", "syndicate")
	var scene := mission.get_tree().current_scene
	scene.add_child(e)
	(e as Node3D).global_position = pos + Vector3.UP * 0.9
	# the damage table sets life by type; the Syndicate is tougher than street gangs
	var mult := float(cfg("enemy_life_mult", 1.5))
	if e.get("max_health") != null:
		e.set("max_health", int(round(int(e.get("max_health")) * mult)))
		e.set("health", int(e.get("max_health")))
	men.append({"node": e, "group": group, "kind": kind, "spot": pos, "dead_t": 0.0, "respawn": group == "siege", "counted": false})
	return e

func _spot(near: Vector3, r := 10.0) -> Vector3:
	if mission.has_method("_free_spot"):
		return mission._free_spot(near, r)
	return near

func spawn_siege() -> void:
	siege_spawned = true
	var c: Vector3 = mission.AIRPORT
	var n := int(cfg("siege_gunmen", 28))
	for i in n:
		var a := TAU * float(i) / float(maxi(1, n))
		var r := SIEGE_RADIUS * (0.55 if i % 3 == 0 else 1.0)
		var kind := "elite_guard" if i % 2 == 0 else "city_guard"
		var e := _enemy(kind, _spot(c + Vector3(cos(a) * r, 0, sin(a) * r)), "Viper_Siege_%d" % (i + 1), "siege")
		e.set("patrol_radius", 9.0)
		e.set("detection_range", 34.0)
	# guards right on every gate: the last metres are the hardest
	for g in range(1, 6):
		for k in int(cfg("gate_guards", 3)):
			var gp: Vector3 = mission.gate_pos(g) + Vector3(-6.0 + 6.0 * k, 0, 4.0)
			var e := _enemy("elite_guard", _spot(gp, 6.0), "Viper_Gate%d_%d" % [g, k + 1], "siege")
			e.set("patrol_radius", 4.0)
	for k in int(cfg("roof_snipers", 6)):
		var top: Vector3 = c + Vector3(-30.0 + 12.0 * k, 0, -8.0 if k % 2 == 0 else 8.0)
		if mission.has_method("_ground_hit"):
			top = mission._ground_hit(top, 60.0)
		var e := _enemy("street_drone", top, "Viper_Sniper_%d" % (k + 1), "siege")
		e.set("detection_range", 60.0)
		e.set("attack_range", 55.0)
		e.set("patrol_radius", 1.0)

func spawn_ambush(i: int) -> void:
	var a: Dictionary = ambushes[i]
	a["spawned"] = true
	var p: Vector3 = a["pos"]
	_barricade(p)
	for k in int(cfg("ambush_size", 6)):
		var kind := "elite_guard" if k < 2 else ("street_drone" if k == 5 else "city_guard")
		var ang := TAU * float(k) / 6.0
		var e := _enemy(kind, _spot(p + Vector3(cos(ang) * 5.0, 0, sin(ang) * 5.0), 8.0), "Viper_Ambush%d_%d" % [i + 1, k + 1], "ambush%d" % i)
		e.set("patrol_radius", 5.0)
		e.set("detection_range", 32.0)

func spawn_hit_squad() -> void:
	_squads += 1
	var at: Vector3 = player.global_position
	if mission.is_escort() and mission.presidents.has(mission.my_team()):
		var pr: Node3D = mission.presidents[mission.my_team()]["node"]
		var goal: Vector3 = mission.gate_pos(int(mission.seat.get("gate", 1)))
		var dir := (goal - pr.global_position)
		dir.y = 0
		at = pr.global_position + (dir.normalized() * 45.0 if dir.length() > 1.0 else Vector3(0, 0, 40))
	else:
		at += Vector3(30, 0, 0).rotated(Vector3.UP, randf() * TAU)
	for k in int(cfg("hit_squad_size", 5)):
		var kind := "elite_guard" if k % 2 == 0 else "city_guard"
		var e := _enemy(kind, _spot(at + Vector3(k * 2.0 - 4.0, 0, 0), 10.0), "Viper_HitSquad%d_%d" % [_squads, k + 1], "squad")
		e.set("detection_range", 60.0)   # they come looking for you
	if mission.has_method("_say"):
		mission._say("☠ RED VIPER HIT SQUAD INCOMING — %d GUNMEN" % int(cfg("hit_squad_size", 5)))

func _barricade(p: Vector3) -> void:
	var root := Node3D.new()
	root.name = "ViperRoadblock"
	mission.get_tree().current_scene.add_child(root)
	root.global_position = Vector3(p.x, 0, p.z)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.08, 0.06)
	mat.roughness = 0.7
	for k in 3:
		var body := StaticBody3D.new()
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.2, 1.1, 0.7)
		mi.mesh = bm
		mi.material_override = mat
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = bm.size
		cs.shape = sh
		body.add_child(mi)
		body.add_child(cs)
		root.add_child(body)
		body.position = Vector3(-3.6 + 3.6 * k, 0.55, (k % 2) * 0.8)
	var lbl := Label3D.new()
	lbl.text = "☠ RED VIPER"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.modulate = Color(1, 0.25, 0.2)
	lbl.font_size = 48
	lbl.position = Vector3(0, 2.4, 0)
	root.add_child(lbl)
	root.add_to_group("map_markers")
	root.set_meta("map_color", Color(1, 0.2, 0.2))
	root.set_meta("map_glyph", "☠")
	_barricades.append(root)

# ------------------------------------------------------------------ loop (called by the mission)
func step(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var me := player.global_position
	if not siege_spawned and Vector2(me.x - mission.AIRPORT.x, me.z - mission.AIRPORT.z).length() < float(cfg("siege_trigger_range", 220.0)):
		spawn_siege()
	for i in ambushes.size():
		var a: Dictionary = ambushes[i]
		if not a["spawned"] and Vector2(me.x - a["pos"].x, me.z - a["pos"].z).length() < float(cfg("ambush_trigger_range", 140.0)):
			spawn_ambush(i)
	# hit squads, up to a cap
	_squad_t -= delta
	if _squad_t <= 0.0:
		_squad_t = float(cfg("hit_squad_seconds", 55))
		if mission.state in ["escort", "hunt", "boarding"] and _count("squad") < int(cfg("hit_squad_cap", 15)):
			spawn_hit_squad()
	_tally(delta)
	_wake_t -= delta
	if _wake_t <= 0.0:
		_wake_t = WAKE_CHECK
		_sleep_far(me)

func _count(group: String) -> int:
	var n := 0
	for s in men:
		if s["group"] == group and _up(s["node"]):
			n += 1
	return n

func _tally(delta: float) -> void:
	var wait := float(cfg("siege_respawn_seconds", 40))
	for s in men:
		var dead: bool = not _up(s["node"])
		if dead and not s["counted"]:
			s["counted"] = true
			kills += 1
		if dead and s["respawn"]:
			s["dead_t"] = float(s["dead_t"]) + delta
			if float(s["dead_t"]) >= wait:
				if is_instance_valid(s["node"]):
					s["node"].queue_free()
				men.erase(s)
				_enemy(String(s["kind"]), s["spot"], "Viper_Reinforcement", "siege")
				return   # one per frame; the list changed
	for i in ambushes.size():
		if ambushes[i]["spawned"] and not ambushes[i]["cleared"] and _count("ambush%d" % i) == 0:
			ambushes[i]["cleared"] = true
			if mission.has_method("_say"):
				mission._say("ROADBLOCK %d CLEARED (%d / %d)" % [i + 1, cleared(), ambushes.size()])

func cleared() -> int:
	var n := 0
	for a in ambushes:
		if a["cleared"]:
			n += 1
	return n

## Gunmen far from my hero sleep: no physics, not drawn (keeps 60+ men cheap on a phone).
func _sleep_far(me: Vector3) -> void:
	for s in men:
		var n = s["node"]
		if not is_instance_valid(n):
			continue
		var near: bool = (n as Node3D).global_position.distance_to(me) < ACTIVE_RANGE
		n.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
		(n as Node3D).visible = near

## % of the president's life per second the Syndicate takes right now (holder phone only).
func pressure_on(pos: Vector3, in_car: bool) -> float:
	var per := float(cfg("president_dps_per_gunman", 0.45))
	var reach := float(cfg("president_threat_range", 16.0))
	var total := 0.0
	for s in men:
		var n = s["node"]
		if _up(n) and (n as Node3D).global_position.distance_to(pos) < reach:
			total += per
	return total * (0.5 if in_car else 1.0)

func threats_near(pos: Vector3, r := 40.0) -> int:
	var c := 0
	for s in men:
		if _up(s["node"]) and (s["node"] as Node3D).global_position.distance_to(pos) < r:
			c += 1
	return c
