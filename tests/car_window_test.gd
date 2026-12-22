extends SceneTree
## CAR WINDOW SHOOTING from the chase camera: the gun sits in the hand that is out of the window,
## tall heroes sink into the seat so the head stays under the roof, the combat camera swings behind
## the gun arm while shooting and goes back behind the car after, and passengers get no on-foot
## buttons on top of SHOOT.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/car_window_test.gd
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
	if img != null: img.save_jpg("/tmp/live_shots/car_window_%s.jpg" % n, 0.85)
func _enemy(car: Node3D, side: Vector3, dist: float) -> Node3D:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.enemy_type = "city_guard"
	current_scene.add_child(e)
	e.global_position = car.global_position + side * dist + Vector3(0, 0.1, 0)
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
	player.get_node("CharacterSystem").select_character("star")
	await _frames(30)
	var car: BQCityCar = null
	for c in ci.cars:
		if c.display_name == "SUPERCAR 2026": car = c
	if car == null: car = ci.cars[0]
	ci.rented_car = car
	ci.enter_car(car, "driver")
	await _frames(20)
	var gun: BQCarGun = ci.car_gun
	var sink: float = ci.seat_sink(car)
	print("roof %.2f  torso %.2f  sink %.2f" % [car.height, ci._torso_height, sink])
	var roof := car.global_position.y + car.height
	var head := car.seat_point(false).y + 0.62 + float(ci._torso_height) - sink
	check(head <= roof - 0.05, "Star's head stays under the supercar roof (head %.2f, roof %.2f)" % [head, roof])
	# the driver sits on the car's right (local -X), so the driver's own window faces -left
	var left := -Vector3.UP.cross(car.global_transform.basis.z.normalized()).normalized()
	var e := _enemy(car, left, 8.0)
	await _frames(10)
	var cam_before := float(player.get("camera_yaw"))
	gun.set_trigger(true)
	await _frames(50)
	var p: BQPoseModifier = ci.pose
	check(p != null and p.aim > 0.9, "arm is out of the window while SHOOT is held")
	var hand: Vector3 = p.hand_global() if p != null else Vector3.INF
	check(hand != Vector3.INF, "hand position is known while aiming")
	var gpos: Vector3 = gun.gun.global_position
	check(hand != Vector3.INF and gpos.distance_to(hand) < 0.05, "gun sits in the aiming hand (%.3f m)" % (gpos.distance_to(hand) if hand != Vector3.INF else 99.0))
	var flat_hand := Vector3(hand.x - car.global_position.x, 0, hand.z - car.global_position.z)
	check(hand != Vector3.INF and flat_hand.dot(left) > car.width * 0.5 - 0.25, "hand + gun are out past the driver's door (%.2f m out)" % flat_hand.dot(left))
	check(gun.gun.visible and gun.gun.get_child(0).scale.x > 1.4, "car gun is drawn larger for the chase view")
	check(float(ci.gun_cam_blend) > 0.9, "combat camera is active while shooting")
	var want := atan2(-gun.aim_dir.x, -gun.aim_dir.z)
	check(absf(angle_difference(float(player.get("camera_yaw")), want)) < 0.35, "camera swung round behind the gun arm")
	var rig := player.get("camera_rig") as SpringArm3D
	check(rig.spring_length < 6.0, "combat camera comes closer (%.1f m)" % rig.spring_length)
	var hp := int(e.health)
	await _frames(30)
	check(int(e.health) < hp, "enemy outside the window is hit")
	await _shot("star_gun_arm")
	gun.set_trigger(false)
	await _frames(150)
	check(float(ci.gun_cam_blend) < 0.05, "combat camera hands back to the chase view after shooting")
	check(rig.spring_length > 8.0, "camera back behind the car (%.1f m)" % rig.spring_length)
	check(not gun.gun.visible, "gun put away after shooting")
	await _shot("chase_after")
	# passenger: no on-foot buttons on top of SHOOT
	ci.exit_car()
	await _frames(10)
	ci.enter_car(car, "passenger")
	await _frames(20)
	var mc := current_scene.get_node_or_null("MobileControls")
	var overlap := false
	if mc != null:
		var sr: Rect2 = ci.car_gun.btn.get_global_rect()
		for k in mc.buttons_dict.keys():
			var b: Button = mc.buttons_dict[k]
			if b.is_visible_in_tree() and k != "action" and b.get_global_rect().intersects(sr):
				overlap = true
				print("  overlaps SHOOT: ", k)
		check(mc.joystick_instance == null or not mc.joystick_instance.visible, "passenger: on-foot joystick hidden")
	check(not overlap, "passenger: no on-foot button overlaps SHOOT")
	check(ci.car_gun != null and ci.car_gun.btn.visible, "passenger: SHOOT button shows")
	ci.car_gun.set_trigger(true)
	await _frames(50)
	check(ci.car_gun.shots > 0, "passenger can shoot from the window")
	ci.car_gun.set_trigger(false)
	ci.exit_car()
	await _frames(10)
	if mc != null:
		check(mc.joystick_instance == null or mc.joystick_instance.visible, "on foot again: joystick back")
	print("RESULT: %d failures" % fails)
	quit(1 if fails > 0 else 0)
