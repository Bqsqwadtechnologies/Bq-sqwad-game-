extends SceneTree
# Headless check: Goodshina's model loads in the player scene and each animation plays in the right situation.

var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed := load("res://scenes/player.tscn") as PackedScene
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(50, 1, 50)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var player := packed.instantiate() as CharacterBody3D
	world.add_child(player)
	await process_frame
	var cs := player.get_node("CharacterSystem")
	_check(cs.select_character("goodshina"), "Goodshina can be selected")
	for i in 5:
		await physics_frame
	var pres := player.get_node("CharacterPresentation")
	var model: Node3D = pres.imported_model
	_check(model != null and is_instance_valid(model), "goodshina.glb loaded as the player's model")
	if model == null:
		_finish(); return
	_check(model.is_inside_tree(), "model is in the scene")
	var ap: AnimationPlayer = pres.animation_player
	_check(ap != null, "model has an AnimationPlayer")
	if ap == null:
		_finish(); return
	var names := Array(ap.get_animation_list())
	print("Clips: ", names)
	for n in ["idle", "walk", "run", "speed_run", "jump", "attack", "talk", "electric_strike", "vanish", "teleport", "thunder_storm", "dodge", "hurt", "defeat", "victory"]:
		_check(names.any(func(a): return String(a).to_lower().contains(n)), "clip present: " + n)
	for n in ["idle", "walk", "run", "speed_run", "talk"]:
		for a in names:
			if String(a).to_lower() == n:
				_check(ap.get_animation(a).loop_mode != Animation.LOOP_NONE, "clip loops: " + n)
	# Feet on the ground: lowest mesh point near the player's origin
	var lowest := INF
	var highest := -INF
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var aabb: AABB = mi.global_transform * mi.get_aabb()
		lowest = min(lowest, aabb.position.y)
		highest = max(highest, aabb.end.y)
	print("Model height range: %.2f to %.2f (player origin %.2f)" % [lowest, highest, player.global_position.y])
	_check(abs(lowest - player.global_position.y) < 0.12, "feet stand on the ground")
	_check(highest - lowest > 1.5 and highest - lowest < 2.4, "model is human-sized")
	# Situations
	player.set_physics_process(false)
	var _pr = player.get_node("CharacterPresentation")
	var _w: float = _pr.clip_speed["walk"]
	var _r: float = _pr.clip_speed["run"]
	var cases := [["idle", Vector3.ZERO], ["walk", Vector3(_w, 0, 0)], ["run", Vector3(_r * 1.2, 0, 0)], ["speed_run", Vector3(17, 0, 0)]]
	for c in cases:
		player.velocity = c[1]
		await process_frame
		await process_frame
		_check(String(ap.current_animation).to_lower().trim_prefix("cat") == c[0], "%s plays when %s (got %s)" % [c[0], str(c[1]), ap.current_animation])
	player.global_position.y = 3.0
	player.velocity = Vector3(0, 2, 0)
	player.move_and_slide()
	await process_frame
	await process_frame
	_check(String(ap.current_animation).to_lower() == "jump", "jump plays in the air (got %s)" % ap.current_animation)
	player.global_position.y = 0.0
	player.velocity = Vector3.ZERO
	player.move_and_slide()
	await process_frame
	pres.set_talking(true)
	await process_frame
	_check(String(ap.current_animation).to_lower().contains("talk"), "talk plays while talking (got %s)" % ap.current_animation)
	pres.set_talking(false)
	await process_frame
	var combat := player.get_node("CombatSystem")
	combat._attack()
	await process_frame
	await process_frame
	_check(String(ap.current_animation).to_lower().contains("attack"), "attack plays when attacking (got %s)" % ap.current_animation)
	await create_timer(1.6).timeout
	var abil := player.get_node("AbilitySystem")
	player.global_position = Vector3.ZERO
	player.rotation.y = 0.0
	# A real enemy 6 m in front of her (+Z), and a second one close to it for the lightning to jump to.
	var enemy_scene := load("res://scenes/enemy_prototype.tscn") as PackedScene
	var e1 := enemy_scene.instantiate() as Node3D
	var e2 := enemy_scene.instantiate() as Node3D
	world.add_child(e1)
	world.add_child(e2)
	e1.global_position = Vector3(0, 0.1, 6)
	e2.global_position = Vector3(2.5, 0.1, 7)
	await physics_frame
	for e in [e1, e2]:
		e.max_health = 600
		e.health = 600
	var h1: int = e1.health
	var h2: int = e2.health
	# Yellow Electric Strike (STRIKE)
	abil.use_primary()
	await process_frame
	await process_frame
	_check(String(ap.current_animation).to_lower().contains("electric_strike"), "electric_strike plays for STRIKE (got %s)" % ap.current_animation)
	_check(e1.health < h1, "Yellow Electric Strike damages the enemy ahead (%d -> %d)" % [h1, e1.health])
	_check(e2.health < h2, "the lightning jumps to a second enemy (%d -> %d)" % [h2, e2.health])
	await create_timer(1.6).timeout
	# Disappearance (VANISH)
	abil.use_secondary()
	await process_frame
	await process_frame
	_check(abil.hidden, "Disappearance makes her hidden")
	_check(pres.is_stealthed(), "her model fades to a shimmer while hidden")
	_check(String(ap.current_animation).to_lower().contains("vanish"), "vanish plays for VANISH (got %s)" % ap.current_animation)
	_check(not e1._is_engaged(), "enemies lose track of her while she is hidden")
	var before: int = e1.health
	await create_timer(1.0).timeout
	abil.use_primary()
	await process_frame
	_check(not abil.hidden, "attacking from hiding makes her reappear")
	_check(before - e1.health > 45, "the ambush strike hits harder (%d damage)" % (before - e1.health))
	_check(not pres.is_stealthed(), "her model is solid again after reappearing")
	await create_timer(1.6).timeout
	abil.use_secondary()
	await create_timer(0.3).timeout
	abil.use_secondary()
	await process_frame
	_check(not abil.hidden, "pressing VANISH again reappears early")
	abil.use_secondary()
	abil.disappear_timer = 0.05
	await create_timer(0.3).timeout
	_check(not abil.hidden, "Disappearance ends by itself when time runs out")
	await create_timer(1.0).timeout
	# Teleportation (BLINK on the dash button): no enemy ahead -> she blinks forward and stays on the ground
	# the ambush strikes use the one damage table (percent of life) and can defeat them: bring fresh ones
	for k in 2:
		var cur: Node3D = e1 if k == 0 else e2
		if not is_instance_valid(cur) or cur.defeated_state:
			cur = enemy_scene.instantiate() as Node3D
			world.add_child(cur)
			if k == 0: e1 = cur
			else: e2 = cur
	await physics_frame
	e1.global_position = Vector3(30, 0.1, -30)
	e2.global_position = Vector3(32, 0.1, -30)
	player.global_position = Vector3(0, 0, 0)
	player.rotation.y = PI * 0.5
	await physics_frame
	var start := player.global_position
	player._trigger_dash()
	await process_frame
	await process_frame
	var moved := player.global_position.distance_to(start)
	_check(moved > 7.0 and moved < 10.0, "BLINK teleports her about 9 m (moved %.1f m)" % moved)
	_check(absf(player.global_position.y) < 0.2, "she lands on the ground after teleporting (y %.2f)" % player.global_position.y)
	_check(String(ap.current_animation).to_lower().contains("teleport"), "teleport plays for BLINK (got %s)" % ap.current_animation)
	# Blink into a wall stops before the wall
	await create_timer(1.6).timeout
	var wall := StaticBody3D.new()
	var ws := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(0.5, 4, 6)
	ws.shape = wb
	wall.add_child(ws)
	world.add_child(wall)
	player.global_position = Vector3(0, 0, 0)
	wall.global_position = Vector3(4, 2, 0)
	await physics_frame
	await physics_frame
	player._trigger_dash()
	await process_frame
	_check(player.global_position.x < 3.8, "she never teleports through or into a wall (x %.2f)" % player.global_position.x)
	wall.queue_free()
	# Teleport behind an enemy ahead
	await create_timer(1.6).timeout
	player.global_position = Vector3(0, 0, 0)
	player.rotation.y = 0.0
	e1.global_position = Vector3(0, 0.1, 8)
	await physics_frame
	await physics_frame
	player._trigger_dash()
	await process_frame
	_check(player.global_position.z > 8.5, "BLINK takes her behind the enemy ahead (z %.2f)" % player.global_position.z)
	await create_timer(1.6).timeout
	# Thunder Storm (STORM)
	player.global_position = Vector3(0, 0, 0)
	e1.global_position = Vector3(3, 0.1, 3)
	e2.global_position = Vector3(-4, 0.1, 2)
	await physics_frame
	h1 = e1.health
	h2 = e2.health
	abil.use_ultimate()
	await process_frame
	await process_frame
	_check(String(ap.current_animation).to_lower().contains("thunder_storm"), "thunder_storm plays for STORM (got %s)" % ap.current_animation)
	await create_timer(2.6).timeout
	_check(e1.defeated_state or e1.health < h1, "Thunder Storm strikes the first enemy")
	_check(e2.defeated_state or e2.health < h2, "Thunder Storm strikes the second enemy")
	player.take_damage(5)
	await process_frame
	await process_frame
	_check(String(ap.current_animation).to_lower().contains("hurt"), "hurt plays when hit (got %s)" % ap.current_animation)
	await create_timer(1.6).timeout
	player.take_damage(100000)
	await process_frame
	await process_frame
	_check(String(ap.current_animation).to_lower().contains("defeat"), "defeat plays when defeated (got %s)" % ap.current_animation)
	_finish()

func _finish() -> void:
	print("RESULT: %d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
