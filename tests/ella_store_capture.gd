extends SceneTree
## Screenshots of Ella's STORE, armed guards, convoy, helicopter and island trip in Landly City.
## xvfb-run godot --path . --rendering-driver opengl3 --script res://tests/ella_store_capture.gd -- /tmp/store_shots
var out_dir := "/tmp/store_shots"
var level: Node
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	level = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	_run.call_deferred()
func _shot(n: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])
	print("SHOT ", n)
func _wait_until(cond: Callable, max_s: float) -> void:
	var t := 0.0
	while t < max_s and not cond.call():
		await create_timer(0.1).timeout
		t += 0.1
func _run() -> void:
	await create_timer(1.5).timeout
	var state := root.get_node("BQGameState")
	state.credits = 20000
	state.bodyguard_count = 0
	state.bodyguard_seconds_left = 0.0
	state.rentals = {}
	state.owned_items.clear()
	var player := level.find_child("Player", true, false) as CharacterBody3D
	player.get_node("CharacterSystem").select_character("ella")
	await create_timer(7.5).timeout
	var ent = player.get_node("EllaEntourage")
	var ops = ent.get_node("EllaOps")
	var store = ops.get_node("EllaStore")
	for pair in [["security", "tactical_team"], ["convoy", "convoy_5"], ["air", "heli_stealth"], ["air", "private_jet"], ["sea", "superyacht"], ["weapons", "w_rail_carbine"]]:
		store.open(pair[0])
		store.select(pair[1])
		await create_timer(0.6).timeout
		await _shot("store_%s" % pair[1])
	store.select("tactical_team")
	store.open("security"); store.select("tactical_team"); store.buy_selected()
	store.close()
	await create_timer(5.0).timeout
	await _shot("guards_formation")
	# an attacker comes for Ella
	var enemy := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate() as Node3D
	level.add_child(enemy)
	enemy.global_position = player.global_position + player.global_transform.basis.z * 9.0 + Vector3(0, 0.5, 0)
	enemy.set("origin", enemy.global_position)
	enemy.set("target", player)
	enemy._report_hit()
	await create_timer(1.0).timeout
	await _shot("guards_engage")
	if is_instance_valid(enemy):
		enemy.queue_free()
	store.open("convoy"); store.select("convoy_3"); store.buy_selected(); store.close()
	await _wait_until(func(): return ops.convoy_state == "parked" and is_instance_valid(ops.ella_car) and ops.ella_car.door_open, 25.0)
	await create_timer(0.6).timeout
	player.global_position = ops.ella_car.door_point() + Vector3(0, 0.1, 0) - ops.ella_car.global_transform.basis.z * 2.0
	await create_timer(0.5).timeout
	await _shot("convoy_door_open")
	ops.do_context_action()
	ops.execute_command("take me to the HQ")
	await create_timer(4.0).timeout
	await _shot("convoy_driving")
	await _wait_until(func(): return ops.convoy_state == "parked", 40.0)
	store.open("air"); store.select("heli_bq"); store.buy_selected(); store.close()
	await _wait_until(func(): return ops.heli_state == "landed", 20.0)
	player.global_position = ops.heli.global_position + Vector3(5, 0.2, -4)
	await create_timer(0.4).timeout
	await _shot("helicopter_landed")
	state.buy_store_item("private_jet")
	state.buy_store_item("superyacht")
	ops.execute_command("jet trip")
	await create_timer(1.0).timeout
	await _shot("airstrip_jet")
	ops.execute_command("take me to my yacht")
	await create_timer(1.5).timeout
	await _shot("yacht_deck")
	ops.execute_command("return to the city")
	ops.toggle_comms()
	await create_timer(0.5).timeout
	await _shot("comms_panel")
	state.credits = 0; state.bodyguard_count = 0; state.bodyguard_seconds_left = 0.0; state.rentals = {}; state.owned_items.clear(); state.save_profile()
	print("STORE CAPTURE DONE")
	quit(0)
