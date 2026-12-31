extends SceneTree
## LIVE WEATHER (31 Dec 2026): the shared schedule picks clear / cloudy / rain / storm the same way for everyone;
## a forced storm darkens the sky, rains around the camera, soaks the streets, kills hard shadows, strikes
## lightning (bolt + flash that fades back); rain stops under a roof; clearing up stops the rain and dries the roads.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await process_frame
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var counts := {}
	for s in 2000:
		var st := BQWeather.state_for_slot(s)
		counts[st] = int(counts.get(st, 0)) + 1
	print("schedule over 2000 slots ", counts)
	_check(counts.size() == 4 and int(counts.get("clear", 0)) > 600 and int(counts.get("storm", 0)) > 80, "the shared schedule has all four kinds of weather, mostly clear")
	_check(BQWeather.state_for_slot(123456) == BQWeather.state_for_slot(123456), "the same slot gives the same weather on every phone")
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var w: BQWeather = current_scene.find_child("Weather", true, false)
	_check(w != null, "weather is running in the live game")
	if w == null:
		quit(1)
		return
	var dn = current_scene.find_child("DayNight", true, false)
	dn.set_forced_hour(13.0)
	w.force_now("storm")
	await _frames(20)
	var rain: MeshInstance3D = w.get_node("Rain")
	var rm: ShaderMaterial = rain.material_override
	var cam := root.get_viewport().get_camera_3d()
	print("camera at ", cam.global_position if cam else Vector3.ZERO, " sheltered=", w.sheltered)
	_check(float(dn.sky_mat.get_shader_parameter("storm")) > 0.8, "storm: the sky turns heavy grey (storm %.2f)" % float(dn.sky_mat.get_shader_parameter("storm")))
	_check(float(dn.sky_mat.get_shader_parameter("cloud_cover")) > 0.9, "storm: thick cloud cover")
	_check(not dn.sun.shadow_enabled, "storm: no hard sun shadows")
	_check(w.wet > 0.95, "storm: the streets are soaked")
	var road: StandardMaterial3D = w._road[0][0] if w._road.size() > 0 else null
	_check(road != null and road.roughness < 0.4, "wet road is glossy (roughness %.2f, %d road materials)" % [road.roughness if road else -1.0, w._road.size()])
	if not w.sheltered:
		_check(rain.visible and float(rm.get_shader_parameter("amount")) > 0.9, "rain falls around the camera (amount %.2f)" % float(rm.get_shader_parameter("amount")))
		_check(w._rain_snd.playing, "the rain sound plays")
	var amb0: float = dn.env.ambient_light_energy
	w.strike()
	await _frames(2)
	_check(w.strikes == 1 and w.get_node("LightningBolt").visible, "lightning strikes with a visible bolt")
	_check(dn.env.ambient_light_energy > amb0 + 0.5, "the city flashes (ambient %.2f -> %.2f)" % [amb0, dn.env.ambient_light_energy])
	await create_timer(1.2).timeout
	_check(absf(dn.env.ambient_light_energy - amb0) < 0.05, "the flash fades back (%.2f)" % dn.env.ambient_light_energy)
	_check(not w.get_node("LightningBolt").visible, "the bolt disappears")
	var roof := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(30, 0.5, 30)
	cs.shape = bs
	roof.add_child(cs)
	current_scene.add_child(roof)
	roof.global_position = cam.global_position + Vector3(0, 6, 0)
	await create_timer(2.5).timeout
	_check(w.sheltered and float(rm.get_shader_parameter("amount")) < 0.1, "under a roof the rain stops (amount %.2f)" % float(rm.get_shader_parameter("amount")))
	roof.queue_free()
	await create_timer(2.5).timeout
	_check(not w.sheltered and float(rm.get_shader_parameter("amount")) > 0.8, "back in the open it rains again")
	w.force("clear")
	await create_timer(14.0).timeout
	_check(w.rain_amount() < 0.15, "clearing up: the rain eases off (%.2f)" % w.rain_amount())
	_check(float(dn.sky_mat.get_shader_parameter("storm")) < 0.3, "clearing up: the sky brightens")
	_check(w.wet < 1.0, "the streets start to dry (%.2f)" % w.wet)
	w.force_now("clear")
	await _frames(10)
	_check(not rain.visible and dn.sun.shadow_enabled, "clear: no rain and the sun casts shadows again")
	print("RESULT ", "OK" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
