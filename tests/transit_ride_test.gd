extends SceneTree
## Airliner flights + freight-train rides (BQTransitRide) through the tap-to-board button.
##   godot --headless --path . -s tests/transit_ride_test.gd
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
	var bb = ci.board_button
	var tr = ci.get_node_or_null("TransitRide")
	ok(tr != null, "transit rides are set up under CityInteract")
	if tr == null:
		quit(1); return
	# clock rules
	ok(BQTransitRide.plane_boarding(5.0) and not BQTransitRide.plane_boarding(60.0), "airliner boards only at its holding point")
	ok(BQTransitRide.plane_on_ground(190.0) and not BQTransitRide.plane_on_ground(100.0), "you can only get off on the ground")
	# --- airport gate
	var gp: Vector3 = BQTransitRide.gate_point(1)
	player.global_position = gp + Vector3(-3.0, 0.6, 0.0)
	player.velocity = Vector3.ZERO
	for i in 10: await physics_frame
	var air := {}
	for c in bb.all_candidates(player.global_position):
		if c["kind"] == "plane" and String(c.get("label", "")) == "BOARD FLIGHT": air = c
	ok(not air.is_empty(), "at gate 2: a BOARD FLIGHT button")
	if not air.is_empty():
		tr.board(air, player, ci)
		ok(tr.state == "gate_wait" and tr.gate == 1, "boarded the jet bridge, waiting for the plane")
		tr.state = "flying"; tr._hold(true); player.visible = false
		for i in 6: await process_frame
		var plane: Node3D = tr._batch3().get("airliner")
		ok(plane != null and player.global_position.distance_to(plane.global_position + Vector3.UP * 2.0) < 0.5, "flying: the hero moves with the airliner")
		ok(not bb.button.visible and tr.pill.visible, "board button hidden, ride pill shown")
		tr.leave()
		await physics_frame
		ok(tr.state == "" and player.visible and Vector2(player.global_position.x - gp.x, player.global_position.z - gp.z).length() < 3.0, "GET OFF -> back at gate 2")
	# --- freight train
	for i in 10: await physics_frame
	var trains: Array = tr._trains()
	ok(trains.size() == 3, "3 freight trains found (%d)" % trains.size())
	if trains.size() > 0:
		var t0: Node3D = trains[0]
		var side: Vector3 = t0.global_position + BQTransitRide.FREIGHT_ROOF + Vector3(0, 0, 2.6)
		player.global_position = Vector3(side.x, 0.7, side.z + 1.0)
		player.velocity = Vector3.ZERO
		await physics_frame
		var fr := {}
		for c in tr.board_candidates(player.global_position, 24.0):
			if c.get("ride", "") == "freight": fr = c
		ok(not fr.is_empty(), "beside a freight train: HOP ON FREIGHT")
		if not fr.is_empty():
			tr.board(fr, player, ci)
			var p0: Vector3 = player.global_position
			for i in 40: await process_frame
			var tn: Node3D = tr.train
			ok(tr.state == "freight" and player.global_position.distance_to(tn.global_position + BQTransitRide.FREIGHT_ROOF) < 0.5, "riding on the wagon roof")
			ok(player.global_position.distance_to(p0) > 0.5, "the train carries the hero along (%.1f m)" % player.global_position.distance_to(p0))
			tr._pill_tap()
			await physics_frame
			ok(tr.state == "" and player.global_position.y < 2.0, "JUMP OFF -> beside the track")
	print("TRANSIT RIDES: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
