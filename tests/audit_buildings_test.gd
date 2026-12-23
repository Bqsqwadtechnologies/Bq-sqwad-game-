extends SceneTree
## 23 Dec city audit: the buildings scan_sealed.gd found sealed (College Towers, College Square student block,
## 3 boardwalk houses) now get a street door, an interior and stairs / lift to their roof (sniper spot).
## godot --headless --path . -s tests/audit_buildings_test.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _wait(n := 6) -> void:
	for i in n: await process_frame
func _until(c: Callable, n := 240) -> void:
	for i in n:
		if c.call(): return
		await process_frame
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(40)
	var player = current_scene.get_node("Player")
	var ci = player.get_node("CityInteract")
	await _until(func(): return ci.homes != null)
	var homes = ci.homes
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	var n: int = BQBuildingsData.BUILDINGS.size()
	for i in range(n - 6, n):
		var b = BQBuildingsData.BUILDINGS[i]
		var c: Vector3 = b[0]
		player.global_position = c + Vector3(0, 2, -b[1].z * 0.5 - 14.0)
		player.velocity = Vector3.ZERO
		homes._scan = 0.0
		await _until(func(): return homes.doors.has(i), 120)
		check(homes.doors.has(i), "#%d %s at (%.0f, %.0f) gets a street door" % [i + 1, b[3], c.x, c.z])
		if not homes.doors.has(i):
			continue
		var dp: Vector3 = (homes.doors[i] as Node3D).global_position
		var off := Vector2(dp.x - c.x, dp.z - c.z).rotated(float(b[2]))
		check(absf(off.x) <= b[1].x * 0.5 + 2.5 and absf(off.y) <= b[1].z * 0.5 + 2.5, "   door sits on the building's wall")
		homes.current = i
		homes._build_interior(i)
		await _wait(3)
		check(homes.home != null and homes.home.has_meta("roof_point"), "   interior with stairs / lift to the roof")
		player.global_position = homes.home.to_global(homes.home.get_meta("roof_point")) + Vector3(0, 1.0, 0)
		await _wait(4)
		ci._refresh_context()
		ci.do_action(ci._context)
		await _until(func(): return homes.current < 0 and not homes._busy and homes.roof_hut != null)
		check(absf(player.global_position.y - (c.y + b[1].y)) < 4.0, "   %s -> on the roof at y %.1f (top %.1f)" % [ci._context, player.global_position.y, c.y + b[1].y])
		if homes.roof_hut != null: homes.roof_hut.queue_free(); homes.roof_hut = null
		homes._close()
		await _wait(3)
	print("AUDIT BUILDINGS: %d failures" % failures)
	quit(1 if failures > 0 else 0)
