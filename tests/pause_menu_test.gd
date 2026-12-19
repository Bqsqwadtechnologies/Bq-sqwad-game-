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
	for k in ["resume", "restart", "reload", "life", "change_weapon", "buy_weapon", "settings", "tutorial", "home"]:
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
	# REFILL LIFE, CHANGE WEAPON and the LIVE 20-second rule
	change_scene_to_file("res://scenes/main.tscn")
	for i in 40: await process_frame
	menu = get_first_node_in_group("bq_pause_menu") as BQPauseMenu
	var pl := current_scene.get_node("Player")
	pl.health = 10
	menu.open_menu()
	menu.buttons["life"].pressed.emit()
	await process_frame
	_check(pl.health == pl.max_health, "REFILL LIFE fills the hero's life")
	var gs := root.get_node("BQGameState")
	var ar := pl.get_node("HeroArsenal")
	var hero: String = ar.hero_id()
	var extra := "ar_%s_02" % hero
	if not gs.ar_owned.has(extra):
		gs.ar_owned.append(extra)
	var before := String(ar.slot_item(0).get("id", ""))
	menu.buttons["change_weapon"].pressed.emit()
	await process_frame
	var after := String(ar.slot_item(0).get("id", ""))
	_check(after != before and after != "", "CHANGE WEAPON puts another owned weapon on W1 (%s -> %s)" % [before, after])
	_check(ar.owned_count() >= 2, "hero owns 2+ weapons, so the HUD CHANGE button can show")
	menu.resume()
	menu._froze_tree = false
	menu.is_open = true
	menu.live_left = BQPauseMenu.LIVE_PAUSE_SECONDS
	menu._refresh_live_note()
	_check(menu.note_label.text.contains("20"), "live pause shows a 20 s countdown (%s)" % menu.note_label.text)
	menu._process(BQPauseMenu.LIVE_PAUSE_SECONDS + 0.1)
	_check(not menu.is_open, "live pause ends by itself after 20 s")
	print("pause_menu_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)
