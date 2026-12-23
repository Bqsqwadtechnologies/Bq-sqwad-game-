extends SceneTree
## Every parked scenery car (landly_batch3.parked) can be driven: ENTER CAR appears beside it and the hero ends up
## in a drivable BQCityCar on the same spot.   godot --headless --path . -s tests/parked_cars_test.gd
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
	var ci = player.get_node("CityInteract")
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	var props := get_nodes_in_group("bq_parked_props")
	ok(props.size() >= 20, "parked scenery cars are drivable props (%d)" % props.size())
	var kinds := {}
	for n in props:
		kinds[String(n.get_meta("car_kind", ""))] = true
	ok(not kinds.has("bus") and not kinds.has(""), "every prop has a car kind, no buses (%s)" % ", ".join(kinds.keys()))
	# try one of each kind
	var tried := {}
	for n in props.duplicate():
		var car := n as Node3D
		var k := String(car.get_meta("car_kind"))
		if tried.has(k): continue
		tried[k] = true
		var at := car.global_position
		var side := car.global_transform.basis.x.normalized()
		player.global_position = at + side * 1.6 + Vector3(0, 0.6, 0)
		player.velocity = Vector3.ZERO
		for i in 8: await physics_frame
		ci._refresh_context()
		ok(ci._context == "ENTER CAR", "%s at %s: ACTION says %s" % [k, at.round(), ci._context])
		if ci._context != "ENTER CAR": continue
		ci.do_action(ci._context)
		for i in 240:
			await process_frame
			if ci.in_car != null: break
		ok(ci.in_car != null and ci.in_car.global_position.distance_to(at) < 1.5, "  hero is in a drivable %s on the same spot" % k)
		ok(not is_instance_valid(car) or car.is_queued_for_deletion() or not car.is_in_group("bq_parked_props"), "  the scenery copy is gone")
		if ci.in_car != null:
			ci.exit_car()
		for i in 90: await process_frame
	print("PARKED CARS: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
