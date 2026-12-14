extends SceneTree
## Screenshots of each hero's entrance (mid-entrance, title card up).
func _initialize() -> void:
	_run.call_deferred()
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/aura_%s.png" % n)
func _run() -> void:
	BQHeroAura.auto_play = false
	change_scene_to_file("res://scenes/main.tscn")
	for i in 40: await process_frame
	var player = current_scene.get_node("Player")
	var aura = player.get_node("HeroAura")
	var cs = player.get_node("CharacterSystem")
	for id in ["ziking", "ep", "goodshina", "star", "ella"]:
		cs.select_character(id)
		await create_timer(0.6).timeout
		aura.hero_id = id
		aura.play_arrival()
		await create_timer(1.2 if id == "ziking" else 0.85).timeout
		await _shot(id + "_a")
		await create_timer(1.6).timeout
		await _shot(id + "_b")
		while aura.arriving: await process_frame
	quit()
