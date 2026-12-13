extends SceneTree
## Screenshots of the driving view (chase + hood + cockpit) with the drive HUD.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/drive_capture.gd
func _initialize() -> void: _run.call_deferred()
func _frames(n: int) -> void:
	for i in n: await process_frame
func _shot(n: String) -> void:
	await _frames(6)
	root.get_viewport().get_texture().get_image().save_jpg("/tmp/live_shots/drive_%s.jpg" % n, 0.85)
func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/live_shots")
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(60)
	var player := current_scene.get_node("Player")
	var ci := player.get_node("CityInteract")
	root.get_node("BQGameState").add_credits(500)
	var dn := current_scene.get_node_or_null("DayNight")
	if dn != null: dn.set_forced_hour(11.0)
	var car: BQCityCar = null
	for c in ci.cars:
		if c.display_name == "SUPERCAR 2026": car = c
	ci.rented_car = car
	ci.enter_car(car, "driver")
	ci.drive_hud._touch[1] = "gas"
	await _frames(70)
	ci.drive_hud._touch.clear()
	await _shot("chase")
	ci.drive_hud.cycle_view(); ci.drive_hud.cycle_view()
	await _shot("hood")
	ci.drive_hud.cycle_view()
	await _shot("cockpit")
	ci.exit_car()
	await _shot("onfoot")
	quit()
