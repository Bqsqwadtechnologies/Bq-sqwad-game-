extends SceneTree
# Live check against the real BQ Sqwad Live Server: this game opens a room, a second player (a script on another
# machine) joins with the room code, and each side sees the other's hero move and use powers.
var failures: Array[String] = []
func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(50, 1, 50)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	player.name = "Player"
	world.add_child(player)
	await process_frame
	player.get_node("CharacterSystem").select_character("goodshina")
	var online := root.get_node("BQOnline")
	online.set_player_name("Tester")
	var joined := [""]
	online.room_joined.connect(func(c): joined[0] = c)
	online.create_room()
	var t := 0.0
	while joined[0] == "" and t < 12.0:
		await create_timer(0.2).timeout
		t += 0.2
	_check(joined[0] != "", "the game opened a room on the live server (%s)" % joined[0])
	if joined[0] == "":
		_finish(); return
	FileAccess.open("/tmp/bq_room_code.txt", FileAccess.WRITE).store_string(joined[0])
	print("ROOM ", joined[0])
	# wait for the guest script to join and send its hero
	t = 0.0
	var remote: Node3D = null
	while t < 25.0:
		await create_timer(0.25).timeout
		t += 0.25
		var holder := world.get_node_or_null("OnlinePlayers")
		if holder != null and holder.get_child_count() > 0:
			remote = holder.get_child(0)
			await create_timer(1.5).timeout
			break
	_check(remote != null, "the friend's hero appeared in the city")
	if remote != null:
		_check(remote.hero == "star", "the friend's hero is the right character (%s)" % remote.hero)
		_check(remote.model != null, "the friend's hero shows their real 3D model")
		_check(remote.global_position.distance_to(Vector3(5, 0, 7)) < 1.5, "the friend's hero is where they are (%s)" % str(remote.global_position))
		_check(String(remote.name_label.text) == "Guest", "the friend's name shows above their head")
	_check(online.player_count() == 2, "the room shows 2 heroes (%d)" % online.player_count())
	# local actions go out
	player.get_node("AbilitySystem").use_primary()
	player.global_position = Vector3(-3, 0, 2)
	await create_timer(4.0).timeout
	online.leave_room()
	_check(not online.is_online(), "leaving the room works")
	_finish()

func _finish() -> void:
	print("RESULT: %d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
