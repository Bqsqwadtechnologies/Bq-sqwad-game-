extends SceneTree
## Landly City v3 traffic: walk up beside ANY moving traffic car -> it stops, GET IN appears, the hero gets in the
## driver seat of the same model, the car leaves the traffic loop, and the hero can drive it and get out again.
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
	var player := current_scene.get_node("Player") as Node3D
	var ci := player.get_node("CityInteract")
	player.get_node("CharacterSystem").select_character("ziking")
	await _frames(200)    # Aura arrival lands the hero
	var traffic := current_scene.find_child("CityTraffic", true, false)
	_check(traffic != null and "vehicle_pool" in traffic, "city traffic exposes its cars for boarding")
	if traffic == null:
		quit(1)
	var n0: int = traffic.vehicle_pool.size()
	_check(n0 >= 10, "traffic cars are driving (%d)" % n0)
	var v: Dictionary = traffic.vehicle_pool[0]
	var node := v["node"] as Node3D
	var kind := BQCityInteract.street_kind(node)
	_check(kind != "", "traffic car is a real 3D model (%s)" % kind)
	# stand beside the moving car (2.4 m to its side) and keep up with it until it stops
	var stopped := false
	for i in 240:
		var side := node.global_transform.basis.x.normalized() * 2.4
		player.global_position = node.global_position + side + Vector3(0, 0.6, 0)
		await _frames(1)
		if float(v["speed"]) < 0.5:
			stopped = true
			break
	_check(stopped, "the traffic car stops for the hero beside it")
	var yaw_before := node.global_rotation.y
	var pos_before := node.global_position
	for i in 40:
		await _frames(1)
		if ci.action_label() == "ENTER CAR": break
	_check(ci.action_label() == "ENTER CAR", "GET IN door button pops out beside the traffic car (got %s)" % ci.action_label())
	ci.do_action("ENTER CAR")
	for i in 200:
		await _frames(1)
		if ci.in_car != null: break
	_check(ci.in_car != null and ci.car_seat == 0, "the hero got into the DRIVER seat")
	_check(traffic.vehicle_pool.size() == n0 - 1, "the car left the traffic loop")
	if ci.in_car != null:
		var car: BQCityCar = ci.in_car
		_check(car.global_position.distance_to(pos_before) < 1.0, "same spot as the traffic car")
		var f := car.global_transform.basis.z
		var tf := -Basis(Vector3.UP, yaw_before).z
		_check(f.dot(tf) > 0.9, "and facing the same way the traffic car drove")
		# drive forward 2 s
		Input.action_press("move_forward")
		var start := car.global_position
		await _frames(120)
		Input.action_release("move_forward")
		_check(car.global_position.distance_to(start) > 3.0, "the hero drives the car (%.1f m)" % car.global_position.distance_to(start))
		await _frames(60)
		ci.exit_car()
		await _frames(30)
		_check(ci.in_car == null, "and gets out again")
	print("RESULT ", "OK" if failures == 0 else "FAIL %d" % failures)
	quit(0 if failures == 0 else 1)
