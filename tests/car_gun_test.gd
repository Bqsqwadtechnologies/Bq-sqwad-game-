extends SceneTree
## SHOOT FROM THE CAR: a hero in a car holds SHOOT -> the arm comes out of the window, real
## bullets hit an enemy beside the car (deadliness ladder applies), and a screenshot is saved.
## xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1280x720 --script res://tests/car_gun_test.gd
var fails := 0
func _initialize() -> void: _run.call_deferred()
func _frames(n: int) -> void:
	for i in n: await process_frame
func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: fails += 1
func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/live_shots")
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(60)
	var player := current_scene.get_node("Player") as CharacterBody3D
	var ci := player.get_node("CityInteract")
	var dn := current_scene.get_node_or_null("DayNight")
	if dn != null: dn.set_forced_hour(11.0)
	var car: BQCityCar = null
	for c in ci.cars:
		if c.display_name == "SUPERCAR 2026": car = c
	if car == null: car = ci.cars[0]
	ci.rented_car = car
	ci.enter_car(car, "driver")
	await _frames(10)
	var gun: BQCarGun = ci.car_gun
	check(gun != null and gun.is_inside_tree(), "SHOOT control appears in the car")
	check(gun != null and gun.btn.visible, "SHOOT button is visible")
	# an enemy standing 7 m out of the driver's window
	var ENEMY := load("res://scenes/enemy_prototype.tscn") as PackedScene
	var e := ENEMY.instantiate()
	e.enemy_type = "city_guard"
	current_scene.add_child(e)
	var left := Vector3.UP.cross(car.global_transform.basis.z.normalized()).normalized()
	e.global_position = car.global_position + left * 7.0 + Vector3(0, 0.1, 0)
	e.set_physics_process(false)
	await _frames(20)
	var hp0 := float(e.get("health")) if e.get("health") != null else -1.0
	gun.set_trigger(true)
	await _frames(90)
	var p: BQPoseModifier = ci.pose
	check(p == null or p.aim > 0.9, "arm is out of the window (aim %.2f)" % (p.aim if p != null else -1.0))
	check(not is_instance_valid(e) or gun.lock == e or gun.last_hit == e or e.get("defeated_state") == true, "aim locks on the enemy beside the car")
	check(gun.shots >= 2, "keeps firing while SHOOT is held (%d shots)" % gun.shots)
	var hp1 := float(e.get("health")) if is_instance_valid(e) else 0.0
	check(hp1 < hp0 or not is_instance_valid(e) or e.get("defeated_state") == true, "bullets hurt the enemy (%s -> %s)" % [hp0, hp1])
	check(gun.gun.visible, "gun is in the hero's hand")
	await _frames(4)
	# headless CI has no rendered picture: skip the screenshot instead of crashing the test
	var shot := root.get_viewport().get_texture().get_image()
	if shot != null: shot.save_jpg("/tmp/live_shots/car_gun.jpg", 0.85)
	gun.set_trigger(false)
	await _frames(100)
	check(p == null or p.aim < 0.05, "arm goes back in after shooting")
	# swing the aim across the car (out of the other window). Since 22 Dec the resting arm is the one
	# by the hero's OWN window (driver = car local -X = the hero's right), so compare with that side.
	var rest_side := p.aim_side if p != null else ""
	gun.set_trigger(true, Vector2(1.0, 0.0))
	await _frames(30)
	check(p == null or p.aim_side != rest_side, "dragging SHOOT rotates the aim to the other side (%s -> %s)" % [rest_side, p.aim_side if p != null else ""])
	gun.set_trigger(false)
	ci.exit_car()
	await _frames(5)
	check(ci.car_gun == null, "SHOOT goes away when leaving the car")
	print("CAR GUN TEST: %d failures" % fails)
	quit(fails)
