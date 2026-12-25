extends SceneTree
## Central Park lake paddle boats (BQPaddleRide) through the tap-to-board button.
##   godot --headless --path . -s tests/paddle_ride_test.gd
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("ok    " if c else "FAIL  ") + m)
	if not c: fails += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	var player := current_scene.get_node("Player") as CharacterBody3D
	var ci = player.get_node("CityInteract")
	var aura := player.get_node_or_null("HeroAura")
	if aura != null and aura.has_method("finish_arrival"): aura.finish_arrival()
	for i in 30: await process_frame
	var pr = ci.get_node_or_null("PaddleRide")
	ok(pr != null, "paddle boat rides are set up under CityInteract")
	if pr == null:
		quit(1); return
	pr._collect()
	ok(pr.boats.size() == 4, "4 paddle boats on the lake (%d)" % pr.boats.size())
	var lake_c: Vector3 = BQLandlyBatch3.PARK_C + (BQLandlyBatch3.LAKE_PARTS[0][0] as Vector3)
	ok(BQPaddleRide.on_lake(lake_c.x, lake_c.z) and not BQPaddleRide.on_lake(lake_c.x, lake_c.z + 40.0), "lake shape: centre is water, 40 m south is grass")
	if pr.boats.is_empty():
		quit(1); return
	var boat: Node3D = pr.boats[0]["node"]
	var bank: Vector3 = BQPaddleRide.shore_point(boat.global_position)
	ok(not BQPaddleRide.on_lake(bank.x, bank.z), "the bank point is on the grass")
	player.global_position = bank + Vector3(0, 0.6, 0)
	for i in 20: await physics_frame
	bank = BQPaddleRide.shore_point(boat.global_position)   # the boat kept circling; stand by it again
	player.global_position = bank + Vector3(0, 0.6, 0)
	player.velocity = Vector3.ZERO
	for i in 2: await physics_frame
	var cand := {}
	for c in ci.board_button.all_candidates(player.global_position):
		if String(c.get("label", "")) == "PADDLE BOAT" and c["node"] == boat: cand = c
	ok(not cand.is_empty(), "on the bank: a PADDLE BOAT button (hero %s, boat %s, cands %s)" % [str(player.global_position.round()), str(boat.global_position.round()), str(ci.board_button.all_candidates(player.global_position).map(func(c): return c.get("label", "")))])
	if not cand.is_empty():
		pr.board(cand, player, ci)
		for i in 3: await process_frame
		ok(pr.is_riding() and player.get("in_vehicle") == true, "hero is in the paddle boat")
		ok(not (boat.get_child(2) as Node3D).visible, "the left rider stepped off for the hero")
		ok(player.global_position.distance_to(boat.global_transform * BQPaddleRide.SEAT) < 0.3, "hero sits on the left seat")
		ok(BQPaddleRide.on_lake(boat.global_position.x, boat.global_position.z), "boat is on the water at the bank")
		ok(not ci.board_button.button.visible and pr.pill.visible, "board button hidden, GET OUT pill shown")
		# pedal ahead for 6 s, steering a little: must stay on the lake the whole time
		var p0 := boat.global_position
		var off := 0
		for i in 360:
			pr.drive(1.0 / 60.0, 1.0, 0.4)
			if not BQPaddleRide.on_lake(boat.global_position.x, boat.global_position.z): off += 1
		ok(boat.global_position.distance_to(p0) > 2.0, "pedalling moves the boat (%.1f m)" % boat.global_position.distance_to(p0))
		ok(off == 0, "the boat never leaves the lake (%d frames off)" % off)
		# circling movers must not move it while pedalled
		pr.speed = 0.0   # let go of the pedals
		var p1 := boat.global_position
		for i in 20: await process_frame
		ok(boat.global_position.distance_to(p1) < 0.3, "the lake loop leaves a pedalled boat alone")
		pr.get_out()
		for i in 5: await physics_frame
		ok(not pr.is_riding() and player.get("in_vehicle") == false, "GET OUT -> off the boat")
		ok(not BQPaddleRide.on_lake(player.global_position.x, player.global_position.z) and player.global_position.y < 3.0, "hero is on the bank at %s" % str(player.global_position.round()))
		ok((boat.get_child(2) as Node3D).visible and String(pr.boats[0]["mover"]["fn"]) == "paddle", "the rider is back and the boat circles again")
	print("PADDLE RIDES: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
