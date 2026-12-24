extends SceneTree
## Camera never ends up inside a wall: ball sweep from centre + shoulder (player.gd _camera_guard).
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("ok    " if c else "FAIL  ") + m)
	if not c: fails += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	var player := current_scene.get_node("Player") as CharacterBody3D
	var aura := player.get_node_or_null("HeroAura")
	if aura != null and aura.has_method("finish_arrival"): aura.finish_arrival()
	player.global_position = Vector3(300, 30.0, 300)   # open air, nothing around
	player.set_physics_process(false)
	for i in 40: await process_frame
	var rig := player.get("camera_rig") as SpringArm3D
	ok(rig.spring_length > 3.5, "open space: full camera distance (%.2f)" % rig.spring_length)
	# a wall 2 m behind the camera's shoulder side
	var back := rig.global_transform.basis.z.normalized()
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(6, 6, 0.3)
	cs.shape = bs; wall.add_child(cs)
	current_scene.add_child(wall)
	wall.global_position = rig.global_position + back * 2.0
	wall.look_at(wall.global_position + back, Vector3.UP)
	for i in 10: await physics_frame
	for i in 5: await process_frame
	var cam := player.get("camera_3d") as Camera3D
	var lens := cam.global_position
	var to_wall := (wall.global_position - lens).dot(back)
	ok(rig.spring_length < 2.0, "wall 2 m behind: camera pulls in (%.2f)" % rig.spring_length)
	ok(to_wall > 0.1, "lens stays in front of the wall (%.2f m)" % to_wall)
	wall.queue_free()
	for i in 90: await process_frame
	ok(rig.spring_length > 3.0, "wall gone: camera eases back out (%.2f)" % rig.spring_length)
	print("CAMERA WALL: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
