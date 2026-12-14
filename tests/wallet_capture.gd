extends SceneTree
## Screenshots of the BQ COIN / BQ CREDITS splash on the home page.
func _initialize() -> void:
	_run.call_deferred()
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/wallet_%s.png" % n)
func _run() -> void:
	change_scene_to_file("res://scenes/home_page.tscn")
	for i in 30: await process_frame
	var gs = root.get_node("BQGameState")
	gs.add_coins(500)
	await create_timer(0.55).timeout
	await _shot("coin_splash")
	await create_timer(2.5).timeout
	gs.add_credits(250)
	await create_timer(0.55).timeout
	await _shot("credit_splash")
	quit()
