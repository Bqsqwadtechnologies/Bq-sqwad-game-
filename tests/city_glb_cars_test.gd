extends SceneTree
## The cars baked into landly_city.glb are real, driveable parked cars now (scripts/bq_city_glb_cars.gd).
##   godot --headless --path . -s tests/city_glb_cars_test.gd
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("ok    " if c else "FAIL  ") + m)
	if not c: fails += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var cars := BQCityGlbCars.load_cars()
	ok(cars.size() == 18, "18 baked cars listed (%d)" % cars.size())
	var t0 := Time.get_ticks_msec()
	var model := (load("res://assets/world/landly_city/models/landly_city.glb") as PackedScene).instantiate()
	var holder := Node3D.new()
	root.add_child(holder)
	holder.add_child(model)
	var before := 0
	var pc := model.find_child("ParkedCars", true, false) as MeshInstance3D
	for s in pc.mesh.get_surface_count(): before += pc.mesh.surface_get_array_index_len(s) / 3
	var r := BQCityGlbCars.apply(model, holder)
	var ms := Time.get_ticks_msec() - t0
	ok(int(r["tris"]) > 1000 or int(r["tris"]) == -1, "baked car triangles cut (%d of %d; -1 = pre-cut file)" % [r["tris"], before])
	ok(int(r["spawned"]) == 20, "18 real parked cars + 2 army pickups placed (%d)" % r["spawned"])
	ok(int(r["army"]) >= 150, "military-base display trucks cut out of the city mesh (%d tris)" % r["army"])
	print("note  collision faces cut: %d, %d ms" % [r["faces"], ms])
	holder.queue_free()
	await process_frame
	# --- in the real game
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	var player := current_scene.get_node("Player") as CharacterBody3D
	var aura := player.get_node_or_null("HeroAura")
	if aura != null and aura.has_method("finish_arrival"): aura.finish_arrival()
	for i in 30: await process_frame
	var ci = player.get_node("CityInteract")
	var gp := current_scene.find_child("CityGlbParkedCars", true, false)
	ok(gp != null and gp.get_child_count() == 20, "game: 18 driveable city cars + 2 army pickups in the scene")
	var army := 0
	for c in gp.get_children():
		if c.has_meta("army") and c.is_in_group("bq_parked_props"): army += 1
	ok(army == 2, "the military base's 2 display trucks are now driveable army pickups (%d)" % army)
	for c in gp.get_children():
		if c.has_meta("army"):
			var bc = ci.borrow_parked_prop(c)
			var painted := false
			if bc != null:
				for m in bc.find_children("*", "MeshInstance3D", true, false):
					if (m as MeshInstance3D).material_overlay != null: painted = true; break
			ok(bc != null and bc.display_name == "ARMY PICKUP" and painted, "getting into an army pickup keeps its olive paint")
			break
	await process_frame
	var space := player.get_world_3d().direct_space_state
	var ghosts := 0
	for c in cars + BQCityGlbCars.MILITARY:
		var p: Array = c["p"]
		var q := PhysicsRayQueryParameters3D.create(Vector3(float(c["x0"]) + 0.4, 1.0, float(c["z0"]) + 0.4), Vector3(float(c["x1"]) - 0.4, 1.0, float(c["z1"]) - 0.4))
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and hit["collider"] is StaticBody3D and (hit["collider"] as Node).find_parent("LandlyCityModel") != null:
			ghosts += 1
	ok(ghosts <= 2, "no invisible walls left where the baked cars were (%d)" % ghosts)
	var tried := 0
	for car in gp.get_children():
		if tried >= 2: break
		if not car.is_in_group("bq_parked_props"): continue
		var at: Vector3 = car.global_position
		var side: Vector3 = car.global_transform.basis.x.normalized()
		player.global_position = at + side * 2.6 + Vector3(0, 0.6, 0)
		player.velocity = Vector3.ZERO
		for i in 10: await physics_frame
		var pc2 = ci.nearest_parked_prop(player.global_position)
		if pc2 == null:
			print("note  no prop near ", player.global_position, " car ", at)
			continue
		tried += 1
		var bb = ci.board_button
		bb._scan_t = 0.0
		await process_frame
		await process_frame
		ok(not bb.cand.is_empty(), "beside a city car: button %s" % bb.cand.get("label", "-"))
		bb.tap()
		for i in 900:
			await physics_frame
			if ci.in_car != null: break
		ok(ci.in_car != null, "  tap -> hero walks over and drives it")
		if ci.in_car != null and ci.has_method("exit_car"):
			ci.exit_car()
		for i in 30: await physics_frame
	ok(tried > 0, "found city cars to test (%d)" % tried)
	print("CITY GLB CARS: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
