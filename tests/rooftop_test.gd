extends SceneTree
## Step 4: ROOFTOP RUNNING — climb a building, pull up onto the roof, long-jump to the next roof,
## grab a ledge while falling, pull up / drop, and roll safely after a big drop.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

func _box(parent: Node, size: Vector3, center: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	c.shape = sh
	b.add_child(c)
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	b.add_child(mi)
	parent.add_child(b)
	b.global_position = center
	return b

func _tap(action: String) -> void:
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var scene := current_scene
	var player := scene.get_node("Player") as CharacterBody3D
	var parkour := player.get_node("Parkour") as BQParkour
	_check(parkour != null, "rooftop running is on the player")
	# a test block high above the city: floor, tower A, a 3 m gap, tower B
	var base := Vector3(0, 300, 0)
	_box(scene, Vector3(80, 1, 80), base + Vector3(0, -0.5, 0))
	_box(scene, Vector3(8, 8, 8), base + Vector3(0, 4, 6))       # tower A: z 2..10, roof y 308
	_box(scene, Vector3(10, 8, 14), base + Vector3(0, 4, 20))    # tower B: z 13..27
	_box(scene, Vector3(4, 14, 4), base + Vector3(18, 7, 0))     # tall pillar for the ledge grab, roof y 314
	player.global_position = base + Vector3(0, 0.1, 1.35)
	player.rotation.y = 0.0     # facing +Z, the wall of tower A
	player.velocity = Vector3.ZERO
	await _frames(10)
	_check(parkour.near_wall(), "the wall in front can be climbed")
	_check(parkour.button_label() == "CLIMB", "phone button says CLIMB next to the wall")
	await _tap("climb")
	_check(parkour.state_name() == "climb", "CLIMB starts climbing")
	var y0 := player.global_position.y
	await _frames(20)
	_check(player.global_position.y > y0 + 1.0, "hero climbs up the wall (%.1f m)" % (player.global_position.y - y0))
	_check(parkour.button_label() == "DROP", "phone button says DROP while climbing")
	for i in 200:
		await physics_frame
		if parkour.state == BQParkour.NONE and player.is_on_floor():
			break
	_check(absf(player.global_position.y - 308.0) < 0.6, "hero pulls up onto the roof (y %.1f)" % player.global_position.y)
	_check(player.global_position.z > 2.2, "hero stands on top of tower A")

	# long jump across the gap
	player.global_position = base + Vector3(0, 8.1, 8.5)
	player.velocity = Vector3.ZERO
	await _frames(5)
	parkour.long_jump(Vector3(0, 0, 1))
	_check(parkour.long_jumps == 1, "sprint + JUMP on a roof is a long jump")
	for i in 120:
		await physics_frame
		if player.is_on_floor() and i > 5:
			break
	_check(player.global_position.z > 13.0 and absf(player.global_position.y - 308.0) < 0.6, "long jump crosses the 3 m gap onto tower B (z %.1f, y %.1f)" % [player.global_position.z, player.global_position.y])

	# ledge grab: falling past the top of the tall pillar (west face at x = 16)
	player.global_position = base + Vector3(15.45, 14.6, 0)
	player.rotation.y = PI / 2.0   # facing +X, the pillar
	player.velocity = Vector3(0, -3, 0)
	var grabbed := false
	for i in 60:
		await physics_frame
		if parkour.state_name() == "hang":
			grabbed = true
			break
	_check(grabbed, "hero grabs the roof edge while falling past it")
	_check(parkour.button_label() == "UP", "phone button says UP while hanging")
	var hang_y := player.global_position.y
	await _frames(10)
	_check(absf(player.global_position.y - hang_y) < 0.05, "hero hangs still on the ledge")
	await _tap("descend")
	await _frames(3)
	_check(parkour.state == BQParkour.NONE and player.global_position.y < hang_y, "DOWN lets go of the ledge")
	# grab again and pull up
	await _frames(60)
	player.global_position = base + Vector3(15.45, 14.6, 0)
	player.rotation.y = PI / 2.0
	player.velocity = Vector3(0, -3, 0)
	for i in 60:
		await physics_frame
		if parkour.state_name() == "hang":
			break
	_check(parkour.state_name() == "hang", "hero grabs the ledge again")
	await _tap("jump")
	for i in 60:
		await physics_frame
		if parkour.state == BQParkour.NONE:
			break
	await _frames(5)
	_check(player.global_position.y > 313.5 and player.global_position.x > 16.0, "JUMP pulls the hero up onto the pillar top")

	# big drop -> safety roll, no damage
	var hp := int(player.get("health")) if player.get("health") != null else 100
	var rolls := parkour.rolls
	player.global_position = base + Vector3(-20, 18, -20)
	player.velocity = Vector3.ZERO
	for i in 120:
		await physics_frame
		if player.is_on_floor() and i > 5:
			break
	await _frames(3)
	_check(parkour.rolls == rolls + 1, "landing from high up turns into a safety roll")
	_check(player.get("health") == null or int(player.get("health")) >= hp, "no damage from the drop")
	print("ROOFTOP: %d failures" % failures)
	quit(1 if failures > 0 else 0)
