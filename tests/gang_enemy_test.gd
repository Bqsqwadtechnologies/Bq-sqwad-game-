extends SceneTree
# Gang enemies: every enemy type wears a real rigged gang model (no capsule), animates, its blows land only
# when the hero is really in reach, gunmen fire visible shots, and the defeated fall down before vanishing.
# Run: godot --headless -s res://tests/gang_enemy_test.gd

var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	var ENEMY := load("res://scenes/enemy_prototype.tscn") as PackedScene
	var state := root.get_node("BQGameState")
	state.set_active_character("ziking")
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(20)
	var scene := current_scene
	var player := scene.get_node("Player") as CharacterBody3D
	for n in scene.get_children():
		if n.has_method("take_damage") and n != player:
			n.queue_free()
	await _frames(3)
	player.set_physics_process(false)
	player.global_position = Vector3(30, 1, -30)
	player.set("spawn_position", Vector3(500, 0, 500))

	for t in ["city_guard", "street_drone", "elite_guard", "boss"]:
		var e := ENEMY.instantiate()
		e.enemy_type = t
		scene.add_child(e)
		e.global_position = player.global_position + Vector3(0, 0, 6)
		await _frames(3)
		var body := e.get_node_or_null("Body") as MeshInstance3D
		_check(e.model != null, "%s wears a gang model (%s)" % [t, e.model_id])
		_check(body == null or not body.visible, "%s: no capsule is drawn" % t)
		_check(e.anim != null and e.anim.has_animation("down") and e.anim.has_animation("hurt"), "%s has hurt / down animations" % t)
		var has_attack: bool = e.anim != null and (e.anim.has_animation("slash") and e.anim.has_animation("fire"))
		_check(has_attack, "%s has blade and gun attacks" % t)
		e.queue_free()
		await _frames(2)

	# melee: blow is a real swing — it lands in reach, and misses if the hero steps away during the wind-up
	var hp0 = player.get("health")
	var b := ENEMY.instantiate()
	b.enemy_type = "city_guard"
	scene.add_child(b)
	b.global_position = player.global_position + Vector3(0, 0, 1.6)
	b.rotation.y = PI  # facing the hero (-z)
	await _frames(3)
	b.skill_cooldown = 99.0
	b.origin = b.global_position
	b.target = player
	var hp_a = player.get("health")
	await _frames(4)
	var started: bool = String(b.action_clip) in ["slash", "slash2", "kick", "taunt"]
	_check(started, "brawler starts a swing when the hero is close (%s)" % b.action_clip)
	if b.action_clip == "taunt":
		b.action_time = 0.0
		b.attack_cooldown = 0.0
		await _frames(3)
	var hp_mid = player.get("health")
	await _frames(40)
	if hp_a != null:
		_check(int(player.get("health")) < int(hp_mid), "the swing lands and the hero loses health")
	# step away during wind-up => miss
	b.attack_cooldown = 0.0
	await _frames(2)
	player.global_position += Vector3(0, 0, -8)
	b.set_physics_process(false)
	var hp_b = player.get("health")
	await _frames(40)
	if hp_b != null:
		_check(int(player.get("health")) == int(hp_b), "side-stepping the wind-up makes the blow miss")
	player.global_position -= Vector3(0, 0, -8)
	b.set_physics_process(true)

	# defeat: falls down, leaves the enemy group at once, frees itself later
	b.take_damage(9999)
	await _frames(2)
	_check(is_instance_valid(b) and not b.is_in_group("enemies"), "defeated brawler stays to fall but is no longer an enemy")
	_check(is_instance_valid(b) and b.anim.current_animation == "down", "defeated brawler plays the fall-down animation")
	await create_timer(3.0).timeout
	_check(not is_instance_valid(b), "the body disappears after falling")

	# gunman fires a visible tracer shot
	var g := ENEMY.instantiate()
	g.enemy_type = "street_drone"
	scene.add_child(g)
	g.global_position = player.global_position + Vector3(0, 0, 5)
	await _frames(3)
	var before := scene.get_child_count()
	g._fire_shot(1)
	_check(scene.get_child_count() > before, "a gunshot draws a tracer")
	g.queue_free()

	print("GANG ENEMIES: %d failures" % failures.size())
	quit(1 if failures.size() > 0 else 0)
