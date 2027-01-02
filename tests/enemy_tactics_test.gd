extends SceneTree
## ENEMY TACTICS (Jan 2027, BQTactics): difficulty scaling, flanking squads, cover + peek, aim spread.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _initialize() -> void: _run.call_deferred()
func _frames(n: int) -> void:
	for i in n: await physics_frame

const HERO_SRC := """extends CharacterBody3D
var health := 1000
var max_health := 1000
var hits := 0
func take_damage(a: int) -> void:
	hits += 1
"""

var world: Node3D
func _box(pos: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	world.add_child(b)
	b.global_position = pos

func _hero() -> CharacterBody3D:
	var gd := GDScript.new()
	gd.source_code = HERO_SRC
	gd.reload()
	var h := CharacterBody3D.new()
	h.set_script(gd)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	h.add_child(cs)
	h.add_to_group("player")
	world.add_child(h)
	return h

func _run() -> void:
	seed(7)
	# 1. difficulty
	BQTactics.set_difficulty(0)
	var easy := BQTactics.skill(null)
	BQTactics.set_difficulty(2)
	var hard := BQTactics.skill(null)
	BQTactics.set_difficulty(1)
	var normal := BQTactics.skill(null)
	_check(easy < normal and normal < hard, "skill easy %.2f < normal %.2f < hard %.2f" % [easy, normal, hard])
	_check(BQTactics.reaction_time(easy) > BQTactics.reaction_time(hard), "hard gunmen react faster")
	_check(BQTactics.aim_spread(normal, 20, 7) > BQTactics.aim_spread(normal, 20, 0) * 2.0, "a running hero is much harder to hit")
	_check(BQTactics.aim_spread(hard, 20, 0) < BQTactics.aim_spread(easy, 20, 0), "hard aims tighter")
	var hi_tier := Node.new()
	hi_tier.set_meta("tier_health", 2.0)
	_check(BQTactics.skill(hi_tier) > normal, "higher mission tier = smarter enemies")
	hi_tier.free()

	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	var hero := _hero()
	hero.global_position = Vector3(0, 0, 0)
	var ENEMY := load("res://scenes/enemy_prototype.tscn") as PackedScene

	# 2. flanking: four fighters that start on the same side spread round the hero
	var squad: Array = []
	for i in 4:
		var e := ENEMY.instantiate()
		e.enemy_type = "city_guard"
		world.add_child(e)
		e.global_position = Vector3(-1.5 + i, 0.1, 16)
		e.origin = e.global_position
		e.skill_cooldown = 999.0
		squad.append(e)
	await _frames(4)
	for e in squad:
		e.target = hero
	var best_side := 0.0
	for k in 240:
		await physics_frame
		var angs: Array = []
		for e in squad:
			var d: Vector3 = e.global_position - hero.global_position
			angs.append(atan2(d.x, d.z))
		var lo: float = angs.min()
		var hi: float = angs.max()
		best_side = maxf(best_side, hi - lo)
	var engaged := 0
	for e in squad:
		if e.is_in_group("bq_engaged"): engaged += 1
	_check(engaged == 4, "all four are engaged (%d)" % engaged)
	_check(best_side > deg_to_rad(70.0), "the squad spreads round the hero (%.0f deg)" % rad_to_deg(best_side))
	for e in squad: e.queue_free()
	await _frames(3)

	# 3. cover: a gunman next to a wall, hit by the hero, runs behind it and the hero loses sight of him
	_box(Vector3(0.0, 1.25, 10.0), Vector3(4.0, 2.5, 1.0))
	var g := ENEMY.instantiate()
	g.enemy_type = "elite_guard"
	world.add_child(g)
	g.global_position = Vector3(3.5, 0.1, 12.0)
	g.origin = g.global_position
	await _frames(4)
	g.target = hero
	var spot: Vector3 = BQTactics.find_cover(g, hero)
	_check(spot != Vector3.INF, "cover found next to the wall (%s)" % str(spot))
	if spot != Vector3.INF:
		var q := PhysicsRayQueryParameters3D.create(Vector3(0, 1.5, 0), spot + Vector3.UP)
		_check(not g.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "the hero cannot see the cover spot")
	g.take_damage(1)
	g.ranged_cooldown = 1.5
	g._tactic_cd = 0.0
	var hidden := false
	var took := false
	for k in 180:
		await physics_frame
		if g.cover_point != Vector3.INF:
			took = true
		var q2 := PhysicsRayQueryParameters3D.create(Vector3(0, 1.5, 0), g.global_position + Vector3.UP * 1.0)
		q2.exclude = [g.get_rid()]
		if not g.get_world_3d().direct_space_state.intersect_ray(q2).is_empty():
			hidden = true
	_check(took, "the hit gunman decides to take cover")
	_check(hidden, "and gets out of the hero's line of fire")
	# peek + shoot: after reloading he leans out and fires again
	var hits0: int = hero.hits
	for k in 480:
		await physics_frame
	var shots: int = hero.hits - hits0
	print("hits on the hero after peeking: %d" % shots)
	_check(shots > 0, "he peeks out and shoots again")
	print("RESULT ", "OK" if failures == 0 else "FAILED (%d)" % failures)
	quit(1 if failures else 0)

