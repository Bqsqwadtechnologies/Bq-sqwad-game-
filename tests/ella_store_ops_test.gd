extends SceneTree
# Headless check of Ella's STORE and operations: store categories with previews and credit prices, refused
# and paid purchases, armed guards shooting only the people attacking Ella, a hired convoy driving in with
# a guard opening her door, the contextual ENTER button, "take me to the HQ", teammates asking to ride
# (let in / blocked by a guard), "call the helicopter" and flying out, weapons and tech taking effect,
# the private jet to her island, the yacht deck, rentals running out, and everything hiding for other heroes.
var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _wait_until(cond: Callable, max_s: float) -> bool:
	var t := 0.0
	while t < max_s:
		if cond.call():
			return true
		await create_timer(0.1).timeout
		t += 0.1
	return cond.call()

func _run() -> void:
	var state := root.get_node("BQGameState")
	state.credits = 100
	state.bodyguard_count = 0
	state.bodyguard_seconds_left = 0.0
	state.rentals = {}
	state.owned_items.clear()
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	current_scene = world
	var city := Node3D.new()
	city.name = "LandlyCity"
	world.add_child(city)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(320, 1, 320)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	player.name = "Player"
	world.add_child(player)
	player.global_position = Vector3(10, 0.1, 10)
	await process_frame
	var cs := player.get_node("CharacterSystem")
	var ent := player.get_node("EllaEntourage")
	var ops = ent.get_node("EllaOps")
	cs.select_character("ella")
	await create_timer(7.0).timeout
	player.set("spawn_position", Vector3(140, 0, 140))
	_check(ops.enabled and ops.ui.visible, "Ella's ops UI is on in the city")
	var store = ops.get_node_or_null("EllaStore")
	_check(store != null and store.store_button.visible, "STORE button available")
	_check(ops.comms_button.visible, "COMMS button available")

	# ---------------------------------------------------------------- store
	store.store_button.pressed.emit()
	_check(store.panel.visible, "tapping STORE opens it")
	_check(store.tabs.get_child_count() == 8 and store.tabs.get_node_or_null("Tab_WEAPONS20") != null and store.tabs.get_node_or_null("Tab_AGENTS") != null, "six store categories + the 20 WEAPONS and ★ AGENTS buttons")
	var total := 0
	for c in BQEllaCatalog.CATEGORIES:
		store.open(String(c["id"]))
		await process_frame
		total += store.list_box.get_child_count()
		_check(is_instance_valid(store.preview_model), "preview shown for %s (%s)" % [c["id"], store.selected_id])
	_check(total == BQEllaCatalog.ITEMS.size() and total >= 25, "all %d items listed" % total)
	store.open("convoy")
	store.select("convoy_3")
	_check(store.price_label.text.begins_with("480"), "three-car convoy priced 480 credits (%s)" % store.price_label.text)
	_check(store.buy_button.disabled, "HIRE disabled with only 100 credits")
	var r: Dictionary = store.buy_selected()
	_check(not r["ok"] and r["reason"] == "not_enough_credits" and state.credits == 100, "purchase refused, credits untouched")
	state.add_credits(20000)
	await process_frame
	_check(not store.buy_button.disabled, "HIRE enabled once she can afford it")

	# ---------------------------------------------------------------- armed guards
	store.open("security")
	store.select("close_protection")
	r = store.buy_selected()
	_check(r["ok"] and ent.guards.size() == 2, "close protection hired from the STORE: 2 armed guards")
	_check(ent.guards[0].muzzle != null, "guards carry weapons (muzzle found)")
	store.close()
	await create_timer(3.0).timeout
	var enemy_scene := load("res://scenes/enemy_prototype.tscn") as PackedScene
	var attacker := enemy_scene.instantiate() as Node3D
	world.add_child(attacker)
	attacker.global_position = player.global_position + Vector3(7, 0.5, 0)
	attacker.set("origin", attacker.global_position)
	var bystander := enemy_scene.instantiate() as Node3D
	world.add_child(bystander)
	bystander.global_position = player.global_position + Vector3(-60, 0.5, 40)
	bystander.set("origin", bystander.global_position)
	await process_frame
	attacker.set("target", player)
	attacker._report_hit()
	var threats: Array = ent.current_threats()
	_check(threats.size() >= 1 and threats[0] == attacker, "the enemy that hit Ella is the guards' first target")
	_check(not bystander in threats, "enemies not coming against Ella are not targeted")
	var hp0 := int(attacker.get("health"))
	var by0 := int(bystander.get("health"))
	await create_timer(2.5).timeout
	_check(not is_instance_valid(attacker) or int(attacker.get("health")) < hp0, "guards shoot the attacker")
	_check(not is_instance_valid(attacker) or attacker.is_suppressed(), "attacker is weakened (suppressed)")
	_check(is_instance_valid(bystander) and int(bystander.get("health")) == by0, "bystander enemy left alone")
	# low health -> evacuation formation
	if is_instance_valid(attacker):
		player.set("health", int(player.get("max_health") * 0.3))
		attacker._report_hit()
		await create_timer(0.5).timeout
		_check(ent.evacuating, "Ella hurt under attack: guards evacuate her")
		attacker.queue_free()
	bystander.queue_free()
	player.set("health", player.get("max_health"))
	ops.execute_command("stand down")
	_check(not ent.evacuating, "stand down ends the evacuation")

	# ---------------------------------------------------------------- convoy
	store.open("convoy")
	store.select("convoy_3")
	r = store.buy_selected()
	_check(r["ok"] and state.is_item_active("convoy_3"), "three-car convoy hired (active at once)")
	await process_frame
	_check(ops.cars.size() == 3, "buying sends the convoy: 3 cars (%d)" % ops.cars.size())
	var parked: bool = await _wait_until(func(): return ops.convoy_state == "parked", 14.0)
	_check(parked, "convoy drives in and parks (%s)" % ops.convoy_state)
	if parked:
		_check(ops._flat_dist(ops.ella_car.global_position, player.global_position) < 14.0, "Ella's car parks beside her")
		var door: bool = await _wait_until(func(): return ops.ella_car.door_open, 9.0)
		_check(door, "a guard walks to the car and opens her door")
		player.global_position = ops.ella_car.door_point() + Vector3(0, 0.1, 0)
		await create_timer(0.2).timeout
		_check(ops.action_button.visible and ops.action_button.text.begins_with("ENTER"), "button changes to %s next to the car" % ops.action_button.text)
		ops.do_context_action()
		await create_timer(0.15).timeout
		_check(player.get("in_vehicle") == true and ops.convoy_state == "riding", "Ella enters the car")
		_check(ops.action_button.text.begins_with("EXIT"), "button changes to EXIT inside")
		var hidden := true
		for g in ent.guards:
			hidden = hidden and not g.visible
		_check(hidden, "guards board the convoy")
		var reply: String = ops.execute_command("Take me to the HQ")
		_check(reply.contains("HQ"), "\"Take me to the HQ\" understood (%s)" % reply)
		var start: Vector3 = player.global_position
		await create_timer(2.0).timeout
		_check(player.global_position.distance_to(start) > 5.0, "convoy rolls with Ella aboard")
		var gap_ok := true
		for i in range(1, ops.cars.size()):
			gap_ok = gap_ok and ops.cars[i].global_position.distance_to(ops.cars[i - 1].global_position) < 25.0
		_check(gap_ok, "escort cars keep formation")
		var arrived: bool = await _wait_until(func(): return ops.convoy_state == "parked" and player.get("in_vehicle") == false, 40.0)
		var hq_road: Vector3 = BQEllaRoads.snap(Vector3(0, 0, 42))["point"]
		_check(arrived and ops._flat_dist(player.global_position, hq_road) < 16.0, "arrives at HQ and Ella steps out (%.1f m)" % ops._flat_dist(player.global_position, hq_road))
		_check(ent.guards.size() > 0 and ent.guards[0].visible, "guards get out with her")
		# player drives
		ops.enter_car()
		_check(ops.ella_car.mode == "drive" or ops.cars[0].mode == "drive", "Ella can drive her car herself")
		ops.exit_vehicle()

	# ---------------------------------------------------------------- teammates
	_check(ops.execute_command("call EP").contains("EP"), "call EP")
	var asked: bool = await _wait_until(func(): return ops.request_panel.visible, 12.0)
	_check(asked and ops.waiting_request == "ep", "EP walks up and asks to ride")
	ops.execute_command("Don't let EP into my car")
	_check(ops.allowed.get("ep") == false and not ops.request_panel.visible, "Ella refuses EP")
	var blocker := false
	for g in ent.guards:
		blocker = blocker or g.role == "block"
	_check(blocker, "a guard rushes to stop EP")
	await create_timer(4.0).timeout
	ops.execute_command("let EP enter")
	_check(ops.allowed.get("ep") == true, "\"let EP enter\" allows him")
	if ops.convoy_state == "parked":
		var boarded: bool = await _wait_until(func(): return String(ops.teammates["ep"].get_meta("state")) == "riding", 15.0)
		_check(boarded, "EP gets into one of the escort cars")

	# ---------------------------------------------------------------- helicopter
	store.open("air")
	store.select("heli_stealth")
	r = store.buy_selected()
	_check(r["ok"] and ops.heli_state == "inbound", "Stealth Gunship hired and inbound")
	var landed: bool = await _wait_until(func(): return ops.heli_state == "landed", 15.0)
	_check(landed, "helicopter lands near Ella")
	if landed:
		player.global_position = ops.heli.global_position + Vector3(3, 0.1, 0)
		await create_timer(0.2).timeout
		_check(ops.action_button.text == "ENTER HELICOPTER", "button says ENTER HELICOPTER")
		ops.board_helicopter("villas")
		_check(player.get("in_vehicle") == true and ops.heli_state == "flying", "Ella boards and lifts off")
		var down: bool = await _wait_until(func(): return player.get("in_vehicle") == false, 20.0)
		var v_road: Vector3 = BQEllaRoads.snap(Vector3(-55, 0, 45))["point"]
		_check(down and ops._flat_dist(player.global_position, v_road) < 10.0, "helicopter drops her at the villas")
	_check(ops.execute_command("call the helicopter").length() > 0, "\"call the helicopter\" is understood")

	# ---------------------------------------------------------------- weapons & tech
	store.open("weapons")
	store.select("w_rail_carbine")
	r = store.buy_selected()
	var ab = player.get_node("AbilitySystem")
	_check(r["ok"] and "Rail Carbine" in ab.get_weapons(), "bought weapon joins Ella's weapon wheel")
	_check(store.buy_button.text == "OWNED" and store.buy_button.disabled, "owned weapon can't be bought twice")
	store.open("tech")
	store.select("t_shield")
	store.buy_selected()
	var hp: int = int(player.get("health"))
	player.take_damage(30)
	_check(hp - int(player.get("health")) == 20, "shield emitter absorbs a third of damage (%d)" % (hp - int(player.get("health"))))

	# ---------------------------------------------------------------- jet / island / yacht
	state.buy_store_item("private_jet")
	state.buy_store_item("superyacht")
	var city_point: Vector3 = player.global_position
	ops.execute_command("fly the jet to my island")
	_check(ops.trip_area == "airstrip", "jet trip starts at the airstrip")
	player.global_position = ops.jet.global_position + Vector3(-1.6, 0.2, 5.6)
	await create_timer(0.2).timeout
	_check(ops.action_button.text == "BOARD JET", "button says BOARD JET")
	_check(ops.jet_stair != null and not ops.jet_stair.is_open, "the jet's airstair door starts closed")
	ops.do_context_action()
	await create_timer(0.3).timeout
	_check(ops.jet_stair.is_open and absf(ops.jet_stair.rotation.z) > 0.3, "the airstair folds down before boarding (rot %.2f)" % ops.jet_stair.rotation.z)
	ops.do_context_action()   # a second tap while the stair swings must not double-board
	var island: bool = await _wait_until(func(): return ops.trip_area == "island" and player.get("in_vehicle") == false, 15.0)
	_check(island, "jet flies Ella to her island")
	ops.execute_command("take me to my yacht")
	await create_timer(1.0).timeout
	_check(player.global_position.y > 1.5 and ops._flat_dist(player.global_position, ops.yacht.global_position) < 16.0, "Ella stands on the yacht deck (y %.1f)" % player.global_position.y)
	# go ashore by the gangway, then board again by it
	ops._update_context_button()
	_check(ops.action_button.text == "GO ASHORE", "on deck the button says GO ASHORE (%s)" % ops.action_button.text)
	_check(ops.yacht_gangway != null, "the yacht has a gangway")
	ops.do_context_action()
	var ashore: bool = await _wait_until(func(): return player.global_position.y < 1.5, 3.0)
	_check(ashore and ops.yacht_gangway.is_open, "the gangway lowers onto the pier and Ella walks ashore")
	ops._update_context_button()
	_check(ops.action_button.text == "BOARD YACHT", "on the pier the button says BOARD YACHT (%s)" % ops.action_button.text)
	ops.do_context_action()
	await create_timer(0.3).timeout
	_check(player.global_position.y > 1.5, "boarding over the lowered gangway is instant")
	ops.execute_command("return to the city")
	_check(ops.trip_area == "" and player.global_position.distance_to(city_point) < 1.0, "back in the city")

	# ---------------------------------------------------------------- rentals end, save
	state.save_profile()
	var f := FileAccess.open(state.SAVE_PATH, FileAccess.READ)
	var saved = JSON.parse_string(f.get_as_text()); f.close()
	_check(saved.get("rentals", {}).has("convoy_3") and "w_rail_carbine" in saved.get("owned_items", []), "rentals and owned items saved")
	state.rentals["convoy_3"] = 0.3
	await create_timer(0.8).timeout
	_check(not state.is_item_active("convoy_3"), "rental ends when its time runs out")
	_check(ops.execute_command("blah blah").contains("Orders"), "unknown order explains what Ella can say")

	# ---------------------------------------------------------------- other heroes
	cs.select_character("star")
	await process_frame
	_check(not ops.ui.visible and not store.visible and ops.cars.is_empty(), "store and convoy gone for other heroes")

	state.bodyguard_count = 0
	state.bodyguard_seconds_left = 0.0
	state.rentals = {}
	state.owned_items.clear()
	state.credits = 0
	state.save_profile()
	print("ELLA STORE/OPS TEST: %d failures" % failures.size())
	for m in failures:
		print("  - " + m)
	quit(1 if failures.size() > 0 else 0)
