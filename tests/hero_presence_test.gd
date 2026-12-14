extends SceneTree
## Hero presence ("aura"): every hero has the presence clips, poses play and end when the hero moves,
## long idle settles into a pose, bench sitting, finisher on the last enemy, mission drop by helicopter.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
const CLIPS := ["gun_check", "war_ready", "neck_crack", "drink", "phone_call", "lean", "arms_crossed",
	"power_pose", "look_around", "sit_crossleg", "sit", "hero_landing", "salute", "wave"]
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 30: await process_frame
	var player = current_scene.get_node("Player")
	var pres = player.get_node_or_null("HeroPresence")
	var aura = player.get_node_or_null("HeroAura")
	check(pres != null, "hero presence is on the player")
	var cs = player.get_node("CharacterSystem")
	var m = player.get_node("CharacterPresentation")
	for id in ["ziking", "ep", "goodshina", "star", "ella"]:
		cs.select_character(id)
		for i in 8: await process_frame
		var ap: AnimationPlayer = m.animation_player
		var missing := []
		for c in CLIPS:
			if ap == null or not ap.has_animation(c): missing.append(c)
		check(missing.is_empty(), "%s: has every presence clip %s" % [id, "" if missing.is_empty() else str(missing)])
		check(ap != null and ap.has_animation("lean") and ap.get_animation("lean").loop_mode != Animation.LOOP_NONE, "%s: lean loops" % id)
		pres.hero_id = id
		check(pres.play_pose("phone_call", 5.0), "%s: phone call pose plays" % id)
		check(ap.current_animation == "phone_call", "%s: phone call clip on screen" % id)
		for i in 3: await process_frame
		check(pres.pose == "phone_call", "%s: pose holds while standing" % id)
		player.global_position += Vector3(0.5, 0, 0)
		for i in 3: await process_frame
		check(pres.pose == "", "%s: moving ends the pose" % id)
		check(pres.play_pose("gun_check"), "%s: gun check plays" % id)
		pres.end_pose()
	# long idle
	cs.select_character("ep"); pres.hero_id = "ep"
	for i in 5: await process_frame
	pres.end_pose()
	player.set_physics_process(true)   # Ella's rope arrival may still be holding the player in this quick test
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	player.global_position = Vector3(player.global_position.x, 0.6, player.global_position.z)
	var tf := Time.get_ticks_msec()
	while (not player.is_on_floor() or not player.is_physics_processing()) and Time.get_ticks_msec() - tf < 6000:
		player.set_physics_process(true)
		await physics_frame
	pres.end_pose()
	pres._still = pres.LONG_IDLE_SECONDS - 0.05
	for i in 6: await physics_frame
	await process_frame
	check(pres.pose != "", "standing still settles into a presence pose (%s)" % pres.pose)
	pres.end_pose()
	# bench sit
	var bench := Node3D.new(); bench.name = "TestBench"
	current_scene.add_child(bench)
	var seat := MeshInstance3D.new(); seat.name = "BenchSeat"
	var bm := BoxMesh.new(); bm.size = Vector3(1.8, 0.08, 0.5); seat.mesh = bm
	bench.add_child(seat)
	var back := Node3D.new(); back.name = "BenchBack"; back.position = Vector3(0, 0.3, -0.22)
	bench.add_child(back)
	bench.global_position = player.global_position + Vector3(1.0, 0.45, 0)
	for i in 2: await process_frame
	check(pres.nearest_bench() == seat, "finds the bench next to the hero")
	check(pres.play_pose("sit_crossleg", 20.0), "SIT plays")
	check(pres.seated_on == seat and m.animation_player.current_animation == "sit_crossleg", "sits cross-legged on the bench")
	check(not player.is_physics_processing(), "hero held on the bench")
	pres.end_pose()
	check(player.is_physics_processing() and pres.seated_on == null, "stands up from the bench")
	bench.queue_free()
	for i in 2: await process_frame
	check(pres.play_pose("sit_crossleg", 5.0) and pres.pose == "arms_crossed", "no bench nearby: SIT becomes arms crossed")
	pres.end_pose()
	# finisher
	var n0: int = pres.finishers_played
	pres._on_slow_motion("last enemy")
	await create_timer(0.6).timeout
	check(pres.finishers_played == n0 + 1 and pres.poses_played > 0, "last enemy down: finisher pose")
	pres.end_pose()
	# mission drop
	var d0: int = aura.drops_played
	var center: Vector3 = player.global_position + Vector3(30, 0, 0)
	aura.play_mission_drop(center, "Test Mission")
	check(aura.arriving and aura.drops_played == d0 + 1, "mission drop starts")
	check(current_scene.find_child("DropHelicopter", true, false) != null, "helicopter brings the hero")
	var stages := {}
	var t0 := Time.get_ticks_msec()
	while aura.arriving and Time.get_ticks_msec() - t0 < 8000:
		stages[aura.stage] = true
		await process_frame
	check(stages.has("dropping") and stages.has("landed") and stages.has("ready"), "drop -> landing -> ready (%s)" % ",".join(stages.keys()))
	var flat: float = Vector2(player.global_position.x - center.x, player.global_position.z - center.z).length()
	check(flat > 6.0 and flat < 12.0, "hero lands next to the mission area (%.1f m)" % flat)
	check(player.is_physics_processing(), "control handed back after the drop")
	print("HERO PRESENCE: %d failure(s)" % failures)
	quit(failures)
