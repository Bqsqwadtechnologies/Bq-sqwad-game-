extends SceneTree
## Full boot timing (Jan 2027): splash -> home page -> DEPLOY -> city finished, like a phone
## (streamed city). Prints each stage and every frame slower than 50 ms.
##   godot --headless --path . -s res://tools/ai/flow_time.gd
var _t0 := 0
var _stage := "splash"
func _initialize() -> void: _run.call_deferred()
func _mark(s: String) -> void:
	print("STAGE %-14s at %6d ms" % [s, Time.get_ticks_msec() - _t0]); _stage = s
func _run() -> void:
	BQCity.force_stream = true
	_t0 = Time.get_ticks_msec()
	change_scene_to_file("res://scenes/bq_splash.tscn")
	var last := Time.get_ticks_msec()
	var worst := {}
	var home_started := false
	var done := false
	for i in 3000:
		await process_frame
		var now := Time.get_ticks_msec()
		var dt := now - last
		last = now
		worst[_stage] = maxi(int(worst.get(_stage, 0)), dt)
		if dt > 50: print("  slow frame %d ms during %s" % [dt, _stage])
		var cs := current_scene
		if cs == null: continue
		var n := cs.scene_file_path.get_file()
		if n == "home_page.tscn" and _stage == "splash":
			_mark("home_shown")
		elif _stage == "home_shown" and not home_started:
			# let the home page sit for 0.5 s like a player glancing at it
			if now - _t0 > 0: 
				await create_timer(0.5).timeout
				last = Time.get_ticks_msec()
				home_started = true; _mark("deploy_pressed")
				cs.call("_start_game")
		elif n == "main.tscn" and _stage == "deploy_pressed":
			_mark("mission_scene")
		elif _stage == "mission_scene":
			var city = cs.find_child("LandlyCity", true, false)
			if city != null and not bool(city.get("streaming")):
				_mark("city_done"); done = true; break
	print("WORST per stage: ", worst)
	print("FLOW done=%s total=%d ms" % [str(done), Time.get_ticks_msec() - _t0])
	quit()
