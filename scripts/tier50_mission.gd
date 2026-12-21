extends Node
class_name BQTier50Mission
## TIER 50 LIVE MISSION — "PROTECT THE PRESIDENT" (owner story, docs/LIVE_TIER50_PLAN.md).
##  • ESCORT teams (1-5): each has its own PRESIDENT. Walk or drive them (they ride in your car) across
##    Landly City to YOUR gate (1-5) at Landly International Airport. At the gate the president walks
##    to the jet, the team boards, someone aboard taps START ENGINE and the whole team flies out = WIN.
##    Ella flies her own jet ("ELLA ONE") with her bodyguards. President down = the team fails and
##    starts again from the beginning.
##  • HUNTER teams (6-15, RED DOT over their heads): find a president and take them down before the
##    escort reaches the plane. Shots and powers hurt presidents; a TIME BOMB on the president's car
##    blows after 8 s. Hunters fight other hunters, escorts fight rival escorts: only your team is safe.
##  • Everyone is told what is coming: escorts hear when hunters close in, hunters hear when an escort
##    nears the airport.
## One phone per escort team (the lowest player id online in that team) runs its president and tells the
## arena where it is; hits and bombs from other phones go to that phone. The aura stays in hero intros.

const T50 := preload("res://scripts/live_tier50.gd")
const AIRPORT := Vector3(334.0, 0.0, -330.0)
const TAXI_X := 396.0
const PRES_HP := 300.0
const SHOT_DAMAGE := 12.0
const POWER_DAMAGE := 35.0
const BOMB_DAMAGE := 220.0
const BOMB_FUSE := 8.0
const BOMB_RADIUS := 8.0
const HIT_RANGE := 35.0
const GATE_REACH := 12.0
const BOARD_REACH := 8.0
const ENGINE_WAIT := 25.0      # START ENGINE unlocks when the whole team is aboard, or after this long
const FLY_TIME := 12.0
const RESET_TIME := 6.0
const PRES_MODEL := "res://assets/world/landly_city/models/people/business_01.glb"

signal state_changed(state: String)
signal notice(text: String)

var online: Node
var player: Node3D
var seat: Dictionary = {}
var state := "escort"            # escort | boarding | flying | won | failed   (hunters stay "hunt")
var presidents: Dictionary = {}  # team -> {node, hp, car, owner_seen}
var pres_hp := PRES_HP
var owns_president := false
var boarded := false
var boarded_ids: Dictionary = {}
var jet: Node3D
var ella_jet: Node3D
var bombs: Array = []            # {node, pos, at, team}
var kills := 0
var wins := 0
var start_pos := Vector3.ZERO
var last_notice := ""
var _board_t := 0.0
var _fly_t := 0.0
var _reset_t := 0.0
var _send_t := 0.0
var _warn_t := 0.0
var _hit_cd := 0.0
var _warned_near: Dictionary = {}
var _mates: Dictionary = {}
var _ui: CanvasLayer
var _brief: Label
var _goal: Label
var _engine_btn: Button
var _bomb_btn: Button

func setup(p: Node3D, o: Node) -> void:
	player = p
	online = o
	seat = o.tier50_seat.duplicate()
	start_pos = p.global_position
	if o.has_signal("tier50_event"):
		o.tier50_event.connect(_on_event)
	if o.has_signal("tier50_seated"):
		o.tier50_seated.connect(func(s: Dictionary):
			seat = s.duplicate()
			_begin())
	var abil := p.get_node_or_null("AbilitySystem")
	if abil != null and abil.has_signal("ability_used"):
		abil.ability_used.connect(func(_a): try_attack(POWER_DAMAGE))
	if DisplayServer.get_name() != "headless":
		_build_ui()
	_begin()

func is_escort() -> bool:
	return String(seat.get("side", "")) == "protect"

func my_team() -> int:
	return int(seat.get("team", -1))

func gate_pos(gate: int) -> Vector3:
	return Vector3(AIRPORT.x + 21.0, 0.0, AIRPORT.z - 45.0 + (gate - 1) * 30.0)

func _begin() -> void:
	state = "escort" if is_escort() else "hunt"
	boarded = false
	boarded_ids.clear()
	pres_hp = PRES_HP
	_board_t = 0.0
	_fly_t = 0.0
	if is_escort():
		var pr := _pres(my_team())
		pr["hp"] = PRES_HP
		pr["car"] = false
		pr["node"].visible = true
		pr["node"].global_position = start_pos + Vector3(1.5, 0, 1.5)
	_say(T50.briefing(seat), true)
	state_changed.emit(state)

# ------------------------------------------------------------------ presidents
func _pres(team: int) -> Dictionary:
	if presidents.has(team) and is_instance_valid(presidents[team]["node"]):
		return presidents[team]
	var n := Node3D.new()
	n.name = "President_T%d" % (team + 1)
	var scene := get_tree().current_scene if get_tree() != null else null
	(scene if scene != null else self).add_child(n)
	if ResourceLoader.exists(PRES_MODEL):
		var packed := load(PRES_MODEL) as PackedScene
		if packed != null:
			var m := packed.instantiate() as Node3D
			m.name = "Model"
			n.add_child(m)
	var lbl := Label3D.new()
	lbl.name = "Tag"
	lbl.position = Vector3(0, 2.3, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 40
	lbl.outline_size = 10
	n.add_child(lbl)
	presidents[team] = {"node": n, "hp": PRES_HP, "car": false, "seen": 0.0}
	_tag(team)
	return presidents[team]

func _tag(team: int) -> void:
	var pr: Dictionary = presidents[team]
	var lbl := pr["node"].get_node("Tag") as Label3D
	var mine := team == my_team()
	lbl.text = "★ %s PRESIDENT  %d%%" % ["YOUR" if mine else "TEAM %d" % (team + 1), int(round(100.0 * float(pr["hp"]) / PRES_HP))]
	lbl.modulate = Color(0.4, 1.0, 0.5) if mine else Color(1.0, 0.85, 0.3)

## The escort phone that runs this team's president: lowest player id of that team on screen.
func _owner_of(team: int) -> String:
	var best := String(online.player_id) if team == my_team() else ""
	var heroes: Dictionary = online.remote_heroes() if online.has_method("remote_heroes") else {}
	for id in heroes:
		var r = heroes[id]
		if is_instance_valid(r) and int(r.get("team")) == team and (best == "" or String(id) < best):
			best = String(id)
	return best

# ------------------------------------------------------------------ main loop
func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if seat.is_empty() or player == null or not is_instance_valid(player):
		return
	_hit_cd = maxf(0.0, _hit_cd - delta)
	if is_escort():
		owns_president = _owner_of(my_team()) == String(online.player_id)
		_escort(delta)
	if InputMap.has_action("fire") and Input.is_action_just_pressed("fire"):
		try_attack(SHOT_DAMAGE)
	_tick_bombs()
	_warn_t -= delta
	if _warn_t <= 0.0:
		_warn_t = 1.5
		_warnings()
	_update_ui()

func _escort(delta: float) -> void:
	var pr := _pres(my_team())
	var n: Node3D = pr["node"]
	match state:
		"escort":
			if owns_president:
				var in_car: bool = player.get("in_vehicle") == true
				pr["car"] = in_car
				var fwd := -player.global_transform.basis.z
				fwd.y = 0.0
				var target: Vector3 = player.global_position if in_car else player.global_position - fwd.normalized() * 2.2
				if n.global_position.distance_to(target) > 25.0 or in_car:
					n.global_position = target
				else:
					n.global_position = n.global_position.move_toward(target, 9.0 * delta)
				n.visible = not in_car
				_send_t -= delta
				if _send_t <= 0.0:
					_send_t = 0.25
					_send_pres()
				var gp := gate_pos(int(seat["gate"]))
				if Vector2(n.global_position.x - gp.x, n.global_position.z - gp.z).length() < GATE_REACH:
					_start_boarding()
					online.t50_send("boarding", {"team": my_team()})
		"boarding":
			_board_t += delta
			if jet != null and not boarded:
				var door := _door(ella_jet if _is_ella() and ella_jet != null else jet)
				if player.global_position.distance_to(door) < BOARD_REACH:
					board()
			if boarded:
				player.global_position = _door(ella_jet if _is_ella() and ella_jet != null else jet) + Vector3(0, 1.0, 0)
		"flying":
			_fly_t += delta
			_fly(jet, _fly_t)
			if ella_jet != null:
				_fly(ella_jet, _fly_t - 1.0)
			if boarded:
				var j := ella_jet if _is_ella() and ella_jet != null else jet
				player.global_position = j.global_position + Vector3(0, 3.0, 0)
			if _fly_t >= FLY_TIME:
				_win()
		"won", "failed":
			_reset_t -= delta
			if _reset_t <= 0.0:
				_restart()

func _send_pres() -> void:
	var pr: Dictionary = presidents[my_team()]
	var p: Vector3 = pr["node"].global_position
	online.t50_send("pres", {"team": my_team(), "p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "hp": int(pres_hp), "car": bool(pr["car"]), "st": state})

func _is_ella() -> bool:
	var cs := player.get_node_or_null("CharacterSystem")
	return cs != null and cs.has_method("get_active_character") and String(cs.get_active_character().get("id", "")) == "ella"

# ------------------------------------------------------------------ airport, jet, take-off
func _start_boarding() -> void:
	if state != "escort":
		return
	state = "boarding"
	_board_t = 0.0
	var gz := gate_pos(int(seat["gate"])).z
	jet = _make_jet("ESCORT JET • GATE %d" % int(seat["gate"]), Color(0.15, 0.45, 0.95))
	jet.global_position = Vector3(TAXI_X, 0.0, gz)
	if _is_ella():
		ella_jet = _make_jet("ELLA ONE", Color(0.85, 0.1, 0.4))
		ella_jet.global_position = Vector3(TAXI_X, 0.0, gz + 16.0)
	var pr: Dictionary = presidents[my_team()]
	pr["node"].visible = false   # the president walks up the steps and is aboard
	pr["car"] = false
	_say("GATE %d — THE PRESIDENT IS ABOARD. GET TO THE JET!%s" % [int(seat["gate"]), "  ELLA: YOUR OWN JET ELLA ONE IS NEXT TO IT." if _is_ella() else ""])
	state_changed.emit(state)

func board() -> void:
	if boarded or state != "boarding":
		return
	boarded = true
	boarded_ids[String(online.player_id)] = true
	player.visible = false
	player.set_physics_process(false)
	online.t50_send("board", {"team": my_team()})
	_say("YOU'RE ABOARD — START THE ENGINE WHEN THE TEAM IS IN")

func team_online() -> int:
	var n := 1
	var heroes: Dictionary = online.remote_heroes() if online.has_method("remote_heroes") else {}
	for id in heroes:
		if is_instance_valid(heroes[id]) and int(heroes[id].get("team")) == my_team():
			n += 1
	return n

func can_start_engine() -> bool:
	return state == "boarding" and boarded and (boarded_ids.size() >= team_online() or _board_t >= ENGINE_WAIT)

func start_engine() -> bool:
	if not can_start_engine():
		return false
	online.t50_send("takeoff", {"team": my_team()})
	_takeoff()
	return true

func _takeoff() -> void:
	if state != "boarding":
		return
	state = "flying"
	_fly_t = 0.0
	if not boarded:
		_say("YOUR TEAM TOOK OFF WITHOUT YOU — THE MISSION STILL COUNTS")
	else:
		_say("ENGINES ON — WHEELS UP!")
	state_changed.emit(state)

## Roll south down the taxiway, then climb out over the sea.
func _fly(j: Node3D, t: float) -> void:
	if j == null or t < 0.0:
		return
	var k := clampf(t / FLY_TIME, 0.0, 1.0)
	var base: Vector3 = j.get_meta("start", j.global_position)
	if not j.has_meta("start"):
		j.set_meta("start", base)
	j.global_position = base + Vector3(0, maxf(0.0, k - 0.35) * 160.0, -k * k * 520.0)
	j.rotation = Vector3(-minf(0.25, maxf(0.0, k - 0.35)), PI, 0.0)

func _make_jet(label: String, livery: Color) -> Node3D:
	var j := Node3D.new()
	j.name = "Tier50Jet"
	var scene := get_tree().current_scene if get_tree() != null else null
	(scene if scene != null else self).add_child(j)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.96, 0.98)
	white.metallic = 0.3
	white.roughness = 0.35
	var liv := StandardMaterial3D.new()
	liv.albedo_color = livery
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 1.3
	cap.height = 16.0
	body.mesh = cap
	body.rotation.x = PI * 0.5
	body.position = Vector3(0, 2.2, 0)
	body.material_override = white
	j.add_child(body)
	for side in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(7.0, 0.25, 2.6)
		w.mesh = bm
		w.position = Vector3(side * 4.2, 1.8, 0.5)
		w.material_override = white
		j.add_child(w)
	var fin := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.3, 3.0, 2.4)
	fin.mesh = fm
	fin.position = Vector3(0, 4.2, -6.8)
	fin.material_override = liv
	j.add_child(fin)
	var stripe := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(2.7, 0.35, 13.0)
	stripe.mesh = sm
	stripe.position = Vector3(0, 2.0, 0)
	stripe.material_override = liv
	j.add_child(stripe)
	var lbl := Label3D.new()
	lbl.text = label
	lbl.position = Vector3(0, 6.5, 0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 64
	lbl.outline_size = 12
	lbl.modulate = livery.lightened(0.4)
	j.add_child(lbl)
	j.rotation.y = PI
	return j

func _door(j: Node3D) -> Vector3:
	return j.global_position + j.global_transform.basis.x * 2.4 if j != null else Vector3.INF

func _win() -> void:
	state = "won"
	wins += 1
	_reset_t = RESET_TIME
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null and gs.has_method("register_mission_completion"):
		gs.register_mission_completion(1500)
	online.t50_send("won", {"team": my_team()})
	_say("MISSION COMPLETE — THE PRESIDENT IS SAFE IN THE AIR!  +1500 XP")
	state_changed.emit(state)

func _fail(by: int) -> void:
	if state == "failed" or state == "won":
		return
	state = "failed"
	_reset_t = RESET_TIME
	_say("YOUR PRESIDENT IS DOWN%s — THE TEAM STARTS AGAIN FROM THE BEGINNING" % ("" if by < 0 else " (TEAM %d)" % (by + 1)))
	state_changed.emit(state)

func _restart() -> void:
	for j in [jet, ella_jet]:
		if j != null and is_instance_valid(j):
			j.queue_free()
	jet = null
	ella_jet = null
	player.visible = true
	player.set_physics_process(true)
	player.global_position = start_pos
	_begin()

# ------------------------------------------------------------------ attacking presidents
## Shots and powers hit any other team's president in front of you (30 m, ~40°). Returns true on a hit.
func try_attack(dmg: float) -> bool:
	if _hit_cd > 0.0 or seat.is_empty():
		return false
	var fwd := -player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	for team in presidents:
		if int(team) == my_team():
			continue
		var pr: Dictionary = presidents[team]
		if float(pr["hp"]) <= 0.0:
			continue
		var to: Vector3 = pr["node"].global_position - player.global_position
		to.y = 0.0
		if to.length() > HIT_RANGE or to.length() < 0.01:
			continue
		if fwd.dot(to.normalized()) < 0.76:
			continue
		_hit_cd = 0.22
		online.t50_send("hit", {"team": int(team), "d": dmg, "by": my_team()})
		return true
	return false

## TIME BOMB: next to another team's president while they ride in a car.
func can_plant() -> bool:
	for team in presidents:
		if int(team) == my_team():
			continue
		var pr: Dictionary = presidents[team]
		if bool(pr["car"]) and float(pr["hp"]) > 0.0 and pr["node"].global_position.distance_to(player.global_position) < 6.0:
			return true
	return false

func plant_bomb() -> bool:
	if not can_plant():
		return false
	var p := player.global_position
	var at := Time.get_unix_time_from_system() + BOMB_FUSE
	online.t50_send("bomb", {"p": [p.x, p.y, p.z], "at": at, "by": my_team()})
	_add_bomb(p, at, my_team())
	_say("TIME BOMB SET — 8 SECONDS. GET CLEAR!")
	return true

func _add_bomb(p: Vector3, at: float, by: int) -> void:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	m.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.1, 0.05)
	mat.emission_enabled = true
	mat.emission = Color(1, 0, 0)
	mat.emission_energy_multiplier = 4.0
	m.material_override = mat
	var scene := get_tree().current_scene if get_tree() != null else null
	(scene if scene != null else self).add_child(m)
	m.global_position = p + Vector3(0, 0.4, 0)
	bombs.append({"node": m, "pos": p, "at": at, "by": by})

func _tick_bombs() -> void:
	var now := Time.get_unix_time_from_system()
	for b in bombs.duplicate():
		var node: Node3D = b["node"]
		if is_instance_valid(node):
			node.visible = fmod(now * (2.0 + 4.0 * clampf(1.0 - (float(b["at"]) - now) / BOMB_FUSE, 0.0, 1.0)), 1.0) < 0.6
		if now >= float(b["at"]):
			bombs.erase(b)
			if is_instance_valid(node):
				node.queue_free()
			var sfx := get_node_or_null("/root/BQSfx")
			if sfx != null and sfx.has_method("play_at"):
				sfx.play_at("explosion", b["pos"])
			if is_escort() and owns_president and state == "escort":
				if presidents[my_team()]["node"].global_position.distance_to(b["pos"]) < BOMB_RADIUS:
					_damage(BOMB_DAMAGE, int(b["by"]))

func _damage(d: float, by: int) -> void:
	pres_hp = maxf(0.0, pres_hp - d)
	presidents[my_team()]["hp"] = pres_hp
	_tag(my_team())
	if pres_hp <= 0.0:
		online.t50_send("down", {"team": my_team(), "by": by})
		_fail(by)
	else:
		_send_pres()

# ------------------------------------------------------------------ messages from other phones
func _on_event(kind: String, d: Dictionary) -> void:
	var team := int(d.get("team", -1))
	match kind:
		"pres":
			if team == my_team() and owns_president:
				return
			var pr := _pres(team)
			var p: Array = d.get("p", [0, 0, 0])
			var target := Vector3(float(p[0]), float(p[1]), float(p[2]))
			var n: Node3D = pr["node"]
			n.global_position = target if n.global_position.distance_to(target) > 12.0 else n.global_position.lerp(target, 0.6)
			pr["hp"] = float(d.get("hp", PRES_HP))
			pr["car"] = bool(d.get("car", false))
			n.visible = not pr["car"] and String(d.get("st", "escort")) == "escort"
			if team == my_team():
				pres_hp = pr["hp"]
			_tag(team)
		"hit":
			if team == my_team() and owns_president and state == "escort":
				_damage(float(d.get("d", SHOT_DAMAGE)), int(d.get("by", -1)))
		"bomb":
			var bp: Array = d.get("p", [0, 0, 0])
			var pos := Vector3(float(bp[0]), float(bp[1]), float(bp[2]))
			_add_bomb(pos, float(d.get("at", Time.get_unix_time_from_system() + BOMB_FUSE)), int(d.get("by", -1)))
			if is_escort() and presidents.has(my_team()) and presidents[my_team()]["node"].global_position.distance_to(pos) < BOMB_RADIUS + 4.0:
				_say("⚠ TIME BOMB ON THE PRESIDENT'S CAR — MOVE NOW!", true)
		"down":
			if presidents.has(team):
				presidents[team]["hp"] = 0.0
				presidents[team]["node"].visible = false
			if team == my_team():
				_fail(int(d.get("by", -1)))
			elif int(d.get("by", -2)) == my_team():
				kills += 1
				var gs := get_node_or_null("/root/BQGameState")
				if gs != null and gs.has_method("register_mission_completion"):
					gs.register_mission_completion(600)
				_say("YOUR TEAM TOOK DOWN THE PRESIDENT OF TEAM %d!  +600 XP" % (team + 1), true)
		"boarding":
			if team == my_team() and is_escort():
				_start_boarding()
			elif presidents.has(team):
				presidents[team]["node"].visible = false
		"board":
			if team == my_team():
				boarded_ids[String(d.get("id", ""))] = true
		"takeoff":
			if team == my_team():
				_takeoff()
			else:
				_say("ESCORT TEAM %d TOOK OFF — THEIR PRESIDENT GOT AWAY" % (team + 1))
		"won":
			if team == my_team() and state != "won":
				_win()

func _warnings() -> void:
	var heroes: Dictionary = online.remote_heroes() if online.has_method("remote_heroes") else {}
	for id in heroes:
		var r = heroes[id]
		if is_instance_valid(r) and int(r.get("team")) == my_team() and not _mates.has(id):
			_mates[id] = true
			_say("A TEAMMATE JUST JOINED YOU — TEAM %d IS NOW %d" % [my_team() + 1, team_online()], true)
	if is_escort() and state == "escort" and presidents.has(my_team()):
		var pp: Vector3 = presidents[my_team()]["node"].global_position
		var near := 0
		for id in heroes:
			var r = heroes[id]
			if is_instance_valid(r) and int(r.get("team")) >= T50.PROTECTOR_TEAMS and r.global_position.distance_to(pp) < 90.0:
				near += 1
		if near > 0:
			_say("⚠ %d HUNTER%s CLOSING IN ON YOUR PRESIDENT" % [near, "" if near == 1 else "S"])
	elif not is_escort():
		for team in presidents:
			var pr: Dictionary = presidents[team]
			if float(pr["hp"]) <= 0.0:
				continue
			var ap: Vector3 = pr["node"].global_position
			var d := Vector2(ap.x - AIRPORT.x, ap.z - AIRPORT.z).length()
			if d < 300.0 and not _warned_near.get(team, false):
				_warned_near[team] = true
				_say("ESCORT TEAM %d IS %d m FROM THE AIRPORT — STOP THEM!" % [int(team) + 1, int(d)], true)

# ------------------------------------------------------------------ screen
func _say(text: String, big := false) -> void:
	last_notice = text
	notice.emit(text)
	if _brief != null:
		_brief.text = text
		_brief.modulate.a = 1.0
		var tw := create_tween()
		tw.tween_interval(6.0 if big else 3.5)
		tw.tween_property(_brief, "modulate:a", 0.0, 0.8)

func objective_text() -> String:
	if is_escort():
		match state:
			"escort":
				var gp := gate_pos(int(seat["gate"]))
				var pp: Vector3 = presidents[my_team()]["node"].global_position if presidents.has(my_team()) else player.global_position
				return "★ PRESIDENT %d%%  •  GATE %d: %d m" % [int(pres_hp / PRES_HP * 100.0), int(seat["gate"]), int(Vector2(pp.x - gp.x, pp.z - gp.z).length())]
			"boarding":
				return "BOARD THE JET  •  %d/%d ABOARD" % [boarded_ids.size(), team_online()]
			"flying":
				return "WHEELS UP"
		return ""
	var best := 1e9
	for team in presidents:
		if float(presidents[team]["hp"]) > 0.0:
			best = minf(best, presidents[team]["node"].global_position.distance_to(player.global_position))
	return "● HUNT: NEAREST PRESIDENT %d m" % int(best) if best < 1e8 else "● HUNT: FIND A PRESIDENT — HEAD FOR THE AIRPORT ROADS"

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 55
	add_child(_ui)
	_brief = _label(Vector2(0.5, 0.17), 22, Color(1, 0.9, 0.4))
	_goal = _label(Vector2(0.5, 0.085), 18, Color(0.85, 0.95, 1.0))
	_engine_btn = _button("START ENGINE", Color(0.3, 1.0, 0.5), func(): start_engine())
	_bomb_btn = _button("PLANT BOMB", Color(1.0, 0.3, 0.25), func(): plant_bomb())

func _label(anchor: Vector2, size: int, col: Color) -> Label:
	var l := Label.new()
	l.anchor_left = 0.1
	l.anchor_right = 0.9
	l.anchor_top = anchor.y
	l.anchor_bottom = anchor.y
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.08))
	l.add_theme_constant_override("outline_size", 7)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(l)
	return l

func _button(text: String, col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.anchor_left = 0.5
	b.anchor_right = 0.5
	b.anchor_top = 0.62
	b.anchor_bottom = 0.62
	b.offset_left = -110
	b.offset_right = 110
	b.offset_bottom = 58
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", col)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.05, 0.1, 0.85)
	sb.border_color = col
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(29)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.pressed.connect(cb)
	b.visible = false
	_ui.add_child(b)
	return b

func _update_ui() -> void:
	if _ui == null:
		return
	_goal.text = objective_text()
	_engine_btn.visible = can_start_engine()
	_bomb_btn.visible = can_plant()
