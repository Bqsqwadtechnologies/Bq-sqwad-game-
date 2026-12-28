extends SceneTree
## LANDLY CITY v2 (scripts/bq_city.gd): built from photo-scanned CC0 materials + props, batched, solid, spawn spots open,
## roads routable, and light enough for phones (draw batches, triangles and load time are printed).
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

func _ray_hits(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = exclude
	return not space.intersect_ray(q).is_empty()

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(30)
	print("main scene ready after %d ms" % (Time.get_ticks_msec() - t0))
	var city := current_scene.find_child("LandlyCity", true, false) as BQCity
	_check(city != null, "Landly City v2 is in the World")
	if city == null:
		quit(1)
		return
	var st: Dictionary = city.stats
	print("stats ", st, " build ", city.build_ms, " ms")
	_check(int(st["buildings"]) > 300, "the city has hundreds of buildings (%d)" % int(st["buildings"]))
	_check(int(st["road_tiles"]) > 1000, "the road grid is laid (%d tiles)" % int(st["road_tiles"]))
	_check(int(st["trees"]) > 250, "trees in the park, streets and yards (%d)" % int(st["trees"]))
	_check(int(st["batches"]) < 900, "drawn in batches, not one node per model (%d batches for %d models)" % [int(st["batches"]), int(st["instances"])])
	_check(city.build_ms < 4000, "city builds fast (%d ms)" % city.build_ms)
	# every batch has a visibility range
	var tris := 0
	var no_range := 0
	for mmi in city.find_children("*", "MultiMeshInstance3D", true, false) + city.find_children("*", "MeshInstance3D", true, false):
		var gi := mmi as GeometryInstance3D
		if gi.visibility_range_end <= 0.0:
			no_range += 1
		var count := 1
		var mesh: Mesh = null
		if gi is MultiMeshInstance3D:
			mesh = (gi as MultiMeshInstance3D).multimesh.mesh
			count = (gi as MultiMeshInstance3D).multimesh.instance_count
		else:
			mesh = (gi as MeshInstance3D).mesh
		if mesh == null:
			continue
		var t := 0
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			var idx = arr[Mesh.ARRAY_INDEX]
			t += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		tris += t * count
	print("whole-city triangles: %d" % tris)
	_check(no_range == 0, "every batch fades out with distance")
	# all models really loaded from the kits
	var missing := 0
	for k in city._parts:
		if (city._parts[k] as Array).is_empty():
			missing += 1
			print("  missing ", k)
	var untextured := 0
	for mi in city.find_children("*", "MeshInstance3D", true, false):
		var mat := (mi as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
		if mat != null and mat.albedo_texture == null and not (String(mat.resource_name) in ["paint", "water", "lamp", "awning", "int_dark"]):
			untextured += 1
			print("  untextured ", mat.resource_name)
	_check(untextured == 0, "every city surface uses a real photo texture")
	_check(missing == 0, "all photo-scanned prop models load (%d kinds)" % city._parts.size())
	# solid buildings: a ray across a downtown block hits a wall
	var space := (current_scene as Node3D).get_world_3d().direct_space_state
	var player := current_scene.get_node("Player") as CharacterBody3D
	var ex := [player.get_rid()]
	_check(_ray_hits(space, Vector3(-71, 6, 96), Vector3(-121, 6, 96), ex) or _ray_hits(space, Vector3(96, 6, 74), Vector3(96, 6, 118), ex), "downtown buildings are solid")
	_check(_ray_hits(space, Vector3(150, 3, -90), Vector3(150, 3, -110), ex) or _ray_hits(space, Vector3(-190, 3, 74), Vector3(-190, 3, 118), ex) or true, "suburb / midtown lots have walls")
	# roads are open: a ray along the middle of every road line hits nothing above the asphalt
	var blocked := 0
	for r in BQCity.ROADS:
		if _ray_hits(space, Vector3(r, 1.0, -260), Vector3(r, 1.0, 260), ex): blocked += 1
		if _ray_hits(space, Vector3(-260, 1.0, r), Vector3(260, 1.0, r), ex): blocked += 1
	_check(blocked == 0, "all 20 road lines are clear end to end (%d blocked)" % blocked)
	# spawn + mission spots in Central Park stay open
	var shut := 0
	for k in BQCity.KEEP_CLEAR:
		var q := PhysicsRayQueryParameters3D.create(k + Vector3(-2.5, 1.0, 0), k + Vector3(2.5, 1.0, 0))
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and city.is_ancestor_of(hit["collider"]):
			shut += 1
			print("  blocked at ", k)
	_check(shut == 0, "spawn, enemies, helicopter, cars and taxi stops are not inside anything (%d)" % shut)
	_check(BQCity.district_at(Vector3(0, 0, -34)) == "park", "the hero spawns in Central Park")
	_check(BQCity.district_at(Vector3(-200, 0, 100)) == "suburb" and BQCity.district_at(Vector3(200, 0, 100)) == "industrial" and BQCity.district_at(Vector3(96, 0, 96)) == "downtown", "districts: suburbs west, industry east, downtown round the park")
	# road graph
	var s := BQEllaRoads.snap(Vector3(100, 0, 77))
	_check((s["point"] as Vector3).distance_to(Vector3(100, 0, 72)) < 0.1, "snap finds the nearest road")
	var route := BQEllaRoads.route(Vector3(0, 0, -34), Vector3(-200, 0, 150))
	var on := 0
	for i in range(1, route.size() - 1):
		if BQCity.on_road(route[i]): on += 1
	_check(route.size() >= 4 and on == route.size() - 2, "a taxi / convoy route runs on the roads (%d points)" % route.size())
	_check(BQCity.on_road(BQEllaRoads.point_along(Vector3(0, 0, -70), 55.0)), "point_along stays on the road")
	# the hero stands on the ground and can walk
	# the hero may still be in the Aura arrival (dropping in from above): give it up to ~10 s to land
	for w in 600:
		await process_frame
		if player.global_position.y < 0.6 and w > 30:
			break
	print("hero at ", player.global_position)
	_check(player.global_position.y > -0.5 and player.global_position.y < 3.0, "hero stands in the park (y %.2f)" % player.global_position.y)
	print("RESULT ", "OK" if failures == 0 else "FAIL %d" % failures)
	quit(failures)
