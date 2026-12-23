extends SceneTree
## City audit: finds tall solid volumes (buildings) that nobody can enter. Downward rays every 2 m over the
## whole city; a cell is "sealed" when its top is > 3.5 m and it is not inside a BQBuildingsData footprint
## (houses/flats/offices with doors), a walk-in landmark, or 14 m of a public-room door. Prints clusters.
## godot --headless --path . -s tools/ai/scan_sealed.gd
const STEP := 2.0
const HALF := 272.0
var f := 0
func _initialize() -> void:
	var l: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(l); current_scene = l
func _in_bld(p: Vector2) -> bool:
	for b in BQBuildingsData.BUILDINGS:
		var c: Vector3 = b[0]; var s: Vector3 = b[1]
		var d := (p - Vector2(c.x, c.z)).rotated(float(b[2]))
		if absf(d.x) <= s.x * 0.5 + 1.0 and absf(d.y) <= s.z * 0.5 + 1.0: return true
	return false
func _process(_d: float) -> bool:
	f += 1
	if f < 160: return false
	var space := (root.get_child(0) as Node).get_viewport().world_3d.direct_space_state
	var walkin: Array[AABB] = []
	for n in ["LandlyLandmarksWalkIn", "TerminalRoof", "StadiumBowl", "BQStadiumBowl"]:
		var nd := root.find_child(n, true, false)
		if nd != null:
			for m in nd.find_children("*", "MeshInstance3D", true, false) + ([nd] if nd is MeshInstance3D else []):
				var mi := m as MeshInstance3D
				walkin.append(mi.global_transform * mi.get_aabb())
	var doors: Array[Vector3] = []
	for nd in root.find_children("*", "", true, false):
		if nd is BQInteriors:
			for id in (nd as BQInteriors).doors.keys(): doors.append((nd as BQInteriors).door_point(id))
	print("walk-in boxes ", walkin.size(), "  public doors ", doors.size())
	var n := int(HALF * 2.0 / STEP)
	var grid := {}
	for i in n:
		for j in n:
			var x := -HALF + i * STEP; var z := -HALF + j * STEP
			var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 160, z), Vector3(x, -2, z)))
			if h.is_empty() or float(h.position.y) < 3.5: continue
			var p := Vector2(x, z)
			if _in_bld(p): continue
			var cov := false
			for a in walkin:
				if p.x >= a.position.x - 1 and p.x <= a.end.x + 1 and p.y >= a.position.z - 1 and p.y <= a.end.z + 1 and a.size.x > 6: cov = true; break
			if not cov:
				for d in doors:
					if Vector2(d.x, d.z).distance_to(p) < 14.0: cov = true; break
			if cov: continue
			var col := h.collider as Node
			grid[Vector2i(i, j)] = [float(h.position.y), String(col.name) + "<" + String(col.get_parent().name) if col else "?"]
	var seen := {}
	var out := []
	for k in grid.keys():
		if seen.has(k): continue
		var stack := [k]; seen[k] = true
		var cells := []
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back(); cells.append(c)
			for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nb: Vector2i = c + dd
				if grid.has(nb) and not seen.has(nb): seen[nb] = true; stack.append(nb)
		var mn := Vector2i(99999, 99999); var mx := Vector2i(-99999, -99999); var top := 0.0
		var owners := {}
		for c in cells:
			mn = Vector2i(mini(mn.x, c.x), mini(mn.y, c.y)); mx = Vector2i(maxi(mx.x, c.x), maxi(mx.y, c.y))
			top = maxf(top, grid[c][0]); owners[grid[c][1]] = int(owners.get(grid[c][1], 0)) + 1
		var w := (mx.x - mn.x + 1) * STEP; var d2 := (mx.y - mn.y + 1) * STEP
		if cells.size() * STEP * STEP < 80.0 or minf(w, d2) < 6.0: continue
		var cx := -HALF + (mn.x + mx.x) * 0.5 * STEP; var cz := -HALF + (mn.y + mx.y) * 0.5 * STEP
		var pl := BQLandlyPlaces.nearest(Vector3(cx, 0, cz))
		var ow := owners.keys(); ow.sort_custom(func(a, b): return owners[a] > owners[b])
		out.append([cells.size() * STEP * STEP, "SEALED %5.0f m2  x %6.0f..%6.0f z %6.0f..%6.0f  top %5.1f  near %-28s  by %s" % [cells.size() * STEP * STEP,
			-HALF + mn.x * STEP, -HALF + mx.x * STEP, -HALF + mn.y * STEP, -HALF + mx.y * STEP, top, String(pl.get("name", "?")), str(ow.slice(0, 2))]])
	out.sort_custom(func(a, b): return a[0] > b[0])
	for o in out: print(o[1])
	print("CLUSTERS ", out.size())
	quit()
	return true
