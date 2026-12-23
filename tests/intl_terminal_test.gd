extends SceneTree
## Expansion airport terminal is a real 2-level walk-in hall with roof (scripts/landly_intl_terminal.gd):
## entrances open, glass closed, a capsule walks in, up the stairs to DEPARTURES, out onto a jet bridge, then up
## the 4-flight stair core to the ROOF; the lift offers ARRIVALS -> DEPARTURES -> ROOF; old sealed box gone.
## godot --headless --path . -s tests/intl_terminal_test.gd
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("ok    " if c else "FAIL  ") + m)
	if not c: fails += 1
func _initialize() -> void:
	_run.call_deferred()
func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.exclude = ex
	return space.intersect_ray(q)
var body: CharacterBody3D
func _walk(points: Array, speed := 4.5, max_frames := 900) -> void:
	for p: Vector3 in points:
		for i in max_frames:
			var d := Vector3(p.x - body.global_position.x, 0, p.z - body.global_position.z)
			if d.length() < 0.5: break
			body.velocity = d.normalized() * speed + Vector3(0, -0.5 if body.is_on_floor() else -8.0, 0)
			body.move_and_slide()
			await physics_frame
		if Vector2(p.x - body.global_position.x, p.z - body.global_position.z).length() >= 0.5:
			print("      stuck going to %s at %s" % [p - BQIntlTerminal.C, body.global_position - BQIntlTerminal.C])
			for k in body.get_slide_collision_count():
				var sc := body.get_slide_collision(k)
				print("         touching %s (%s) normal %s at %s" % [sc.get_collider().name, sc.get_collider().get_parent().name, sc.get_normal(), sc.get_position() - BQIntlTerminal.C])
			return
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	var player := current_scene.get_node("Player") as Node3D
	player.global_position = Vector3(0, 300, 0)        # keep the hero out of the way
	player.set_physics_process(false)
	for n in ["IntlTerminal", "IntlTerminalGlow", "IntlTerminalCollision", "IntlTerminalGlass", "IntlTerminalLift"]:
		ok(current_scene.find_child(n, true, false) != null, n + " exists")
	var t := 0
	for n in ["IntlTerminal", "IntlTerminalGlow", "IntlTerminalGlass"]:
		var mi := current_scene.find_child(n, true, false) as MeshInstance3D
		if mi: t += mi.mesh.get_faces().size() / 3
	print("      triangles ", t)
	ok(t > 5000 and t < 30000, "terminal detailed but phone-light")
	var left := 0
	for n in current_scene.find_children("Exp_*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not (String(mi.name).ends_with("_glass_teal") or String(mi.name).ends_with("_mullion")) or not mi.visible: continue
		var fa := mi.mesh.get_faces()
		for k in range(0, fa.size(), 3):
			var p := mi.global_transform * ((fa[k] + fa[k + 1] + fa[k + 2]) / 3.0)
			if p.x > 30 and p.x < 160 and p.z > 186 and p.z < 214 and p.y > 0.2: left += 1
	ok(left == 0, "old sealed glass box removed (%d tris left)" % left)
	var c := BQIntlTerminal.C
	var space := (current_scene.find_child("IntlTerminal", true, false) as Node3D).get_world_3d().direct_space_state
	var open := 0
	for x in BQIntlTerminal.DOORS:
		var hd := _ray(space, c + Vector3(x, 1.3, -20), c + Vector3(x, 1.3, -12))
		while not hd.is_empty() and hd.collider is CharacterBody3D:
			hd = _ray(space, c + Vector3(x, 1.3, -20), c + Vector3(x, 1.3, -12), [hd.collider.get_rid()])
		if hd.is_empty(): open += 1
		else: print("      door x %.0f blocked at %s by %s" % [x, hd.position - c, hd.collider.name])
	ok(open == 5, "%d / 5 landside entrances walk-in" % open)
	ok(not _ray(space, c + Vector3(-30, 1.3, -20), c + Vector3(-30, 1.3, -12)).is_empty(), "landside glass closed between entrances")
	ok(not _ray(space, c + Vector3(-30, 1.3, 20), c + Vector3(-30, 1.3, 12)).is_empty(), "airside glass closed at ground")
	var rf := _ray(space, c + Vector3(-40, 40, -5), c + Vector3(-40, 0, -5))
	ok(not rf.is_empty() and float(rf.position.y) > 13.5, "roof walkable (y %.1f)" % (float(rf.position.y) if not rf.is_empty() else -1.0))
	var gl := _ray(space, c + Vector3(-20, 9, 4.5), c + Vector3(-20, 0, 4.5))
	ok(not gl.is_empty() and absf(float(gl.position.y) - (c.y + BQIntlTerminal.MZ)) < 0.3, "departures gallery floor at +5 m")
	# ---- walk: entrance -> stair -> gallery -> gate 1 jet bridge
	body = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	cs.shape = cap; cs.position.y = 0.9
	body.add_child(cs)
	body.floor_max_angle = deg_to_rad(46)
	body.floor_snap_length = 0.6
	current_scene.add_child(body)
	body.global_position = c + Vector3(-40, 0.2, -19)
	await _walk([c + Vector3(-40, 0, -12.5), c + Vector3(-55, 0, -12.5), c + Vector3(-55, 0, -8), c + Vector3(-55, 0, 4.5)])
	ok(body.global_position.y > c.y + 4.6, "walked in and up the stairs to DEPARTURES (y %.1f)" % body.global_position.y)
	await _walk([c + Vector3(-47, 0, 8), c + Vector3(-47, 0, 12.5), c + Vector3(-47, 0, 22)])
	ok(body.global_position.z > c.z + 18 and body.global_position.y > c.y + 4.6, "walked through gate 1 onto the jet bridge (z %.1f y %.1f)" % [body.global_position.z - c.z, body.global_position.y])
	# ---- walk the stair core to the roof
	body.global_position = c + Vector3(50, 0.2, -12.2)
	var co := BQIntlTerminal.CORE
	var la := co.position.x + 1.75
	var lb := co.position.x + 5.25
	await _walk([c + Vector3(la, 0, -12.2), c + Vector3(la, 0, -3.0), c + Vector3(lb, 0, -3.0), c + Vector3(lb, 0, -12.2),
		c + Vector3(la, 0, -12.2), c + Vector3(la, 0, -3.0), c + Vector3(lb, 0, -3.0), c + Vector3(lb, 0, -12.2), c + Vector3(50, 0, -12.2), c + Vector3(45, 0, -6)])
	ok(body.global_position.y > c.y + 13.5 and body.global_position.x < c.x + 56, "walked the stair core out onto the ROOF (y %.1f)" % body.global_position.y)
	# ---- lift
	var lift := current_scene.find_child("IntlTerminalLift", true, false) as BQLift
	var s0: Vector3 = lift.stops[0][0]
	var ctx := lift.lift_context(s0 + Vector3(0, 1.0, 0))
	ok(String(ctx.get("label", "")) == "LIFT TO DEPARTURES", "lift at arrivals offers %s" % ctx.get("label", "-"))
	ctx = lift.lift_context((lift.stops[1][0] as Vector3) + Vector3(0, 1.0, 0))
	ok(String(ctx.get("label", "")) == "LIFT TO ROOF", "lift at departures offers %s" % ctx.get("label", "-"))
	var ci = player.get_node("CityInteract")
	player.set_physics_process(true)
	player.global_position = (lift.stops[1][0] as Vector3) + Vector3(0, 1.0, 0)
	for i in 4: await process_frame
	ci._refresh_context()
	ok(ci._context == "LIFT TO ROOF", "ACTION button says %s" % ci._context)
	ci.do_action(ci._context)
	for i in 200:
		await process_frame
		if player.global_position.y > c.y + 13.0: break
	ok(player.global_position.y > c.y + 13.0, "lift rides the hero to the roof (y %.1f)" % player.global_position.y)
	print("INTL TERMINAL: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
