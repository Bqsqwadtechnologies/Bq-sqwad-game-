extends SceneTree
## Heritage Hall + BQ Air hangar are hollow walk-ins now; they and Landly Auto have a lift to a roof (sniper spot).
## godot --headless --path . -s tests/landmarks_roof_test.gd
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("ok    " if c else "FAIL  ") + m)
	if not c: fails += 1
func _initialize() -> void:
	_run.call_deferred()
var body: CharacterBody3D
func _walk(points: Array, speed := 4.5, max_frames := 600) -> void:
	for p: Vector3 in points:
		for i in max_frames:
			var d := Vector3(p.x - body.global_position.x, 0, p.z - body.global_position.z)
			if d.length() < 0.5: break
			body.velocity = d.normalized() * speed + Vector3(0, -0.5 if body.is_on_floor() else -8.0, 0)
			body.move_and_slide()
			await physics_frame
		if Vector2(p.x - body.global_position.x, p.z - body.global_position.z).length() >= 0.5:
			print("      stuck going to %s at %s" % [p, body.global_position])
			return
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	var player := current_scene.get_node("Player") as CharacterBody3D
	var ci = player.get_node("CityInteract")
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	body = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	cs.shape = cap; cs.position.y = 0.9
	body.add_child(cs)
	body.floor_max_angle = deg_to_rad(46)
	body.floor_snap_length = 0.6
	current_scene.add_child(body)
	var routes := {
		"Heritage Hall (plaza ramp)": [Vector3(-136, 0.2, -93), [Vector3(-136, 0, -97), Vector3(-136, 0, -106), Vector3(-132, 0, -112)], 1.0],
		"BQ Air hangar": [Vector3(139, 0.2, 131), [Vector3(136, 0, 127), Vector3(136, 0, 120)], -1.0],
		"Landly Auto showroom": [Vector3(110, 0.2, -117), [Vector3(110, 0, -122), Vector3(110, 0, -128), Vector3(104, 0, -128)], -1.0],
	}
	for nm in routes:
		var r: Array = routes[nm]
		body.global_position = r[0]
		body.velocity = Vector3.ZERO
		await physics_frame
		await _walk(r[1])
		var last: Vector3 = r[1][r[1].size() - 1]
		var inside := Vector2(body.global_position.x - last.x, body.global_position.z - last.z).length() < 0.6
		ok(inside and (r[2] < 0 or body.global_position.y > r[2]), "walked into %s (at %s)" % [nm, body.global_position])
	body.global_position = Vector3(0, 500, 0)
	for ln in ["HeritageLift", "HangarLift", "LandlyAutoLift"]:
		var lift := current_scene.find_child(ln, true, false) as BQLift
		ok(lift != null, ln + " exists")
		if lift == null: continue
		var s0: Vector3 = lift.stops[0][0]
		var top: Vector3 = lift.stops[lift.stops.size() - 1][0]
		player.global_position = s0 + Vector3(0, 1.0, 0)
		player.velocity = Vector3.ZERO
		for i in 6: await physics_frame
		ci._refresh_context()
		ok(ci._context == "LIFT TO ROOF", "  %s: ACTION says %s" % [ln, ci._context])
		ci.do_action(ci._context)
		for i in 200:
			await process_frame
			if player.global_position.y > top.y - 0.5: break
		for i in 30: await physics_frame
		ok(absf(player.global_position.y - top.y) < 1.5, "  %s: hero stands on the roof (y %.1f, roof %.1f)" % [ln, player.global_position.y, top.y])
	print("LANDMARK ROOFS: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
