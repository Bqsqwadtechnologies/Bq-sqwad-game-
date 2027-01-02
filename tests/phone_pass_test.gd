extends SceneTree
## PHONE PASS (Jan 2027): the city streams in without long frames and ends identical to the one-shot build;
## LOW quality has no sun shadows and a shorter draw distance; weak phones start on LOW; the FPS overlay text;
## animations are compressed; teammates use the main hero model.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	# 1. one-shot reference build
	var ref := BQCity.new()
	root.add_child(ref)
	ref.build()
	var ref_stats: Dictionary = ref.stats.duplicate()
	var ref_sky := ref.skyline.size()
	ref.free()
	# 2. streamed build, measure the longest frame
	var city := BQCity.new()
	root.add_child(city)
	var done := [false]
	city.built.connect(func(): done[0] = true)
	city.build_async(Vector3.ZERO)
	_check(city.streaming, "city is streaming after build_async returns")
	var worst := 0
	var frames := 0
	var last := Time.get_ticks_msec()
	while not done[0] and frames < 3000:
		await process_frame
		var now := Time.get_ticks_msec()
		worst = maxi(worst, now - last)
		last = now
		frames += 1
	print("streamed over %d frames, longest frame %d ms" % [frames, worst])
	_check(done[0], "streamed city finished")
	_check(frames > 5, "work was spread over several frames (%d)" % frames)
	# the whole frame too, not just the city's own slice: a new shader built on first draw used to freeze 230 ms
	_check(worst < 150, "no frozen frame while the city appears (longest %d ms)" % worst)
	_check(city.max_step_ms < 60, "each slice of city work is short (%d ms, longest whole frame %d ms)" % [city.max_step_ms, worst])
	for k in ["buildings", "stores", "lifts", "floors", "balconies", "boxes", "meshes", "walk_in"]:
		_check(int(city.stats[k]) == int(ref_stats[k]), "streamed %s %d == one-shot %d" % [k, int(city.stats[k]), int(ref_stats[k])])
	_check(city.skyline.size() == ref_sky, "skyline records identical")
	# 3. LOW quality
	var gfx = root.get_node_or_null("BQGraphics")
	_check(gfx != null, "BQGraphics autoload")
	if gfx != null:
		var saved := int(gfx.quality)
		gfx.quality = 0
		_check(is_equal_approx(gfx.view_scale(), 0.65), "LOW draws the city at 65 % distance")
		_check(not gfx.shadows_allowed(), "LOW: no sun shadows allowed")
		var sun := DirectionalLight3D.new()
		sun.name = "Sun"
		sun.shadow_enabled = true
		root.add_child(sun)
		gfx.tune_sun(sun)
		_check(not sun.shadow_enabled, "LOW turns the sun shadow off")
		sun.free()
		var low_city := BQCity.new()
		root.add_child(low_city)
		low_city.build()
		var mi := low_city.find_child("*", true, false)
		var far := 0.0
		for m in low_city.find_children("*", "MeshInstance3D", true, false):
			far = maxf(far, (m as MeshInstance3D).visibility_range_end)
		_check(far > 0.0 and far <= 480.0 * 0.65 + 0.1, "LOW city meshes end at %.0f m" % far)
		low_city.free()
		gfx.quality = 1
		_check(is_equal_approx(gfx.view_scale(), 1.0) and gfx.shadows_allowed(), "MEDIUM keeps full distance + shadows")
		gfx.quality = saved
		_check(gfx.weak_device("gl_compatibility"), "phones without Vulkan count as weak")
	# 4. FPS overlay text
	var txt := BQGameSettings.fps_text(0.033)
	print(txt)
	_check(txt.contains("FPS") and txt.contains("draws") and txt.contains("RAM") and txt.contains("slowest 33 ms"), "FPS overlay shows fps, slowest frame, draws, memory")
	# 5. compressed animations
	var z := (load("res://assets/characters/ziking/ziking.glb") as PackedScene).instantiate()
	var ap := z.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var comp := 0
	for a in ap.get_animation_list():
		var an := ap.get_animation(a)
		if an.get_track_count() > 0 and an.track_is_compressed(0): comp += 1
	_check(comp > 30, "hero clips are compressed (%d)" % comp)
	z.free()
	var lib := load("res://assets/animations/retarget/ella.res") as AnimationLibrary
	_check(lib.has_animation("walk") and not lib.get_animation("walk").track_is_compressed(0), "ella walk stays editable for the catwalk")
	_check(lib.get_animation("idle").track_is_compressed(0), "baked idle clip is compressed")
	# 6. teammate model
	_check(not ResourceLoader.exists("res://assets/characters/star/star_coloured.glb"), "duplicate star_coloured.glb removed")
	var tex := load("res://assets/city/real/asphalt.jpg") as Texture2D
	_check(tex != null and tex.get_image() != null and tex.get_image().has_mipmaps(), "city photos have mipmaps")
	print("RESULT ", "OK" if failures == 0 else "FAILED (%d)" % failures)
	quit(1 if failures else 0)
