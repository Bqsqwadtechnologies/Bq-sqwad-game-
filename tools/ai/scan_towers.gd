extends SceneTree
## Tower audit: lists tall (>22 m) solid clusters outside BQBuildingsData footprints with no BQLift stop above 10 m.
## godot --headless --path . -s tools/ai/scan_towers.gd   (23 Dec: 10 found -> fixed by scripts/landly_tower_lifts.gd)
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
	if f < 200: return false
	var space := current_scene.get_viewport().world_3d.direct_space_state
	var lifts: Array = []
	for lf in get_nodes_in_group("bq_lifts"):
		for s in lf.stops: lifts.append(s[0])
	var cells := {}
	var x := -560.0
	while x <= 560.0:
		var z := -700.0
		while z <= 560.0:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -5, z))
			var h := space.intersect_ray(q)
			if not h.is_empty() and h.position.y > 22.0 and not _in_bld(Vector2(x, z)):
				cells[Vector2i(int(x / 3), int(z / 3))] = h.position.y
			z += 3.0
		x += 3.0
	var seen := {}
	var out := []
	for k in cells:
		if seen.has(k): continue
		var st := [k]; seen[k] = true; var mn := Vector2(1e9,1e9); var mx := Vector2(-1e9,-1e9); var top := 0.0; var n := 0
		while st.size() > 0:
			var c: Vector2i = st.pop_back(); n += 1; top = maxf(top, cells[c])
			mn = mn.min(Vector2(c) * 3); mx = mx.max(Vector2(c) * 3)
			for dd in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
				var nb: Vector2i = c + dd
				if cells.has(nb) and not seen.has(nb): seen[nb] = true; st.append(nb)
		if n < 4: continue
		var lifted := false
		for p in lifts:
			if p.x > mn.x - 6 and p.x < mx.x + 6 and p.z > mn.y - 6 and p.z < mx.y + 6 and p.y > 10: lifted = true
		var ctr := (mn + mx) * 0.5
		out.append("%s top %.0f m  size %.0fx%.0f  cells %d  roof_lift=%s" % [str(ctr.round()), top, mx.x-mn.x+3, mx.y-mn.y+3, n, lifted])
	out.sort()
	for o in out: print("TOWER ", o)
	quit(); return true
