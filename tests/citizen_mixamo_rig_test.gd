extends SceneTree
# Run: godot --headless -s res://tests/citizen_mixamo_rig_test.gd
# Checks every Mixamo-rigged citizen: real skinned skeleton, every clip landly_human_npc.gd plays, legs that really walk, human height.
const MODELS := ["citizen_01","citizen_02","citizen_03","citizen_04","citizen_05","citizen_06","citizen_07","citizen_08"]
const CLIPS := ["clap","guard","idle","look_around","point","radio","run","salute","sit","talk","walk","wave"]
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c: fails += 1
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	for n in MODELS:
		var ps: PackedScene = load("res://assets/world/landly_city/models/people/%s.glb" % n)
		ok(ps != null, n + " loads")
		if ps == null: continue
		var m: Node3D = ps.instantiate(); root.add_child(m)
		var sk := m.find_children("*", "Skeleton3D", true, false)
		ok(sk.size() == 1 and (sk[0] as Skeleton3D).get_bone_count() >= 30, n + " has the Mixamo skeleton (%d bones)" % ((sk[0] as Skeleton3D).get_bone_count() if sk.size() else 0))
		if sk.is_empty(): continue
		var s: Skeleton3D = sk[0]
		var skinned := m.find_children("*", "MeshInstance3D", true, false).filter(func(mi): return (mi as MeshInstance3D).skin != null)
		ok(not skinned.is_empty(), n + " mesh is skinned to the skeleton (%d)" % skinned.size())
		var aps := m.find_children("*", "AnimationPlayer", true, false)
		ok(aps.size() == 1, n + " has one AnimationPlayer")
		if aps.is_empty(): continue
		var ap: AnimationPlayer = aps[0]
		var missing := CLIPS.filter(func(c): return not ap.has_animation(c))
		ok(missing.is_empty(), n + " has every citizen clip " + str(missing))
		for b in ["hips", "head", "hand.L", "hand.R", "foot.L", "foot.R"]:
			ok(s.find_bone(b) >= 0, n + " has bone " + b)
		ap.play("walk"); ap.seek(0.0, true); await process_frame
		var a := s.get_bone_global_pose(s.find_bone("foot.L")).origin
		var stride := 0.0
		for k in range(1, 9):  # sample the whole cycle: clips start at different points of the stride
			ap.seek(ap.current_animation_length * k / 8.0, true); await process_frame
			stride = maxf(stride, a.distance_to(s.get_bone_global_pose(s.find_bone("foot.L")).origin))
		ok(stride > 0.12, n + " legs really walk (%.2f m)" % stride)
		ap.play("wave"); ap.seek(ap.current_animation_length * 0.5, true); await process_frame
		var hand_up := maxf(s.get_bone_global_pose(s.find_bone("hand.L")).origin.y, s.get_bone_global_pose(s.find_bone("hand.R")).origin.y)
		var head_y := s.get_bone_global_pose(s.find_bone("head")).origin.y
		ok(hand_up > head_y - 0.25, n + " raises a hand to wave (hand %.2f, head %.2f)" % [hand_up, head_y])
		var aabb := AABB()
		ap.play("idle"); ap.seek(0.5, true); await process_frame
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			aabb = aabb.merge((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb())
		ok(aabb.size.y > 1.5 and aabb.size.y < 2.2, n + " stands at human height (%.2f m)" % aabb.size.y)
		m.queue_free()
	print("CITIZEN MIXAMO RIGS: %d failures" % fails)
	quit(1 if fails else 0)
