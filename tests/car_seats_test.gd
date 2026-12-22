extends SceneTree
## Any street car can be entered (GET IN door button), 4 seats, and Ella's bodyguards ride with her.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

func _street_car(life: Node) -> Dictionary:
	for v in life.vehicle_pool:
		var n := v["node"] as Node3D
		if is_instance_valid(n) and BQCityInteract.street_kind(n) != "":
			return v
	return {}

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var player := current_scene.get_node("Player")
	var ci := player.get_node("CityInteract")
	player.get_node("CharacterSystem").select_character("ziking")
	await _frames(10)
	var life := current_scene.find_child("CityLifeManager", true, false)
	_check(life != null and life.vehicle_pool.size() > 5, "street traffic is running")
	var v := _street_car(life)
	var n := v["node"] as Node3D
	var pool_before: int = life.vehicle_pool.size()
	# stand at the car's left (driver's) door; the car brakes for the hero beside it
	player.global_position = n.global_position + n.global_transform.basis.x * -2.0 + Vector3(0, 1.0, 0)
	for i in 60:
		player.global_position = n.global_position + n.global_transform.basis.x * -2.0 + Vector3(0, 1.0, 0)
		await _frames(1)
		if ci.action_label() == "ENTER CAR": break
	_check(ci.action_label() == "ENTER CAR", "next to a car driving on the street, the door button pops out (got %s)" % ci.action_label())
	var mobile := current_scene.find_child("MobileControls", true, false)
	if mobile != null and mobile.has_method("button_caption"):
		await _frames(3)
		_check(mobile.button_caption("action") == "GET IN", "the button says GET IN with a car-door picture (got %s)" % mobile.button_caption("action"))
	ci.do_action("ENTER CAR")
	for i in 150:
		await _frames(1)
		if ci.in_car != null: break
	_check(ci.in_car != null and ci.car_seat == 0, "the hero opened the door and sat in the DRIVER seat")
	_check(life.vehicle_pool.size() == pool_before - 1, "that car left the traffic loop (now the hero's)")
	var car: BQCityCar = ci.in_car
	_check(car != null and car.seat_of(player) == 0, "seat 0 is taken by the hero")
	_check(car != null and car.free_seat(0) == 1, "three more seats are free (next free = front seat)")
	ci.do_action("EXIT CAR")
	await _frames(5)
	_check(ci.in_car == null and car.free_seat(0) == 0, "getting out frees the seat")

	# ---- any seat: the hero gets in at the back right
	player.global_position = car.door_point_i(3) + Vector3(0, 1, 0)
	await _frames(3)
	ci.get_in_through_door(car, 3)
	for i in 150:
		await _frames(1)
		if ci.in_car != null: break
	_check(ci.in_car == car and ci.car_seat == 3 and ci.car_role == "rider", "the hero can sit in the back right seat")
	_check(player.global_position.distance_to(car.seat_point_i(3)) < 1.6, "the hero sits at the back right seat")
	_check(ci.action_label() == "EXIT CAR", "a rider gets EXIT CAR (got %s)" % ci.action_label())
	ci.do_action("EXIT CAR")
	await _frames(5)

	# ---- Ella: front seat, her bodyguards fill the other seats
	var state := root.get_node("BQGameState")
	state.bodyguard_count = 4
	state.bodyguard_seconds_left = 900.0
	player.get_node("CharacterSystem").select_character("ella")
	await _frames(20)
	state.bodyguards_changed.emit(4, 900.0)
	await _frames(60)
	var ent := player.get_node_or_null("EllaEntourage")
	var guards: Array = ent.active_guards() if ent != null else []
	print("  ella guards active: ", guards.size())
	player.global_position = car.door_point_i(0) + Vector3(0, 1, 0)
	await _frames(3)
	ci.get_in_through_door(car, 0)
	for i in 150:
		await _frames(1)
		if ci.in_car != null: break
	_check(ci.in_car == car and ci.car_seat == 0, "Ella sits in the front")
	if guards.size() > 0:
		_check(ci.riding_guards.size() == mini(3, guards.size()), "her bodyguards climb into the other seats (%d)" % ci.riding_guards.size())
		await _frames(5)
		var g := ci.riding_guards[0] as Node3D
		_check(g.global_position.distance_to(car.seat_point_i(car.seat_of(g))) < 0.5, "a bodyguard sits in his seat")
		ci.do_action("EXIT CAR")
		await _frames(5)
		_check(ci.riding_guards.is_empty() and BQStr.of(g.get("role")) == "follow" and g.visible, "the bodyguards step out with her and follow again")
	print("RESULT: %d failure(s)" % failures)
	# tear the city down before quitting: quitting with the whole city + traffic alive could crash the
	# engine at exit on the build machine (signal 11 after RESULT: 0)
	if current_scene != null:
		current_scene.queue_free()
	await _frames(5)
	quit(failures)
