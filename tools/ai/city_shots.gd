extends SceneTree
## Screenshots of Landly City v2 (needs a real renderer: run with --rendering-driver opengl3 under Xvfb).
## usage: godot --path . -s tools/ai/city_shots.gd -- /tmp/out_dir
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var out := "/tmp/city_shots"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 40: await process_frame
	var dn := current_scene.get_node_or_null("DayNight")
	if dn != null:
		dn.set_forced_hour(15.5)
	var pl := current_scene.get_node_or_null("Player")
	if pl != null:
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		for c in pl.find_children("*", "Camera3D", true, false): (c as Camera3D).current = false
	var cam := Camera3D.new()
	cam.far = 900.0
	current_scene.add_child(cam)
	cam.make_current()
	var hud_layers := current_scene.find_children("*", "CanvasLayer", true, false)
	for l in hud_layers: (l as CanvasLayer).visible = false
	var views := {
		"aerial": [Vector3(-200, 160, 200), Vector3(0, 0, 0)],
		"downtown": [Vector3(60, 14, 60), Vector3(150, 10, 150)],
		"park": [Vector3(0, 9, -60), Vector3(0, 2, 0)],
		"street": [Vector3(74, 1.8, -80), Vector3(74, 4, -220)],
		"suburb": [Vector3(-160, 22, 74), Vector3(-215, 0, 130)],
		"industry": [Vector3(165, 26, 74), Vector3(215, 0, 140)],
	}
	for k in views:
		cam.global_position = views[k][0]
		cam.look_at(views[k][1])
		cam.make_current()
		for l in current_scene.find_children("*", "CanvasLayer", true, false): (l as CanvasLayer).visible = false
		for i in 8: await process_frame
		root.get_texture().get_image().save_jpg(out + "/" + k + ".jpg", 0.85)
		print("shot ", k)
	quit()
