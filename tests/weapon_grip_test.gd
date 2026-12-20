extends SceneTree
## Every hero holds the weapon IN the fist (palm), past the wrist, not floating beside the hand.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

func _skel(p: Node) -> Skeleton3D:
	for s in p.find_children("*", "Skeleton3D", true, false):
		if (s as Node).is_visible_in_tree():
			return s
	return null

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var player := current_scene.get_node("Player") as CharacterBody3D
	var cs := player.get_node("CharacterSystem")
	var ars: Node = null
	for c in player.get_children():
		if c is BQHeroArsenal: ars = c
	_check(ars != null, "hero arsenal found")
	for hero in ["ziking", "ep", "goodshina", "star", "ella"]:
		cs.select_character(hero)
		await _frames(8)
		ars.show_basic_gun()
		await _frames(6)
		var sk := _skel(player)
		if sk == null:
			_check(false, hero + ": skeleton"); continue
		var idx := BQHeroArsenal._hand_bone(sk, true)
		var gun := ars.hand_model(0) as Node3D
		_check(gun != null, hero + ": pistol is in the right hand")
		if gun == null or idx < 0: continue
		sk = gun.get_parent() as Skeleton3D
		idx = sk.find_bone((gun as BoneAttachment3D).bone_name)
		var model := gun.get_child(0) as Node3D if gun.get_child_count() > 0 else gun
		var wrist: Vector3 = sk.global_transform * sk.get_bone_global_pose(idx).origin
		var elbow: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.get_bone_parent(idx)).origin
		var at := model.global_position
		var d := at.distance_to(wrist)
		_check(d > 0.03 and d < 0.14, "%s: grip is in the palm (%.3f m from wrist)" % [hero, d])
		_check(at.distance_to(elbow) > wrist.distance_to(elbow), "%s: grip is past the wrist, not on the forearm" % hero)
	print("WEAPON GRIP: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
