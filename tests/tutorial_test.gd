extends SceneTree
## First-time tutorial: steps complete by doing them, NEXT/SKIP work, it is remembered, and HOW TO PLAY replays it.
var fails := 0
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _initialize(): _run.call_deferred()
func _tap(action: String) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
func _wait_step(t: BQTutorial, from: int) -> bool:
	for i in 120:
		await process_frame
		if t.step != from or not t.active:
			return true
	return false
func _run():
	BQTutorial.set_done(false)
	_check(not BQTutorial.is_done(), "a new player has not seen the tutorial")
	change_scene_to_file("res://scenes/main.tscn")
	for i in 30: await process_frame
	var t := get_first_node_in_group("bq_tutorial") as BQTutorial
	_check(t != null, "tutorial is in the mission")
	if t == null:
		quit(1); return
	t.start()
	await process_frame
	_check(t.active and t.card.visible and t.step == 0 and t.title_label.text == "MOVE", "tutorial opens on MOVE")
	var player := current_scene.get_node("Player") as Node3D
	player.global_position += Vector3(5, 0, 0)
	_check(await _wait_step(t, 0), "walking finishes MOVE")
	_check(t.title_label.text == "LOOK AROUND", "then LOOK AROUND")
	for i in 6:
		var d := InputEventScreenDrag.new()
		d.relative = Vector2(60, 0)
		d.position = Vector2(900, 300)
		root.push_input(d)
	_check(await _wait_step(t, 1), "dragging the camera finishes LOOK AROUND")
	var order := [["jump", "JUMP"], ["attack", "FIGHT"], ["ability_primary", "HERO POWER"], ["interact", "ACTION"], ["character_select", "FIVE HEROES"], ["map", "MISSION & MAP"]]
	for pair in order:
		_check(t.title_label.text.begins_with(pair[1]), "step %s shows" % pair[1])
		var s := t.step
		await _tap(pair[0])
		_check(await _wait_step(t, s), "%s finishes %s" % [pair[0], pair[1]])
		# close anything the action opened (hero picker, map)
		for n in current_scene.find_children("*", "CanvasLayer", true, false):
			if n.has_method("close_map"): n.close_map()
	_check(t.step == t.STEPS.size() - 1 and t.next_button.text == "LET'S GO!", "last step READY offers LET'S GO!")
	t.next_button.pressed.emit()
	await process_frame
	_check(not t.active and not t.card.visible and BQTutorial.is_done(), "finishing hides it and remembers it")
	var menu := get_first_node_in_group("bq_pause_menu") as BQPauseMenu
	menu.open_menu()
	await process_frame
	menu.buttons["tutorial"].pressed.emit()
	await process_frame
	_check(t.active and t.step == 0 and not paused and not menu.is_open, "HOW TO PLAY replays it with the game running")
	t.next_button.pressed.emit()
	await process_frame
	_check(t.step == 1, "NEXT moves on without doing the step")
	t.skip_button.pressed.emit()
	await process_frame
	_check(not t.active and not t.card.visible and BQTutorial.is_done(), "SKIP closes it for good")
	print("tutorial_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)
