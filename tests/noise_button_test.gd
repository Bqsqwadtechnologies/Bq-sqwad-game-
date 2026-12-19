extends SceneTree
## The in-game NOISE button really lowers the city's background noise (Environment bus) and saves it.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	var pm: BQPauseMenu = null
	for n in get_nodes_in_group("bq_pause_menu"): pm = n
	check(pm != null and pm.noise_button != null and pm.panel.is_ancestor_of(pm.noise_button), "NOISE control lives in the pause menu (not on the HUD)")
	var env := AudioServer.get_bus_index("Environment")
	check(env >= 0, "Environment (background noise) bus exists")
	var on_env := 0
	var total := 0
	for p in current_scene.find_children("*", "AudioStreamPlayer3D", true, false):
		if p.autoplay or p.playing:
			total += 1
			if p.bus == "Environment": on_env += 1
	# owner rule (19 Dec 2026): no background noise at all in the city
	check(on_env == 0, "no looping city noise plays (%d of %d)" % [on_env, total])
	var levels := []
	for i in 4:
		pm.cycle_noise()
		await process_frame
		levels.append(snappedf(pm.noise_level(), 0.01))
	print("levels ", levels, " label ", pm.noise_button.text)
	check(0.0 in levels, "a few taps turn background noise OFF")
	pm.cycle_noise(); await process_frame  # back up
	for i in 4:
		if pm.noise_level() <= 0.01: break
		pm.cycle_noise(); await process_frame
	check(AudioServer.get_bus_volume_db(env) <= -79.0, "OFF really silences the Environment bus (%.1f dB)" % AudioServer.get_bus_volume_db(env))
	var cfg := ConfigFile.new(); cfg.load("user://settings.cfg")
	print("saved ", cfg.get_value("audio", "area_sound_volume", -1))
	pm.cycle_noise(); await process_frame
	check(pm.noise_level() > 0.9 and AudioServer.get_bus_volume_db(env) > -1.0, "tapping again brings it back to 100%")
	pm.step_noise(-0.1); await process_frame
	check(pm.noise_level() < 0.95, "pause-menu − lowers background sound (%.2f)" % pm.noise_level())
	pm.step_noise(0.1); await process_frame
	check(pm.noise_level() > 0.95, "pause-menu + raises it back")
	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
