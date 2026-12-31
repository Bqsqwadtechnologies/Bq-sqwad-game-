extends SceneTree
## Screenshots of the live weather (OpenGL + Xvfb):
##   godot --rendering-driver opengl3 --path . -s tools/ai/weather_shots.gd -- /tmp/out storm 14.0
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/weather_shots"
	var wx := args[1] if args.size() > 1 else "storm"
	var hour := float(args[2]) if args.size() > 2 else 14.0
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 40: await process_frame
	var dn := current_scene.get_node_or_null("DayNight")
	if dn != null: dn.set_forced_hour(hour)
	var w = current_scene.find_child("Weather", true, false)
	if w != null: w.force_now(wx)
	var pl := current_scene.get_node_or_null("Player")
	if pl != null:
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		for c in pl.find_children("*", "Camera3D", true, false): (c as Camera3D).current = false
	var cam := Camera3D.new()
	cam.far = 4000.0
	current_scene.add_child(cam)
	var views := {
		"street": [Vector3(4, 1.8, 30), Vector3(4, 4, -60)],
		"sea": [Vector3(250, 6, 316), Vector3(700, 60, 600)],
		"skyline": [Vector3(420, 30, 520), Vector3(0, 60, 0)],
	}
	for k in views:
		cam.global_position = views[k][0]
		cam.look_at(views[k][1])
		for l in current_scene.find_children("*", "CanvasLayer", true, false): (l as CanvasLayer).visible = false
		for i in 12:
			cam.make_current()
			await process_frame
		if k == "skyline" and w != null and wx == "storm":
			w._rng.seed = 5
			w.strike()
			await process_frame
			await process_frame
		root.get_texture().get_image().save_jpg(out + "/" + k + ".jpg", 0.85)
		print("shot ", k)
	quit()
