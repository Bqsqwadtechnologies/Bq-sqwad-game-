extends SceneTree
## BQ HQ is a safe place: enemies leave it and never hurt a hero there; heroes show their moves on the plaza.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	var player = current_scene.get_node("Player")
	var near := 0
	for e in get_nodes_in_group("enemies"):
		if BQSafeZone.contains((e as Node3D).global_position): near += 1
	check(near == 0, "no enemy starts at BQ HQ (%d found)" % near)
	for m in BQMissionCatalog.MISSIONS:
		if String(m.get("type", "")) == "squad":
			check(not BQSafeZone.contains(m["center"]), "fight mission '%s' is not at HQ" % m["title"])
	var disp := current_scene.find_child("HQHeroDisplay", true, false)
	player.global_position = Vector3(0, 1.2, 24)   # display only animates when a hero is near
	await create_timer(2.5).timeout
	check(disp != null and disp.stations.size() == 4, "4 heroes are showing their moves on the HQ plaza")
	var moved := 0
	for st in disp.stations:
		if int(st["move"]) >= 0: moved += 1
	check(moved >= 3, "the heroes are doing their moves (%d started)" % moved)
	# an enemy that wanders in walks out and does not hurt the hero standing at HQ
	player.global_position = Vector3(0, 1.2, 36)
	var hp0 = player.get("health")
	var e = load("res://scenes/enemy_prototype.tscn").instantiate()
	e.set("enemy_type", "elite_guard")
	current_scene.add_child(e)
	e.global_position = Vector3(2, 1.0, 34)
	await create_timer(12.0).timeout
	check(not BQSafeZone.contains(e.global_position, 1.0), "an enemy that walks in leaves HQ (now %.1f m from centre)" % Vector2(e.global_position.x, e.global_position.z - 38.0).length())
	check(player.get("health") == hp0, "the hero at HQ took no damage (%s -> %s)" % [hp0, player.get("health")])
	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
