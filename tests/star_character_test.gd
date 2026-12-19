extends SceneTree
# Headless check: Star's model loads in the player scene and each animation plays in the right situation.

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
	_check(cs.select_character("star"), "Star can be selected")
	for i in 5:
		await physics_frame
	var pres := player.get_node("CharacterPresentation")
	var model: Node3D = pres.imported_model
	_check(model != null and is_instance_valid(model), "star.glb loaded as the player's model")
	if model == null:
		_finish(); return
	_check(model.is_inside_tree(), "model is in the scene")
	var ap: AnimationPlayer = pres.animation_player
	_check(ap != null, "model has an AnimationPlayer")
	if ap == null:
		_finish(); return
	var names := Array(ap.get_animation_list())
	print("Clips: ", names)
	for n in ["idle", "walk", "run", "speed_run", "jump", "attack", "talk", "energy_burst", "speed_burst", "star_nova", "takeoff", "fly", "fly_forward", "dodge", "hurt", "defeat", "victory"]:
		_check(names.any(func(a): return String(a).to_lower().contains(n)), "clip present: " + n)
	for n in ["idle", "walk", "run", "speed_run", "talk", "fly", "fly_forward"]:
		for a in names:
			if String(a).to_lower() == n:
				_check(ap.get_animation(a).loop_mode != Animation.LOOP_NONE, "clip loops: " + n)
	# Motion-capture moves added from Mixamo (Dec 18): catwalk walk, car entry/exit, door, block, heavy hit, punch combo
	for n in ["catwalk", "catwalk_idle", "interact", "car_exit", "open_door", "block", "hurt_big", "punch_combo", "look_around", "power_pose", "phone_call", "drink", "point", "neck_crack", "jump_attack"]:
		_check(names.has(n), "mocap clip present: " + n)
	if names.has("catwalk"):
		_check(ap.get_animation("catwalk").loop_mode != Animation.LOOP_NONE, "catwalk loops")
		_check(pres._find_clip(["catwalk", "walk"]) == "catwalk", "Star walks with the catwalk motion capture")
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
	for pair in [["use_primary", "energy_burst"], ["use_ultimate", "star_nova"]]:
		abil.call(pair[0])
		await process_frame
		await process_frame
		_check(String(ap.current_animation).to_lower().contains(pair[1]), "%s plays for %s (got %s)" % [pair[1], pair[0], ap.current_animation])
		await create_timer(1.6).timeout
	# Enhanced Speed (SPEED button) keeps her fast, and can be pressed again any time
	abil.start_speed_mode("Enhanced Speed")
	await process_frame
	await process_frame
	_check(abil.is_speed_mode() and abil.speed_multiplier() > 1.5, "Enhanced Speed makes Star faster")
	_check(String(ap.current_animation).to_lower().contains("speed_burst"), "speed_burst plays for Enhanced Speed (got %s)" % ap.current_animation)
	await create_timer(1.2).timeout
	abil.start_speed_mode("Enhanced Speed")
	_check(abil.speed_mode_timer > 5.0, "Enhanced Speed can be re-triggered")
	# Flight: FLY takes off, hover and forward flight loops play, LAND ends it
	abil.use_secondary()
	await process_frame
	await process_frame
	_check(abil.flying, "Flight turns on")
	_check(String(ap.current_animation).to_lower().contains("takeoff"), "takeoff plays when flight starts (got %s)" % ap.current_animation)
	await create_timer(1.0).timeout
	player.velocity = Vector3.ZERO
	await process_frame
	await process_frame
	_check(String(ap.current_animation).to_lower() == "fly", "fly (hover) plays while flying still (got %s)" % ap.current_animation)
	player.velocity = Vector3(8, 0, 0)
	await process_frame
	await process_frame
	_check(String(ap.current_animation).to_lower() == "fly_forward", "fly_forward plays while flying along (got %s)" % ap.current_animation)
	player.velocity = Vector3.ZERO
	abil.land()
	_check(not abil.flying, "Star lands")
	await create_timer(1.0).timeout
	# Weapons
	var weapons: Array = abil.get_weapons()
	_check(weapons.size() >= 2, "Star has weapons to choose from: %s" % str(weapons))
	var first: String = abil.current_weapon()
	abil.cycle_weapon()
	_check(abil.current_weapon() != first, "WEAPON switches weapon (%s -> %s)" % [first, abil.current_weapon()])
	if player.has_signal("dashed"):
		player._trigger_dash()
		await process_frame
		await process_frame
		_check(String(ap.current_animation).to_lower().contains("dodge"), "dodge plays when dashing (got %s)" % ap.current_animation)
		await create_timer(1.6).timeout
	player.take_damage(5)
	await process_frame
	await process_frame
	_check(String(ap.current_animation).to_lower().contains("hurt"), "hurt plays when hit (got %s)" % ap.current_animation)
	await create_timer(1.6).timeout
	# owner rule (19 Dec): no refill — the hero only gets back up with the extra life, so this check holds one
	var lr := player.get_node_or_null("LifeRules")
	if lr != null:
		lr.extra_lives = 1
	player.take_damage(100000)
	await process_frame
	await process_frame
	_check(String(ap.current_animation).to_lower().contains("defeat"), "defeat plays when defeated (got %s)" % ap.current_animation)
	await create_timer(2.0).timeout
	_check(String(ap.assigned_animation).to_lower() == "defeat", "defeat pose holds after the clip ends (got %s)" % ap.assigned_animation)
	if player.has_method("_respawn_after_delay"):
		player.set_physics_process(true)
		var kit := player.get_node_or_null("EPKit")
		await create_timer((kit.revive_window if kit != null else player.respawn_delay) + 0.8).timeout
		_check(String(ap.current_animation).to_lower() == "idle", "idle returns after respawn (got %s)" % ap.current_animation)
	_finish()

func _finish() -> void:
	print("RESULT: %d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
