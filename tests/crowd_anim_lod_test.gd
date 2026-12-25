extends SceneTree
## CROWD ANIMATION LOD: far / off-screen citizens pose every Nth frame (catching up the missed time), near
## on-screen citizens still animate every frame, and an animation keeps the right clock either way.
var failures := 0
func _ok(c: bool, msg: String) -> void:
	print(("ok    " if c else "FAIL  ") + msg)
	if not c: failures += 1
func _frames(n: int) -> void:
	for i in n: await process_frame
func _initialize() -> void:
	_run.call_deferred()
func _host(p: AnimationPlayer) -> Node3D:
	var h := p.get_parent()
	while h != null and not (h is Node3D): h = h.get_parent()
	return h as Node3D
func _run() -> void:
	var level := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	await _frames(60)
	var lod := root.get_node_or_null("BQCrowdAnimLOD") as BQCrowdAnimLOD
	_ok(lod != null, "crowd LOD manager is running")
	if lod == null:
		quit(1); return
	var n := lod._players.size()
	var cits := get_nodes_in_group("citizens").size()
	_ok(n >= 100 and n <= cits, "citizens' animation players are tracked (%d of %d citizens)" % [n, cits])
	await _frames(20)
	_ok(lod.reduced > n / 2, "most of the crowd is far away and runs reduced (%d reduced, %d full)" % [lod.reduced, lod.full_rate])
	var cam := root.get_camera_3d()
	var far_p: AnimationPlayer = null
	var near_p: AnimationPlayer = null
	for p in lod._players:
		if not is_instance_valid(p) or not p.is_playing(): continue
		var d := _host(p).global_position.distance_to(cam.global_position)
		if far_p == null and d > 200.0: far_p = p
	_ok(far_p != null, "found a far citizen")
	if far_p != null:
		_ok(far_p.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL, "far citizen animates in manual (LOD) mode")
		# the far clip keeps real time: measure over 2 s with looping wrap handled
		var len := far_p.current_animation_length
		var t0 := far_p.current_animation_position
		var ms0 := Time.get_ticks_msec()
		var adv := 0.0
		var last := t0
		for i in 120:
			await process_frame
			var t := far_p.current_animation_position
			adv += fposmod(t - last, len) if len > 0.0 else 0.0
			last = t
		var real := (Time.get_ticks_msec() - ms0) * 0.001
		_ok(adv > 0.3, "far citizen's animation still moves (%.2f s in %.2f s)" % [adv, real])
	var cit := get_nodes_in_group("citizens")[0] as Node
	var meshes := cit.find_children("*", "GeometryInstance3D", true, false)
	_ok(not meshes.is_empty() and meshes.all(func(g): return g.visibility_range_end > 0.0 and g.visibility_range_end <= BQCrowdAnimLOD.HIDE), "citizen meshes stop drawing past %d m" % int(BQCrowdAnimLOD.HIDE))
	# bring one citizen right in front of the camera: it must switch to full rate
	near_p = far_p
	if near_p != null:
		var h := _host(near_p)
		var body := h
		while body != null and not (body is LandlyHumanNPC): body = body.get_parent() as Node3D
		if body != null:
			body.set_physics_process(false)
			body.global_position = cam.global_position - cam.global_transform.basis.z * 6.0 - Vector3(0, 1.0, 0)
			await _frames(BQCrowdAnimLOD.RECHECK * 3)
			_ok(near_p.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE, "a citizen in front of the camera animates every frame again")
	print("crowd_anim_lod_test failures: %d" % failures)
	quit(1 if failures > 0 else 0)
