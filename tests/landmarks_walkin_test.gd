extends SceneTree
## Casino & Hotel podium + College Library are real walk-in buildings (scripts/landly_casino_hotel.gd,
## scripts/landly_library.gd): open entrances, closed walls, floors, stair, walkable roof, old painted proxy gone.
## godot --headless --path . -s tests/landmarks_walkin_test.gd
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
func _tris(names: Array) -> int:
	var t := 0
	for n in names:
		var mi := root.find_child(n, true, false) as MeshInstance3D
		if mi != null: t += mi.mesh.get_faces().size() / 3
	return t
func _old_left(x0: float, z0: float, x1: float, z1: float, mats: Array) -> int:
	var c := 0
	for n in root.find_children("Exp_*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var hit := false
		for m in mats:
			if String(mi.name).ends_with("_" + m): hit = true
		if not hit or not mi.visible: continue
		var fa := mi.mesh.get_faces()
		for t in range(0, fa.size(), 3):
			var p := mi.global_transform * ((fa[t] + fa[t + 1] + fa[t + 2]) / 3.0)
			if p.x > x0 and p.x < x1 and p.z > z0 and p.z < z1 and p.y > 0.2 and not Rect2(174.5, 104.5, 25, 23).has_point(Vector2(p.x, p.z)): c += 1
	return c
func _process(_d: float) -> bool:
	f += 1
	if f < 150:
		return false
	for n in ["CasinoHotelPodium", "CasinoHotelPodiumGlow", "CasinoHotelPodiumCollision", "CasinoHotelGlass",
			"CollegeLibrary", "CollegeLibraryGlow", "CollegeLibraryCollision", "CollegeLibraryGlass"]:
		ok(root.find_child(n, true, false) != null, n + " exists")
	var ct := _tris(["CasinoHotelPodium", "CasinoHotelPodiumGlow", "CasinoHotelGlass"])
	var lt := _tris(["CollegeLibrary", "CollegeLibraryGlow", "CollegeLibraryGlass"])
	print("      casino tris ", ct, "   library tris ", lt)
	ok(ct > 3000 and ct < 30000, "casino detailed but phone-light (<30k)")
	ok(lt > 3000 and lt < 30000, "library detailed but phone-light (<30k)")
	ok(_old_left(167.5, 71.5, 206.6, 146.5, ["dark", "roof", "shopfront", "sign_casino"]) == 0, "old painted casino box removed")
	ok(_old_left(-105, 228, -35, 263, ["stone", "roof_slate", "sign_library"]) == 0, "old library box removed")
	var space := (root.find_child("CollegeLibrary", true, false) as Node3D).get_world_3d().direct_space_state
	# ---- casino
	var cc := BQCasinoHotel.C
	var open := 0
	for z in BQCasinoHotel.DOORS:
		if _ray(space, cc + Vector3(24, 1.3, z), cc + Vector3(13.5, 1.3, z)).is_empty(): open += 1
	ok(open == 3, "%d / 3 casino entrances walk-in" % open)
	ok(not _ray(space, cc + Vector3(24, 1.3, -20), cc + Vector3(14, 1.3, -20)).is_empty(), "casino glass closed between doors")
	ok(_ray(space, cc + Vector3(10, 1.3, -6), cc + Vector3(10, 1.3, -35)).is_empty(), "lobby opens onto the gaming floor")
	var fl := _ray(space, cc + Vector3(10, 3.0, -20), cc + Vector3(10, -2, -20))
	ok(not fl.is_empty() and float(fl.position.y) < 0.4, "casino floor walkable inside")
	var rf := _ray(space, cc + Vector3(-5, 40, -25), cc + Vector3(-5, 0, -25))
	ok(not rf.is_empty() and float(rf.position.y) > 11.0, "casino roof walkable (snipers / rooftop)")
	ok(not _ray(space, cc + Vector3(-25, 1.3, 0), cc + Vector3(-17, 1.3, 0)).is_empty(), "casino back wall solid")
	# ---- library
	var lc := BQLibrary.C
	open = 0
	for x in BQLibrary.DOORS:
		if _ray(space, lc + Vector3(x, 2.4, -14.0), lc + Vector3(x, 2.4, -6.0)).is_empty(): open += 1
	ok(open == 3, "%d / 3 library doors walk-in" % open)
	ok(not _ray(space, lc + Vector3(-25, 2.4, -16), lc + Vector3(-25, 2.4, -8)).is_empty(), "library front wall solid beside portico")
	var st := _ray(space, lc + Vector3(0, 5, -18.0), lc + Vector3(0, -2, -18.0))
	ok(not st.is_empty() and float(st.position.y) > 0.2 and float(st.position.y) < 1.2, "front stair ramp between street and floor")
	var lf := _ray(space, lc + Vector3(-10, 5, 0), lc + Vector3(-10, -2, 0))
	ok(not lf.is_empty() and absf(float(lf.position.y) - (lc.y + BQLibrary.FL)) < 0.2, "reading-room floor on the plinth")
	var lr := _ray(space, lc + Vector3(-25, 40, 0), lc + Vector3(-25, 0, 0))
	ok(not lr.is_empty() and float(lr.position.y) > 13.5, "library roof walkable")
	ok(_ray(space, lc + Vector3(-15, 2.4, -6), lc + Vector3(15, 2.4, -6)).is_empty(), "reading room aisle clear")
	# ---- a player capsule can really walk up the stair and in through the middle door
	var body := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	cs.shape = cap; cs.position.y = 0.9
	body.add_child(cs)
	root.add_child(body)
	body.global_position = lc + Vector3(0, 0.1, -22)
	body.floor_max_angle = deg_to_rad(46)
	for i in 240:
		body.velocity = Vector3(0, -6, 5.0)
		body.move_and_slide()
	print("      walker ended at ", body.global_position)
	ok(body.global_position.z > lc.z - 8.0 and body.global_position.y > lc.y + 1.0, "walker climbs the stair into the library")
	print("LANDMARKS: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
	return true
