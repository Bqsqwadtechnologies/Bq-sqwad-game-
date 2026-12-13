extends SceneTree
## Photo batch 3 (scripts/landly_batch3.gd): 7 new places east and south of the city, open edge,
## moving airliner / trains / fire engine / supercars / boats, places on the map, night glow.
var failures := 0
func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("FAIL  ", msg)
	else:
		print("ok    ", msg)

func _initialize() -> void:
	var level := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	for i in 20:
		await process_frame
	var b3 := level.get_node_or_null("LandlyCity/LandlyBatch3") as BQLandlyBatch3
	check(b3 != null, "batch 3 districts are in the city")
	if b3 == null:
		_done(); return
	for id in ["intl_airport", "stadium", "city_hall", "fire_station", "harbour", "central_park", "rail_yard", "nightlife"]:
		check(b3.built_places.has(id), "built: " + id)
		var p := BQLandlyPlaces.get_place(id)
		check(not p.is_empty() and BQLandlyBatch3.in_new_land(p["pos"].x, p["pos"].z), "on the map in the new land: " + id)
		check(not p.is_empty() and FileAccess.file_exists("res://assets/world/landly_city/reference_photos/" + String(p["photo"])), "reference photo saved: " + id)
	check(BQLandlyPlaces.WORLD_HALF == 430.0, "map and places cover x/z to 430 m")
	check(BQEllaRoads.snap(Vector3(362, 0, -98))["dist"] < 3.0, "Neon Strip is on the direction road network")
	check(BQEllaRoads.snap(Vector3(290, 0, -300))["dist"] < 1.0, "East Parkway is on the direction road network")
	# shared-clock motion: everything moves smoothly, no teleports
	var worst := 0.0
	for i in 2000:
		var t := float(i) * 0.1
		var a: Vector3 = BQLandlyBatch3.airliner_state(t)[0]
		var b: Vector3 = BQLandlyBatch3.airliner_state(t + 0.1)[0]
		worst = maxf(worst, a.distance_to(b))
	check(worst < 8.0, "airliner path has no jumps (max %.1f m per 0.1 s)" % worst)
	var y_min := 1e9; var y_max := -1e9
	for i in 200:
		var y: float = BQLandlyBatch3.airliner_state(float(i))[0].y
		y_min = minf(y_min, y); y_max = maxf(y_max, y)
	check(y_min < 0.5 and y_max > 100.0, "airliner sits on the runway and flies high")
	var fire_out := false; var fire_home := false
	for i in 150:
		var fs: Array = BQLandlyBatch3.fire_call_state(float(i))
		if (fs[0] as Vector3).z > 200.0: fire_out = true
		if (fs[0] as Vector3).x > 300.0: fire_home = true
	check(fire_out and fire_home, "fire engine leaves on a call and comes back")
	var c0: Vector3 = BQLandlyBatch3.strip_car_state(0.0, 1.5)[0]
	var c1: Vector3 = BQLandlyBatch3.strip_car_state(3.0, 1.5)[0]
	check(c0.distance_to(c1) > 10.0, "supercars cruise the Neon Strip")
	check(BQLandlyBatch3.train_state(0.0, 0.0, 5.0) != BQLandlyBatch3.train_state(10.0, 0.0, 5.0), "freight trains move")
	var plane := b3.airliner
	var p0 := plane.global_position
	for i in 30:
		await process_frame
	await create_timer(1.0).timeout
	check(plane.global_position.distance_to(p0) > 0.01 or BQLandlyBatch3.airliner_state(BQLandlyBatch3.shared_time())[0].distance_to(p0) < 0.5, "airliner node follows the shared clock")
	# lots of life
	var people := 0
	for n in get_nodes_in_group("bq_live_people"):
		if n is Node3D and BQLandlyBatch3.in_new_land((n as Node3D).global_position.x, (n as Node3D).global_position.z):
			people += 1
	check(people >= 120, "busy: %d people in the new districts" % people)
	var cars := 0
	for n in b3.find_children("*", "Node3D", true, false):
		if n.scene_file_path.contains("/vehicles/"):
			cars += 1
	check(cars >= 60, "busy: %d cars parked and moving" % cars)
	check(b3.swings.size() == 3 and b3.flags.size() >= 3, "swings swing, flags wave")
	# the old invisible edge is open: the hero can walk from the city into the east strip
	var player := level.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(262, 1.2, 0)
	player.velocity = Vector3.ZERO
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(262, 1.5, 3), Vector3(300, 1.5, 3))
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	check(hit.is_empty(), "no invisible wall at x = 270 any more (Boulevard into the east strip)")
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(3, 1.5, -262), Vector3(3, 1.5, -300))
	q2.exclude = [player.get_rid()]
	check(space.intersect_ray(q2).is_empty(), "no invisible wall at z = -270 (Avenue into the south strip)")
	var q3 := PhysicsRayQueryParameters3D.create(Vector3(350, 30, 0), Vector3(350, -5, 0))
	var g := space.intersect_ray(q3)
	check(not g.is_empty() and absf((g["position"] as Vector3).y) < 0.3, "solid ground in the new land")
	var q4 := PhysicsRayQueryParameters3D.create(Vector3(420, 1.5, 0), Vector3(445, 1.5, 0))
	check(not space.intersect_ray(q4).is_empty(), "new east edge has a wall so nobody falls off")
	# night glow
	var dn: BQDayNight = level.get_node_or_null("DayNight")
	if dn != null:
		dn.set_forced_hour(23.0)
		for i in 5:
			await process_frame
		var lamps := 0
		for n in get_nodes_in_group("bq_street_lamps"):
			if b3.is_ancestor_of(n):
				lamps += 1
		check(lamps >= 40, "new roads have %d street lamps that light at night" % lamps)
	_done()

func _done() -> void:
	print("BATCH 3: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
