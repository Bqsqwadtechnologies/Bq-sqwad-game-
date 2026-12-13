extends SceneTree
## Map: real Landly City places, ONE target pin, live direction arrow that follows the camera.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var scene := current_scene
	var player := scene.get_node("Player")
	var map := scene.get_node("CityMap") as BQCityMap
	var marker := scene.get_node("LandlyObjectiveMarker") as Node3D
	_check(map != null and map.mini != null, "minimap is built")
	_check(BQCityMap.WORLD_HALF == 430.0, "map covers the whole city incl. batch 3 east/south districts")
	await process_frame
	_check(not map.target.is_empty(), "the current mission is the target")
	var pins := 0
	for n in get_nodes_in_group("enemies"): pass
	# only one target is ever tracked
	_check(map.target.has("pos") and map.target["pos"] is Vector3, "exactly one target position")
	for c in map.mini.get_children():
		if c.name.begins_with("EnemyPin"): pins += 1
	_check(pins == 0, "no enemy squares cluttering the minimap")
	_check(map.nav_panel.visible, "direction guide is showing")

	# arrow points ahead when the target is straight ahead of the camera
	player.global_position = Vector3(3.6, 1.0, -40.0)
	marker.global_position = Vector3(3.6, 0.1, -20.0)   # north along the avenue, 20 m
	player.set("camera_yaw", PI)        # camera looks to +z (north)
	await process_frame
	await process_frame
	_check(absf(map.nav_arrow.angle) < 0.2, "arrow points straight up when the target is ahead (%.2f rad)" % map.nav_arrow.angle)
	player.set("camera_yaw", -PI * 0.5) # camera looks to +x; +z is then on the camera's right
	await process_frame
	await process_frame
	_check(map.nav_arrow.angle > 1.2 and map.nav_arrow.angle < 1.9, "arrow turns RIGHT when the target is to the right (%.2f rad)" % map.nav_arrow.angle)
	_check(map.ground_arrow != null and map.ground_arrow.visible, "glowing arrow on the ground leads the way")
	var ga: Vector3 = map.ground_arrow.global_position - player.global_position
	_check(ga.z > 1.5 and absf(ga.x) < 0.5, "ground arrow sits on the way to the target")

	# a far target follows the roads and gives a turn instruction
	player.global_position = Vector3(-20, 1.0, 3.6)
	marker.global_position = Vector3(64, 0.1, 40)
	player.set("camera_yaw", -PI * 0.5)  # looking along +x
	await process_frame
	await process_frame
	_check(map.route.size() >= 3, "route follows the roads (%d points)" % map.route.size())
	var instr := String(map.nav_text.text)
	_check(instr.begins_with("TURN") or instr.begins_with("GO") or instr.begins_with("BEAR"), "turn-by-turn instruction shown (%s)" % instr)
	_check(String(map.nav_dist.text).find(" m") > 0, "distance shown (%s)" % map.nav_dist.text)

	# full map
	map._toggle_full_map()
	await process_frame
	_check(map.full_map.visible and map.full_view != null, "full city map opens")
	var p: Vector2 = map.full_view.w2m(Vector3(-101, 0, 80))
	_check(p.x > map.full_view.size.x * 0.5 and p.y < map.full_view.size.y * 0.5, "Landly Villas drawn where you see them in the city: ahead and to the right when facing north (+z)")
	_check(String(map.full_info.text).find("TARGET") >= 0, "full map names the one target (%s)" % map.full_info.text)
	map._toggle_full_map()

	# no target -> no arrow
	marker.visible = false
	await process_frame
	await process_frame
	_check(not map.nav_panel.visible and not map.ground_arrow.visible, "no target, no arrow")
	print("\nCITY MAP: %d failures" % failures)
	quit(1 if failures > 0 else 0)
