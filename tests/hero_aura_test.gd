extends SceneTree
## Hero aura: every hero's entrance plays its steps, hands the camera back, hero ends on the ground, in control.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 30: await process_frame
	var player = current_scene.get_node("Player")
	var aura = player.get_node_or_null("HeroAura")
	check(aura != null, "hero aura is on the player")
	var cs = player.get_node("CharacterSystem")
	var cam0: Camera3D = root.get_viewport().get_camera_3d()
	for id in ["ziking", "ep", "goodshina", "star", "ella"]:
		cs.select_character(id)
		for i in 5: await process_frame
		aura.hero_id = id
		var p0: Vector3 = player.global_position
		aura.play_arrival()
		check(aura.arriving, "%s: entrance starts" % id)
		check(not player.is_physics_processing(), "%s: hero is held during the entrance" % id)
		check(root.get_viewport().get_camera_3d().name == "AuraCamera", "%s: cinematic camera" % id)
		var stages := {}
		var t0 := Time.get_ticks_msec()
		while aura.arriving and Time.get_ticks_msec() - t0 < 8000:
			stages[aura.stage] = true
			await process_frame
		check(stages.has("ready"), "%s: reaches the ready moment (%s)" % [id, ",".join(stages.keys())])
		check(not aura.arriving, "%s: entrance ends by itself" % id)
		if id in ["ziking", "ep", "star"]:
			check(stages.has("kiss"), "%s: kisses the weapon(s) in the entrance" % id)
		if id in ["goodshina", "star"]:
			check(stages.has("catwalk"), "%s: catwalks after landing" % id)
		check(player.is_physics_processing(), "%s: control handed back" % id)
		check(root.get_viewport().get_camera_3d() == cam0, "%s: game camera back" % id)
		# entrances now walk / run / catwalk a few metres forward (never through a wall)
		check(player.global_position.distance_to(p0) < 7.5, "%s: hero ends close to the start (%.1f m)" % [id, player.global_position.distance_to(p0)])
		var m = player.get_node("CharacterPresentation")
		check(m.visual_root == null or m.visual_root.visible, "%s: hero visible after" % id)
	# skipping
	aura.play_arrival()
	await create_timer(0.7).timeout
	var ev := InputEventKey.new(); ev.pressed = true; ev.keycode = KEY_SPACE
	root.push_input(ev)
	for i in 3: await process_frame
	check(not aura.arriving, "any key skips the entrance")
	var n0: int = aura.signatures_played
	aura.play_signature()
	check(aura.signatures_played == n0 + 1, "signature move plays")
	print("HERO AURA: %d failure(s)" % failures)
	quit(failures)
