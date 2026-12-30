extends SceneTree
## Screenshots of the island horizon (OpenGL + Xvfb): godot --rendering-driver opengl3 --path . -s tools/ai/horizon_shots.gd -- /tmp/out [hour]
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/horizon_shots"
	var hour := float(args[1]) if args.size() > 1 else 16.5
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 40: await process_frame
	var dn := current_scene.get_node_or_null("DayNight")
	if dn != null: dn.set_forced_hour(hour)
	var pl := current_scene.get_node_or_null("Player")
	if pl != null:
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		for c in pl.find_children("*", "Camera3D", true, false): (c as Camera3D).current = false
	var cam := Camera3D.new()
	cam.far = 4000.0
	current_scene.add_child(cam)
	var views := {
		"skyline_from_sea": [Vector3(420, 30, 520), Vector3(0, 60, 0)],
		"bridge": [Vector3(120, 40, -380), Vector3(0, 60, -900)],
		"beach": [Vector3(250, 3, 316), Vector3(330, 2, 200)],
		"lighthouse": [Vector3(500, 12, 330), Vector3(725, 20, 300)],
		"aerial": [Vector3(-500, 380, 700), Vector3(0, 0, -200)],
		"street_to_sea": [Vector3(20, 2, 255), Vector3(30, 3, 500)],
	}
	for k in views:
		cam.global_position = views[k][0]
		cam.look_at(views[k][1])
		cam.make_current()
		for l in current_scene.find_children("*", "CanvasLayer", true, false): (l as CanvasLayer).visible = false
		for i in 10:
			cam.make_current()
			await process_frame
		root.get_texture().get_image().save_jpg(out + "/" + k + ".jpg", 0.85)
		print("shot ", k)
	quit()
