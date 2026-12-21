extends Node
class_name BQT50Motorcade
## TIER 50: YOUR OWN CAR + YOUR BODYGUARD DETAIL (owner brief, 21 Dec 2026).
##  - Every player gets their OWN car at the start ("each character should enter a separate car").
##    Ella's is a black armoured SUV.
##  - Every player has a detail of bodyguards (Ella keeps the guards she hired; if she hired none she
##    gets the Tier 50 detail too). ONE guard rides with you; the EXTRA guards pull up in a BLACK ESCORT
##    CAR right away and escort you, following your car.
##  - Guards shoot for real on both sides (hunters' guards too): BQTeams.bullet + the one damage table
##    (BQDamage, attacker "bodyguard"). On foot they walk in a ring around you — or around the PRESIDENT,
##    who walks in the middle of the team. From a car they shoot out of the window.
##  - Hunters' gunfire damages escort cars (BQCityCar.take_body_damage); a wrecked escort car drops its
##    guards on foot.
## Everything stays on this phone; online_session sends the guards and the cars so other phones see them.

const GUARD_SCRIPT := preload("res://scripts/ella_guard.gd")
const PEOPLE := "res://assets/world/landly_city/models/people/"
const VEHICLES := "res://assets/world/landly_city/models/vehicles/"
const GUARD_MODELS := ["bodyguard_01", "bodyguard_04", "bodyguard_02", "bodyguard_05"]
const OWN_CAR := {
	"ella": ["luxury_suv", "ELLA ONE • ARMOURED"], "ziking": ["suv", "ZIKING'S SUV"],
	"star": ["supercar", "STAR'S SUPERCAR"], "ep": ["ev_sedan", "EP'S EV"], "goodshina": ["grand_coupe", "GOODSHINA'S COUPE"],
}
const ESCORT_MODEL := "police_suv"
const RING := [Vector3(-1.6, 0, 1.4), Vector3(1.6, 0, 1.4), Vector3(-1.8, 0, -1.6), Vector3(1.8, 0, -1.6)]
const GUARD_RANGE := 34.0
const SHOT_RATE := 0.75
const GUARD_SHOT := 18          # base hit (BQDamage "bodyguard_shot"): ~7 % of a hero, 13 % of a president

var player: Node3D
var interact: Node
var team := -1
var hero := ""
var own_car: BQCityCar
var escort_car: BQCityCar
var guards: Array = []          # BQEllaGuard — the Tier 50 detail
var riding: Dictionary = {}     # guard -> seat in own_car
var in_escort: Array = []       # guards riding in the escort car
var center_override: Node3D     # the president: the ring forms around him when he walks with us
var shots := 0                  # tests / HUD
var _trail: Array = []
var _follow_t := 0.0
var _abil: Node
var _car_in: BQCityCar          # the car I'm in (from CityInteract's car_entered / car_left)

func setup(p: Node3D, t: int, hero_id: String, guard_count := 2, spawn_cars := true) -> void:
	player = p
	team = t
	hero = hero_id
	interact = p.get_node_or_null("CityInteract")
	_abil = p.get_node_or_null("AbilitySystem")
	if interact != null and interact.has_signal("car_entered"):
		interact.car_entered.connect(_on_entered)
		interact.car_left.connect(_on_left)
	if spawn_cars:
		spawn_own_car()
	var hired := 0
	var ent := p.get_node_or_null("EllaEntourage")
	if ent != null and ent.has_method("active_guards"):
		hired = ent.active_guards().size()
	for i in (guard_count if hired == 0 else 0):
		_spawn_guard(i)

func _scene() -> Node:
	return player.get_tree().current_scene if player != null and player.is_inside_tree() else self

func _car(model_id: String, label: String) -> BQCityCar:
	var path := VEHICLES + model_id + ".glb"
	if not ResourceLoader.exists(path):
		path = VEHICLES + "suv.glb"
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var car := BQCityCar.new()
	car.name = "T50Car_" + label.replace(" ", "_").replace("'", "").replace("•", "")
	_scene().add_child(car)
	car.setup(packed, label, "own", 0)
	car.set_meta("t50_team", team)
	car.set_meta("model_id", model_id)
	return car

## Your own car, parked 4 m to your right, facing the way you face.
func spawn_own_car() -> BQCityCar:
	var spec: Array = OWN_CAR.get(hero, ["suv", "YOUR CAR"])
	own_car = _car(String(spec[0]), String(spec[1]))
	if own_car == null:
		return null
	own_car.armoured = hero == "ella"
	if hero == "ella":
		_paint_black(own_car)
	var b := player.global_transform.basis
	own_car.global_position = player.global_position + b.x.normalized() * 4.0
	own_car.global_position.y = player.global_position.y
	own_car.rotation.y = player.rotation.y
	if interact != null and interact.get("cars") is Array and not interact.cars.has(own_car):
		interact.cars.append(own_car)
	return own_car

func _paint_black(car: BQCityCar) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.03, 0.035)
	m.metallic = 0.7
	m.roughness = 0.25
	for mi in car.model.find_children("*body*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m

func _spawn_guard(i: int) -> BQEllaGuard:
	var packed := load(PEOPLE + GUARD_MODELS[i % GUARD_MODELS.size()] + ".glb") as PackedScene
	if packed == null:
		return null
	var g: BQEllaGuard = GUARD_SCRIPT.new()
	g.name = "T50Guard_%d" % (i + 1)
	g.setup(packed, i)
	g.set_meta("t50_team", team)
	_scene().add_child(g)
	g.global_position = _ring_point(i)
	guards.append(g)
	g.crack_gun.call_deferred()
	return g

func _center() -> Node3D:
	return center_override if center_override != null and is_instance_valid(center_override) and center_override.visible else player

func _ring_point(i: int) -> Vector3:
	var c := _center()
	var b := player.global_transform.basis
	var off: Vector3 = RING[i % RING.size()]
	var p := c.global_position + b.x.normalized() * off.x + b.z.normalized() * off.z
	p.y = player.global_position.y
	return p

# ---------------------------------------------------------------- cars
func _on_entered(car: Node3D, _seat: int) -> void:
	var c := car as BQCityCar
	if c == null:
		return
	_car_in = c
	c.set_meta("t50_team", team)
	var alive := guards.filter(func(g): return is_instance_valid(g) and not g.defeated_state)
	if alive.is_empty():
		return
	# ONE guard rides with you (front seat if you drive, else a free seat)
	var first: BQEllaGuard = alive[0]
	var s := c.free_seat(1)
	if s >= 0:
		_board(first, c, s)
	# the EXTRA guards pull up in a black escort car and follow you
	var extra := alive.slice(1)
	if extra.is_empty():
		return
	if escort_car == null or not is_instance_valid(escort_car) or escort_car.is_wrecked:
		escort_car = _car(ESCORT_MODEL, "ESCORT")
		if escort_car == null:
			return
		_paint_black(escort_car)
		escort_car.armoured = true
		escort_car.global_position = c.global_position - c.forward() * 10.0
		escort_car.rotation.y = c.rotation.y
		escort_car.wrecked.connect(func(_x): _escort_bail_out())
	for g in extra:
		in_escort.append(g)
		g.role = "ride"
		g.visible = false
	_say("Guards: \"Escort car is up — we're right behind you.\"")

func _board(g: BQEllaGuard, c: BQCityCar, s: int) -> void:
	c.take_seat(s, g)
	riding[g] = s
	g.role = "ride"
	g.play("sit_ride" if g.anim != null and g.anim.has_animation("sit_ride") else "sit")

func _on_left(car: Node3D, _seat: int) -> void:
	var c := car as BQCityCar
	_car_in = null
	for g in riding.keys():
		if is_instance_valid(g):
			if c != null:
				c.leave_seat(g)
				g.global_position = c.door_point_i(int(riding[g]))
			g.role = "follow"
			g.visible = true
	riding.clear()
	_escort_bail_out()

func _escort_bail_out() -> void:
	for i in in_escort.size():
		var g: BQEllaGuard = in_escort[i]
		if not is_instance_valid(g):
			continue
		g.visible = true
		g.role = "follow"
		if escort_car != null and is_instance_valid(escort_car):
			g.global_position = escort_car.door_point_i(i % 4)
	in_escort.clear()
	if escort_car != null and is_instance_valid(escort_car) and not escort_car.is_wrecked:
		escort_car.park()

func _riding_car() -> BQCityCar:
	if interact != null and interact.get("in_car") != null:
		return interact.get("in_car") as BQCityCar
	return _car_in if _car_in != null and is_instance_valid(_car_in) else null

# ---------------------------------------------------------------- every frame
func _physics_process(delta: float) -> void:
	tick(delta)

func tick(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var car := _riding_car()
	var threats := current_threats()
	_follow_escort(car, delta)
	for i in guards.size():
		var g: BQEllaGuard = guards[i]
		if not is_instance_valid(g):
			continue
		g.tick(delta)
		if g.defeated_state:
			continue
		var threat: Node3D = threats[i % threats.size()] if not threats.is_empty() else null
		if riding.has(g) and car != null:
			g.global_position = car.seat_point_i(int(riding[g]))
			g.rotation.y = car.rotation.y
			if threat != null:
				_shoot(g, g.global_position + Vector3.UP * 1.1 + car.global_transform.basis.x * (0.9 if int(riding[g]) % 2 == 1 else -0.9), threat)
			continue
		if in_escort.has(g):
			if threat != null and escort_car != null and is_instance_valid(escort_car):
				var side := escort_car.global_transform.basis.x * (1.0 if i % 2 == 0 else -1.0)
				g.global_position = escort_car.global_position
				_shoot(g, escort_car.global_position + Vector3.UP * 1.4 + side, threat)
			continue
		_walk(g, i, threat, delta)

func _walk(g: BQEllaGuard, i: int, threat: Node3D, delta: float) -> void:
	var goal := _ring_point(i)
	var to := goal - g.global_position
	to.y = 0.0
	var dist := to.length()
	if dist > 30.0:
		g.global_position = goal
		dist = 0.0
	var speed := 0.0
	if dist > 0.4:
		speed = clampf(dist * 2.2, 1.4, 9.0)
		g.global_position += to.normalized() * minf(speed * delta, dist)
	g.global_position.y = lerpf(g.global_position.y, player.global_position.y, minf(1.0, delta * 8.0))
	var look := to if speed > 0.0 else player.global_transform.basis.z
	if threat != null:
		look = threat.global_position - g.global_position
	look.y = 0.0
	if look.length_squared() > 0.001:
		g.rotation.y = lerp_angle(g.rotation.y, atan2(look.x, look.z), minf(1.0, delta * 9.0))
	if threat != null:
		g.play("run_armed" if speed > 4.0 else ("walk_armed" if speed > 0.0 else "aim"))
		if speed < 6.0:
			_shoot(g, g.muzzle_position(), threat)
	elif speed > 4.0:
		g.play("escort_run")
	elif speed > 0.0:
		g.play("catwalk" if g.catwalks else "walk_armed")
	else:
		g.play("idle_armed")

## Hostiles in range: anyone in "enemies" this guard is allowed to hurt (rival heroes, their guards,
## other teams' presidents, gangs), nearest first.
func current_threats() -> Array:
	var out: Array = []
	if player == null or not player.is_inside_tree():
		return out
	var c := player.global_position
	for e in player.get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n == null or not n.is_inside_tree() or not n.visible or n.get("defeated_state") == true:
			continue
		var d := n.global_position.distance_to(c)
		if d > GUARD_RANGE:
			continue
		if not BQTeams.can_hurt(player, n):
			continue
		out.append([d, n])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(x): return x[1])

func _shoot(g: BQEllaGuard, from: Vector3, target: Node3D) -> void:
	if g.shot_timer > 0.0:
		return
	g.shot_timer = float(g.loadout.get("rate", SHOT_RATE)) + 0.1 * g.index
	var to := target.global_position + Vector3.UP * 1.0
	if _abil != null and _abil.has_method("_spawn_tracer"):
		_abil._spawn_tracer(from, to, g.loadout.get("tracer", Color(1.0, 0.8, 0.35)))
	if g.visible and g.lock_time <= 0.0 and g.clip == "aim":
		g.act("fire")
	shots += 1
	var victim := BQTeams.bullet(g, from, to)
	if victim == null:
		return
	BQDamage.attacker = "bodyguard"
	BQTeams.hurt(victim, GUARD_SHOT, "ballistic")
	BQDamage.attacker = ""

## The escort car keeps 10 m behind your car on your own track.
func _follow_escort(car: BQCityCar, delta: float) -> void:
	if escort_car == null or not is_instance_valid(escort_car) or escort_car.is_wrecked or in_escort.is_empty():
		return
	if car == null:
		return
	if _trail.is_empty() or _trail[-1].distance_to(car.global_position) > 1.0:
		_trail.append(car.global_position)
		if _trail.size() > 60:
			_trail.pop_front()
	var goal: Vector3 = car.global_position - car.forward() * 10.0
	for k in range(_trail.size() - 1, -1, -1):
		if (_trail[k] as Vector3).distance_to(car.global_position) >= 10.0:
			goal = _trail[k]
			break
	var d := escort_car.global_position.distance_to(goal)
	if d > 70.0:
		escort_car.global_position = car.global_position - car.forward() * 10.0
		escort_car.rotation.y = car.rotation.y
		return
	_follow_t -= delta
	if _follow_t <= 0.0:
		_follow_t = 0.25
		escort_car.auto_top = clampf(absf(car.speed) + d * 0.6, 4.0, BQCityCar.MAX_SPEED + 4.0)
		if d > 3.0:
			escort_car.drive_route([goal])

func status() -> Dictionary:
	return {"own_car": own_car, "escort": escort_car, "guards": guards.size(), "riding": riding.size(), "in_escort": in_escort.size()}

## Guards for online_session: [[x, y, z, yaw, life %, riding]] (max 3).
func net_guards() -> Array:
	var out: Array = []
	for g in guards:
		if not is_instance_valid(g) or out.size() >= 3:
			continue
		var p: Vector3 = g.global_position
		out.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(g.rotation.y, 0.01),
			int(round(100.0 * g.health / float(BQEllaGuard.MAX_HEALTH))), g.visible])
	return out

## A hit from another phone on one of my guards.
func hit_guard(i: int, pct: float) -> void:
	if i >= 0 and i < guards.size() and is_instance_valid(guards[i]):
		(guards[i] as BQEllaGuard).hit_percent(pct)

func _say(text: String) -> void:
	if interact != null and interact.has_method("say"):
		interact.say(null, "SECURITY", text)

func _exit_tree() -> void:
	for g in guards:
		if is_instance_valid(g):
			g.queue_free()
	for c in [own_car, escort_car]:
		if c != null and is_instance_valid(c):
			c.queue_free()
