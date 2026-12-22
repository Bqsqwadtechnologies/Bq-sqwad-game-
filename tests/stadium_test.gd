extends SceneTree
## Landly City Stadium is real architecture (scripts/landly_stadium_bowl.gd): seating bowl with rows you can
## stand on, glass VIP band, roof ring, four open gate tunnels from the street to the pitch, light enough.
## godot --headless --path . -s tests/stadium_test.gd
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
	var bowl := root.find_child("StadiumBowl", true, false) as MeshInstance3D
	ok(bowl != null, "stadium seating bowl mesh exists")
	ok(root.find_child("StadiumRoof", true, false) != null, "roof ring + trusses exist")
	ok(root.find_child("StadiumVIPGlass", true, false) != null, "glass VIP band exists")
	ok(root.find_child("StadiumBowlCollision", true, false) != null, "stands have collision")
	var b3: Node = null
	for n in root.find_children("*", "", true, false):
		if n is BQLandlyBatch3:
			b3 = n
			break
	ok(b3 != null and not (b3.stadium_info as Dictionary).is_empty(), "stadium build info recorded")
	if bowl == null or b3 == null or (b3.stadium_info as Dictionary).is_empty():
		print("STADIUM: %d failure(s)" % fails); quit(1); return true
	var info: Dictionary = b3.stadium_info
	print("      seat cells ", info["seat_cells"], "  triangles ", info["tris"])
	ok(int(info["seat_cells"]) > 2000, "more than 2000 seat cells")
	ok(int(info["tris"]) < 60000, "stadium under 60k triangles")
	var c: Vector3 = BQLandlyBatch3.STADIUM_C
	var space := bowl.get_world_3d().direct_space_state
	var open := 0
	for gp: Vector3 in info["gates"]:
		var out := (gp - c).normalized()
		var hit := _ray(space, gp + out * 3.0 + Vector3(0, 1.2, 0), c + (gp - c) * 0.6 + Vector3(0, 1.2, 0))
		if hit.is_empty():
			open += 1
		else:
			print("      gate blocked by ", hit.collider.name, " at ", hit.position)
	ok(open == 4, "%d / 4 gate tunnels open from the street to the pitch" % open)
	var p := c + Vector3(cos(0.7) * 44.0 * 1.12, 30, sin(0.7) * 34.0 * 1.12)
	var hit := _ray(space, p, p - Vector3(0, 40, 0))
	ok(not hit.is_empty() and float(hit.position.y) > c.y + 1.5, "lower-tier rows are solid (hit at %.1f m)" % (float(hit.position.y) if not hit.is_empty() else -1.0))
	var wp := c + Vector3(cos(0.8) * 44.0 * 1.6, 2.0, sin(0.8) * 34.0 * 1.6)
	ok(not _ray(space, wp, c + Vector3(0, 2.0, 0)).is_empty(), "facade closed between the gates")
	print("STADIUM: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
	return true
