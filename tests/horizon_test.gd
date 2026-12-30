extends SceneTree
## ISLAND HORIZON (30 Dec 2026): Landly is an island city. A hero-sized capsule walks from the last city road over the
## grass onto the beach and the boardwalk, and the sea wall stops it at the railing (no falling off the world).
## The sea, mainland mountains, bay bridge, lighthouse, boats and the far skyline exist and stay inside the phone budget.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

var walker: CharacterBody3D

func _walk_dir(dir: Vector3, secs: float) -> void:
	var t := 0.0
	while t < secs:
		walker.velocity.x = dir.x * 5.0
		walker.velocity.z = dir.z * 5.0
		walker.velocity.y = 0.0 if walker.is_on_floor() else walker.velocity.y - 20.0 / 60.0
		walker.move_and_slide()
		await physics_frame
		t += 1.0 / 60.0

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(30)
	var hz := current_scene.find_child("Horizon", true, false)
	_check(hz != null, "the island horizon is built")
	if hz == null:
		quit(1)
		return
	var st: Dictionary = hz.stats
	print("horizon stats ", st)
	for n in ["Beach", "Boardwalk", "Railing", "Sea", "Mainland", "BayBridge", "Lighthouse", "LighthouseBeam", "Palms", "CitySkyline"]:
		_check(hz.get_node_or_null(n) != null, "%s exists" % n)
	_check(int(st["triangles"]) < 70000, "horizon stays in the phone budget (%d triangles)" % int(st["triangles"]))
	_check(int(st.get("skyline", 0)) > 400, "far skyline has every building (%d)" % int(st.get("skyline", 0)))
	_check(int(st["boats"]) >= 5 and int(st["palms"]) > 40, "boats (%d) and palm trees (%d)" % [int(st["boats"]), int(st["palms"])])
	var sky: MeshInstance3D = hz.get_node("CitySkyline")
	_check(sky.visibility_range_begin > 300.0, "the skyline only draws far away (from %.0f m)" % sky.visibility_range_begin)
	# boats move
	var boat: Node3D = hz.get_node("Boat")
	var p0 := boat.global_position
	await _frames(60)
	_check(boat.global_position.distance_to(p0) > 0.5, "boats cruise round the island (%.1f m in 1 s)" % boat.global_position.distance_to(p0))
	# walk from the city edge to the sea on all four sides
	walker = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	walker.add_child(cs)
	walker.floor_snap_length = 0.35
	current_scene.add_child(walker)
	for side in [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)]:
		var start: Vector3 = side * 296.0 + side.cross(Vector3.UP) * 40.0 + Vector3(0, 0.3, 0)
		walker.global_position = start
		walker.velocity = Vector3.ZERO
		await _frames(5)
		await _walk_dir(side, 12.0)
		var reach: float = walker.global_position.dot(side)
		_check(reach > 320.0 and reach < 334.0, "%s: walked across the beach onto the boardwalk and the sea wall stopped me at %.1f m" % [side, reach])
		_check(walker.global_position.y > -0.2 and walker.global_position.y < 0.6, "%s: standing on the boardwalk (y %.2f), not in the sea" % [side, walker.global_position.y])
		# step back onto the sand
		await _walk_dir(-side, 2.0)
		_check(walker.is_on_floor() and walker.global_position.y > -0.1, "%s: the beach sand is solid" % [side])
	# night: lighthouse beam turns on and windows glow
	var dn := current_scene.get_node_or_null("DayNight")
	if dn != null:
		dn.set_forced_hour(22.0)
		await _frames(150)
		_check(hz.get_node("LighthouseBeam").visible, "the lighthouse beam sweeps at night")
		dn.set_forced_hour(12.0)
		await _frames(150)
		_check(not hz.get_node("LighthouseBeam").visible, "no beam by day")
	print("RESULT ", "OK" if failures == 0 else "FAIL (%d)" % failures)
	quit(0 if failures == 0 else 1)
