extends SceneTree
## Screenshots: a front door on the street, the house interior (living room, kitchen, bedroom, open fridge,
## TV close-up) and an office lobby.  xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 -s tests/homes_capture.gd
func _initialize() -> void:
	_run.call_deferred()
func _shot(n: String) -> void:
	for i in 3: await process_frame
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/home_%s.png" % n)
func _cam(at: Vector3, look: Vector3, fov := 62.0) -> Camera3D:
	var c := Camera3D.new()
	current_scene.add_child(c)
	c.fov = fov
	c.global_position = at
	c.look_at(look, Vector3.UP)
	c.current = true
	return c
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 40: await process_frame
	var player = current_scene.get_node("Player")
	var ci = player.get_node("CityInteract")
	while ci.homes == null: await process_frame
	var homes = ci.homes
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	for cl in root.find_children("*", "CanvasLayer", true, false):
		(cl as CanvasLayer).visible = false
	for i in 30:
		await process_frame
		for cl in root.find_children("*", "CanvasLayer", true, false):
			(cl as CanvasLayer).visible = false
	var house := -1
	var office := -1
	for i in BQBuildingsData.BUILDINGS.size():
		var sp: Dictionary = homes._find_spot(i)
		homes.spots[i] = sp
		if bool(sp["ok"]):
			if house < 0 and BQBuildingsData.BUILDINGS[i][3] == "house" and i > 3: house = i
			if office < 0 and BQBuildingsData.BUILDINGS[i][3] == "office": office = i
	player.set_physics_process(false)
	player.global_position = homes.door_point(house) + Vector3(0, 1.0, 0) + Vector3(sin(float(homes.spots[house]["yaw"])), 0, cos(float(homes.spots[house]["yaw"]))) * 2.0
	homes._scan = 0.0
	await create_timer(1.5).timeout
	var yaw := float(homes.spots[house]["yaw"])
	var dp: Vector3 = homes.spots[house]["pos"]
	var out := Vector3(sin(yaw), 0, cos(yaw))
	var c := _cam(dp + out * 5.0 + Vector3(0, 1.7, 0) + Vector3(out.z, 0, -out.x) * 1.5, dp + Vector3(0, 1.3, 0))
	await _shot("door")
	c.queue_free()
	homes.enter(house)
	while homes.current != house or homes._busy: await process_frame
	await create_timer(1.0).timeout
	var h: Node3D = homes.home
	player.global_position = h.to_global(Vector3(1.2, 0.0, 6.0))
	c = _cam(h.to_global(Vector3(0.5, 1.65, 5.6)), h.to_global(Vector3(-6.5, 0.9, 1.8)))
	await _shot("living")
	c.global_position = h.to_global(Vector3(-1.5, 1.6, 0.8)); c.look_at(h.to_global(Vector3(5.5, 1.0, -5.5)))
	await _shot("kitchen")
	c.global_position = h.to_global(Vector3(-3.0, 1.5, -1.2)); c.look_at(h.to_global(Vector3(-0.6, 0.6, -3.6)))
	await _shot("dining")
	var fr: Node3D = h.find_child("Fridge", true, false)
	homes._fridge(fr, true)
	await create_timer(0.8).timeout
	c.global_position = h.to_global(Vector3(7.0, 1.6, -3.9)); c.look_at(h.to_global(Vector3(8.4, 1.0, -6.2)))
	await _shot("fridge")
	c.global_position = h.to_global(Vector3(4.1, 1.6, 5.9)); c.look_at(h.to_global(Vector3(8.0, 0.6, 2.5)))
	await _shot("bedroom")
	for tvn in h.find_children("*", "", true, false):
		if tvn is BQTv:
			var tv: BQTv = tvn
			for ch in [0, 1, 3]:
				tv.set_channel(ch)
				await create_timer(0.4).timeout
				c.global_position = tv.to_global(Vector3(0, 0.45 * tv.scale_m, 1.6 * tv.scale_m)); c.look_at(tv.to_global(Vector3(0, 0.42 * tv.scale_m, 0)))
				await _shot("tv_%d" % ch)
			break
	homes._close()
	if office >= 0:
		homes.enter(office)
		while homes.current != office or homes._busy: await process_frame
		await create_timer(1.0).timeout
		h = homes.home
		player.global_position = h.to_global(Vector3(0, 0, 7.0))
		c.global_position = h.to_global(Vector3(6, 1.7, 6.5)); c.look_at(h.to_global(Vector3(-3, 1.2, -4)))
		await _shot("office")
	quit()
