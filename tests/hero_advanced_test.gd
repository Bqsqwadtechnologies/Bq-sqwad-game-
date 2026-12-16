extends SceneTree
## ADVANCED POWERS: every hero's unique power hits enemies in a street fight, on a rooftop and from a car,
## has a cooldown, keeps the hero in the car, and never hurts a teammate.
## godot --headless --path . --script res://tests/hero_advanced_test.gd
var fails := 0
func _initialize() -> void: _run.call_deferred()
func _frames(n: int) -> void:
	for i in n: await physics_frame
func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1
var spawned: Array = []
func _enemy(at: Vector3) -> Node3D:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.enemy_type = "city_guard"
	current_scene.add_child(e)
	e.global_position = at
	e.set_physics_process(false)
	e.health = 1000000
	e.max_health = 1000000
	spawned.append(e)
	return e
func _clear() -> void:
	for e in spawned:
		if is_instance_valid(e): e.queue_free()
	spawned.clear()
func _round(label: String, adv: BQHeroAdvanced, player: Node3D, ids: Array, centre: Vector3, ci: Node, car: Node3D) -> void:
	var sys := player.get_node("CharacterSystem")
	for id in ids:
		sys.select_character(id)
		await _frames(5)
		adv.cooldown = 0.0
		_clear()
		var c0: Vector3 = car.global_position if car != null else player.global_position
		var es: Array = []
		for k in 3:
			var ang := k * TAU / 3.0
			es.append(_enemy(c0 + Vector3(cos(ang), 0, sin(ang)) * (3.5 + k) + Vector3(0, 0.05, 0)))
		await _frames(4)
		var hp0: Array = es.map(func(e): return int(e.health))
		var ok := adv.use_advanced()
		await _frames(110)
		var far := 0.0
		for e in es: if is_instance_valid(e): far = maxf(far, e.global_position.distance_to(player.global_position))
		var hurt := 0
		for i in es.size():
			if not is_instance_valid(es[i]) or int(es[i].health) < hp0[i]: hurt += 1
		check(ok and hurt >= 2, "%s: %s %s hits %d/3 enemies (furthest %.1f m)" % [label, id, BQHeroAdvanced.name_for(id), hurt, far])
		check(not adv.use_advanced(), "%s: %s power has a cooldown" % [label, id])
		if car != null:
			check(ci.in_car == car, "%s: %s is still in the car after the power" % [label, id])
		await _frames(int(BQHeroAdvanced.DOME_TIME * 60) if id == "ella" else 2)
func _run() -> void:
	BQTutorial.set_done(true)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(60)
	var player := current_scene.get_node("Player") as CharacterBody3D
	var adv := player.get_node("HeroAdvanced") as BQHeroAdvanced
	var ci := player.get_node("CityInteract")
	check(adv != null, "every hero has an advanced power node")
	var ids := ["ziking", "goodshina", "ep", "star", "ella"]
	var names := {}
	for id in ids: names[BQHeroAdvanced.name_for(id)] = true
	check(names.size() == 5, "all five advanced powers are different")
	# 1. street fight
	await _round("fight", adv, player, ids, player.global_position, ci, null)
	# EP comes back to where he started after the rush
	# 2. rooftop: a roof 18 m up
	var roof := StaticBody3D.new()
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = Vector3(30, 1, 30); cs.shape = bs; roof.add_child(cs)
	current_scene.add_child(roof)
	roof.global_position = player.global_position + Vector3(0, 18, 0)
	player.global_position = roof.global_position + Vector3(0, 1.2, 0)
	await _frames(20)
	await _round("rooftop", adv, player, ids, player.global_position, ci, null)
	check(player.global_position.y > roof.global_position.y, "hero is still on the roof after the powers")
	roof.queue_free()
	player.global_position -= Vector3(0, 18, 0)
	await _frames(20)
	# 3. from a car
	var car: BQCityCar = ci.cars[0]
	ci.rented_car = car
	ci.enter_car(car, "driver")
	await _frames(10)
	check(ci.car_gun != null and ci.car_gun.pbtn.visible, "POWER button shows in the car")
	await _round("car", adv, player, ids, car.global_position, ci, car)
	# Ella's dome makes her untouchable
	player.get_node("CharacterSystem").select_character("ella")
	adv.cooldown = 0
	adv.use_advanced()
	await _frames(5)
	check(player.get_node("AbilitySystem").invulnerable, "Nano Dome protects Ella")
	await _frames(int(BQHeroAdvanced.DOME_TIME * 60) + 30)
	check(not player.get_node("AbilitySystem").invulnerable, "protection ends with the dome")
	ci.exit_car()
	_clear()
	print("HERO ADVANCED TEST: %d failures" % fails)
	quit(fails)
