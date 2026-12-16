extends SceneTree
## Settings screen: graphics quality, frame rate and camera sensitivity apply and reset.
var fails := 0
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _initialize(): _run.call_deferred()
func _run():
	change_scene_to_file("res://scenes/main.tscn")
	for i in 30: await process_frame
	var s: BQGameSettings = null
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n is BQGameSettings: s = n
	_check(s != null, "settings screen is in the city")
	if s == null:
		quit(1); return
	var player = current_scene.get_node("Player")
	s.quality_option.select(0); s.quality_option.item_selected.emit(0)
	_check(is_equal_approx(root.get_viewport().scaling_3d_scale, 0.67), "LOW quality lowers the render resolution")
	s.fps_option.select(0); s.fps_option.item_selected.emit(0)
	_check(Engine.max_fps == 30, "30 FPS cap applies")
	s.sensitivity_slider.value = 2.0
	_check(is_equal_approx(player.mouse_sensitivity, 0.006), "camera sensitivity speeds up the look")
	_check(s.get("address_edit") == null, "old server address box is gone")
	s._reset_settings()
	var medium_scale := 0.8 if OS.has_feature("mobile") else 0.9
	_check(is_equal_approx(root.get_viewport().scaling_3d_scale, medium_scale) and Engine.max_fps == 60 and is_equal_approx(player.mouse_sensitivity, 0.003), "RESET restores medium quality, 60 FPS and normal look speed")
	print("settings_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)
