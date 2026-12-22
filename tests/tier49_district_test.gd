extends SceneTree
## Plan item 4: Tier 49 map — Kade Military Base south of the city (scripts/tier49_district.gd).
var fails := 0
func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func _ray(root: Node3D, at: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 60.0, at + Vector3.DOWN * 5.0)
	return root.get_world_3d().direct_space_state.intersect_ray(q)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	# a stand-in for the city's south wall (landly_batch3.gd build_walls)
	var walls := Node3D.new(); walls.name = "Batch3Walls"; root.add_child(walls)
	var wb := StaticBody3D.new(); var wcs := CollisionShape3D.new(); var wsh := BoxShape3D.new()
	wsh.size = Vector3(595, 8, 1); wcs.shape = wsh; wb.add_child(wcs); walls.add_child(wb)
	wb.position = Vector3((-165.0 + 430.0) * 0.5, 4.0, -430.5)
	await process_frame
	var d := BQTier49District.new()
	var t0 := Time.get_ticks_msec()
	check(d.build_base(root), "Kade Military Base built")
	print("  build time %d ms, %d solid boxes, %d children" % [Time.get_ticks_msec() - t0, d.solid_boxes, d.get_child_count()])
	await physics_frame
	await physics_frame
	check(d.get_child_count() > 50, "base has many parts")
	check(d.solid_boxes > 40, "walls, towers, buildings, cover are solid (%d)" % d.solid_boxes)
	check(d.instance_count > 100 or d.meshes.size() > 10, "MegaKit pieces used for the HQ / barracks (%d kit pieces)" % d.instance_count)
	check(d.sniper_perches().size() == 6, "6 guard towers with sniper platforms")
	var area := (BQTier49District.X1 - BQTier49District.X0) * (BQTier49District.Z_NORTH - BQTier49District.Z_SOUTH)
	check(area > 600.0 * 560.0 * 0.15, "base adds %.0f m2 of new room" % area)
	# ground under the parade ground, the HQ and the gate road
	for p in [BQTier49District.CENTRE, Vector3(0, 0, -440), Vector3(-120, 0, -620), Vector3(130, 0, -460)]:
		var hit := _ray(root, p)
		check(not hit.is_empty(), "solid ground / building at %s" % str(p))
	# gate: the old one-piece wall is gone, the 20 m gap at x = 0 is open, the rest still walls
	var segs := 0
	var gap_open := true
	for b in walls.get_children():
		if b.is_queued_for_deletion():
			continue
		segs += 1
		var s: Vector3 = ((b.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
		if absf(b.position.x) < s.x * 0.5:
			gap_open = false
	check(segs == 2 and gap_open, "city south wall split around a 20 m gate on Avenue South (%d pieces)" % segs)
	var st := d.staging_spot(15)
	check(st.z > -430.0, "teams gather inside the city, outside the base gate")
	# the mission now fights in the base
	var on := Node.new(); root.add_child(on)
	var pl := CharacterBody3D.new(); root.add_child(pl)
	pl.global_position = Vector3(0, 0.5, -400)
	var m := BQTier49Mission.new(); m.use_base = false; root.add_child(m)
	m.base = d; m.fort_centre = BQTier49District.CENTRE
	m.setup(pl, null)
	await process_frame
	var post: Vector3 = m.get_meta("command_post", Vector3.ZERO)
	check(post.distance_to(BQTier49District.CENTRE) < 40.0, "the Commander's command post is on the base parade ground")
	var on_tower := 0
	for s in m.sp:
		if s["kind"] == "street_drone" and (s["spot"] as Vector3).y > 8.0:
			on_tower += 1
	check(on_tower == 6, "HARD: all 6 SP snipers stand on the 6 guard towers (%d)" % on_tower)
	print("RESULT %s (%d fails)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
