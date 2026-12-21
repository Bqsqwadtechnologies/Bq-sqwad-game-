extends SceneTree
## SHARED ONLINE CARS (plan item 7): a team mate's car on this phone is a real car with 4 seats; the
## ACTION button says RIDE WITH <name>; you get in through a door; your packet says whose car + seat;
## every phone draws riders in their seat; seat clashes resolve; the driver leaving drops everyone out;
## rivals' cars are not offered; shots on their car go to their phone; you fire out of the window.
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
	var player := current_scene.get_node("Player")
	var ci := player.get_node("CityInteract")
	player.get_node("CharacterSystem").select_character("ziking")
	var aura := player.get_node_or_null("HeroAura")
	if aura != null and aura.has_method("finish_arrival"): aura.finish_arrival()
	await _frames(10)
	var online := root.get_node("BQOnline")
	online.player_id = "p_mmm"
	var at: Vector3 = player.global_position + Vector3(12, 0, 0)
	var R = load("res://scripts/remote_player.gd")
	# ---- the driver: a team mate driving on another phone
	var drv = R.new(); drv.name = "Online_p_drv"
	current_scene.add_child(drv)
	online._remotes["p_drv"] = drv
	for i in 300:   # models load on a thread now (anti-hang): keep sending like a real phone
		drv.apply_state({"id": "p_drv", "h": "ep", "n": "Kofi", "p": [at.x, at.y, at.z], "r": 0.0, "hp": 100, "car": true,
			"veh": {"m": "suv", "p": [at.x, at.y, at.z], "r": 0.0, "s": 0, "cl": 100}})
		await process_frame
		if drv.car_vis != null and drv.model != null: break
	_check(drv.model != null, "their hero model loaded without freezing the game")
	var car = drv.car_vis
	_check(drv.pid == "p_drv", "the remote knows its player id (hits are addressed to it)")
	_check(car is BQCityCar and car.kind == "remote" and car.is_in_group("bq_remote_cars") and not car.is_in_group("bq_city_cars"), "their car is a real 4-seat car in remote mode")
	_check(car != null and car.seat_of(drv) == 0 and car.free_seat(1) == 1, "seat 0 is the driver, 3 seats free")
	# ---- walk up: RIDE WITH KOFI
	var door: Vector3 = car.door_point_i(1)
	for i in 30:
		player.global_position = door + Vector3(0, 1.0, 0)
		await _frames(1)
		if ci.action_label().begins_with("RIDE WITH"): break
	_check(ci.action_label() == "RIDE WITH KOFI", "beside a team mate's car the button says RIDE WITH KOFI (got %s)" % ci.action_label())
	ci.do_action(ci.action_label())
	for i in 150:
		await _frames(1)
		if ci.in_car != null: break
	_check(ci.in_car == car and ci.car_seat >= 1 and ci.car_role == "rider", "the hero got in through the door and sits as a rider (seat %d)" % ci.car_seat)
	_check(player.get("in_vehicle") == true, "the hero is in the car (sit pose)")
	var v = online._veh_state(player)
	_check(typeof(v) == TYPE_DICTIONARY and v.get("rid", "") == "p_drv" and int(v["s"]) == ci.car_seat and (v.get("o", []) as Array).size() == 3, "my packet says whose car, my seat and where I sit")
	# ---- the car moves on the driver's phone: we go with it
	var goal: Vector3 = at + Vector3(0, 0, 30)
	for i in 40:
		drv.apply_state({"id": "p_drv", "h": "ep", "n": "Kofi", "p": [goal.x, goal.y, goal.z], "r": 0.0, "hp": 100, "car": true,
			"veh": {"m": "suv", "p": [goal.x, goal.y, goal.z], "r": 0.0, "s": 0, "cl": 100}})
		await process_frame
	_check(car.global_position.distance_to(goal) < 1.0 and player.global_position.distance_to(car.global_position) < 3.0, "the car drives away with the rider inside (%.1f m from the car)" % player.global_position.distance_to(car.global_position))
	# ---- another team mate rides in the back: drawn in that seat
	var r2 = R.new(); r2.name = "Online_p_aaa"
	current_scene.add_child(r2)
	online._remotes["p_aaa"] = r2
	var off: Vector3 = car.seat_local(3)
	r2.apply_state({"id": "p_aaa", "h": "star", "n": "Ama", "p": [0, 0, 0], "hp": 100, "car": true,
		"veh": {"m": "suv", "p": [goal.x, goal.y, goal.z], "r": 0.0, "s": 3, "rid": "p_drv", "o": [off.x, off.y, off.z]}})
	await _frames(3)
	_check(car.seat_of(r2) == 3 and r2.global_position.distance_to(car.global_transform * off) < 0.2, "a 2nd rider is drawn in the back-right seat of that car")
	# ---- seat clash: Ama (lower id) picks MY seat too -> I move
	var mine: int = ci.car_seat
	r2.apply_state({"id": "p_aaa", "h": "star", "n": "Ama", "p": [0, 0, 0], "hp": 100, "car": true,
		"veh": {"m": "suv", "p": [goal.x, goal.y, goal.z], "r": 0.0, "s": mine, "rid": "p_drv", "o": [off.x, off.y, off.z]}})
	await _frames(4)
	_check(car.seat_of(r2) == mine and ci.in_car == car and ci.car_seat != mine and ci.car_seat >= 1, "same seat picked at once: the lower id keeps it, I moved to seat %d" % ci.car_seat)
	# ---- firing out of the window: the bullet leaves the car
	var foe := Node3D.new(); foe.add_to_group("enemies")
	var gd := GDScript.new(); gd.source_code = "extends Node3D\nvar hp := 100\nfunc take_damage(a: int) -> void:\n\thp -= a\n"; gd.reload(); foe.set_script(gd)
	foe.add_to_group("enemies")
	current_scene.add_child(foe); foe.global_position = car.global_position + Vector3(9, 0, 0)
	await _frames(2)
	var from: Vector3 = player.global_position + Vector3(0, 1.0, 0)
	var hit = BQTeams.bullet(player, from, foe.global_position + Vector3(0, 0.95, 0))
	_check(hit == foe, "a shot from inside the car goes out of the window and hits the enemy")
	# ---- shots on their car go to their phone (not dented here)
	_check(car.remote_owner == drv, "their car reports hits to its driver's phone")
	car.take_body_damage(20, "ballistic")
	_check(is_equal_approx(car.body_life, 100.0) and not car.is_wrecked, "this phone never wrecks a team mate's car by itself")
	# ---- the driver gets out: everyone steps out
	drv.apply_state({"id": "p_drv", "h": "ep", "n": "Kofi", "p": [goal.x + 3, goal.y, goal.z], "r": 0.0, "hp": 100, "car": false, "veh": null})
	await _frames(4)
	_check(ci.in_car == null and player.get("in_vehicle") == false, "the driver left the car: the rider stepped out")
	_check(drv.car_vis == null, "their car is gone from this phone")
	# ---- a rival's car is never offered
	var rival = R.new(); rival.name = "Online_p_riv"
	current_scene.add_child(rival)
	online._remotes["p_riv"] = rival
	var rp: Vector3 = player.global_position + Vector3(-6, 0, 0)
	for i in 300:
		rival.apply_state({"id": "p_riv", "h": "ziking", "n": "Rival", "p": [rp.x, rp.y, rp.z], "hp": 100, "tm": 8, "car": true,
			"veh": {"m": "suv", "p": [rp.x, rp.y, rp.z], "r": 0.0, "s": 0, "cl": 100}})
		await process_frame
		if rival.car_vis != null: break
	rival.set_team(8, 2)
	await _frames(3)
	var ride := BQSharedRide.nearest_ride(player, rival.car_vis.global_position + Vector3(2.0, 0, 0))
	_check(ride.is_empty(), "a rival's car is not offered (no RIDE WITH)")
	# ---- the driver's phone: a rider in MY car is drawn in my seat
	rival.queue_free(); online._remotes.erase("p_riv")
	await _frames(2)
	var my_car := BQCityCar.new(); current_scene.add_child(my_car)
	my_car.setup(load("res://assets/world/landly_city/models/vehicles/sedan.glb"), "MINE", "rental", 0)
	my_car.global_position = player.global_position + Vector3(0, 0, 8)
	await _frames(2)
	ci.enter_car(my_car, "driver", 0)
	await _frames(2)
	var so: Vector3 = my_car.seat_local(1)
	r2.apply_state({"id": "p_aaa", "h": "star", "n": "Ama", "p": [0, 0, 0], "hp": 100, "car": true,
		"veh": {"m": "sedan", "p": [0, 0, 0], "r": 0.0, "s": 1, "rid": "p_mmm", "o": [so.x, so.y, so.z]}})
	await _frames(3)
	_check(my_car.seat_of(r2) == 1 and r2.global_position.distance_to(my_car.global_transform * so) < 0.2, "on the driver's phone the rider sits in the front seat of the driver's own car")
	r2.apply_state({"id": "p_aaa", "h": "star", "n": "Ama", "p": [0, 0, 0], "hp": 100, "car": false, "veh": null})
	await _frames(2)
	_check(my_car.free_seat(1) == 1, "the rider got out: the seat is free again")
	ci.exit_car()
	await _frames(2)
	print("shared_ride_test: %d failures" % failures)
	quit(1 if failures > 0 else 0)
