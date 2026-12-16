extends SceneTree
## Screenshots of the full-size street entrances with the hero standing at them for scale.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tests/entrance_capture.gd
func _initialize() -> void:
	_run.call_deferred()
func _hide_ui() -> void:
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
func _shot(n: String) -> void:
	for i in 4: await process_frame
	_hide_ui()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/entr_%s.png" % n)
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 40: await process_frame
	var player = current_scene.get_node("Player")
	var ci = player.get_node("CityInteract")
	while ci.homes == null: await process_frame
	var homes = ci.homes
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	for i in 30:
		await process_frame
		_hide_ui()
	var picks := {"house": [], "apartments": [], "office": []}
	for i in BQBuildingsData.BUILDINGS.size():
		var sp: Dictionary = homes._find_spot(i)
		homes.spots[i] = sp
		if bool(sp["ok"]):
			var k: String = BQBuildingsData.BUILDINGS[i][3]
			if picks[k].size() < 2: picks[k].append(i)
	player.set_physics_process(false)
	var c := Camera3D.new()
	current_scene.add_child(c)
	c.fov = 58.0
	var n := 0
	for k in ["house", "apartments", "office"]:
		for i in picks[k]:
			var yaw := float(homes.spots[i]["yaw"])
			var dp: Vector3 = homes.spots[i]["pos"]
			var out := Vector3(sin(yaw), 0, cos(yaw))
			var side := Vector3(out.z, 0, -out.x)
			player.global_position = homes.door_point(i) + Vector3(0, 1.0, 0) + side * 0.9
			player.rotation.y = yaw + PI
			homes._scan = 0.0
			await create_timer(1.6).timeout
			c.global_position = dp + out * 9.0 + Vector3(0, 2.2, 0) + side * 3.0
			c.look_at(dp + Vector3(0, 2.0, 0) + out * 1.0, Vector3.UP)
			c.current = true
			await _shot("%s_%d" % [k, n])
			if n == 0:
				homes._swing(homes.doors.get(i), true)
				await create_timer(0.8).timeout
				await _shot("house_open")
				homes._swing(homes.doors.get(i), false)
			n += 1
	quit(0)
