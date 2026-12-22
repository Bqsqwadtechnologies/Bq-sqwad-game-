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
## One phone per escort team runs its president — the HOLDER: whoever has him in their car, or the lowest
## player id when he walks — and tells the arena where he is; hits and bombs from other phones go there.
## The aura stays in hero intros.
## 21 Dec 2026 (owner brief):
##  • ONE DAMAGE TABLE (BQDamage): everyone, the president included, has 100 % life; real shots, powers
##    and guards hit him (he has a hitbox) and take a percent; he goes down fast. Rival heroes, their
##    guards and their cars can be hit too (remote_player.gd), only your own team is safe.
##  • Every player has their OWN CAR and a BODYGUARD DETAIL (scripts/t50_motorcade.gd): one guard rides
##    with you, the extras follow in a black escort car. Ella's car is armoured.
##  • THE PRESIDENT RIDES IN A TEAMMATE'S CAR: get in your car next to him and he walks to the back door
##    and climbs in. BACK DOOR: the hero walks round, opens the back door and pulls him out; he then walks
##    IN THE MIDDLE OF THE TEAM, guards in a ring around him. Another teammate can then take him in theirs.
##  • JOINING MID-MISSION: you start behind your team's convoy and are told to follow — or take your own
##    route; the president still has to make it.

const T50 := preload("res://scripts/live_tier50.gd")
const AIRPORT := Vector3(334.0, 0.0, -330.0)
const TAXI_X := 396.0
const PRES_HP := 100.0          # % life (one damage table, BQDamage life "president")
const SHOT_DAMAGE := 12.0       # % per "hit" from an old client that still sends "d"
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
## Escort finish order tracking & rewards (owner brief 21 Dec)
var finish_place := 0
var presidents_escaped := 0
var presidents_down := 0
var promoted_to_tier49 := false
## Rewards now come from the ladder (BQLadder "50"); kept for old references only.
const ESCORT_REWARDS := {1: 10, 2: 10, 3: 10, 4: 5, 5: 5}
static var _last_fail_pay_ms := -1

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
var _door_btn: Button
var motorcade: BQT50Motorcade
var pres_holder := ""            # player id of the phone that runs our president ("" = lowest id)
var pres_riding := false         # our president is in the holder's car
var pres_car: Node3D             # that car (holder phone only)
var follow_hint := false         # joined mid-mission behind the convoy
var pvp_downs := 0
var _claim_cd := 0.0
var _late_t := 0.0
var _busy := false               # BACK DOOR / boarding animation running
## HARD MODE (owner 22 Dec): the Red Viper Syndicate army (scripts/t50_syndicate.gd).
var syndicate: BQT50Syndicate
var _viper_dmg := 0.0
var _viper_t := 0.0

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
	# real shots and powers land on the president's hitbox now (BQT50President) — no cone attack
	if DisplayServer.get_name() != "headless":
		_build_ui()
	show_story_card()
	_begin()
	syndicate = BQT50Syndicate.new()
	syndicate.name = "RedViperSyndicate"
	add_child(syndicate)
	syndicate.setup(self)
	_start_motorcade.call_deferred()

func _start_motorcade() -> void:
	if player == null or not is_instance_valid(player) or player.get_node_or_null("T50Motorcade") != null:
		return
	motorcade = BQT50Motorcade.new()
	motorcade.name = "T50Motorcade"
	player.add_child(motorcade)
	motorcade.setup(player, my_team(), _hero(), 2, true)
	var ci := player.get_node_or_null("CityInteract")
	if ci != null and ci.has_signal("car_entered"):
		ci.car_entered.connect(_on_car_entered)

func _hero() -> String:
	var cs := player.get_node_or_null("CharacterSystem")
	return String(cs.get_active_character().get("id", "ziking")) if cs != null and cs.has_method("get_active_character") else "ziking"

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
		_unseat_president()
		pr["node"].health = PRES_HP
		pr["node"].defeated_state = false
		pr["node"].visible = true
		pr["node"].global_position = start_pos + Vector3(1.5, 0, 1.5)
	_say(T50.briefing(seat), true)
	state_changed.emit(state)

# ------------------------------------------------------------------ presidents
func _pres(team: int) -> Dictionary:
	if presidents.has(team) and is_instance_valid(presidents[team]["node"]):
		return presidents[team]
	var n := BQT50President.new()
	var scene := get_tree().current_scene if get_tree() != null else null
	(scene if scene != null else self).add_child(n)
	n.setup(team, team == my_team())
	n.on_hit = func(pct: float, _kind: String): _on_pres_hit(team, pct)
	presidents[team] = {"node": n, "hp": PRES_HP, "car": false, "seen": 0.0}
	_tag(team)
	return presidents[team]

func _tag(team: int) -> void:
	var pr: Dictionary = presidents[team]
	var n: BQT50President = pr["node"]
	var mine := team == my_team()
	n.health = float(pr["hp"])
	n.set_mine(mine)
	n.set_label("★ %s PRESIDENT  %d%%" % ["YOUR" if mine else "TEAM %d" % (team + 1), int(round(100.0 * float(pr["hp"]) / PRES_HP))])

## The escort phone that runs this team's president: the HOLDER (he's in their car / they took him),
## else the lowest player id of that team on screen.
func _owner_of(team: int) -> String:
	var heroes: Dictionary = online.remote_heroes() if online.has_method("remote_heroes") else {}
	if team == my_team() and pres_holder != "":
		if pres_holder == String(online.player_id) or (heroes.has(pres_holder) and is_instance_valid(heroes[pres_holder])):
			return pres_holder
		pres_holder = ""   # the holder left the game: back to the lowest id
	var best := String(online.player_id) if team == my_team() else ""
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
	_claim_cd = maxf(0.0, _claim_cd - delta)
	if syndicate != null:
		syndicate.step(delta)
		_viper_pressure(delta)
	_late_join_check(delta)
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
				_run_president(pr, n, delta)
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

## The Syndicate's gunmen near our president wear his life down (holder phone only, sent twice a second).
func _viper_pressure(delta: float) -> void:
	if not is_escort() or not owns_president or (state != "escort" and state != "boarding"):
		_viper_dmg = 0.0
		return
	var pr: Dictionary = presidents.get(my_team(), {})
	if pr.is_empty() or not is_instance_valid(pr["node"]):
		return
	_viper_dmg += syndicate.pressure_on(pr["node"].global_position, bool(pr.get("car", false))) * delta
	_viper_t -= delta
	if _viper_t <= 0.0:
		_viper_t = 0.5
		if _viper_dmg > 0.0:
			var d := _viper_dmg
			_viper_dmg = 0.0
			_damage(d, -1)

func _ground_hit(at: Vector3, from_h := 40.0) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * from_h, at + Vector3.DOWN * 30.0)
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else Vector3(at.x, 0.0, at.z)

func _free_spot(near: Vector3, max_r := 12.0) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 2.0, 1.6)
	for r in [0.0, 3.0, 6.0, max_r]:
		for k in 8:
			var a := TAU * float(k) / 8.0
			var p := _ground_hit(near + Vector3(cos(a) * r, 0, sin(a) * r), 3.0)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.transform = Transform3D(Basis(), p + Vector3.UP * 1.2)
			if space.intersect_shape(q, 1).is_empty():
				return p
			if r == 0.0:
				break
	return _ground_hit(near)

func _send_pres() -> void:
	var pr: Dictionary = presidents[my_team()]
	var p: Vector3 = pr["node"].global_position
	online.t50_send("pres", {"team": my_team(), "p": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "hp": snappedf(pres_hp, 0.1), "car": bool(pr["car"]), "st": state, "hold": String(online.player_id)})

# ------------------------------------------------------------------ the president with the team
## Holder phone: in my car he sits in the back; on foot he walks IN THE MIDDLE OF THE TEAM (the centre of
## everyone in my team within 40 m) and my guards form their ring around him.
func _run_president(pr: Dictionary, n: BQT50President, delta: float) -> void:
	if _busy:
		return
	if pres_riding and pres_car != null and is_instance_valid(pres_car):
		n.global_position = (pres_car as BQCityCar).seat_point_i(3) if pres_car is BQCityCar else pres_car.global_position
		pr["car"] = true
		if motorcade != null:
			motorcade.center_override = null
		return
	if pres_riding:
		_unseat_president()   # the car is gone
	pr["car"] = false
	# I'm in a car right next to him: he gets in (the holder takes him)
	var ci := player.get_node_or_null("CityInteract")
	var my_car = ci.get("in_car") if ci != null else null
	if my_car != null and is_instance_valid(my_car) and my_car.global_position.distance_to(n.global_position) < 10.0:
		_board_president(my_car)
		return
	var target := team_centre()
	if player.get("in_vehicle") == true and (my_car == null or my_car.global_position.distance_to(n.global_position) >= 10.0):
		target = player.global_position   # holder drove off without him (e.g. a helicopter): keep up
	if n.global_position.distance_to(target) > 30.0:
		n.global_position = target
	else:
		var d := n.global_position.distance_to(target)
		n.global_position = n.global_position.move_toward(target, (6.5 if d > 5.0 else 2.4) * delta)
	n.global_position.y = player.global_position.y
	if motorcade != null:
		motorcade.center_override = n

## The middle of my team: me + every teammate within 40 m, a step behind the front.
func team_centre() -> Vector3:
	var sum := player.global_position
	var count := 1
	var heroes: Dictionary = online.remote_heroes() if online.has_method("remote_heroes") else {}
	for id in heroes:
		var r = heroes[id]
		if is_instance_valid(r) and int(r.get("team")) == my_team() and not bool(r.get("in_car")) \
				and (r as Node3D).global_position.distance_to(player.global_position) < 40.0:
			sum += (r as Node3D).global_position
			count += 1
	var c := sum / float(count)
	if count == 1:
		var fwd := player.global_transform.basis.z
		fwd.y = 0.0
		c -= fwd.normalized() * 1.8   # alone: he walks just behind you
	return c

func _on_car_entered(car: Node3D, _seat: int) -> void:
	if not is_escort() or state != "escort" or not presidents.has(my_team()):
		return
	var n: Node3D = presidents[my_team()]["node"]
	if pres_riding or not n.visible or n.global_position.distance_to(car.global_position) > 10.0:
		return
	if owns_president:
		_board_president(car)
	elif _claim_cd <= 0.0:
		# a teammate takes over: he comes to MY car; my phone runs him from now on
		_claim_cd = 3.0
		pres_holder = String(online.player_id)
		online.t50_send("hold", {"team": my_team(), "holder": pres_holder})
		owns_president = true
		_board_president(car)

## He walks to the back door, it opens, he climbs in, it shuts.
func _board_president(car: Node3D) -> void:
	if _busy or pres_riding or not presidents.has(my_team()):
		return
	var n: BQT50President = presidents[my_team()]["node"]
	var c := car as BQCityCar
	pres_holder = String(online.player_id)
	pres_riding = true
	pres_car = car
	if c != null:
		var seat_i := 3 if not c.seat_taken(3) else (2 if not c.seat_taken(2) else 3)
		c.take_seat(seat_i, n)
		if not c.wrecked.is_connected(_on_pres_car_wrecked):
			c.wrecked.connect(_on_pres_car_wrecked)
		_busy = true
		var door := c.door_point_i(seat_i)
		var tw := n.create_tween()
		tw.tween_property(n, "global_position", Vector3(door.x, n.global_position.y, door.z), clampf(n.global_position.distance_to(door) / 3.0, 0.2, 1.6))
		tw.tween_callback(func(): c.swing_door(true, 0.3))
		tw.tween_interval(0.35)
		tw.tween_property(n, "global_position", c.seat_point_i(seat_i), 0.4)
		tw.tween_callback(func():
			n.set_riding(true)
			c.swing_door(false)
			_busy = false)
	else:
		n.set_riding(true)
	presidents[my_team()]["car"] = true
	if motorcade != null:
		motorcade.center_override = null
	_say("THE PRESIDENT IS IN YOUR CAR — BACK DOOR lets him out")
	_send_pres()

## BACK DOOR: the hero walks round to the back door, opens it and pulls the president out; he then walks
## in the middle of the team. Works from the driver's seat (you step out first) or standing by the car.
func can_back_door() -> bool:
	if not (is_escort() and state == "escort" and owns_president and pres_riding) or _busy:
		return false
	if pres_car == null or not is_instance_valid(pres_car):
		return false
	var ci := player.get_node_or_null("CityInteract")
	var in_this = ci != null and ci.get("in_car") == pres_car
	if in_this:
		return absf(float(pres_car.get("speed"))) < 2.0
	return player.global_position.distance_to(pres_car.global_position) < 6.0

func back_door() -> bool:
	if not can_back_door():
		return false
	var c := pres_car as BQCityCar
	var n: BQT50President = presidents[my_team()]["node"]
	var ci := player.get_node_or_null("CityInteract")
	if ci != null and ci.get("in_car") == pres_car and ci.has_method("exit_car"):
		ci.exit_car()
	_busy = true
	var seat_i := c.seat_of(n) if c != null else 3
	if seat_i < 0:
		seat_i = 3
	var door := c.door_point_i(seat_i) if c != null else pres_car.global_position + Vector3(2, 0, 0)
	var stand := door + (door - pres_car.global_position).normalized() * 0.6
	stand.y = player.global_position.y
	var pres_anim := player.get_node_or_null("CharacterPresentation")
	player.set_physics_process(false)
	var tw := player.create_tween()
	tw.tween_property(player, "global_position", stand, clampf(player.global_position.distance_to(stand) / 3.2, 0.2, 1.4))
	tw.parallel().tween_property(player, "rotation:y", atan2(pres_car.global_position.x - stand.x, pres_car.global_position.z - stand.z), 0.3)
	tw.tween_callback(func():
		if pres_anim != null and pres_anim.has_method("play_action_animation"):
			pres_anim.play_action_animation("car_exit")   # reach for the handle
		if c != null:
			c.swing_door(true, 0.35))
	tw.tween_interval(0.45)
	tw.tween_callback(func():
		n.set_riding(false)
		n.global_position = c.seat_point_i(seat_i) if c != null else door
		n.act("walk", 0.9))
	tw.tween_property(n, "global_position", Vector3(door.x, player.global_position.y, door.z) + (door - pres_car.global_position).normalized() * 1.2, 0.8)
	tw.tween_callback(func():
		if c != null:
			c.swing_door(false)
			c.leave_seat(n)
		player.set_physics_process(true)
		_unseat_president()
		_busy = false
		_say("THE PRESIDENT IS OUT — HE WALKS IN THE MIDDLE OF THE TEAM"))
	return true

func _unseat_president() -> void:
	if pres_car != null and is_instance_valid(pres_car) and pres_car is BQCityCar:
		var c := pres_car as BQCityCar
		if c.wrecked.is_connected(_on_pres_car_wrecked):
			c.wrecked.disconnect(_on_pres_car_wrecked)
		if presidents.has(my_team()):
			c.leave_seat(presidents[my_team()]["node"])
	pres_riding = false
	pres_car = null
	if presidents.has(my_team()):
		var n: BQT50President = presidents[my_team()]["node"]
		n.set_riding(false)
		presidents[my_team()]["car"] = false

## His car was shot to pieces: he is thrown out and the blast hurts him.
func _on_pres_car_wrecked(car: Node3D) -> void:
	if car != pres_car:
		return
	var n: BQT50President = presidents[my_team()]["node"]
	_unseat_president()
	n.global_position = (car as BQCityCar).door_point_i(3) if car is BQCityCar else car.global_position
	_say("⚠ THE PRESIDENT'S CAR IS WRECKED — GET HIM COVERED!", true)
	_damage(float(BQDamage.table()["car_wreck_blast_pct"]), -1)

## Joined while the team is already on the move: start behind the convoy and follow it.
func _late_join_check(delta: float) -> void:
	if follow_hint or not is_escort() or state != "escort":
		return
	_late_t += delta
	if _late_t > 8.0:
		follow_hint = true   # nobody far away: the team starts together
		return
	if player.global_position.distance_to(start_pos) > 5.0:
		return
	var heroes: Dictionary = online.remote_heroes() if online.has_method("remote_heroes") else {}
	var lead: Node3D = null
	for id in heroes:
		var r = heroes[id]
		if is_instance_valid(r) and int(r.get("team")) == my_team() and (r as Node3D).global_position.distance_to(start_pos) > 40.0:
			if lead == null or String(id) == pres_holder:
				lead = r
	if lead == null:
		return
	follow_hint = true
	for id in heroes:
		_mates[id] = true   # already on the team: no "teammate joined" over the follow order
	var back := Vector3(sin(lead.rotation.y), 0.0, cos(lead.rotation.y))
	player.global_position = lead.global_position - back * 14.0 + Vector3(0, 0.5, 0)
	player.rotation.y = lead.rotation.y
	if motorcade != null and motorcade.own_car != null:
		motorcade.own_car.global_position = player.global_position + player.global_transform.basis.x.normalized() * 4.0 - Vector3(0, 0.5, 0)
		motorcade.own_car.rotation.y = lead.rotation.y
	_say("YOUR TEAM IS ALREADY ON THE MOVE — YOU'RE BEHIND THE CONVOY. FOLLOW THEM, OR TAKE YOUR OWN ROUTE: THE PRESIDENT MUST MAKE IT", true)

func convoy_lead() -> Node3D:
	var heroes: Dictionary = online.remote_heroes() if online.has_method("remote_heroes") else {}
	if pres_holder != "" and heroes.has(pres_holder) and is_instance_valid(heroes[pres_holder]):
		return heroes[pres_holder]
	if presidents.has(my_team()):
		return presidents[my_team()]["node"]
	return null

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
	presidents_escaped += 1
	finish_place = mini(5, presidents_escaped)
	# LADDER (scripts/bq_ladder.gd): escort places 1-3 promoted to Tier 49, later places stay. Small BQ Credits
	# (owner 22 Dec: Tier 50 = 10), more BQ Coins + XP.
	var gs := get_node_or_null("/root/BQGameState")
	var got := BQLadder.apply(gs, 50, "promoted" if finish_place <= int(BQLadder.rules(50).get("promote", 3)) else "stay")
	if String(got["result"]) == "promoted":
		promoted_to_tier49 = true
	online.t50_send("won", {"team": my_team(), "place": finish_place})
	_say("MISSION COMPLETE — PRESIDENT SAFE!  %s" % BQLadder.describe(50, finish_place, got), true)
	BQTierResults.for_tier(self, 50, "PROTECT THE PRESIDENT", "PRESIDENT SAFE — WHEELS UP!", true, got, _t50_rows())
	state_changed.emit(state)

func _fail(by: int) -> void:
	if state == "failed" or state == "won":
		return
	state = "failed"
	_reset_t = RESET_TIME
	# small consolation (at most once every 10 min, so dying on purpose can't farm it)
	var now := Time.get_ticks_msec()
	if _last_fail_pay_ms < 0 or now - _last_fail_pay_ms > 600000:
		_last_fail_pay_ms = now
		var paid := BQLadder.apply(get_node_or_null("/root/BQGameState"), 50, "relegated")
		BQTierResults.for_tier(self, 50, "PROTECT THE PRESIDENT", "PRESIDENT DOWN", false, paid, _t50_rows())
	else:
		BQTierResults.for_tier(self, 50, "PROTECT THE PRESIDENT", "PRESIDENT DOWN", false, {}, _t50_rows())
	_say("YOUR PRESIDENT IS DOWN%s — THE TEAM STARTS AGAIN FROM THE BEGINNING" % ("" if by < 0 else " (TEAM %d)" % (by + 1)))
	state_changed.emit(state)

func _t50_rows() -> Array:
	var rows := [["Side", "ESCORT" if is_escort() else "HUNTER"], ["Presidents escaped", presidents_escaped], ["Presidents down", presidents_down]]
	if is_escort():
		rows.append(["President life", "%d%%" % int(pres_hp / PRES_HP * 100.0)])
	if syndicate != null:
		rows.append(["Red Viper kills", syndicate.kills])
		rows.append(["Road blocks cleared", "%d / %d" % [syndicate.cleared(), syndicate.ambushes.size()]])
	return rows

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
	if syndicate != null:
		syndicate.reset()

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
			if sfx != null and sfx.has_method("play"):
				sfx.play("explosion", b["pos"])
			# every phone blows up its own cars in the blast; the holder phone hurts the president
			if motorcade != null:
				for car in [motorcade.own_car, motorcade.escort_car]:
					if car != null and is_instance_valid(car) and car.global_position.distance_to(b["pos"]) < BOMB_RADIUS:
						car.take_body_damage(1, "bomb")
			if is_escort() and owns_president and state == "escort":
				if presidents[my_team()]["node"].global_position.distance_to(b["pos"]) < BOMB_RADIUS:
					_damage(BQDamage.bomb_percent("president"), int(b["by"]))

## A hit on a president's hitbox here: my own team's (holder) is applied, any other is sent to its phone.
func _on_pres_hit(team: int, pct: float) -> void:
	if team == my_team():
		if owns_president and state == "escort":
			_damage(pct, -1)
		return
	if float(presidents[team]["hp"]) <= 0.0:
		return
	presidents[team]["hp"] = maxf(0.0, float(presidents[team]["hp"]) - pct)   # shown now, confirmed by "pres"
	_tag(team)
	online.t50_send("hit", {"team": team, "pct": snappedf(pct, 0.01), "by": my_team()})

func _damage(d: float, by: int) -> void:
	if state != "escort" and state != "boarding":
		return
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
			pr["hp"] = minf(PRES_HP, float(d.get("hp", PRES_HP)))
			pr["car"] = bool(d.get("car", false))
			(pr["node"] as BQT50President).riding = pr["car"]
			if team == my_team() and String(d.get("hold", "")) != "":
				pres_holder = String(d.get("hold", ""))
			n.visible = not pr["car"] and String(d.get("st", "escort")) == "escort"
			if team == my_team():
				pres_hp = pr["hp"]
			_tag(team)
		"hit":
			if team == my_team() and owns_president and state == "escort":
				_damage(float(d.get("pct", d.get("d", SHOT_DAMAGE))), int(d.get("by", -1)))
		"hold":
			if team == my_team():
				var was_mine := owns_president
				pres_holder = String(d.get("holder", ""))
				if was_mine and pres_holder != String(online.player_id):
					_unseat_president()   # a teammate took him: their phone runs him now
					owns_president = false
		"phit", "chit", "ghit", "pctl", "pdown":
			_on_pvp(kind, d)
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
				presidents_down += 1
				# first rival president down = promoted (ladder Tier 50 reward, once); every further one = +25 BQ Coins
				var gs := get_node_or_null("/root/BQGameState")
				if not promoted_to_tier49:
					promoted_to_tier49 = true
					var got := BQLadder.apply(gs, 50, "promoted")
					_say("YOUR TEAM ELIMINATED PRESIDENT OF TEAM %d!  %s" % [team + 1, BQLadder.describe(50, 1, got)], true)
				else:
					if gs != null and gs.has_method("add_coins"):
						gs.add_coins(25)
					_say("YOUR TEAM ELIMINATED PRESIDENT OF TEAM %d!  +25 BQ COINS" % (team + 1), true)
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
				presidents_escaped += 1
				_say("ESCORT TEAM %d TOOK OFF — THEIR PRESIDENT ESCAPED! (ESCAPED: %d/5)" % [team + 1, presidents_escaped], true)
		"won":
			if team == my_team() and state != "won":
				_win()

# ------------------------------------------------------------------ hero vs hero (Tier 50 PvP)
## Hits other phones landed on me, my car or my guards (percent of life, one damage table).
func _on_pvp(kind: String, d: Dictionary) -> void:
	var by := int(d.get("by", -1))
	if kind == "pdown":
		if by == my_team():
			pvp_downs += 1
			var gs := get_node_or_null("/root/BQGameState")
			if gs != null and gs.has_method("register_mission_completion"):
				gs.register_mission_completion(150)
			_say("RIVAL DOWN  +150 XP")
		return
	if String(d.get("to", "")) != String(online.player_id):
		return
	if by >= 0 and by == my_team():
		return   # teammates never hurt each other
	var pct := float(d.get("pct", 0.0))
	match kind:
		"phit":
			if player.get("in_vehicle") == true:
				return   # I'm in a car: the car body takes it ("chit")
			var was := float(player.get("health")) > 0.0 if player.get("health") != null else true
			if player.get("health") != null:
				BQDamage.apply_percent(player, pct)
			else:
				player.set_meta("t50_hp", float(player.get_meta("t50_hp", 100.0)) - pct)
			if was and player.get("health") != null and int(player.get("health")) <= 0:
				online.t50_send("pdown", {"by": by})
		"chit":
			var ci := player.get_node_or_null("CityInteract")
			var car = ci.get("in_car") if ci != null else null
			if car == null and motorcade != null:
				car = motorcade.own_car
			if car != null and is_instance_valid(car) and car.has_method("apply_body_percent"):
				car.apply_body_percent(pct)
		"ghit":
			if motorcade != null:
				motorcade.hit_guard(int(d.get("i", 0)), pct)
		"pctl":
			if player.get("in_vehicle") != true and player.is_physics_processing():
				player.set_physics_process(false)
				_say("FROZEN BY A RIVAL'S CONTROL!")
				get_tree().create_timer(clampf(float(d.get("t", 1.0)), 0.3, 1.5)).timeout.connect(func():
					if is_instance_valid(player) and player.get("in_vehicle") != true:
						player.set_physics_process(true))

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
				var lead := convoy_lead()
				if not owns_president and lead != null and lead.global_position.distance_to(player.global_position) > 25.0:
					return "★ FOLLOW THE CONVOY: %d m  •  PRESIDENT %d%%" % [int(lead.global_position.distance_to(player.global_position)), int(pres_hp)]
				var gp := gate_pos(int(seat["gate"]))
				var pp: Vector3 = presidents[my_team()]["node"].global_position if presidents.has(my_team()) else player.global_position
				var vip := ""
				if syndicate != null:
					vip = "  •  ☠ ROADBLOCKS %d/%d  •  VIPERS NEAR %d" % [syndicate.cleared(), syndicate.ambushes.size(), syndicate.threats_near(pp)]
				return "★ PRESIDENT %d%%  •  GATE %d: %d m%s" % [int(pres_hp / PRES_HP * 100.0), int(seat["gate"]), int(Vector2(pp.x - gp.x, pp.z - gp.z).length()), vip]
			"boarding":
				return "BOARD THE JET  •  %d/%d ABOARD" % [boarded_ids.size(), team_online()]
			"flying":
				return "WHEELS UP"
		return ""
	var best := 1e9
	for team in presidents:
		if float(presidents[team]["hp"]) > 0.0:
			best = minf(best, presidents[team]["node"].global_position.distance_to(player.global_position))
	var in_city := maxi(0, 5 - presidents_escaped - presidents_down)
	return "● HUNT: IN CITY %d | ESCAPED %d • NEAREST %d m" % [in_city, presidents_escaped, int(best)] if best < 1e8 else "● HUNT: IN CITY %d | ESCAPED %d" % [in_city, presidents_escaped]

## TIER 50 STORY CARD: shown once when you enter the mode — who you are, what happened, what to do.
## Tap anywhere (or wait 10 s) to start. It sits in "bq_modal", so the fire / move buttons under it don't fire.
var story_card: CanvasLayer
func story_title() -> String:
	return "PROTECT THE PRESIDENT" if is_escort() else "HUNT THE PRESIDENT"

func story_text() -> String:
	var gate := int(seat.get("gate", 1))
	if is_escort():
		return ("Landly City, tonight. The RED VIPER SYNDICATE has put a price on your President's head: their army holds "
			+ "road blocks across the city, hit squads hunt your convoy and gunmen ring the airport. Ten hunter squads are "
			+ "already in the streets too.\n\nYour squad is his only protection. Get him into a team car, drive the convoy to "
			+ "Landly Airport GATE %d and get him aboard the jet. Use the BACK DOOR to pull him out and walk him in the "
			+ "middle of the team. Your bodyguards ride with you; extras follow in the black escort car.\n\n"
			+ "If he goes down, the whole team starts again.") % gate
	return ("Landly City, tonight. The President is crossing the city to the airport with five escort squads and their "
		+ "bodyguards.\n\nYou are a hunter squad. Find a convoy, shoot the cars, plant a time bomb, take the President "
		+ "down before his jet leaves. Escorts, other hunter squads and the Red Viper army will shoot back — only your own team is safe.")

func show_story_card() -> void:
	if story_card != null:
		return
	story_card = CanvasLayer.new()
	story_card.name = "T50StoryCard"
	story_card.layer = 70
	add_child(story_card)
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.02, 0.05, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_to_group("bq_modal")
	story_card.add_child(bg)
	var col := Color(0.4, 0.85, 1.0) if is_escort() else Color(1.0, 0.35, 0.3)
	var box := VBoxContainer.new()
	box.anchor_left = 0.08
	box.anchor_right = 0.92
	box.anchor_top = 0.14
	box.anchor_bottom = 0.9
	box.add_theme_constant_override("separation", 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(box)
	var tier := Label.new()
	tier.text = "★ TIER 50 · TEAM %d · %s" % [my_team(), "ESCORT" if is_escort() else "HUNTER"]
	tier.add_theme_font_size_override("font_size", 20)
	tier.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
	tier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tier)
	var title := Label.new()
	title.text = story_title()
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", col)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var body := Label.new()
	body.text = story_text()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 22)
	body.add_theme_color_override("font_color", Color(0.9, 0.94, 1.0))
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(body)
	var tap := Label.new()
	tap.text = "TAP TO START"
	tap.add_theme_font_size_override("font_size", 24)
	tap.add_theme_color_override("font_color", col)
	tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tap)
	bg.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(bg, "modulate:a", 1.0, 0.4)
	tw.parallel().tween_property(title, "scale", Vector2.ONE, 0.5).from(Vector2(1.15, 1.15))
	var pulse := create_tween().set_loops(20)
	pulse.tween_property(tap, "modulate:a", 0.35, 0.6)
	pulse.tween_property(tap, "modulate:a", 1.0, 0.6)
	bg.gui_input.connect(func(e: InputEvent):
		if (e is InputEventScreenTouch or e is InputEventMouseButton) and e.pressed:
			close_story_card())
	get_tree().create_timer(10.0).timeout.connect(close_story_card)

func close_story_card() -> void:
	if story_card == null or not is_instance_valid(story_card):
		return
	var c := story_card
	story_card = null
	for n in c.get_children():
		n.remove_from_group("bq_modal")
	var tw := c.create_tween()
	tw.tween_property(c.get_child(0), "modulate:a", 0.0, 0.3)
	tw.tween_callback(c.queue_free)

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 55
	add_child(_ui)
	_brief = _label(Vector2(0.5, 0.17), 22, Color(1, 0.9, 0.4))
	_goal = _label(Vector2(0.5, 0.085), 18, Color(0.85, 0.95, 1.0))
	_engine_btn = _button("START ENGINE", Color(0.3, 1.0, 0.5), func(): start_engine())
	_bomb_btn = _button("PLANT BOMB", Color(1.0, 0.3, 0.25), func(): plant_bomb())
	_door_btn = _button("🚪 BACK DOOR", Color(0.45, 0.85, 1.0), func(): back_door())
	_door_btn.anchor_top = 0.72
	_door_btn.anchor_bottom = 0.72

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
	_door_btn.visible = can_back_door()
