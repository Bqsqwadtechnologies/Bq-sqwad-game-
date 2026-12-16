extends SceneTree
## Every building has a door; houses and offices open into finished interiors with working things:
## TV channels, fridge food and drinks, sink, kettle, microwave, wardrobe, lamp, bed, seats, leaving.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _wait(n := 6) -> void:
	for i in n: await process_frame
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(40)
	var player = current_scene.get_node("Player")
	var ci = player.get_node("CityInteract")
	for i in 60:
		if ci.homes != null: break
		await process_frame
	var homes = ci.homes
	check(homes != null, "homes system is running")
	check(BQBuildingsData.BUILDINGS.size() >= 100, "building index lists %d buildings" % BQBuildingsData.BUILDINGS.size())
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	# place every door (doors are made near the hero; probe them all here)
	var ok := 0
	var kinds := {}
	for i in BQBuildingsData.BUILDINGS.size():
		homes.spots[i] = homes._find_spot(i)
		if bool(homes.spots[i]["ok"]):
			ok += 1
			kinds[BQBuildingsData.BUILDINGS[i][3]] = true
	print("doors placed: %d / %d" % [ok, BQBuildingsData.BUILDINGS.size()])
	check(ok >= int(BQBuildingsData.BUILDINGS.size() * 0.75), "most buildings got a front door (%d)" % ok)
	check(kinds.has("house") and kinds.has("apartments") and kinds.has("office"), "houses, apartments and offices all have doors")
	# walk to a house door
	var house := -1
	var office := -1
	for i in BQBuildingsData.BUILDINGS.size():
		if bool(homes.spots[i]["ok"]):
			if house < 0 and BQBuildingsData.BUILDINGS[i][3] == "house": house = i
			if office < 0 and BQBuildingsData.BUILDINGS[i][3] == "office": office = i
	check(house >= 0, "found a house with a door")
	player.set_physics_process(false)
	player.global_position = homes.door_point(house) + Vector3(0, 1.0, 0)
	homes._scan = 0.0
	await _wait(4)
	check(homes.doors.has(house), "the house door is built when the hero is near")
	var door: Node3D = homes.doors.get(house)
	check(door != null and (door.get_meta("leaves", []) as Array).size() >= 1, "door has hinged leaves")
	ci._refresh_context()
	check(ci._context == "ENTER HOUSE", "ACTION says ENTER HOUSE at the door (%s)" % ci._context)
	ci.do_action(ci._context)
	for i in 120:
		if homes.current == house and not homes._busy: break
		await process_frame
	check(homes.current == house and homes.home != null, "hero is inside the house")
	check(homes.is_inside(player.global_position), "hero stands in the interior")
	var tvs := 0; var fr := 0; var kinds2 := {}
	for a in get_nodes_in_group("bq_appliances"):
		kinds2[String(a.get_meta("kind"))] = a
	for k in ["tv", "fridge", "sink", "kettle", "microwave", "wardrobe", "lamp", "bed"]:
		check(kinds2.has(k), "house has a %s" % k)
	check(homes.seats.size() >= 10, "sofa, armchairs and dining chairs are seats (%d)" % homes.seats.size())
	check(homes.home.find_child("Fridge", true, false) != null and homes.home.find_child("Sofa", true, false) != null, "furniture models are in place")
	# TV
	var tv = kinds2["tv"]
	var ch0: int = tv.channel
	player.global_position = tv.to_global(tv.get_meta("point")) + Vector3(0, 1.0, 0)
	ci._refresh_context()
	check(ci._context == "CHANGE CHANNEL", "ACTION near TV is CHANGE CHANNEL (%s)" % ci._context)
	ci.do_action(ci._context)
	check(tv.channel == (ch0 + 1) % 5, "channel changed to %s" % tv.channel_name())
	for c in 5:
		tv.set_channel(c)
		await _wait(2)
	check(tv.viewport != null and tv.screen != null and tv.screen.material_override != null, "TV screen shows its picture")
	# fridge
	var fridge = kinds2["fridge"]
	player.global_position = fridge.to_global(fridge.get_meta("point")) + Vector3(0, 1.0, 0)
	ci._refresh_context()
	check(ci._context == "OPEN FRIDGE", "ACTION near fridge is OPEN FRIDGE (%s)" % ci._context)
	player.health = 40
	ci.do_action(ci._context)
	await create_timer(0.6).timeout
	var fd: Node3D = fridge.find_child("FridgeDoor", true, false)
	check(fd != null and fd.rotation.y < -1.0, "fridge door swings open")
	check(ci._options.size() >= 6, "fridge offers food and drinks (%d)" % ci._options.size())
	var eat: Callable = ci._options[0][1]
	ci._pick(eat)
	await _wait(3)
	check(player.health > 40, "eating jollof rice heals (%d)" % player.health)
	check(ci.glass != null and is_instance_valid(ci.glass), "hero holds the plate")
	await create_timer(0.6).timeout
	check(fd.rotation.y > -0.2, "fridge closes after taking food")
	# wardrobe, lamp, sink
	var wr = kinds2["wardrobe"]
	player.global_position = wr.to_global(wr.get_meta("point")) + Vector3(0, 1.0, 0)
	ci._refresh_context()
	check(ci._context == "OPEN WARDROBE", "wardrobe can be opened (%s)" % ci._context)
	ci.do_action(ci._context)
	await create_timer(0.7).timeout
	check(bool(wr.get_meta("open")), "wardrobe is open")
	var lamp = kinds2["lamp"]
	player.global_position = lamp.to_global(lamp.get_meta("point")) + Vector3(0, 1.0, 0)
	ci._refresh_context()
	check(ci._context == "LAMP OFF", "lamp switch (%s)" % ci._context)
	ci.do_action(ci._context)
	check(not (lamp.get_meta("light") as Light3D).visible, "lamp turns off")
	# sit on the sofa
	var sofa = homes.home.find_child("Sofa", true, false)
	player.global_position = sofa.global_position + Vector3(0, 1.0, 0)
	ci._refresh_context()
	check(ci._context == "SIT", "SIT offered at the sofa (%s)" % ci._context)
	# leave
	player.global_position = homes.home.to_global(homes.home.get_meta("exit_point")) + Vector3(0, 1.0, 0)
	ci._refresh_context()
	check(ci._context == "LEAVE HOUSE", "LEAVE HOUSE at the inside door (%s)" % ci._context)
	ci.do_action(ci._context)
	for i in 120:
		if homes.current < 0 and not homes._busy: break
		await process_frame
	check(homes.current < 0 and homes.home == null, "left the house")
	check(player.global_position.distance_to(homes.door_point(house)) < 3.0, "back outside at the front door")
	# office
	if office >= 0:
		player.global_position = homes.door_point(office) + Vector3(0, 1.0, 0)
		homes._scan = 0.0
		await _wait(4)
		ci._refresh_context()
		check(ci._context == "ENTER OFFICES", "office door says ENTER OFFICES (%s)" % ci._context)
		ci.do_action(ci._context)
		for i in 120:
			if homes.current == office and not homes._busy: break
			await process_frame
		var vend := false
		for a in get_nodes_in_group("bq_appliances"):
			if String(a.get_meta("kind")) == "vending": vend = true
		check(homes.current == office and vend, "office lobby with vending machine")
		homes.leave()
		for i in 120:
			if homes.current < 0 and not homes._busy: break
			await process_frame
	# public room gets a TV
	ci.enter_interior("hospital")
	await create_timer(1.2).timeout
	var ptv := false
	for a in get_nodes_in_group("bq_appliances"):
		if String(a.get_meta("kind")) == "tv" and a.is_inside_tree() and ci.interiors.room != null and ci.interiors.room.is_ancestor_of(a): ptv = true
	check(ptv, "hospital has a working TV")
	print("FAILURES: %d" % failures)
	quit(failures)
