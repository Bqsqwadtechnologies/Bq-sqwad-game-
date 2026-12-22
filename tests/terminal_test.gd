extends SceneTree
## Airport terminal is a real walk-in hall (scripts/landly_terminal.gd): 3 open landside entrances, glass walls
## closed elsewhere, solid wave roof for the Tier 46/50 roof snipers, light enough for phones.
## godot --headless --path . -s tests/terminal_test.gd
var f := 0
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("ok    " if c else "FAIL  ") + m)
	if not c: fails += 1
func _initialize() -> void:
	var l: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(l)
	current_scene = l
func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))
func _process(_d: float) -> bool:
	f += 1
	if f < 150:
		return false
	for n in ["TerminalRoof", "TerminalGlass", "TerminalFrame", "TerminalLights", "TerminalRoofCollision"]:
		ok(root.find_child(n, true, false) != null, n + " exists")
	var b3: BQLandlyBatch3 = null
	for n in root.find_children("*", "", true, false):
		if n is BQLandlyBatch3:
			b3 = n
			break
	if b3 == null or b3.terminal_info.is_empty():
		ok(false, "terminal build info recorded"); print("TERMINAL: %d failure(s)" % fails); quit(1); return true
	var info: Dictionary = b3.terminal_info
	print("      triangles ", info["tris"])
	ok(int(info["tris"]) < 30000, "terminal under 30k triangles")
	var t: Vector3 = BQLandlyBatch3.AP_TERM
	var space := (root.find_child("TerminalRoof", true, false) as Node3D).get_world_3d().direct_space_state
	var open := 0
	for e: Vector3 in info["entrances"]:
		if _ray(space, e + Vector3(-2, 1.2, 0), e + Vector3(8, 1.2, 0)).is_empty():
			open += 1
	ok(open == 3, "%d / 3 landside entrances walk-in" % open)
	ok(not _ray(space, t + Vector3(-20, 1.2, -20), t + Vector3(0, 1.2, -20)).is_empty(), "landside glass closed between entrances")
	ok(not _ray(space, t + Vector3(20, 1.2, 5), t + Vector3(0, 1.2, 5)).is_empty(), "airside glass closed")
	var hits := 0
	for k in 4:
		var h := _ray(space, Vector3(334.0, 80, -375.0 + 30.0 * k), Vector3(334.0, -5, -375.0 + 30.0 * k))
		if not h.is_empty() and float(h.position.y) > 12.0:
			hits += 1
	ok(hits == 4, "%d / 4 Tier 46 roof-sniper spots land on the roof" % hits)
	var fl := _ray(space, t + Vector3(-11, 3.0, -10), t + Vector3(-11, -2.0, -10))
	ok(not fl.is_empty() and float(fl.position.y) < 0.6, "walkable floor inside the hall")
	print("TERMINAL: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
	return true
