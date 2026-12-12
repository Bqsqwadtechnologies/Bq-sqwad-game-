extends SceneTree
## Cars (rental + taxi with meters), talking people, people walking up with questions,
## and CLUB VERDE (enter, bar drinks, sitting, leaving).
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
	var state := root.get_node("BQGameState")
	player.get_node("CharacterSystem").select_character("ep")
	await _frames(10)
	state.add_credits(500)
	_check(ci.enabled, "city interactions are on in Landly City")
	_check(ci.cars.size() == 6, "4 rental cars and 2 taxis are parked (got %d)" % ci.cars.size())
	_check(ci.club != null and ci.club.tiles.size() == 48, "Club Verde is built with its dance floor")

	# ---- rental car
	var car: BQCityCar = null
	for c in ci.cars:
		if c.kind == "rental": car = c; break
	player.global_position = car.door_point() + Vector3(0, 1.0, 0)
	await _frames(4)
	_check(ci.action_label() == "RENT CAR", "next to a rental car ACTION says RENT CAR (got %s)" % ci.action_label())
	_check(car.door_marker.visible, "a glowing car door shows on the car")
	ci.do_action("RENT CAR")
	await _frames(2)
	_check(ci.dialog.visible and ci._options.size() == 2, "the owner names the price and offers RENT IT / NO THANKS")
	_check(String(car.person.get("hold_mode")) == "talk", "the owner turns to talk")
	ci._pick(ci._options[0][1])
	await _frames(2)
	_check(ci.rented_car == car, "car is rented")
	_check(ci.action_label() == "ENTER CAR", "ACTION now says ENTER CAR")
	ci.do_action("ENTER CAR")
	await _frames(2)
	_check(ci.in_car == car and player.in_vehicle, "hero is in the driver's seat")
	_check(ci.meter_on, "the rental meter starts when the hero gets in")
	_check(ci.pose != null and ci.pose.pose == "drive", "hero sits with hands on the wheel (drive pose)")
	var start: Vector3 = car.global_position
	var c0: int = state.credits
	ci.meter_rate = 2.0   # speed the meter up for the test
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	_check(car.global_position.distance_to(start) > 3.0, "the hero drives the car (moved %.1f m)" % car.global_position.distance_to(start))
	_check(player.global_position.distance_to(car.seat_point()) < 2.0, "the hero moves with the car")
	_check(state.credits < c0 and ci.meter_paid > 0, "the meter charges while inside (%d paid)" % ci.meter_paid)
	ci.do_action("EXIT CAR")
	await _frames(2)
	var after_exit: int = state.credits
	await _frames(60)
	_check(not ci.meter_on and state.credits == after_exit, "getting out stops the meter")
	_check(not player.in_vehicle and player.is_physics_processing(), "hero is back on foot")

	# ---- taxi
	var taxi: BQCityCar = null
	for c in ci.cars:
		if c.kind == "taxi": taxi = c; break
	player.global_position = taxi.door_point() + Vector3(0, 1.0, 0)
	await _frames(4)
	_check(ci.action_label() == "HIRE TAXI", "next to a taxi ACTION says HIRE TAXI (got %s)" % ci.action_label())
	ci.do_action("HIRE TAXI")
	await _frames(2)
	_check(ci._options.size() >= 3, "the driver asks where to")
	ci._start_taxi(taxi, "HQ")
	await _frames(2)
	_check(taxi.mode == "auto" and ci.car_role == "passenger", "the taxi drives with the hero in the back")
	var t0: Vector3 = taxi.global_position
	ci.meter_rate = 3.0
	await _frames(120)
	_check(taxi.global_position.distance_to(t0) > 5.0, "taxi drives along the road (%.1f m)" % taxi.global_position.distance_to(t0))
	_check(ci.meter_paid > 0, "the taxi meter charges per second")
	ci.do_action("STOP & GET OUT")
	await _frames(2)
	_check(ci.in_car == null and not ci.meter_on and taxi.mode == "parked", "STOP & GET OUT ends the ride and the meter")

	# ---- talking
	var npc: Node3D = null
	for n in get_nodes_in_group("citizens"):
		if String(n.get("mode")) == "walk": npc = n; break
	player.global_position = npc.global_position + Vector3(1.2, 1.0, 0)
	await _frames(3)
	ci._refresh_context()
	_check(ci.action_label() == "TALK", "near a person ACTION says TALK (got %s)" % ci.action_label())
	ci.talk_to(npc)
	await _frames(2)
	_check(ci.dialog.visible and ci._options.size() == 4 and String(npc.get("hold_mode")) == "talk", "the person stops, faces the hero and talks; 4 replies")
	ci._pick(ci._options[1][1])
	await _frames(2)
	_check(ci.dialog_text.text.contains("Club Verde"), "the person answers the reply")
	ci.close_dialog()
	npc.release()

	# ---- someone walks up with a question
	ci._approach_timer = 0.0
	player.global_position = Vector3(10.6, 1.0, -40.0)
	await _frames(3)
	var asked := false
	for i in 1000:
		await physics_frame
		if ci.dialog.visible and not ci._options.is_empty():
			asked = true
			break
	_check(asked, "a passer-by walks up and asks the hero a question")
	if asked:
		ci._pick(ci._options[0][1])
	await _frames(2)

	# ---- club
	ci.close_dialog()
	player.global_position = ci.club.entrance_point() + Vector3(0, 1.0, 0)
	await _frames(3)
	_check(ci.action_label() == "ENTER CLUB", "at the green arch ACTION says ENTER CLUB (got %s)" % ci.action_label())
	await ci.enter_club()
	await _frames(3)
	_check(ci.club.is_inside(player.global_position), "the hero is inside Club Verde")
	_check(ci.club.music.playing, "the club music plays")
	player.global_position = ci.club.bar_point() + Vector3(0, 1.0, 0)
	await _frames(3)
	_check(ci.action_label() == "BUY DRINK", "at the bar ACTION says BUY DRINK (got %s)" % ci.action_label())
	ci.do_action("BUY DRINK")
	await _frames(2)
	_check(ci._options.size() == 5, "the bartender lists 4 drinks + NO THANKS")
	var c1: int = state.credits
	ci._pick(ci._options[0][1])
	await _frames(30)
	_check(state.credits == c1 - 5, "the drink costs 5 coins")
	_check(ci.glass != null and ci.pose.drink > 0.0, "the hero lifts the glass and drinks")
	await _frames(300)
	_check(ci.glass == null, "the glass is finished")
	var seat: Dictionary = {}
	for s in ci.club.seats:
		if not s["taken"]: seat = s; break
	player.global_position = (seat["pos"] as Vector3) + Vector3(0.3, 0.5, 0)
	await _frames(3)
	_check(ci.action_label() == "SIT", "next to a free seat ACTION says SIT (got %s)" % ci.action_label())
	ci.do_action("SIT")
	await _frames(3)
	_check(not ci.seated.is_empty() and ci.pose.pose == "sit" and not player.is_physics_processing(), "the hero sits down")
	ci.stand_up()
	await _frames(3)
	_check(ci.seated.is_empty() and player.is_physics_processing(), "STAND UP")
	await ci.leave_club()
	await _frames(3)
	_check(not ci.club.is_inside(player.global_position) and not ci.club.music.playing, "leaving puts the hero back on the street, music off")

	# ---- every hero can sit and drive
	for hero in ["ep", "ziking", "goodshina", "star", "ella"]:
		player.get_node("CharacterSystem").select_character(hero)
		await _frames(6)
		ci.pose = null
		_check(ci.pose_supported(), "%s can sit / drive with a posed skeleton" % hero)
	print("RESULT: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
