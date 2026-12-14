extends SceneTree
# Headless check: Ella's model, animations, tech abilities, camera controls, her helicopter arrival with
# bodyguards, and the city's uniformed NPC models.

var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _cur(ap: AnimationPlayer) -> String:
	return String(ap.current_animation).to_lower()

func _run() -> void:
	var packed := load("res://scenes/player.tscn") as PackedScene
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	current_scene = world
	var city := Node3D.new()
	city.name = "LandlyCity"   # lets Ella's helicopter arrival run, as in the real city
	world.add_child(city)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var player := packed.instantiate() as CharacterBody3D
	player.name = "Player"
	world.add_child(player)
	await process_frame
	var cs := player.get_node("CharacterSystem")
	# Bodyguards are hired with credits: give her a two-guard contract for the arrival checks.
	var state := root.get_node("BQGameState")
	state.bodyguard_count = 2
	state.bodyguard_seconds_left = 600.0
	_check(cs.select_character("ella"), "Ella can be selected")
	for i in 5:
		await physics_frame
	var pres := player.get_node("CharacterPresentation")
	var model: Node3D = pres.imported_model
	_check(model != null and is_instance_valid(model), "ella.glb loaded as the player's model")
	if model == null:
		_finish(); return
	var ap: AnimationPlayer = pres.animation_player
	_check(ap != null, "model has an AnimationPlayer")
	if ap == null:
		_finish(); return
	var names := Array(ap.get_animation_list()).map(func(a): return String(a).to_lower())
	print("Clips (%d): %s" % [names.size(), names])
	_check(names.size() >= 40, "Ella has 40+ animations")
	for n in ["idle", "walk", "run", "speed_run", "jump", "attack", "kick", "shoot", "talk", "tech_construct", "ring_teleport",
			"systems_override", "drone_command", "tech_overdrive", "hack", "rope_descend", "hero_landing", "heli_exit",
			"salute", "wave", "dodge", "roll", "hurt", "defeat", "victory", "crouch_idle", "crouch_walk", "strafe_left", "strafe_right", "fly"]:
		_check(names.has(n), "clip present: " + n)
	for n in ["idle", "walk", "run", "speed_run", "talk", "rope_descend", "fly"]:
		if names.has(n):
			_check(ap.get_animation(n).loop_mode != Animation.LOOP_NONE, "clip loops: " + n)

	# Helicopter arrival: she rappels down with two bodyguards, then gets control back.
	var ent := player.get_node("EllaEntourage")
	_check(world.get_node_or_null("EllaHelicopter") != null, "Ella's helicopter flies in when she is chosen in the city")
	await create_timer(1.0).timeout
	_check(not player.is_physics_processing(), "she is on the rope during the arrival")
	await create_timer(5.0).timeout
	_check(player.is_physics_processing(), "she has control after landing")
	_check(absf(player.global_position.y) < 0.3, "she lands on the ground (y=%.2f)" % player.global_position.y)
	_check(ent.guards.size() == 2, "two bodyguards are with her")
	for g in ent.guards:
		_check(g.global_position.distance_to(player.global_position) < 4.0, "bodyguard stands near her")
	await create_timer(4.0).timeout
	_check(world.get_node_or_null("EllaHelicopter") == null, "the helicopter leaves")
	player.global_position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO

	# Feet on the ground, human size
	await physics_frame
	var lowest := INF
	var highest := -INF
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var aabb: AABB = mi.global_transform * mi.get_aabb()
		lowest = min(lowest, aabb.position.y)
		highest = max(highest, aabb.end.y)
	print("Model height range: %.2f to %.2f (origin %.2f)" % [lowest, highest, player.global_position.y])
	_check(abs(lowest - player.global_position.y) < 0.15, "feet stand on the ground")
	_check(highest - lowest > 1.4 and highest - lowest < 2.1, "model is human-sized")

	player.set_physics_process(false)
	var _pr = player.get_node("CharacterPresentation")
	var _w: float = _pr.clip_speed["walk"]
	var _r: float = _pr.clip_speed["run"]
	for c in [["idle", Vector3.ZERO], ["walk", Vector3(_w, 0, 0)], ["run", Vector3(_r * 1.2, 0, 0)]]:
		player.velocity = c[1]
		await process_frame
		await process_frame
		_check(_cur(ap).trim_prefix("cat") == c[0], "%s plays when moving %s (got %s)" % [c[0], str(c[1]), _cur(ap)])
	player.velocity = Vector3.ZERO
	await process_frame
	var combat := player.get_node("CombatSystem")
	combat._attack()
	await process_frame
	await process_frame
	_check(_cur(ap) in ["attack", "kick"], "attack/kick plays when attacking (got %s)" % _cur(ap))
	await create_timer(1.4).timeout

	var abil := player.get_node("AbilitySystem")
	abil.use_primary()
	await process_frame
	await process_frame
	_check(_cur(ap).contains("tech_construct") or _cur(ap).contains("drone"), "Tech Construct animation plays (got %s)" % _cur(ap))
	_check(abil.drone_count() == 1, "Tech Construct deploys a support drone")
	await create_timer(1.3).timeout
	abil.use_primary()
	await create_timer(0.2).timeout
	_check(abil.drone_count() == 2, "a second drone joins")
	await create_timer(1.2).timeout
	abil.use_primary()
	await process_frame
	await process_frame
	_check(_cur(ap).contains("systems_override"), "with two drones out, CONSTRUCT becomes Systems Override (got %s)" % _cur(ap))
	_check(abil.drone_count() == 2, "drone count is capped at two")
	await create_timer(1.3).timeout
	player.set_physics_process(true)
	var before := player.global_position
	abil.use_secondary()
	await process_frame
	await process_frame
	var moved := player.global_position.distance_to(before)
	_check(moved > 4.0 and moved <= 12.5, "Ring Teleport moves her (%.1f m)" % moved)
	_check(_cur(ap).contains("ring_teleport"), "ring_teleport plays (got %s)" % _cur(ap))
	await create_timer(1.0).timeout
	abil.use_ultimate()
	await process_frame
	await process_frame
	_check(_cur(ap).contains("tech_overdrive"), "Tech Overdrive plays for the ultimate (got %s)" % _cur(ap))
	await create_timer(1.5).timeout

	# Switching away dismisses her detail
	cs.select_character("star")
	await process_frame
	_check(ent.guards.is_empty(), "bodyguards leave when another hero is chosen")

	# City people: every uniformed NPC loads with its animations
	for n in ["citizen_01", "citizen_05", "citizen_08", "police_01", "police_02", "soldier_01", "soldier_02", "pilot_01",
			"bodyguard_01", "bodyguard_02", "paramedic_01", "business_01"]:
		var p := load("res://assets/world/landly_city/models/people/%s.glb" % n) as PackedScene
		_check(p != null, "NPC model loads: " + n)
		if p == null:
			continue
		var inst := p.instantiate()
		var aps := inst.find_children("*", "AnimationPlayer", true, false)
		var clips: Array = Array(aps[0].get_animation_list()) if not aps.is_empty() else []
		_check(clips.has("walk") and clips.has("idle") and clips.has("salute") and clips.has("guard"), "%s has walk/idle/salute/guard (%d clips)" % [n, clips.size()])
		inst.free()
	var heli := load("res://assets/world/landly_city/models/vehicles/bq_helicopter.glb") as PackedScene
	_check(heli != null, "helicopter model loads")
	if heli != null:
		var h := heli.instantiate()
		_check(h.get_node_or_null("MainRotor") != null and h.get_node_or_null("TailRotor") != null, "helicopter has spinning rotors")
		h.free()
	_finish()

func _finish() -> void:
	print("\n%d failure(s)" % failures.size())
	for f in failures:
		print("  - " + f)
	quit(1 if failures.size() > 0 else 0)
