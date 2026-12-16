extends SceneTree
## Multi-storey homes: a real staircase you can WALK up to a ROOF door, out onto the building's roof,
## a stair hut with GO DOWNSTAIRS back inside; offices take the lift to the roof.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _wait(n := 6) -> void:
	for i in n: await process_frame
func _until(c: Callable, n := 240) -> void:
	for i in n:
		if c.call(): return
		await process_frame
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(40)
	var player = current_scene.get_node("Player")
	var ci = player.get_node("CityInteract")
	await _until(func(): return ci.homes != null)
	var homes = ci.homes
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	var tall := -1; var low := -1; var office := -1
	for i in BQBuildingsData.BUILDINGS.size():
		var b = BQBuildingsData.BUILDINGS[i]
		if b[3] == "house" and homes.is_multi_storey(i) and tall < 0: tall = i
		if b[3] == "house" and not homes.is_multi_storey(i) and low < 0: low = i
		if b[3] == "office" and office < 0: office = i
	check(tall >= 0 and low >= 0, "found a 2-storey house (%d) and a bungalow (%d)" % [tall, low])
	# bungalow: no stairs
	homes.current = low
	homes._build_interior(low)
	check(not homes.home.has_meta("roof_point"), "a one-storey house has no stairs")
	homes._close()
	# tall house: stairs
	homes.current = tall
	homes._build_interior(tall)
	await _wait(3)
	check(homes.home.has_meta("roof_point") and homes.home.has_meta("stair_bottom"), "a 2-storey house has a staircase")
	player.global_position = homes.home.to_global(homes.home.get_meta("stair_bottom")) + Vector3(0.4, 1.0, 0)
	player.velocity = Vector3.ZERO
	await _wait(20)
	var start_y: float = player.global_position.y
	# walk up: push toward -x (the stairs climb toward the west wall)
	var top_y := start_y
	for f in 260:
		player.velocity.x = -3.0
		player.velocity.z = 0.0
		await physics_frame
		top_y = maxf(top_y, player.global_position.y)
		if player.global_position.y - start_y > 2.8: break
	print("climbed from %.2f to %.2f" % [start_y, top_y])
	check(top_y - start_y > 2.6, "the hero can walk up the stairs (%.2f m)" % (top_y - start_y))
	var rp: Vector3 = homes.home.to_global(homes.home.get_meta("roof_point"))
	player.global_position = rp + Vector3(0, 1.0, 0)
	await _wait(8)
	ci._refresh_context()
	check(ci._context == "GO UP TO THE ROOF", "landing says GO UP TO THE ROOF (%s)" % ci._context)
	ci.do_action(ci._context)
	await _until(func(): return homes.current < 0 and not homes._busy and homes.roof_hut != null)
	await _wait(10)
	var b = BQBuildingsData.BUILDINGS[tall]
	var roof_y: float = b[0].y + b[1].y
	print("hero at %s, roof ~%.1f" % [player.global_position, roof_y])
	check(homes.roof_hut != null and is_instance_valid(homes.roof_hut), "a stair hut stands on the roof")
	check(absf(player.global_position.y - roof_y) < 3.0, "the hero stands on the building's roof (y %.1f)" % player.global_position.y)
	check(Vector2(player.global_position.x - b[0].x, player.global_position.z - b[0].z).length() < maxf(b[1].x, b[1].z), "...of the same building")
	player.global_position = homes.roof_hut.to_global(homes.roof_hut.get_meta("door_point")) + Vector3(0, 0.5, 0)
	await _wait(4)
	ci._refresh_context()
	check(ci._context == "GO DOWNSTAIRS", "the hut door says GO DOWNSTAIRS (%s)" % ci._context)
	ci.do_action(ci._context)
	await _until(func(): return homes.current == tall and not homes._busy)
	check(homes.current == tall and homes.is_inside(player.global_position), "back inside on the stair landing")
	check(homes.roof_hut == null, "the roof hut is cleared")
	homes._close()
	# office lift
	homes.current = office
	homes._build_interior(office)
	await _wait(3)
	player.global_position = homes.home.to_global(homes.home.get_meta("roof_point")) + Vector3(0, 1.0, 0)
	await _wait(4)
	ci._refresh_context()
	check(ci._context == "TAKE LIFT TO ROOF", "office lift says TAKE LIFT TO ROOF (%s)" % ci._context)
	ci.do_action(ci._context)
	await _until(func(): return homes.current < 0 and not homes._busy and homes.roof_hut != null)
	var ob = BQBuildingsData.BUILDINGS[office]
	check(absf(player.global_position.y - (ob[0].y + ob[1].y)) < 3.5, "the lift brings the hero to the office roof (y %.1f)" % player.global_position.y)
	print("STAIRS ROOF: %d failures" % failures)
	quit(1 if failures > 0 else 0)
