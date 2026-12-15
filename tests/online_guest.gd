extends SceneTree
# Second player for online_play_test.gd: waits for the room code the host writes, joins as "Guest" playing Star
# at (5, 0, 7), stays a while so the host can see them, then leaves.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	current_scene = world
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	player.name = "Player"
	world.add_child(player)
	await process_frame
	player.get_node("CharacterSystem").select_character("star")
	player.set_physics_process(false)
	player.global_position = Vector3(5, 0, 7)
	var t := 0.0
	var code := ""
	while code == "" and t < 30.0:
		if FileAccess.file_exists("/tmp/bq_room_code.txt"):
			code = FileAccess.get_file_as_string("/tmp/bq_room_code.txt").strip_edges()
		await create_timer(0.25).timeout
		t += 0.25
	if code == "":
		print("GUEST: no room code"); quit(1); return
	var online := root.get_node("BQOnline")
	online.player_id = "pguest%04d" % (randi() % 10000)   # its own id (both test players share one computer)
	online.set_player_name("Guest")
	online.join_room(code)
	print("GUEST: joining ", code)
	await create_timer(14.0).timeout
	print("GUEST: sees %d heroes" % online.player_count())
	online.leave_room()
	await create_timer(1.0).timeout
	quit(0)
