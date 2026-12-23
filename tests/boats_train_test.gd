extends SceneTree
## Marina boats (BQBoatRide) and the sky-train (BQMonorailRide) through the tap-to-board button.
##   godot --headless --path . -s tests/boats_train_test.gd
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
	var heli := current_scene.find_child("EllaHelicopter", true, false)
	if heli != null: heli.queue_free()
	var aura := player.get_node_or_null("HeroAura")
	if aura != null and aura.has_method("finish_arrival"): aura.finish_arrival()
	for i in 30: await process_frame
	var bb = ci.board_button
	var br = ci.get_node("BoatRide")
	var mr = ci.get_node("MonorailRide")
	br._collect()
	ok(br.boats.size() >= 10, "marina boats are boardable (%d)" % br.boats.size())
	# --- boat
	var b0: Node3D = br.boats[0]["node"]
	var bp: Vector3 = br.board_point({"node": b0})
	player.global_position = bp + Vector3(4.0, 0.6, 0.0)
	player.velocity = Vector3.ZERO
	for i in 10: await physics_frame
	bb._scan_t = 0.0
	await process_frame
	await process_frame
	ok(String(bb.cand.get("kind", "")) == "ship" and bb.button.visible, "on the quay: button says %s (%s)" % [bb.cand.get("label", "-"), bb.cand.get("kind", "-")])
	if bb.cand.get("kind", "") == "ship":
		bb.tap()
		for i in 1200:
			await physics_frame
			if br.is_riding(): break
	ok(br.is_riding(), "tap -> hero walks down the pontoon and takes the wheel")
	if br.is_riding():
		var boat: Node3D = br.riding["node"]
		ok(player.global_position.distance_to(boat.global_position) < 2.5, "  hero stands on deck")
		var p0 := boat.global_position
		for i in 120:
			br.drive(1.0 / 60.0, 1.0, 0.3)
		ok(boat.global_position.distance_to(p0) > 4.0, "  full ahead: the boat sails (%.1f m)" % boat.global_position.distance_to(p0))
		ok(BQBoatRide.is_water(boat.global_position.x, boat.global_position.z, 0.0), "  still on the water")
		await process_frame
		ok(br.pill.visible and not bb.button.visible, "  GO ASHORE pill on top, board button hidden")
		br.go_ashore()
		await physics_frame
		ok(not br.is_riding() and not BQBoatRide.is_water(player.global_position.x, player.global_position.z, 0.0), "  GO ASHORE -> back on dry land")
	ok(not BQBoatRide.is_water(-100.0, -300.0) and BQBoatRide.is_water(-200.0, -300.0), "water test: quay land vs harbour")
	# --- sky-train
	for i in 20: await physics_frame
	var base := BQMonorailRide.base_point(BQPhotoDistricts.STATIONS[0], 1.0)
	player.global_position = base + Vector3(-8.0, 0.6, 1.0)
	player.velocity = Vector3.ZERO
	for i in 10: await physics_frame
	bb._scan_t = 0.0
	await process_frame
	await process_frame
	var has_train := false
	for c in bb.all_candidates(player.global_position):
		if c["kind"] == "train": has_train = true
	ok(has_train, "near the station: a TAKE THE TRAIN button")
	var cand := {}
	for c in mr.board_candidates(player.global_position, 24.0):
		cand = c; break
	mr.board(cand, player, ci)
	ok(mr.state == "waiting" and player.global_position.y > BQPhotoDistricts.RAIL_Y, "lift up: waiting on the platform")
	# force the train to this station: step the shared clock by searching a time when it dwells here
	var found := false
	var t0 := BQPhotoDistricts.shared_time()
	for k in 2000:
		if BQMonorailRide.stopped_at(BQPhotoDistricts.train_x_at(t0 + k * 0.5), mr.station_x): found = true; break
	ok(found, "the timetable stops at the station")
	mr.state = "riding"
	mr.offset = Vector3(-12.4, 0.75, 0)
	player.set_physics_process(false)
	await process_frame
	var train: Node3D = current_scene.find_child("LandlyPhotoDistricts", true, false).train
	ok(player.global_position.distance_to(train.global_position + mr.offset) < 1.0, "riding: hero moves with the train")
	mr.station_x = BQPhotoDistricts.STATIONS[1]
	mr.leave()
	await physics_frame
	ok(mr.state == "" and player.global_position.y < 3.0 and absf(player.global_position.x - (BQPhotoDistricts.STATIONS[1] + 14.0)) < 3.0, "GET OFF -> lift down to the street at DOWNTOWN")
	print("BOATS + TRAIN: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
