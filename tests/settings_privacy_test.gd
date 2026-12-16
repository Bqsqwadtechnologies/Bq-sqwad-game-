extends SceneTree
## Settings: touch button size/opacity, FPS counter, PRIVACY & DATA (leaderboard sharing, policy, erase) and
## the leaderboard name filter.
var fails := 0
const CS := preload("res://scripts/cloud_sync.gd")
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _initialize(): _run.call_deferred()
func _run():
	var cloud = root.get_node_or_null("BQCloud")
	if cloud != null:
		cloud.enabled = false          # no real network calls from the test
	change_scene_to_file("res://scenes/main.tscn")
	for i in 30: await process_frame
	var s: BQGameSettings = null
	for n in root.find_children("*", "CanvasLayer", true, false):
		if n is BQGameSettings: s = n
	_check(s != null, "settings screen is in the city")
	if s == null:
		quit(1); return
	var mc = current_scene.get_node_or_null("MobileControls")
	_check(mc != null, "touch controls are in the city")
	s.button_size_slider.value = 1.25
	s.button_opacity_slider.value = 0.5
	await process_frame
	_check(mc != null and is_equal_approx(mc.ui_size, 1.25), "TOUCH BUTTON SIZE makes the buttons bigger")
	_check(mc != null and is_equal_approx(mc.root_control.modulate.a, 0.5), "TOUCH BUTTON OPACITY makes the buttons see-through")
	var cfg := ConfigFile.new()
	cfg.load("user://bq_sqwad_settings.cfg")
	_check(is_equal_approx(float(cfg.get_value("controls", "button_size", 0)), 1.25), "button size is saved")
	s.fps_counter_check.button_pressed = true
	for i in 40: await process_frame
	_check(s.fps_label.visible and s.fps_label.text.contains("FPS"), "FPS counter shows (%s)" % s.fps_label.text)
	var player = current_scene.get_node("Player")
	s.invert_y_check.button_pressed = true
	var p0: float = player.camera_pitch
	player._rotate_camera(Vector2(0, 20))
	_check(player.invert_look_y and player.camera_pitch > p0, "INVERT CAMERA turns dragging down into looking up")
	var vp: Vector2 = root.get_viewport().get_visible_rect().size
	var jx: float = mc.joystick_instance.position.x
	s.left_handed_check.button_pressed = true
	await process_frame
	_check(mc.left_handed and mc.joystick_instance.position.x > vp.x * 0.5 and jx < vp.x * 0.5, "LEFT-HANDED moves the joystick to the right")
	_check(mc.buttons_dict["attack"].position.x < vp.x * 0.5, "LEFT-HANDED moves ATTACK to the left")
	s._reset_settings()
	await process_frame
	_check(not player.invert_look_y and mc.joystick_instance.position.x < vp.x * 0.5, "RESET brings back normal look and right-handed layout")
	_check(mc != null and is_equal_approx(mc.ui_size, 1.0) and is_equal_approx(mc.root_control.modulate.a, 1.0) and not s.fps_label.visible, "RESET brings back normal buttons and hides FPS")
	# privacy
	_check(s.share_check != null, "PRIVACY & DATA has the leaderboard switch")
	s.share_check.button_pressed = false
	_check(cloud != null and cloud.share_scores == false, "turning it off stops sharing scores")
	s.share_check.button_pressed = true
	_check(cloud != null and cloud.share_scores == true, "turning it on shares again")
	s.open_privacy_policy()
	_check(s.privacy_panel != null and s.privacy_panel.visible and not s.PRIVACY_TEXT.contains("30 days"), "privacy policy opens in the game")
	var old_id: String = cloud.player_id
	s.erase_cloud_data()
	await process_frame
	_check(cloud.player_id != old_id and cloud.share_scores == false, "ERASE gives a new private id and stops sharing")
	_check(s._erased_id == old_id, "full-deletion request will quote the old id")
	# name filter + hidden rows
	_check(CS.safe_name("  Ziking_99 ") == "Ziking_99", "normal names are kept")
	_check(CS.safe_name("fuck3r") == "Hero" and CS.safe_name("a") == "Hero", "rude or empty names become Hero")
	var rows: Array = CS.visible_entries([{"display_name": "Deleted player", "rank": 1}, {"display_name": "Ann", "rank": 2}])
	_check(rows.size() == 1 and int(rows[0]["rank"]) == 1, "cleared players are left off the board and ranks recount")
	print("settings_privacy_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)
