extends Node
class_name BQAgentSquad
## HIRED AGENTS (owner, 21 Dec: "confirm he added all the agents and gave them sniper"). The STORE sold agent
## contracts (BQGameState.hired_agents: sniper / bomber / convoy, counted in GAMES) but nothing came to help.
## This node puts them in the world for EVERY hero while a contract has games left:
##  - SNIPER AGENT: takes an overwatch spot (a rooftop when there is one) near the hero, sniper rifle with scope,
##    picks off enemies fighting the hero from long range, tracer + crack.
##  - BOMBER AGENT: walks with the hero and lays proximity bombs on the path of attacking enemies.
##  - CONVOY: two armed escorts (AK / carbine) follow any hero and return fire.
## A contract loses one game each time a mission is completed (BQGameState.register_mission_completion).
const SNIPER_MODEL := "res://assets/world/landly_city/models/people/bodyguard_03.glb"
const BOMBER_MODEL := "res://assets/world/landly_city/models/people/bodyguard_02.glb"
const CONVOY_MODELS := ["res://assets/world/landly_city/models/people/bodyguard_01.glb", "res://assets/world/landly_city/models/people/bodyguard_05.glb"]
const SNIPER_LOADOUT := {"gun": "sniper", "name": "Sniper Rifle", "rate": 2.2, "damage": 48, "tracer": Color(1.0, 0.95, 0.75)}
const BOMBER_LOADOUT := {"gun": "smg", "name": "SMG + Bombs", "rate": 0.5, "damage": 6, "tracer": Color(1.0, 0.8, 0.4)}
const SNIPER_RANGE := 75.0
const SNIPER_SPOT_DIST := 18.0
const BOMB_COOLDOWN := 9.0
const BOMB_RADIUS := 4.5
const BOMB_TRIGGER := 2.4
const BOMB_DAMAGE := 70
const CONVOY_RANGE := 16.0

var player: CharacterBody3D
var sniper: BQEllaGuard
var bomber: BQEllaGuard
var convoy: Array = []
var bombs: Array = []
var sniper_kills := 0
var bombs_laid := 0
var _spot := Vector3.ZERO
var _bomb_cd := 2.0
var _check_cd := 0.0

func _ready() -> void:
	player = get_parent() as CharacterBody3D
	var st := _state()
	if st != null and st.has_signal("profile_changed"):
		st.profile_changed.connect(func(): _check_cd = 0.0)

func _state() -> Node:
	return get_node_or_null("/root/BQGameState")

func games_left(kind: String) -> int:
	var st := _state()
	return int(st.hired_agents.get(kind, 0)) if st != null else 0

func _in_city() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.get_node_or_null("LandlyCity") != null and player != null and player.is_inside_tree()

func _physics_process(delta: float) -> void:
	if player == null:
		return
	_check_cd -= delta
	if _check_cd <= 0.0:
		_check_cd = 1.0
		_sync()
	if is_instance_valid(sniper):
		_tick_sniper(delta)
	if is_instance_valid(bomber):
		_tick_bomber(delta)
	for g in convoy:
		if is_instance_valid(g):
			_tick_convoy(g, delta)
	_tick_bombs()

## Spawn / dismiss agents to match the contracts.
func _sync() -> void:
	var city := _in_city()
	if city and games_left("sniper") > 0 and not is_instance_valid(sniper):
		sniper = _spawn(SNIPER_MODEL, 20, SNIPER_LOADOUT, "SniperAgent")
		if sniper != null:
			_spot = _overwatch_spot()
			sniper.global_position = _spot
			_notify("SNIPER AGENT", "Overwatch in position — %d game%s left" % [games_left("sniper"), "" if games_left("sniper") == 1 else "s"])
	elif (not city or games_left("sniper") <= 0) and is_instance_valid(sniper):
		sniper.queue_free(); sniper = null
	if city and games_left("bomber") > 0 and not is_instance_valid(bomber):
		bomber = _spawn(BOMBER_MODEL, 21, BOMBER_LOADOUT, "BomberAgent")
		if bomber != null:
			bomber.global_position = player.global_position - player.global_transform.basis.z * 3.0
	elif (not city or games_left("bomber") <= 0) and is_instance_valid(bomber):
		bomber.queue_free(); bomber = null
	var want := 2 if city and games_left("convoy") > 0 else 0
	while convoy.size() > want:
		var g = convoy.pop_back()
		if is_instance_valid(g): g.queue_free()
	while convoy.size() < want:
		var i := convoy.size()
		var g := _spawn(CONVOY_MODELS[i], 22 + i, BQGuardLoadout.for_index(i * 2), "ConvoyAgent_%d" % (i + 1))
		if g == null:
			break
		g.global_position = _convoy_goal(i)
		convoy.append(g)

func _spawn(model_path: String, idx: int, loadout: Dictionary, nm: String) -> BQEllaGuard:
	var packed := load(model_path) as PackedScene
	var scene := get_tree().current_scene
	if packed == null or scene == null:
		return null
	var g := BQEllaGuard.new()
	g.name = nm
	g.setup(packed, idx, loadout)
	g.add_to_group("bq_agents")
	scene.add_child(g)
	BQTeamMarker.attach(g, true, "sniper" if nm.to_lower().contains("sniper") else ("bomber" if nm.to_lower().contains("bomber") else "escort"))
	g.crack_gun.call_deferred()
	return g

## Enemies near the hero that are fighting (engaged / hit the hero) — never citizens.
func _threats(center: Vector3, radius: float) -> Array:
	var out: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not e is Node3D or e.get("defeated_state") == true or e.get("dead") == true:
			continue
		var d := (e as Node3D).global_position.distance_to(center)
		if d < radius:
			out.append([d, e])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(p): return p[1])

# ------------------------------------------------------------------ sniper
## A spot ~18 m behind-left of the hero; on a roof if a building stands there (ray from above).
func _overwatch_spot() -> Vector3:
	var b := player.global_transform.basis
	var base := player.global_position - b.z.normalized() * SNIPER_SPOT_DIST * 0.7 - b.x.normalized() * SNIPER_SPOT_DIST * 0.7
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(base + Vector3.UP * 60.0, base + Vector3.DOWN * 20.0)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		return hit["position"]
	base.y = player.global_position.y
	return base

func _tick_sniper(delta: float) -> void:
	sniper.tick(delta)
	if sniper.defeated_state:
		return
	if sniper.global_position.distance_to(player.global_position) > SNIPER_RANGE * 0.7:
		_spot = _overwatch_spot()
		sniper.global_position = _spot   # relocates (moves between rooftops off-screen)
	var threats := _threats(player.global_position, SNIPER_RANGE * 0.8)
	if threats.is_empty():
		sniper.play("idle_armed")
		_face(sniper, player.global_position, delta)
		return
	var t: Node3D = threats[0]
	_face(sniper, t.global_position, delta)
	sniper.play("aim")
	if sniper.shot_timer <= 0.0:
		sniper.shot_timer = float(SNIPER_LOADOUT["rate"])
		var was_alive: bool = t.get("defeated_state") != true
		_fire(sniper, t, int(SNIPER_LOADOUT["damage"]), SNIPER_RANGE * 1.3)
		if was_alive and is_instance_valid(t) and (t.get("defeated_state") == true or t.get("dead") == true):
			sniper_kills += 1

# ------------------------------------------------------------------ bomber
func _tick_bomber(delta: float) -> void:
	bomber.tick(delta)
	if bomber.defeated_state:
		return
	_bomb_cd -= delta
	var goal := player.global_position - player.global_transform.basis.z.normalized() * 2.5 + player.global_transform.basis.x.normalized() * 2.0
	var threats := _threats(player.global_position, 22.0)
	_move(bomber, goal, delta, not threats.is_empty())
	if threats.is_empty():
		return
	var t: Node3D = threats[0]
	if _bomb_cd <= 0.0:
		_bomb_cd = BOMB_COOLDOWN
		# on the enemy's path: 40 % of the way from the attacker to the hero
		var at := t.global_position.lerp(player.global_position, 0.4)
		at.y = player.global_position.y
		lay_bomb(at)
		bomber.act("radio")
	elif bomber.shot_timer <= 0.0:
		bomber.shot_timer = float(BOMBER_LOADOUT["rate"])
		_fire(bomber, t, int(BOMBER_LOADOUT["damage"]), 30.0)

func lay_bomb(at: Vector3) -> Node3D:
	var bomb := Node3D.new()
	bomb.name = "ProximityBomb"
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16; cyl.bottom_radius = 0.18; cyl.height = 0.09
	body.mesh = cyl
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.15, 0.17, 0.12); m.roughness = 0.6; m.metallic = 0.4
	body.material_override = m
	body.position.y = 0.045
	bomb.add_child(body)
	var led := OmniLight3D.new()
	led.light_color = Color(1, 0.1, 0.05); led.light_energy = 1.2; led.omni_range = 1.2; led.position.y = 0.15
	bomb.add_child(led)
	var tw := led.create_tween().set_loops()
	tw.tween_property(led, "light_energy", 0.0, 0.35); tw.tween_property(led, "light_energy", 1.2, 0.35)
	get_tree().current_scene.add_child(bomb)
	bomb.global_position = at
	bomb.set_meta("armed_at", Time.get_ticks_msec() + 600)
	bombs.append(bomb)
	bombs_laid += 1
	return bomb

func _tick_bombs() -> void:
	for bomb in bombs.duplicate():
		if not is_instance_valid(bomb):
			bombs.erase(bomb); continue
		if Time.get_ticks_msec() < int(bomb.get_meta("armed_at", 0)):
			continue
		for e in _threats(bomb.global_position, BOMB_TRIGGER):
			_explode(bomb)
			break

func _explode(bomb: Node3D) -> void:
	var at := bomb.global_position
	bombs.erase(bomb)
	bomb.queue_free()
	BQHeroFX.burst(self, at + Vector3.UP * 0.4, Color(1.0, 0.55, 0.15), 2.2)
	var src: Node = bomber if is_instance_valid(bomber) else player
	for e in _threats(at, BOMB_RADIUS):
		if BQTeams.can_hurt(src, e):
			BQTeams.hurt(e, BOMB_DAMAGE, "explosive")
			if e is CharacterBody3D:
				var push := (e as Node3D).global_position - at
				push.y = 0.0
				(e as CharacterBody3D).velocity += push.normalized() * 7.0 + Vector3.UP * 3.0

# ------------------------------------------------------------------ convoy escorts
func _convoy_goal(i: int) -> Vector3:
	var b := player.global_transform.basis
	var p := player.global_position + b.x.normalized() * (1.8 if i == 0 else -1.8) - b.z.normalized() * 2.2
	p.y = player.global_position.y
	return p

func _tick_convoy(g: BQEllaGuard, delta: float) -> void:
	g.tick(delta)
	if g.defeated_state:
		return
	var i := convoy.find(g)
	var threats := _threats(player.global_position, CONVOY_RANGE)
	_move(g, _convoy_goal(i), delta, not threats.is_empty())
	if threats.is_empty():
		return
	var t: Node3D = threats[i % threats.size()]
	_face(g, t.global_position, delta)
	if g.shot_timer <= 0.0:
		g.shot_timer = float(g.loadout.get("rate", 0.8)) + 0.1 * i
		_fire(g, t, int(g.loadout.get("damage", 9)), 40.0)

# ------------------------------------------------------------------ shared
func _move(g: BQEllaGuard, goal: Vector3, delta: float, fighting: bool) -> void:
	var to := goal - g.global_position
	to.y = 0.0
	var dist := to.length()
	if dist > 30.0:
		g.global_position = goal; return
	if dist > 0.4:
		var speed := clampf(dist * 2.2, 1.4, 9.0)
		g.global_position += to.normalized() * minf(speed * delta, dist)
		g.play("run_armed" if speed > 4.0 else "walk_armed")
		if not fighting:
			_face(g, goal, delta)
	else:
		g.play("aim" if fighting else "idle_armed")
	g.global_position.y = lerpf(g.global_position.y, player.global_position.y, minf(1.0, delta * 8.0))

func _face(g: Node3D, at: Vector3, delta: float) -> void:
	var d := at - g.global_position
	d.y = 0.0
	if d.length_squared() > 0.001:
		g.rotation.y = lerp_angle(g.rotation.y, atan2(d.x, d.z), minf(1.0, delta * 9.0))

func _fire(g: BQEllaGuard, target: Node3D, damage: int, max_range: float) -> void:
	var from := g.muzzle_position()
	var to := target.global_position + Vector3.UP * 1.1
	BQHeroFX.beam(self, from, to, g.loadout.get("tracer", Color(1, 0.85, 0.4)), 0.05 if g == sniper else 0.035, 0.09)
	if g.lock_time <= 0.0:
		g.act("fire")
	var victim := BQTeams.bullet(g, from, to, max_range)
	if victim != null:
		BQTeams.hurt(victim, damage)

func _notify(title: String, msg: String) -> void:
	var st := _state()
	if st != null:
		st.notification_requested.emit(title, msg)
