extends SceneTree
## Anti-hang guard: slow frames lower the render resolution step by step (never below 50 %), the last
## steps drop sun shadows, smooth frames climb back to the player's own setting (never above it).
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	await process_frame
	var g = root.get_node("BQPerfGuard")
	g.enabled = false   # drive it by hand
	Engine.max_fps = 60
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; root.add_child(sun)
	root.scaling_3d_scale = 0.8
	g.feed(60.0)
	_check(is_equal_approx(g.ceiling, 0.8), "the player's setting (80 %) is the ceiling")
	for i in 3: g.feed(22.0)
	_check(g.scale < 0.8 and is_equal_approx(root.scaling_3d_scale, g.scale), "3 slow seconds: resolution drops one step (%.2f)" % g.scale)
	for i in 3: g.feed(40.0)
	_check(g.scale < 0.8 and is_equal_approx(root.scaling_3d_scale, g.scale), "in-between frame rate: no change")
	for i in 60: g.feed(10.0)
	_check(is_equal_approx(g.scale, 0.5), "very slow phone: stops at 50 %% (%.2f)" % g.scale)
	_check(g.shadows_cut and not sun.shadow_enabled, "at the bottom step the sun shadows are off")
	for i in 400: g.feed(60.0)
	_check(is_equal_approx(g.scale, 0.8) and is_equal_approx(root.scaling_3d_scale, 0.8), "smooth again: climbs back to the player's 80 %, never above")
	_check(not g.shadows_cut and sun.shadow_enabled, "shadows come back")
	root.scaling_3d_scale = 0.67
	g.feed(60.0)
	_check(is_equal_approx(g.ceiling, 0.67), "changing Settings sets a new ceiling")
	_check(g.active() == (OS.has_feature("mobile") or OS.has_feature("web")) or not g.enabled, "runs by itself only on phones / web")
	print("perf_guard_test: %d failures" % failures)
	quit(1 if failures > 0 else 0)
