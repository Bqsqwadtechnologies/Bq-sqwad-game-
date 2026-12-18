extends SceneTree
# Run: godot --headless -s res://tests/bodyguard_mixamo_rig_test.gd
# Checks every Mixamo-rigged bodyguard: real skeleton, every clip ella_guard.gd / the city plays, gun in the hand and aimed forward.
const MODELS := ["bodyguard_01","bodyguard_02","bodyguard_03","bodyguard_04","bodyguard_05","bodyguard_06"]
const CLIPS := ["aim","clap","cover_ella","crouch_aim","down","escort_run","fire","get_up","guard","hurt","idle","idle_armed","kick","look_around","open_door","point","punch","push","radio","run","run_armed","salute","signal","sit","sit_ride","stop","talk","walk","walk_armed","wave"]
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
		var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		var missing := CLIPS.filter(func(c): return not ap.has_animation(c))
		ok(missing.is_empty(), n + " has every guard clip " + str(missing))
		var mz: Node3D = m.find_child("Muzzle", true, false)
		ok(mz != null, n + " keeps its gun muzzle")
		if mz == null: continue
		var hand := s.find_bone("hand.R")
		for c in ["idle_armed", "aim", "fire", "run_armed", "crouch_aim"]:
			ap.play(c); ap.seek(ap.current_animation_length * 0.5, true); await process_frame
			var hp := s.global_transform * s.get_bone_global_pose(hand).origin
			ok(hp.distance_to(mz.global_position) < 1.0, n + " gun stays in the hand in %s (%.2f m)" % [c, hp.distance_to(mz.global_position)])
		ap.play("aim"); ap.seek(ap.current_animation_length * 0.5, true); await process_frame
		var hp2 := s.global_transform * s.get_bone_global_pose(hand).origin
		var dir := (mz.global_position - hp2).normalized()
		ok(dir.z > 0.6, n + " gun points forward when aiming (z %.2f)" % dir.z)
		ap.play("walk"); ap.seek(0.0, true); await process_frame
		var a := s.get_bone_global_pose(s.find_bone("foot.L")).origin
		ap.seek(ap.current_animation_length * 0.5, true); await process_frame
		var b := s.get_bone_global_pose(s.find_bone("foot.L")).origin
		ok(a.distance_to(b) > 0.15, n + " legs really walk (%.2f m)" % a.distance_to(b))
		var aabb := AABB()
		ap.play("idle"); ap.seek(0.5, true); await process_frame
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			aabb = aabb.merge((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb())
		ok(aabb.size.y > 1.5 and aabb.size.y < 2.6, n + " stands at human height (%.2f m)" % aabb.size.y)
		m.queue_free()
	print("BODYGUARD MIXAMO RIGS: %d failures" % fails)
	quit(1 if fails else 0)
