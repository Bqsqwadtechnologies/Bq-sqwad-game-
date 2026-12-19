extends SceneTree
## LIFE RULES: one life, one hidden extra life shown in 3 places, no refill, game over after that.
var fails := 0
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _initialize(): _run.call_deferred()
func _wait(n: int) -> void:
	for i in n: await process_frame
func _run():
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(30)
	var pl := current_scene.get_node("Player")
	var lr := pl.get_node_or_null("LifeRules") as BQLifeRules
	_check(lr != null, "hero carries the life rules")
	if lr == null:
		quit(1); return
	await create_timer(1.6).timeout
	_check(lr.pickups.size() == 3, "the one extra life is shown in 3 places")
	for p in lr.pickups:
		_check(p.global_position.distance_to(pl.global_position) > 15.0, "extra-life spot is away from the start")
	var menu := get_first_node_in_group("bq_pause_menu")
	_check(menu != null and not menu.buttons.has("life"), "no REFILL LIFE button")
	_check(lr.take_extra_life() and lr.has_extra_life(), "taking it from one spot gives the extra life")
	await _wait(2)
	var left := 0
	for i in 3:
		if current_scene.get_node_or_null("ExtraLife%d" % (i + 1)) != null: left += 1
	_check(left == 0, "the other two spots vanish")
	_check(not lr.take_extra_life(), "it can only be taken once")
	pl.take_damage(100000)
	await create_timer(pl.respawn_delay + 0.6).timeout
	_check(not pl.defeated_state and pl.health == pl.max_health and not lr.has_extra_life(), "first defeat uses the extra life: back up on the spot")
	pl.take_damage(100000)
	await create_timer(pl.respawn_delay + 2.4).timeout
	_check(lr.is_game_over and pl.defeated_state, "second defeat: game over, hero stays down")
	var go := current_scene.get_node_or_null("GameOverScreen")
	_check(go != null and paused, "GAME OVER screen shows and the game stops")
	paused = false
	print("RESULT: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
