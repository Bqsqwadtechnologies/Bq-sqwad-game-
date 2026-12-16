extends SceneTree
## Controls guide: new players are asked (optional), NO THANKS never asks again, the guide lists every
## touch button, and Settings has SHOW ALL BUTTONS / PLAY THE TUTORIAL / tips toggle that work.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://bq_tutorial.cfg"))
	_check(not BQControlsGuide.asked_before(), "a new player has not been asked yet")
	_check(BQControlsGuide.tips_enabled(), "tips for new players are on by default")
	var guide := BQControlsGuide.new()
	root.add_child(guide)
	await process_frame
	# ask -> NO THANKS
	guide.ask_new_player.call()
	await process_frame
	var no_btn := guide.find_child("NoButton", true, false) as Button
	_check(no_btn != null and guide.is_open(), "the optional question shows YES / SEE ALL BUTTONS / NO THANKS")
	_check(guide.find_child("YesButton", true, false) != null and guide.find_child("AllButtonsButton", true, false) != null, "all three choices are there")
	no_btn.pressed.emit()
	for i in 4: await process_frame
	_check(not guide.is_open(), "NO THANKS closes it")
	_check(BQControlsGuide.asked_before(), "NO THANKS is remembered, it won't ask again")
	# full guide
	guide.show_guide()
	await process_frame
	var grid := guide.find_child("ButtonGrid", true, false) as GridContainer
	_check(grid != null and grid.get_child_count() == BQControlsGuide.BUTTONS.size() * 4, "guide lists all %d buttons" % BQControlsGuide.BUTTONS.size())
	for name in ["JUMP", "ATTACK", "FIRE", "PWR", "SPEC", "SURGE", "DASH", "ACTION", "SPRINT", "MAP"]:
		_check(guide.find_child("Chip_" + name, true, false) != null, "guide shows the %s button" % name)
	(guide.find_child("CloseGuideButton", true, false) as Button).pressed.emit()
	await process_frame
	_check(not guide.is_open(), "CLOSE hides the guide")
	# PLAY THE TUTORIAL outside the city -> runs next time in the city
	guide.start_tutorial()
	_check(BQTutorial._run_next() and not BQTutorial.is_done(), "PLAY THE TUTORIAL from the home page queues it for the next city visit")
	# settings
	var settings = load("res://scripts/game_settings.gd").new()
	root.add_child(settings)
	for i in 3: await process_frame
	var show_btn := settings.find_child("ShowControlsGuideButton", true, false) as Button
	var tut_btn := settings.find_child("ReplayTutorialButton", true, false) as Button
	var tips := settings.find_child("ControlTipsCheck", true, false) as CheckButton
	_check(show_btn != null and tut_btn != null and tips != null, "Settings has SHOW ALL BUTTONS, PLAY THE TUTORIAL and the tips switch")
	if show_btn != null:
		show_btn.pressed.emit()
		await process_frame
		_check(guide.is_open() and guide.find_child("ButtonGrid", true, false) != null, "SHOW ALL BUTTONS in Settings opens the guide")
		guide.close_guide()
	if tips != null:
		tips.button_pressed = false
		_check(not BQControlsGuide.tips_enabled(), "turning tips off is saved")
		tips.button_pressed = true
		_check(BQControlsGuide.tips_enabled(), "turning tips back on is saved")
	print("RESULT: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
