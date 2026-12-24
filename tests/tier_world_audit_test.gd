extends SceneTree
## TIER WORLD AUDIT (owner 24 Dec 2026: "not the one they tell you there's a yacht in a tier but you will not see
## the yacht"). Loads the REAL Landly City (main.tscn) once per live tier and checks that what the tier promises is
## really there and visible: the mission starts, its PARTS run, its zone has visible models (not hidden, not buried
## under the ground, inside the city), enemies spawned, the hero starts free (not stuck inside a building), and the
## tier's headline objects exist (yachts, trucks, airships, gold...).
##   godot --headless --path . -s tests/tier_world_audit_test.gd -- 50 43     (range; default all 50..35)
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

## headline objects per tier: [array field on the mission, minimum count, what the story calls them]
const HEADLINE := {
	48: ["trucks", 1, "armoured gold trucks"], 41: ["trucks", 6, "convoy trucks"], 40: ["yachts", 3, "yachts"],
	39: ["clinics", 4, "clinics"], 38: ["ships", 4, "airships"], 37: ["mirrors", 5, "chrome clones"],
}

func _meshes(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n)
	if n is MultiMeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_meshes(c, out)

func _visible_ok(n: Node) -> bool:
	var ms: Array = []
	_meshes(n, ms)
	for m in ms:
		var g := m as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var bb: AABB = g.global_transform * g.get_aabb()
		if bb.end.y > -1.5 and absf(bb.get_center().x) < 900.0 and absf(bb.get_center().z) < 900.0 and bb.size.length() > 0.05:
			return true
	return false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var hi := int(args[0]) if args.size() > 0 else 50
	var lo := int(args[1]) if args.size() > 1 else 35
	var my_team := int(args[2]) if args.size() > 2 else 0
	var bo := get_root().get_node("BQOnline")
	var gs := get_root().get_node("BQGameState")
	for t in range(hi, lo - 1, -1):
		bo.live_tier = t
		bo.tier50_seat = {"arena": 1, "team": my_team, "code": "T%d-1" % t, "role": "escort"}
		if not ("tier_%d" % t) in gs.unlocked_features:
			gs.unlocked_features.append("tier_%d" % t)
		change_scene_to_file("res://scenes/main.tscn")
		for i in 45: await process_frame
		for i in 10: await physics_frame
		var m := current_scene.get_node_or_null("Tier%dMission" % t)
		check(m != null, "T%d: the mission starts in the real city" % t)
		if m == null:
			continue
		var parts := m.get_node_or_null("TierParts")
		check(parts != null and int(parts.get("count")) == BQTierParts.part_count(t), "T%d: PARTS running (%d parts)" % [t, BQTierParts.part_count(t)])
		var zone: Node = m.get("zone") if "zone" in m else null
		# T37/T36 build their props during the match (shards, cash drops, clouds) — checked by their own tests
		if zone != null and is_instance_valid(zone) and not t in [37, 36]:
			var shown := 0
			var hidden := []
			for c in zone.get_children():
				var ms: Array = []
				_meshes(c, ms)
				if ms.is_empty():
					continue
				if _visible_ok(c): shown += 1
				else: hidden.append(String(c.name))
			check(shown >= 3 and hidden.size() <= shown / 4, "T%d: %d visible mission models in the city%s" % [t, shown, (" (hidden/buried: %s)" % str(hidden.slice(0, 6))) if not hidden.is_empty() else ""])
		var foes := 0
		for e in get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e.get("defeated_state") != true: foes += 1
		check(foes >= 4, "T%d: %d enemies in the fight" % [t, foes])
		var pl := current_scene.get_node_or_null("Player") as CharacterBody3D
		if pl != null:
			var q := PhysicsShapeQueryParameters3D.new()
			var cap := CapsuleShape3D.new(); cap.radius = 0.3; cap.height = 1.4
			q.shape = cap
			q.transform = Transform3D(Basis(), pl.global_position + Vector3.UP * 1.0)
			q.exclude = [pl.get_rid()]
			var hits := pl.get_world_3d().direct_space_state.intersect_shape(q, 4)
			var stuck := false
			for h in hits:
				if h["collider"] is StaticBody3D: stuck = true
			for i in 30: await physics_frame
			check(not stuck and pl.global_position.y > -2.0 and pl.is_on_floor(), "T%d: hero starts free at %s" % [t, str(pl.global_position.round())])
		if t == 47 or t == 46:
			var off := 0
			var centre: Vector3 = BQTier47Mission.CENTRE if t == 47 else BQTier46Mission.CENTRE
			for team in 15:
				var raw: Vector3 = BQTier47Mission.staging_spot(team) if t == 47 else BQTier46Mission.staging_spot(team)
				var sp: Vector3 = BQTierParts.on_land(pl.get_world_3d().direct_space_state, raw, centre, [pl.get_rid()])
				var q := PhysicsRayQueryParameters3D.create(sp + Vector3.UP * 40.0, sp + Vector3.DOWN * 10.0)
				var gh := pl.get_world_3d().direct_space_state.intersect_ray(q)
				if gh.is_empty() or absf(float(gh["position"].y)) > 2.0: off += 1
			check(off == 0, "T%d: all 15 team starts are on solid ground (%d off the map)" % [t, off])
		if HEADLINE.has(t):
			var spec: Array = HEADLINE[t]
			var list = m.get(String(spec[0]))
			var n := (list as Array).size() if list is Array else 0
			var vis := 0
			if list is Array:
				for it in list:
					var node = (it["boss"].get("node") if it.has("boss") else it.get("node")) if it is Dictionary else it
					if node is Node and is_instance_valid(node) and _visible_ok(node): vis += 1
			check(n >= int(spec[1]) and vis >= int(spec[1]), "T%d: %d %s, %d visible" % [t, n, spec[2], vis])
	bo.tier50_seat = {}
	bo.live_tier = 50
	print("RESULT: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
