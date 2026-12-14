extends SceneTree
## Fighting aura: hit-stop, shake, slow motion on the last enemy / boss / ultimate, time always comes back.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var feel = root.get_node_or_null("BQCombatFeel")
	check(feel != null, "BQCombatFeel autoload exists")
	check(not feel.enabled, "off in headless runs unless a test turns it on")
	feel.enabled = true
	change_scene_to_file("res://scenes/main.tscn")
	for i in 30: await process_frame
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var fov0 := cam.fov
	var h0 := cam.h_offset
	feel.hit_stop(0.08)
	check(Engine.time_scale < 0.2, "hit-stop freezes the action")
	await create_timer(0.3, true, false, true).timeout
	for i in 20: await process_frame
	check(is_equal_approx(Engine.time_scale, 1.0), "time comes back after hit-stop")
	feel.slow_motion(0.25, 0.4, "test")
	check(Engine.time_scale <= 0.26 and feel.slow_active, "slow motion runs")
	await create_timer(0.2, true, false, true).timeout
	cam = root.get_viewport().get_camera_3d()
	check(cam.fov < fov0 - 1.0, "camera pushes in during slow motion")
	await create_timer(1.6, true, false, true).timeout
	check(is_equal_approx(Engine.time_scale, 1.0) and not feel.slow_active, "slow motion ends")
	check(absf(cam.fov - fov0) < 0.01, "camera zoom restored exactly")
	feel.shake(0.3, 0.2)
	for i in 3: await process_frame
	await create_timer(0.5, true, false, true).timeout
	for i in 3: await process_frame
	check(absf(cam.h_offset - h0) < 0.05, "shake leaves the shoulder camera where it was")
	# last enemy of a fight -> slow motion
	var es = root.get_node("BQEnemySystem")
	var e: Node = null
	for x in es.active_enemies:
		if is_instance_valid(x): e = x; break
	if e != null:
		for x in es.active_enemies.duplicate():
			if is_instance_valid(x) and x != e: x.queue_free()
		await process_frame
		e.take_damage(99999)
		await process_frame
		check(feel.last_reason == "last enemy" or feel.last_reason == "boss down", "defeating the last enemy plays slow motion (%s)" % feel.last_reason)
	else:
		check(true, "no enemies in scene (skipped kill check)")
	feel._on_ability("Star Nova")
	check(feel.last_reason == "ultimate", "ultimates play slow motion")
	await create_timer(1.5, true, false, true).timeout
	for i in 20: await process_frame
	check(is_equal_approx(Engine.time_scale, 1.0), "time is normal at the end")
	print("COMBAT FEEL: %d failure(s)" % failures)
	quit(failures)
