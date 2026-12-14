extends SceneTree
## ONE INPUT SYSTEM: every control is listed once, has keys (and controller buttons), no key does two
## things, every phone button presses a real action, last input is shown, remaps are saved.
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
	var bq := root.get_node("/root/BQInput")
	var saved = null
	if FileAccess.file_exists(bq.CONFIG_PATH):
		saved = FileAccess.get_file_as_string(bq.CONFIG_PATH)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var missing: Array = []
	var no_keys: Array = []
	var key_owner := {}
	var clashes: Array = []
	for action in bq.ACTIONS:
		if not InputMap.has_action(action):
			missing.append(action); continue
		var keys: Array = bq.keys_of(action)
		if keys.is_empty(): no_keys.append(action)
		for k in keys:
			if key_owner.has(k) and key_owner[k] != action:
				clashes.append("%s: %s + %s" % [OS.get_keycode_string(k), key_owner[k], action])
			key_owner[k] = action
	_check(missing.is_empty(), "every control is in the input map %s" % str(missing))
	_check(no_keys.is_empty(), "every control has a key %s" % str(no_keys))
	_check(clashes.is_empty(), "no key does two things %s" % str(clashes))
	var pad_ok := true
	for a in ["jump", "attack", "dash", "ability_primary", "ability_secondary", "ability_ultimate", "interact", "move_forward", "arsenal_a"]:
		var has := false
		for ev in InputMap.action_get_events(a):
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion: has = true
		if not has:
			pad_ok = false; print("  no controller button for ", a)
	_check(pad_ok, "main controls work on a controller")
	# every phone button presses an action that exists and that BQInput sees
	var mc := current_scene.find_child("MobileControls", true, false)
	if mc == null:
		for n in current_scene.find_children("*", "", true, false):
			if n.get_script() != null and String(n.get_script().resource_path).ends_with("mobile_controls.gd"): mc = n
	_check(mc != null, "phone controls exist")
	var dead: Array = []
	if mc != null:
		var src := FileAccess.get_file_as_string("res://scripts/mobile_controls.gd")
		var re := RegEx.new()
		re.compile('_create_action_button\\("[^"]*", "([a-z_0-9]+)"')
		for m in re.search_all(src):
			if not InputMap.has_action(m.get_string(1)): dead.append(m.get_string(1))
	_check(dead.is_empty(), "no dead phone buttons %s" % str(dead))
	# a phone tap shows as the last input
	Input.action_press("attack")
	await _frames(2)
	Input.action_release("attack")
	_check(bq.last_action == "attack", "last pressed control is tracked (%s)" % bq.last_action)
	_check(bq._label.text.contains("ATTACK"), "last input is shown on screen")
	# keyboard event goes through the same place
	var ev := InputEventKey.new(); ev.physical_keycode = KEY_SPACE; ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(2)
	var up := ev.duplicate(); up.pressed = false
	Input.parse_input_event(up)
	_check(bq.last_action == "jump", "keyboard Space = jump (%s)" % bq.last_action)
	# remap + save + load
	bq.remap_key("jump", KEY_P)
	_check(bq.keys_of("jump") == [KEY_P], "jump can be moved to P")
	var cfg := ConfigFile.new()
	_check(cfg.load(bq.CONFIG_PATH) == OK and cfg.get_value("keys", "jump") == [KEY_P], "controls saved in user://controls.cfg")
	bq.reset_controls()
	_check(bq.keys_of("jump").has(KEY_SPACE), "reset brings Space back")
	if saved != null:
		var f := FileAccess.open(bq.CONFIG_PATH, FileAccess.WRITE); f.store_string(saved); f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(bq.CONFIG_PATH))
	print("INPUT MANAGER: %d failures" % failures)
	quit(1 if failures > 0 else 0)
