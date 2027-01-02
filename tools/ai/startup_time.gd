extends SceneTree
## Startup timing (phone pass, Jan 2027): how long the live map takes to appear and the worst frame after.
##   godot --headless --path . -s res://tools/ai/startup_time.gd
func _initialize() -> void: _run.call_deferred()
var _added := {}
func _on_add(n: Node) -> void:
	var k := str(n.get_script().resource_path.get_file()) if n.get_script() != null else n.get_class()
	_added[k] = int(_added.get(k, 0)) + 1
func _run() -> void:
	if OS.get_environment("BQ_STREAM") == "1": BQCity.force_stream = true
	node_added.connect(_on_add)
	var t0 := Time.get_ticks_msec()
	var packed := load("res://scenes/main.tscn") as PackedScene
	var t1 := Time.get_ticks_msec()
	var main := packed.instantiate()
	root.add_child(main)
	current_scene = main
	var t2 := Time.get_ticks_msec()
	var worst := 0
	var last := Time.get_ticks_msec()
	for i in 180:
		await process_frame
		var now := Time.get_ticks_msec()
		worst = maxi(worst, now - last)
		if now - last > 40:
			var top := _added.keys()
			top.sort_custom(func(a, b): return _added[a] > _added[b])
			print("SLOW frame %d: %d ms  added: %s" % [i, now - last, str(top.slice(0, 10).map(func(k): return "%s x%d" % [k, _added[k]]))])
		_added.clear()
		last = now
	var city = main.find_child("LandlyCity", true, false)
	print("STARTUP load_scene=%d ms  build(_ready)=%d ms  worst_frame_after=%d ms  city_ready=%s  build_ms=%s" % [
		t1 - t0, t2 - t1, worst, str(city != null and (not ("streaming" in city) or not city.streaming)), str(city.build_ms if city else -1)])
	quit()
