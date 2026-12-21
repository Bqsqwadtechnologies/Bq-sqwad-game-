extends SceneTree
# Owner 21 Dec: Ella hires as many bodyguards as she can pay for. Contracts ADD guards, permanent guards have no
# cap, up to 8 walk with her (3 in live), the rest are reserves that replace a guard who goes down.
var failures: Array[String] = []
func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond: failures.append(msg)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var state := root.get_node("BQGameState")
	state.credits = 100000
	state.bodyguard_count = 0
	state.bodyguard_seconds_left = 0.0
	state.permanent_guards = 0
	state.hired_agents["guards"] = 0
	var world := Node3D.new(); world.name = "World"; root.add_child(world); current_scene = world
	var city := Node3D.new(); city.name = "LandlyCity"; world.add_child(city)
	var floor_body := StaticBody3D.new(); var shape := CollisionShape3D.new(); var box := BoxShape3D.new()
	box.size = Vector3(160, 1, 160); shape.shape = box; shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape); world.add_child(floor_body)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	player.name = "Player"; world.add_child(player)
	await process_frame
	var ent := player.get_node("EllaEntourage")
	player.get_node("CharacterSystem").select_character("ella")
	await create_timer(7.0).timeout
	state.hire_bodyguards("tactical_team")
	state.hire_bodyguards("elite_detail")
	_check(state.get_bodyguard_count() == 10, "two contracts stack: 6 + 4 = 10 guards (%d)" % state.get_bodyguard_count())
	for i in 6:
		state.hire_agent("hire_guard_perm")
	_check(state.permanent_guards == 6, "permanent guards are not capped at 4 (%d)" % state.permanent_guards)
	_check(state.get_bodyguard_count() == 16, "16 guards in total")
	await create_timer(1.0).timeout
	_check(ent.guards.size() == 8, "8 guards walk with Ella on a phone (%d)" % ent.guards.size())
	_check(ent.reserves_left() == 8, "8 reserves wait (%d)" % ent.reserves_left())
	var first: BQEllaGuard = ent.guards[0]
	for k in 40:
		if not first.defeated_state: first.hit_percent(30.0)
	_check(first.defeated_state, "a guard goes down")
	await create_timer(3.5).timeout
	_check(ent.guards[0] != first and is_instance_valid(ent.guards[0]) and not (ent.guards[0] as BQEllaGuard).defeated_state, "a fresh reserve takes his place")
	_check(ent.reserves_left() == 7, "one reserve used (%d left)" % ent.reserves_left())
	var shooting := 0
	for g in ent.guards:
		if is_instance_valid(g) and (g as BQEllaGuard).is_active(): shooting += 1
	_check(shooting == 8, "all 8 on-screen guards are ready to shoot (%d)" % shooting)
	_check(state.is_item_active("security_tactical") == false, "a guard contract can always be bought again")
	# leave the saved profile as other checks expect it
	state.permanent_guards = 0
	state.bodyguard_count = 0
	state.bodyguard_seconds_left = 0.0
	state.hired_agents["guards"] = 0
	state.save_profile()
	print("UNLIMITED GUARDS: %d failure(s)" % failures.size())
	quit(failures.size())
