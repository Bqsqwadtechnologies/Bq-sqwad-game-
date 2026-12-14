extends SceneTree
## HOME PAGE: drags scroll the page from anywhere, coins/BQ Credits are big and shining with a coin
## spray when coins are added, the CHARACTERS tile cycles through the real heroes, wins rain flowers.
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
	root.size = Vector2i(1280, 600)   # a phone-like short screen, so the page has to scroll
	change_scene_to_file("res://scenes/home_page.tscn")
	await _frames(8)
	var home := current_scene as BQHomePage
	var sc := home.scroll_container
	var stoppers := 0
	for c in sc.find_children("*", "Control", true, false):
		if (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP and not (c is ScrollBar):
			stoppers += 1
			print("  stops drag: ", c.get_path(), " ", c.get_class())
	_check(stoppers == 0, "nothing on the page swallows a scroll drag (%d)" % stoppers)
	await _frames(4)
	var content := sc.get_child(0) as Control
	_check(content.size.y > sc.size.y, "page is taller than the screen, so it scrolls (%d > %d)" % [content.size.y, sc.size.y])
	# (Godot only drag-scrolls on a real touchscreen, so the drag itself is checked on the phone; here we
	#  check the page is scrollable and that every tile lets the drag through.)
	sc.scroll_vertical = 200
	await _frames(2)
	_check(sc.scroll_vertical > 0, "the page scrolls down")
	# coins
	_check(home.credits_label.get_theme_font_size("font_size") >= 22, "BQ Credits text is big")
	_check(home.credits_label.text.ends_with("BQ CREDITS"), "says BQ CREDITS")
	var before := home.get_child_count()
	var state := root.get_node("/root/BQGameState")
	var c0: int = state.credits
	state.add_credits(50)
	await _frames(2)
	_check(home.get_child_count() >= before + 10, "coins spray when coins are added")
	state.credits = c0
	# characters tile
	var pic := home.chars_tile.get_node("Picture") as TextureRect
	var first := String(pic.get_meta("hero", ""))
	home.next_hero_in_tile()
	await create_timer(0.7).timeout
	_check(String(pic.get_meta("hero", "")) != first and String(pic.get_meta("hero", "")) != "", "CHARACTERS tile shifts to the next hero (%s → %s)" % [first, pic.get_meta("hero", "")])
	_check(not String(pic.texture.resource_path).contains("tile_characters"), "tile shows the game's own hero, not the old picture")
	_check(home.chars_tile.get_node_or_null("LockBadge") != null, "locked heroes have a blinking lock")
	# win
	var layer := CanvasLayer.new(); root.add_child(layer)
	BQCelebration.flowers_rain(layer, 30)
	_check(layer.get_child_count() == 30, "flowers and confetti fall on a win")
	print("HOME POLISH: %d failures" % failures)
	quit(1 if failures > 0 else 0)
