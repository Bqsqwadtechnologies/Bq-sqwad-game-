extends SceneTree
## Screenshots of the four gang enemy types standing in the city in front of the hero (looks check).
##   xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tests/gang_capture.gd -- /tmp/gang_shots

var out_dir := "/tmp/gang_shots"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var ENEMY := load("res://scenes/enemy_prototype.tscn") as PackedScene
	root.get_node("BQGameState").set_active_character("ep")
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(30)
	var scene := current_scene
	var player := scene.get_node("Player") as CharacterBody3D
	for n in scene.get_children():
		if n.has_method("take_damage") and n != player:
			n.queue_free()
	await _frames(3)
	var base := player.global_position
	var types := ["city_guard", "street_drone", "elite_guard", "boss"]
	var es := []
	for i in types.size():
		var e := ENEMY.instantiate()
		e.enemy_type = types[i]
		scene.add_child(e)
		e.global_position = base + Vector3(-3.0 + i * 2.0, 0.2, -6.0)
		e.set_physics_process(false)
		es.append(e)
	await _frames(40)
	player.set_physics_process(false)
	player.camera_yaw = 0.0
	var rig := player.get_node_or_null("CameraRig") as Node3D
	if rig != null:
		rig.rotation = Vector3(player.camera_pitch, 0.0, 0)
	for e in es:
		e.look_at(player.global_position, Vector3.UP, true)
		e.global_rotation.x = 0; e.global_rotation.z = 0
	await _frames(20)
	root.get_viewport().get_texture().get_image().save_jpg(out_dir + "/gang_line.jpg", 0.9)
	for e in es:
		e.set_physics_process(true)
	player.set_physics_process(true)
	await _frames(70)
	root.get_viewport().get_texture().get_image().save_jpg(out_dir + "/gang_fight.jpg", 0.9)
	print("GANG CAPTURE DONE")
	quit(0)
