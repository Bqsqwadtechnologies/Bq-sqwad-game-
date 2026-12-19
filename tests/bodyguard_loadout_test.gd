extends SceneTree
## Ella's bodyguards: each has a real gun (AK-47 / pistol / carbine / SMG / shotgun), shield bearers carry a
## riot shield that stops enemy bullets, and every guard "cracks" the gun after arriving.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 30: await process_frame
	var scene := current_scene
	var guards: Array = []
	for i in 4:
		var g: BQEllaGuard = load("res://scripts/ella_guard.gd").new()
		g.setup(load(BQEllaEntourage.GUARD_MODELS[i]) as PackedScene, i)
		scene.add_child(g)
		g.global_position = Vector3(200 + i * 3, 0, 200)
		guards.append(g)
	await process_frame
	var kinds := {}
	for g in guards:
		check(g.gun != null, "guard %d holds a %s" % [g.index, g.loadout["name"]])
		check(g.muzzle != null and g.gun.is_ancestor_of(g.muzzle), "guard %d shoots from the gun's muzzle" % g.index)
		kinds[g.loadout["gun"]] = true
	check(kinds.has("ak47") and kinds.size() >= 3, "different guns across the detail (%s)" % ",".join(kinds.keys()))
	check(guards[1].shield != null and guards[3].shield != null, "guards 2 and 4 carry riot shields")
	check(guards[0].shield == null, "rifle guard has no shield")
	check(guards[1].catwalks and guards[3].catwalks, "the women on the detail (guards 2 and 4) have a catwalk")
	check(not guards[0].catwalks and not guards[2].catwalks, "the men keep the armed walk")
	# crack the gun
	for g in guards:
		g.crack_gun()
	await create_timer(2.0).timeout
	var all_ready := true
	for g in guards:
		all_ready = all_ready and g.ready_for_war
	check(all_ready, "every guard finishes the gun-crack ritual")
	# shield stops an enemy bullet
	var sg: BQEllaGuard = guards[1]
	sg.raise_shield(true)
	for i in 3: await physics_frame
	var enemy: Node3D = null
	for e in get_nodes_in_group("enemies"):
		if e is Node3D:
			enemy = e
			break
	check(enemy != null, "an enemy exists to shoot")
	if enemy != null:
		var front := sg.global_position + sg.global_transform.basis.z * 6.0 + Vector3.UP * 1.1
		var victim = BQTeams.bullet(enemy, front, sg.global_position + Vector3.UP * 1.1)
		check(sg.shield_blocks >= 1, "raised shield stops the enemy bullet (blocks=%d)" % sg.shield_blocks)
		check(victim == null, "the bullet does not reach the guard behind the shield")
	print("RESULT failures=%d" % failures)
	quit(failures)
