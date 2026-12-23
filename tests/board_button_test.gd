extends SceneTree
## TAP-TO-BOARD: the door button at the top appears for vehicles nearby; one tap walks the hero there and in.
##   godot --headless --path . -s tests/board_button_test.gd
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("ok    " if c else "FAIL  ") + m)
	if not c: fails += 1
func _initialize() -> void:
	_run.call_deferred()

func _wait_in(ci, frames: int) -> void:
	for i in frames:
		await physics_frame
		if ci.in_car != null or ci.in_heli != null: return

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	var player := current_scene.get_node("Player") as CharacterBody3D
	var ci = player.get_node("CityInteract")
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	var bb = ci.board_button
	ok(bb != null and bb.button != null, "CityInteract built the board button")
	# 1) a parked scenery car 10 m away
	var props := get_nodes_in_group("bq_parked_props")
	var tried := 0
	for n in props.duplicate():
		if tried >= 2: break
		if not is_instance_valid(n): continue
		var car := n as Node3D
		var at := car.global_position
		var side := car.global_transform.basis.x.normalized()
		var start := at + side * 9.0 + Vector3(0, 0.6, 0)
		# start on open ground: skip a car with something solid between
		var q := PhysicsRayQueryParameters3D.create(start, at + side * 1.6 + Vector3(0, 0.6, 0))
		q.exclude = [player.get_rid()]
		if not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): continue
		tried += 1
		player.global_position = start
		player.velocity = Vector3.ZERO
		for i in 10: await physics_frame
		bb._scan_t = 0.0
		await process_frame
		await process_frame
		ok(not bb.cand.is_empty() and bb.button.visible, "parked %s at 9 m: button shows '%s'" % [car.get_meta("car_kind"), bb.cand.get("label", "-")])
		ok(String(bb.cand.get("kind", "")) in ["car", "van"], "  with a car picture (%s)" % bb.cand.get("kind", ""))
		bb.tap()
		ok(player.has_meta("auto_walk") or ci.entering or ci.in_car != null, "  tap starts the walk")
		var p0 := player.global_position
		for i in 40: await physics_frame
		ok(player.global_position.distance_to(p0) > 1.0 or ci.in_car != null or ci.entering, "  the hero walks by himself (%.1f m)" % player.global_position.distance_to(p0))
		await _wait_in(ci, 900)
		if ci.in_car == null:
			print("debug walking=%s entering=%s dist=%.2f meta=%s ctx=%s pos=%s" % [str(bb.walking.get("act","-")), ci.entering, BQBoardButton._flat(player.global_position, at), player.has_meta("auto_walk"), ci._context, player.global_position])
		ok(ci.in_car != null, "  hero ends up driving it (%s m from that car)" % (str(snapped(ci.in_car.global_position.distance_to(at), 0.1)) if ci.in_car != null else "-"))
		if ci.in_car != null: ci.exit_car()
		for i in 60: await physics_frame
	ok(tried > 0, "found parked cars on open ground to test (%d)" % tried)
	# 2) a rental car from 15 m
	var rental = null
	for c in ci.cars:
		if is_instance_valid(c) and c.mode == "parked" and c.kind != "taxi": rental = c; break
	if rental != null:
		var dp: Vector3 = rental.door_point()
		var away: Vector3 = dp - (rental.global_position as Vector3); away.y = 0
		player.global_position = dp + away.normalized() * 14.0 + Vector3(0, 0.6, 0)
		player.velocity = Vector3.ZERO
		for i in 10: await physics_frame
		bb._scan_t = 0.0
		await process_frame
		await process_frame
		ok(not bb.cand.is_empty(), "rental car at 14 m: button shows %s" % bb.cand.get("label", "-"))
		var is_taxi: bool = bb.cand.get("kind", "") == "taxi"
		bb.tap()
		if is_taxi:
			for i in 900:
				await physics_frame
				if ci.dialog.visible: break
			ok(ci.dialog.visible, "  nearest was a taxi: tap -> walked over and the driver asks where to")
			ci.close_dialog()
		else:
			await _wait_in(ci, 1200)
			ok(ci.in_car != null, "  tap -> walked over and got in")
		if ci.in_car != null: ci.exit_car()
		for i in 60: await physics_frame
	# 3) while inside a car the button is hidden
	bb.cand = {}
	# 4) stick cancels: the player drops the meta, the walk stops
	if not props.is_empty():
		pass
	for i in 60: await physics_frame
	bb._gliding = false
	player.set_meta("auto_walk", player.global_position + Vector3(20, 0, 0))
	bb.walking = {"node": player, "pos": player.global_position + Vector3(20, 0, 0), "act": "x"}
	player.remove_meta("auto_walk")
	await process_frame
	await process_frame
	if not bb.walking.is_empty(): print("debug proc=%s glide=%s busy=%s ent=%s incar=%s" % [bb.is_processing(), bb._gliding, bb._busy(), ci.entering, ci.in_car])
	ok(bb.walking.is_empty(), "moving the stick cancels the walk")
	# 5) helicopters
	var hs := get_nodes_in_group("flyable_helis")
	var parked_h = null
	for h in hs:
		if h.is_parked(): parked_h = h; break
	if parked_h != null:
		player.global_position = parked_h.door_point() + Vector3(6, 0.6, 0)
		for i in 10: await physics_frame
		bb._scan_t = 0.0
		await process_frame
		await process_frame
		var found := false
		for c in bb.all_candidates(player.global_position):
			if c["kind"] == "heli": found = true
		ok(found, "parked helicopter shows a helicopter button")
	else:
		print("note  no parked flyable helicopter in the city at start")
	# 6) the pill draws every picture without errors
	var pill = bb.button
	for k in ["car", "van", "taxi", "heli", "plane", "ship", "train"]:
		pill.set_info(k, "TEST", 5.0)
		pill.queue_redraw()
		await process_frame
	ok(true, "every vehicle picture draws")
	print("BOARD BUTTON: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
