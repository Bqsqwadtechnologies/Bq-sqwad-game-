extends SceneTree
## In-mission pause menu: pause button, ESC, resume, settings while paused, homepage.
var fails := 0
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _initialize(): _run.call_deferred()
func _esc() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	root.push_input(e)
	var u := InputEventKey.new()
	u.keycode = KEY_ESCAPE
	u.pressed = false
	root.push_input(u)
func _run():
	change_scene_to_file("res://scenes/main.tscn")
	for i in 30: await process_frame
	var menu := get_first_node_in_group("bq_pause_menu") as BQPauseMenu
	_check(menu != null, "pause menu is in the mission")
	if menu == null:
		quit(1); return
	_check(menu.pause_button.visible and not menu.panel.visible, "pause button shows, menu hidden at start")
	_check(not paused, "mission runs at start")
	Input.action_press("move_forward")
	menu.pause_button.pressed.emit()
	await process_frame
	_check(menu.is_open and menu.panel.visible and paused, "pause button freezes the mission and opens the menu")
	_check(not Input.is_action_pressed("move_forward"), "held controls are released on pause")
	for k in ["resume", "restart", "settings", "tutorial", "home"]:
		_check(menu.buttons.has(k), "menu has %s" % k.to_upper())
	var player := current_scene.get_node("Player") as Node3D
	var p0 := player.global_position
	for i in 20: await physics_frame
	_check(player.global_position.distance_to(p0) < 0.01, "hero does not move while paused")
	menu.buttons["settings"].pressed.emit()
	await process_frame
	var s := current_scene.get_node("Settings") as BQGameSettings
	_check(s.settings_open and s.panel.visible and not menu.panel.visible, "SETTINGS opens on top of the paused game")
	_check(s.can_process(), "settings work while paused")
	_esc()
	await process_frame
	_check(not s.settings_open and menu.panel.visible and paused, "ESC closes settings back to the pause menu")
	_esc()
	await process_frame
	_check(not menu.is_open and not paused and menu.pause_button.visible, "ESC resumes the mission")
	_esc()
	await process_frame
	_check(menu.is_open and paused, "ESC pauses again")
	menu.buttons["resume"].pressed.emit()
	await process_frame
	_check(not menu.is_open and not paused, "RESUME continues the mission")
	menu.open_menu()
	menu.buttons["home"].pressed.emit()
	for i in 10: await process_frame
	_check(not paused and current_scene != null and current_scene.scene_file_path.ends_with("home_page.tscn"), "HOMEPAGE leaves the mission unpaused")
	print("pause_menu_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)
