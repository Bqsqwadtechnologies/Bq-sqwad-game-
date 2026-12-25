extends SceneTree
## FLY A HELICOPTER: walk up -> FLY HELICOPTER, spin up, climb, fly, can't pass through buildings,
## LAND, GET OUT.
var level: Node
var failures := 0

func _ok(c: bool, msg: String) -> void:
	print(("ok    " if c else "FAIL  ") + msg)
	if not c:
		failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	level = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	await _frames(40)
	var player := level.get_node("Player") as CharacterBody3D
	var aura := player.get_node_or_null("HeroAura")
	if aura != null and aura.has_method("skip"):
		aura.skip()
	var interact := player.get_node("CityInteract")
	var helis := get_nodes_in_group("flyable_helis")
	_ok(helis.size() >= 1, "flyable helicopter on the open ground (%d)" % helis.size())
	for h in helis:
		var hh := h as BQFlyableHeli
		var space := hh.get_world_3d().direct_space_state
		var q := PhysicsShapeQueryParameters3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(3.0, 2.0, 8.0)
		q.shape = bs
		q.transform = Transform3D(Basis(Vector3.UP, hh.rotation.y), hh.global_position + Vector3(0, 1.6, 0))
		q.exclude = [hh.get_node("HeliBody").get_rid()]
		var hits := space.intersect_shape(q, 4)
		_ok(hits.is_empty(), "helicopter at %s parks in a clear spot" % hh.global_position.snapped(Vector3.ONE))
	var heli := helis[0] as BQFlyableHeli
	player.global_position = heli.door_point() + Vector3(0, 0.5, 0)
	await _frames(20)
	_ok(String(interact.action_label()) == "FLY HELICOPTER", "ACTION says FLY HELICOPTER at the door (%s)" % interact.action_label())
	interact.do_action("FLY HELICOPTER")
	await _frames(5)
	_ok(interact.in_heli == heli and heli.mode == "flying", "hero is in the pilot seat")
	var y0 := heli.global_position.y
	Input.action_press("jump")
	await _frames(30)
	_ok(heli.global_position.y - y0 < 0.3, "no lift until the rotor has spun up")
	await _frames(200)
	Input.action_release("jump")
	_ok(heli.height_above_ground > 12.0, "climbs (%.1f m up)" % heli.height_above_ground)
	_ok(player.global_position.distance_to(heli.global_position) < 3.0, "the hero rides along")
	_ok(String(interact.action_label()) == "LAND", "ACTION says LAND in the air")
	# fly west
	player.camera_yaw = PI * 0.5
	Input.action_press("move_forward")
	var x0 := heli.global_position.x
	await _frames(180)
	_ok(heli.global_position.x < x0 - 25.0, "flies forward (%.0f m)" % (x0 - heli.global_position.x))
	_ok(absf(heli.rotation.x) > 0.05 or absf(heli.rotation.z) > 0.05, "body tilts into the flight")
	Input.action_release("move_forward")
	# wall test: low, straight at a big box
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs2 := BoxShape3D.new()
	bs2.size = Vector3(4, 200, 400)
	cs.shape = bs2
	wall.add_child(cs)
	level.add_child(wall)
	wall.global_position = heli.global_position + Vector3(-30, 0, 0)
	await _frames(5)
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _frames(240)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	_ok(heli.global_position.x > wall.global_position.x + 2.0, "can't fly through a building (x %.1f, wall %.1f)" % [heli.global_position.x, wall.global_position.x])
	wall.queue_free()
	interact.do_action("LAND")
	for i in 900:
		await physics_frame
		if String(interact.action_label()) == "GET OUT":
			break
	_ok(heli.height_above_ground < 1.2, "LAND sets it down (%.1f m)" % heli.height_above_ground)
	_ok(String(interact.action_label()) == "GET OUT", "ACTION says GET OUT on the ground")
	interact.do_action("GET OUT")
	await _frames(30)
	_ok(interact.in_heli == null and heli.mode == "parked", "hero gets out")
	_ok(player.is_physics_processing() and not bool(player.get("in_vehicle")), "hero walks again")
	_ok(player.global_position.distance_to(heli.global_position) < 6.0, "hero stands next to the helicopter")
	print("HELICOPTER: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
