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
	# the hero's Aura entrance owns the player while it plays (its props load on a thread, so it can start a
	# little later on a busy machine) — let it start, then skip it, or it pulls EP out of the car mid-test
	var aura := player.get_node_or_null("HeroAura")
	if aura != null:
		for i in 240:
			if bool(aura.arriving) or int(aura.arrivals_played) > 0: break
			await _frames(1)
		if aura.arriving: aura.finish_arrival()
		await _frames(4)
	state.add_credits(500)
	_check(ci.enabled, "city interactions are on in Landly City")
	_check(ci.cars.size() == 11, "9 rental cars (5 of them 2026 models in the new districts) and 2 taxis are parked (got %d)" % ci.cars.size())
	_check(ci.club != null and ci.club.tiles.size() == 48, "Club Verde is built with its dance floor")

	# ---- rental car
	var car: BQCityCar = null
	for c in ci.cars:
		if c.kind == "rental": car = c; break
	player.global_position = car.door_point() + Vector3(0, 1.0, 0)
	await _frames(4)
	_check(ci.action_label() == "ENTER CAR", "next to a parked car ACTION says ENTER CAR, no renting (got %s)" % ci.action_label())
	_check(car.door_marker.visible, "a glowing car door shows on the car")
	_check(String((car.door_marker.get_node("Label") as Label3D).text).contains("ENTER"), "the door sign says ENTER")
	ci.do_action("ENTER CAR")
	var opened := false
	for i in 150:
		await _frames(1)
		if car.door_hinge.visible and absf(car.door_hinge.rotation.y) > 0.8: opened = true
		if ci.in_car == car: break
	_check(opened, "the car door swings open as the hero gets in")
	_check(ci.in_car == car and player.in_vehicle, "hero is in the driver's seat")
	_check(not ci.meter_on, "no rental meter (the car is free to drive)")
	_check(ci.pose != null and ci.pose.pose == "drive", "hero sits with hands on the wheel (drive pose)")
	var start: Vector3 = car.global_position
	var c0: int = state.credits
	ci.meter_rate = 2.0   # speed the meter up for the test
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	_check(car.global_position.distance_to(start) > 3.0, "the hero drives the car (moved %.1f m)" % car.global_position.distance_to(start))
	_check(player.global_position.distance_to(car.seat_point()) < 2.0, "the hero moves with the car (%.2f m from the seat)" % player.global_position.distance_to(car.seat_point()))
	# ---- drive HUD: wheel, pedals, camera views
	var hud: BQDriveHUD = ci.drive_hud
	_check(hud != null and hud.is_inside_tree() and car.hud == hud, "the drive HUD (wheel, GAS, BRAKE, CAMERA, HORN) shows while driving")
	var mobile := current_scene.find_child("MobileControls", true, false)
	if mobile != null and mobile.get("joystick_instance") != null:
		await _frames(2)
		_check(not mobile.joystick_instance.visible, "the joystick hides while driving (the wheel replaces it)")
	# headlights: on at night, off by day
	var dn = current_scene.get("day_night")
	if dn != null:
		dn.set_forced_hour(23.0)
		car._update_night_lights()
		_check(car._lights[0].light_energy > 1.0, "headlights come on at night")
		dn.set_forced_hour(12.0)
		car._update_night_lights()
		_check(car._lights[0].light_energy == 0.0, "headlights off in daylight")
		dn.set_forced_hour(-1.0)
	# (moving city traffic can be in front by now — go back to the clear parking spot first)
	car.speed = 0.0
	car.global_position = start
	await _frames(2)
	hud._touch[7] = "gas"
	await _frames(60)
	var v0: float = car.speed
	_check(v0 > 5.0, "holding GAS accelerates the car (%.1f m/s)" % v0)
	var y0: float = car.rotation.y
	hud._touch[8] = "wheel"
	hud._wheel_steer = 1.0
	await _frames(40)
	_check(absf(wrapf(car.rotation.y - y0, -PI, PI)) > 0.15, "turning the wheel steers the car")
	hud._touch.clear()
	hud._wheel_steer = 0.0
	hud._touch[9] = "brake"
	await _frames(50)
	_check(car.speed < v0 * 0.4, "BRAKE slows the car (%.1f m/s)" % car.speed)
	await _frames(90)
	_check(car.speed < 0.0, "holding BRAKE at a stop reverses")
	hud._touch.clear()
	await _frames(40)
	var rig: SpringArm3D = player.camera_rig
	hud.cycle_view(); hud.cycle_view()   # HOOD
	await _frames(3)
	_check(hud.view == 2 and rig.spring_length == 0.0 and rig.global_position.distance_to(car.global_position) < car.length, "HOOD camera sits on the bonnet")
	hud.cycle_view()   # COCKPIT
	await _frames(3)
	_check(rig.global_position.distance_to(car.seat_point()) < 2.0 and ci.hero_hidden_for_cockpit(), "COCKPIT camera looks out of the driver's eyes")
	hud.cycle_view()   # CHASE
	await _frames(3)
	_check(rig.spring_length > 5.0 and not ci.hero_hidden_for_cockpit(), "CHASE camera is back behind the car")
	ci.do_action("EXIT CAR")
	await _frames(2)
	_check(ci.drive_hud == null and not is_instance_valid(hud) or hud.is_queued_for_deletion(), "the drive HUD goes away on EXIT CAR")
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
		if BQStr.of(n.get("mode")) == "walk": npc = n; break
	player.global_position = npc.global_position + Vector3(1.2, 1.0, 0)
	await _frames(3)
	ci._refresh_context()
	_check(ci.action_label() == "TALK", "near a person ACTION says TALK (got %s)" % ci.action_label())
	ci.talk_to(npc)
	await _frames(2)
	_check(ci.dialog.visible and ci._options.size() == 4 and BQStr.of(npc.get("hold_mode")) == "talk", "the person stops, faces the hero and talks; 4 replies")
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
		if i % 120 == 119 and not is_instance_valid(ci.get("_approach_npc")):
			# nobody suitable walking 4-16 m away right now (city foot traffic is random): stand 8 m from a
			# walking citizen and look again
			for n in root.get_tree().get_nodes_in_group("citizens"):
				if BQStr.of(n.get("mode")) == "walk" and BQStr.of(n.get("hold_mode")) == "" and ci._kind_of(n) == "citizen":
					player.global_position = (n as Node3D).global_position + Vector3(8, 1.0, 0)
					break
			ci._approach_timer = 0.0
		if ci.dialog.visible and not ci._options.is_empty():
			asked = true
			break
	if not asked:
		var near := 0; var walk := 0
		for n in root.get_tree().get_nodes_in_group("citizens"):
			var dd: float = Vector2(n.global_position.x - player.global_position.x, n.global_position.z - player.global_position.z).length()
			if dd < 16.0:
				near += 1
				if BQStr.of(n.get("mode")) == "walk" and BQStr.of(n.get("hold_mode")) == "": walk += 1
		print("DEBUG approach: near %d walk %d npc %s seated %s in_car %s club %s timer %.1f" % [near, walk, str(ci.get("_approach_npc")), str(ci.seated), str(ci.in_car), str(ci.club.is_inside(player.global_position)), ci._approach_timer])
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
	_check(not ci.club.music.playing, "no club music (owner rule: only the home song plays)")
	player.global_position = ci.club.bar_point() + Vector3(0, 1.0, 0)
	await _frames(6)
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
		# Ella arrives by helicopter and rope: she is hidden until she lands, so wait for her
		for i in 600:
			var ent := player.find_child("*Entourage*", true, false)
			if player.visible and (ent == null or not bool(ent.get("_arriving"))): break
			await _frames(1)
		ci.pose = null
		_check(ci.pose_supported(), "%s can sit / drive with a posed skeleton" % hero)
	print("RESULT: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
