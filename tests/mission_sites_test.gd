extends SceneTree
## Every Tier 35-50 mission spot (the Vector3 consts in scripts/tierNN_mission.gd) is on the map (inside the
## 600 m ground) and stands in the open: a ray from 60 m up lands on the street/plaza, not on a building roof.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

func _collect(v, out: Array, roof_ok: bool) -> void:
	if v is Vector3:
		out.append([v, roof_ok])
	elif v is Array:
		var roof := roof_ok
		for e in v:
			if e is bool and e:
				roof = true
		for e in v:
			_collect(e, out, roof)
	elif v is Dictionary:
		for k in v:
			_collect(v[k], out, roof_ok)

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var space: PhysicsDirectSpaceState3D = current_scene.get_world_3d().direct_space_state
	for t in range(35, 51):
		var path := "res://scripts/tier%d_mission.gd" % t
		if not ResourceLoader.exists(path):
			continue
		var consts: Dictionary = (load(path) as Script).get_script_constant_map()
		var pts: Array = []
		for k in consts:
			if String(k) in ["POINTS"]:
				continue
			_collect(consts[k], pts, false)
		var off_map := 0
		var blocked := 0
		for e in pts:
			var p: Vector3 = e[0]
			if p.length() < 0.01 or absf(p.y) > 0.01:
				continue            # offsets / directions, not map spots
			if absf(p.x) > 292.0 or absf(p.z) > 292.0:
				off_map += 1
				print("  T%d off the map: %s" % [t, p])
				continue
			if e[1]:
				continue            # a rooftop spot on purpose
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 60, p.z), Vector3(p.x, -5, p.z))
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty() and (hit["position"] as Vector3).y > 0.6:
				blocked += 1
				print("  T%d spot %s lands on something %.1f m up (%s)" % [t, p, (hit["position"] as Vector3).y, hit["collider"]])
		_check(off_map == 0, "T%d: every mission spot is on the map (%d spots)" % [t, pts.size()])
		_check(blocked == 0, "T%d: mission spots stand in the open city" % t)
	print("RESULT ", "OK" if failures == 0 else "FAIL %d" % failures)
	quit(0 if failures == 0 else 1)
