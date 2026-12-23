extends SceneTree
## Every tall building found sealed by the tower scan now has a lift: street -> roof -> street (BQTowerLifts).
## godot --headless --path . -s tests/tower_lifts_test.gd
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("ok    " if c else "FAIL  ") + m)
	if not c: fails += 1
func _initialize() -> void:
	_run.call_deferred()
func _ride(player: Node3D, ci: Node, want: String, dest: Vector3, nm: String) -> void:
	ci._refresh_context()
	ok(ci._context == want, "  %s: ACTION says %s" % [nm, ci._context])
	if ci._context != want: return
	ci.do_action(ci._context)
	for i in 200:
		await process_frame
		if absf(player.global_position.y - dest.y) < 2.0 and Vector2(player.global_position.x - dest.x, player.global_position.z - dest.z).length() < 1.0: break
	for i in 40: await physics_frame
	ok(absf(player.global_position.y - dest.y) < 1.2, "  %s: hero stands at %s (y %.1f, stop %.1f)" % [nm, want.trim_prefix("LIFT TO "), player.global_position.y, dest.y])
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	var player := current_scene.get_node("Player") as CharacterBody3D
	var ci = player.get_node("CityInteract")
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	var root := current_scene.find_child("LandlyTowerLifts", true, false)
	ok(root != null, "LandlyTowerLifts built")
	var lifts: Array = []
	for t in BQTowerLifts.towers():
		var l := current_scene.find_child("TowerLift_" + String(t[0]), true, false) as BQLift
		ok(l != null, "TowerLift_%s exists" % t[0])
		if l != null: lifts.append(l)
	ok(lifts.size() == 13, "13 tower lifts (8 park, 5 Neon Strip)")
	for l: BQLift in lifts:
		var s0: Vector3 = l.stops[0][0]
		var top: Vector3 = l.stops[1][0]
		ok(top.y > 17.0, "%s roof is high (%.1f m)" % [l.name, top.y])
		player.global_position = s0 + Vector3(0, 1.0, 0)
		player.velocity = Vector3.ZERO
		for i in 10: await physics_frame
		ok(absf(player.global_position.y - s0.y) < 1.2, "  %s: street stop is on the ground (y %.1f)" % [l.name, player.global_position.y])
		await _ride(player, ci, "LIFT TO ROOF", top, l.name)
		await _ride(player, ci, "LIFT TO STREET", s0, l.name)
	print("TOWER LIFTS: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
