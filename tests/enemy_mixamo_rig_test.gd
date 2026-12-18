extends SceneTree
# Run: godot --headless -s res://tests/enemy_mixamo_rig_test.gd
# Checks every Mixamo-rigged enemy model: full skeleton, every clip enemy_prototype.gd plays, weapon marker in the hand.
const MODELS := ["thug_brawler_01","thug_brawler_02","thug_brawler_03","thug_gunner_01","thug_gunner_02","thug_rifle_01","thug_rifle_02","thug_boss_01"]
const CLIPS := ["idle","walk","run","idle_armed","aim","fire","walk_armed","run_armed","hurt","down","get_up","fight_idle","jab","cross","kick","slash","slash2","heavy_slash","lunge","spin","taunt","dodge_l","dodge_r","block","throw"]
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c: fails += 1
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	for n in MODELS:
		var ps: PackedScene = load("res://assets/world/landly_city/models/enemies/%s.glb" % n)
		ok(ps != null, n + " loads")
		if ps == null: continue
		var m: Node3D = ps.instantiate(); root.add_child(m)
		var sk := m.find_children("*", "Skeleton3D", true, false)
		ok(sk.size() == 1 and (sk[0] as Skeleton3D).get_bone_count() >= 30, n + " has the Mixamo skeleton (%d bones)" % ((sk[0] as Skeleton3D).get_bone_count() if sk.size() else 0))
		var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		var missing := CLIPS.filter(func(c): return not ap.has_animation(c))
		ok(missing.is_empty(), n + " has every enemy clip " + str(missing))
		var tip: Node3D = m.find_child("Muzzle", true, false)
		if tip == null: tip = m.find_child("BladeTip", true, false)
		ok(tip != null, n + " keeps its weapon marker")
		var hand := (sk[0] as Skeleton3D).find_bone("hand.R")
		ok(hand >= 0, n + " has a right hand bone")
		ap.play("slash"); ap.seek(0.0, true); await process_frame
		var a := tip.global_position
		ap.seek(ap.current_animation_length * 0.45, true); await process_frame
		var b := tip.global_position
		ok(a.distance_to(b) > 0.2, n + " weapon swings with the hand (%.2f m)" % a.distance_to(b))
		var hp := (sk[0] as Skeleton3D).global_transform * (sk[0] as Skeleton3D).get_bone_global_pose(hand).origin
		ok(hp.distance_to(b) < 1.2, n + " weapon stays at the hand (%.2f m)" % hp.distance_to(b))
		ap.play("idle"); ap.seek(0.5, true); await process_frame
		var aabb := AABB()
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			aabb = aabb.merge((mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb())
		ok(aabb.size.y > 1.5 and aabb.size.y < 2.6, n + " stands at human height (%.2f m)" % aabb.size.y)
		m.queue_free()
	print("ENEMY MIXAMO RIGS: %d failures" % fails)
	quit(fails)
