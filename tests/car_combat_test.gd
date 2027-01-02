extends SceneTree
## CAR COMBAT: lock-on, TARGET switching, 360 degree aim while holding SHOOT, non-stop fire while the
## car is moving (driver and passenger), and chase-camera screenshots of the arm out of the window.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/car_combat_test.gd
var fails := 0
func _initialize() -> void: _run.call_deferred()
func _frames(n: int) -> void:
	for i in n: await process_frame
func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1
func _shot(n: String) -> void:
	await _frames(3)
	# headless CI has no rendered picture: skip the screenshot instead of crashing the test
	var img := root.get_viewport().get_texture().get_image()
	if img != null: img.save_jpg("/tmp/live_shots/car_combat_%s.jpg" % n, 0.85)
func _enemy(car: Node3D, side: Vector3, dist: float, along := 0.0) -> Node3D:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.enemy_type = "city_guard"
	current_scene.add_child(e)
	e.global_position = car.global_position + side * dist + car.global_transform.basis.z.normalized() * along + Vector3(0, 0.1, 0)
	e.set_physics_process(false)
	e.health = 100000
	e.max_health = 100000
	e.set_meta("tier_health", 200.0)   # damage is % of life (BQDamage): a very tough target for the test
	return e
func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/live_shots")
	BQTutorial.set_done(true)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(60)
	for t in current_scene.find_children("*", "", true, false):
		if t is BQTutorial: t.queue_free()
	var player := current_scene.get_node("Player") as CharacterBody3D
	var ci := player.get_node("CityInteract")
	var dn := current_scene.get_node_or_null("DayNight")
	if dn != null: dn.set_forced_hour(11.0)
	var car: BQCityCar = null
	for c in ci.cars:
		if c.display_name == "SUPERCAR 2026": car = c
	if car == null: car = ci.cars[0]
	# open ground (Central Park lawn, the uplink mission ring): city blocks stand right beside the car park
	var sp := car.get_world_3d().direct_space_state
	var down := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(36, 60, 40), Vector3(36, -20, 40)))
	if not down.is_empty():
		car.global_position = (down["position"] as Vector3) + Vector3.UP * 0.6
		car.rotation = Vector3.ZERO
		await _frames(5)
	ci.rented_car = car
	ci.enter_car(car, "driver")
	await _frames(10)
	var gun: BQCarGun = ci.car_gun
	check(gun != null and gun.tbtn.visible, "TARGET button shows next to SHOOT")
	# the live world may already have a roaming enemy near the car park: this test wants only its own 3
	for other in get_nodes_in_group("enemies"):
		(other as Node).queue_free()
	await _frames(2)
	var left := Vector3.UP.cross(car.global_transform.basis.z.normalized()).normalized()
	var near := _enemy(car, left, 6.0)
	var mid := _enemy(car, -left, 10.0)
	var far := _enemy(car, left, 16.0, 4.0)
	await _frames(10)
	gun.set_trigger(true)
	await _frames(30)
	check(gun.lock == near, "locks the nearest enemy first")
	check(gun.info.visible and gun.info.text.begins_with("LOCKED"), "lock label shows: '%s'" % gun.info.text)
	check(gun.marker.visible and gun.bar_bg.visible, "red ring and health bar mark the locked enemy")
	check(gun.targets.size() == 3, "all 3 enemies are switchable targets (%d)" % gun.targets.size())
	gun.switch_target()
	await _frames(20)
	check(gun.lock == mid, "TARGET switches to the next enemy")
	var p: BQPoseModifier = ci.pose
	check(p == null or p.aim_side == "r", "arm swaps to the passenger window for the enemy on the right")
	await _shot("chase_lock_right")
	var hp_mid := int(mid.health)
	await _frames(40)
	check(gun.lock == mid, "lock stays on the chosen enemy while firing")
	check(int(mid.health) < hp_mid, "the switched-to enemy is the one being hit")
	gun.switch_target()
	await _frames(5)
	check(gun.lock == far, "TARGET again -> third enemy")
	gun.switch_target()
	await _frames(5)
	check(gun.lock == near, "TARGET wraps round to the first enemy")
	await _shot("chase_lock_left")
	# keyboard TAB
	var ev := InputEventAction.new(); ev.action = "car_target"; ev.pressed = true
	Input.parse_input_event(ev)
	await _frames(4)
	check(gun.lock == mid, "TAB switches target too")
	# rotate all the way round while holding: drag 0 -> 0.5 -> 1.0 -> 1.5 (beyond the button = past 180)
	var yaws: Array = []
	for dx in [0.5, 1.0, 1.5]:
		gun.set_trigger(true, Vector2(dx, 0))
		await _frames(6)
		yaws.append(gun.aim_yaw)
	check(gun.manual and gun.lock == null, "dragging switches to hand aim")
	check(absf(wrapf(yaws[2] - yaws[0], -PI, PI)) > 2.5, "aim rotates round the car (%.2f -> %.2f rad)" % [yaws[0], yaws[2]])
	# keep holding + drive forward: still firing, car moving
	gun.set_trigger(true, Vector2(-0.5, 0.0))
	var s0 := gun.shots
	ci.drive_hud._touch[1] = "gas"
	var top := 0.0
	var p0 := car.global_position
	for i in 40:
		await _frames(3)
		top = maxf(top, absf(car.speed))
	check(top > 2.0 and car.global_position.distance_to(p0) > 2.0, "car keeps driving while shooting (top %.1f m/s, moved %.1f m)" % [top, car.global_position.distance_to(p0)])
	check(gun.shots - s0 >= 8, "SHOOT held = non-stop fire, unlimited bullets (%d shots)" % (gun.shots - s0))
	await _shot("chase_driving_fire")
	ci.drive_hud._touch.clear()
	gun.set_trigger(true, Vector2.ZERO)
	gun.switch_target()
	await _frames(10)
	check(not gun.manual and gun.lock != null, "TARGET returns to lock-on after hand aim")
	gun.set_trigger(false)
	ci.exit_car()
	await _frames(20)
	# passenger
	ci.enter_car(car, "passenger")
	await _frames(15)
	gun = ci.car_gun
	gun.set_trigger(true)
	await _frames(40)
	check(gun.lock != null and gun.shots >= 2, "passenger can lock and fire (%d shots)" % gun.shots)
	await _shot("chase_passenger")
	gun.set_trigger(false)
	print("CAR COMBAT TEST: %d failures" % fails)
	quit(fails)
