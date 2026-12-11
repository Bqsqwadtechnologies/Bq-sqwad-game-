extends SceneTree
## Saves screenshots of the homepage, mission select, character select, then deploys as EP.
##   xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tests/home_capture.gd -- /tmp/home_shots

var out_dir := "/tmp/home_shots"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)

func _run() -> void:
	change_scene_to_file("res://scenes/home_page.tscn")
	await _frames(20)
	var home := current_scene
	await _shot("01_home")
	home.scroll_container.scroll_vertical = 420
	await _frames(5)
	await _shot("02_home_scrolled")
	home.scroll_container.scroll_vertical = 0
	home._open_mission_modal()
	await _frames(5)
	await _shot("03_mission_select")
	home.mission_modal.visible = false
	home._open_character_modal()
	await _frames(5)
	await _shot("04_character_select")
	home._on_hero_picked("ep")
	await _frames(5)
	home.scroll_container.scroll_vertical = 420
	await _frames(5)
	await _shot("05_ep_selected")
	home._on_deploy_pressed()
	await _frames(200)
	await _shot("06_city_as_ep")
	quit()
