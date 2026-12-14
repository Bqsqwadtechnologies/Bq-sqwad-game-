extends SceneTree
## Live Landly City (docs/LANDLY_LIVE_CITY.md): device-clock day/night, photo districts, map, sounds.
var failures := 0
func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("FAIL  ", msg)
	else:
		print("ok    ", msg)

func _initialize() -> void:
	var level := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	for i in 15:
		await process_frame
	var dn: BQDayNight = level.get_node_or_null("DayNight")
	check(dn != null, "day/night system is in the city")
	if dn != null:
		# real clock by default
		var now := Time.get_unix_time_from_system()
		check(absf(dn.current_hour() - BQDayNight.game_hour_at(now)) < 0.05, "time follows the shared city clock (same for every player)")
		var nights := 0
		for i in 480:
			if BQDayNight.phase_for(BQDayNight.game_hour_at(i * 6.0)) == "night": nights += 1
		check(nights > 100 and nights < 140, "one part night for three parts light (%d/480)" % nights)
		check(absf(BQDayNight.game_hour_at(1000.0) - BQDayNight.game_hour_at(1000.0 + 2880.0)) < 0.001, "a city day lasts 48 real minutes")
		await process_frame
		check(dn.clock_label != null and dn.clock_label.text.contains(":"), "the city clock shows on screen (%s)" % (dn.clock_label.text if dn.clock_label else ""))
		dn.set_forced_hour(9.0)
		check(dn.phase == "morning" and dn.night < 0.1, "9:00 is morning daylight")
		check((level.get_node("Sun") as DirectionalLight3D).light_energy > 1.2, "morning sun is bright")
		dn.set_forced_hour(14.0)
		check(dn.phase == "afternoon", "14:00 is afternoon")
		dn.set_forced_hour(18.5)
		check(dn.phase == "evening", "18:30 is evening")
		dn.set_forced_hour(23.0)
		check(dn.phase == "night" and dn.night > 0.9, "23:00 is night")
		var hl := level.get_node("Player").get_node_or_null("HeroNightLight") as OmniLight3D
		check(hl != null and hl.visible and hl.light_energy > 1.0, "hero has a light at night so the player is not lost")
		dn.set_forced_hour(12.0)
		check(hl != null and not hl.visible, "hero light is off in daytime")
		level.set_night_mode(true)
		dn.forced_hour = -1.0
		dn.refresh()
		check(dn.is_night(), "Settings Night Mode forces night")
		level.set_night_mode(false)
	await _more_checks(level)
	await _atrium_checks(level)
	_sound_checks(level)
	await _flyover_checks(level)
	print("RESULT: %d failure(s)" % failures)
	quit(failures)

## Districts / sound / map checks are appended here as each part is pushed.
func _more_checks(level: Node) -> void:
	var d: BQPhotoDistricts = level.get_node_or_null("LandlyCity/LandlyPhotoDistricts")
	check(d != null, "photo districts are built")
	if d == null:
		return
	# photo 1: monorail boulevard
	check("boulevard" in d.built_places, "Monorail Boulevard (photo 1) is built")
	check(d.train != null, "monorail train exists")
	var x0 := BQPhotoDistricts.train_x_at(100.0)
	var x1 := BQPhotoDistricts.train_x_at(130.0)
	check(absf(x1 - x0) > 1.0 or absf(BQPhotoDistricts.train_x_at(160.0) - x0) > 1.0, "monorail train moves along its timetable")
	check(BQPhotoDistricts.train_x_at(12345.0) == BQPhotoDistricts.train_x_at(12345.0 + BQPhotoDistricts.train_cycle()), "train position is the same for every player (shared clock)")
	check(d.buses.size() == 3, "3 Landly City electric buses drive the boulevard")
	check(d.riders.size() == 6, "6 cyclists ride the boulevard")
	var p0: Vector3 = (d.riders[0]["node"] as Node3D).position
	await process_frame
	for i in 30:
		await process_frame
	check((d.riders[0]["node"] as Node3D).position.distance_to(p0) > 0.01, "cyclists are moving")
	# photo 4 + 5
	check("cafe_row" in d.built_places and d.get_node_or_null("CafeRow") != null, "Café Row (photo 4) is built")
	check(d.get_node("CafeRow").find_children("LivePerson_*", "", true, false).size() >= 10, "Café Row has people sitting, chatting and walking")
	check("gate" in d.built_places, "Welcome Home Gate (photo 5) is built")
	var texts: Array = []
	for l in d.get_node("WelcomeHomeGate").find_children("*", "Label3D", true, false):
		texts.append((l as Label3D).text)
	check("LANDLY CITY" in texts, "LANDLY CITY letters stand on the Welcome Home arch (correct spelling)")
	# photo 3
	check("grand_arch" in d.built_places and "heritage_hall" in d.built_places and "waterfront" in d.built_places, "Grand Arch, Heritage Hall and Waterfront (photo 3) are built")
	check(d.boats.size() == 3, "3 boats sail on the waterfront")
	var bp: Vector3 = (d.boats[0]["node"] as Node3D).position
	for i in 20:
		await process_frame
	check((d.boats[0]["node"] as Node3D).position.distance_to(bp) > 0.001, "boats are moving")
	# photos 6, 7, 8
	check("college_towers" in d.built_places, "glass towers beside Landly College (photo 6) are built")
	check("villas" in d.built_places and d.get_node("VillaLife").find_children("LivePerson_*", "", true, false).size() >= 9, "villas have pool life: loungers, sunbathers, families (photo 7)")
	check("landly_auto" in d.built_places and d.turntables.size() == 4, "Landly Auto showroom with 4 supercars on turntables (photo 8)")
	var r0: float = d.turntables[0].rotation.y
	for i in 10:
		await process_frame
	check(d.turntables[0].rotation.y != r0, "showroom turntables rotate")
	# airfield (photo 1 background)
	check("airfield" in d.built_places and d.helicopters.size() == 2 and d.jet != null, "Landly Airfield with 2 helicopters and the BQ jet")
	var pad: Vector3 = d.helicopters[0]["pad"]
	check((BQPhotoDistricts.heli_state(5.0, pad, 0.0)[0] as Vector3).distance_to(pad) < 0.1, "helicopter waits on its pad")
	check((BQPhotoDistricts.heli_state(60.0, pad, 0.0)[0] as Vector3).y > 30.0, "helicopter flies over the city")
	check((BQPhotoDistricts.jet_state(80.0)[0] as Vector3).y > 50.0 and (BQPhotoDistricts.jet_state(10.0)[0] as Vector3).y < 1.0, "jet takes off, flies and lands on a shared timetable")
	var prev: Vector3 = BQPhotoDistricts.jet_state(0.0)[0]
	var max_jump := 0.0
	for i in range(1, 1600):
		var q: Vector3 = BQPhotoDistricts.jet_state(i * 0.1)[0]
		max_jump = maxf(max_jump, q.distance_to(prev))
		prev = q
	var hp: Vector3 = BQPhotoDistricts.heli_state(0.0, pad, 0.0)[0]
	var hj := 0.0
	for i in range(1, 1200):
		var q: Vector3 = BQPhotoDistricts.heli_state(i * 0.1, pad, 0.0)[0]
		hj = maxf(hj, q.distance_to(hp))
		hp = q
	check(hj < 2.0, "helicopter path is smooth (max step %.1f m)" % hj)
	check(max_jump < 6.0, "jet path is smooth, no teleports (max step %.1f m)" % max_jump)

## Photo 2: walk-in Landly College atrium
func _atrium_checks(level: Node) -> void:
	var at := level.get_node_or_null("CollegeAtrium") as BQCollegeAtrium
	check(at != null, "Landly College atrium (photo 2) is built")
	if at == null:
		return
	check(at.people.size() >= 14, "atrium has students walking, sitting and chatting (%d)" % at.people.size())
	var ci: Node = null
	for n in level.get_children():
		if n.has_method("enter_atrium"):
			ci = n
	if ci == null:
		for n in level.find_children("*", "", true, false):
			if n.has_method("enter_atrium"):
				ci = n
				break
	check(ci != null, "city interaction knows ENTER COLLEGE")
	if ci == null:
		return
	var player := level.get_node("Player") as Node3D
	await ci.enter_atrium()
	check(at.is_inside(player.global_position), "ENTER COLLEGE puts the hero inside the atrium")
	for i in 30:
		await physics_frame
	check(at.is_inside(player.global_position) and player.global_position.y > at.INSIDE.y - 1.0, "hero stands on the atrium floor (does not fall through)")
	await ci.leave_atrium()
	check(player.global_position.distance_to(at.street_exit_point()) < 3.0, "LEAVE COLLEGE returns the hero to the college doors")

## Location sounds
func _sound_checks(level: Node) -> void:
	var snd := level.get_node_or_null("LandlyCity/LandlyCitySounds") as BQCitySounds
	check(snd != null, "Landly City location sounds are set up")
	if snd == null:
		return
	for n in ["Traffic", "CafeChatter", "Waterfront", "LandlyAutoNeon", "VillaBirds", "CollegeMurmur",
			"TransitTraffic", "DailyMartCrowd", "AvenueShoppers", "FinancialTraffic", "CasinoNeon", "PoliceRadio",
			"HospitalSiren", "LibraryFountain", "AirportJets", "PortGulls", "PortHorn", "BeachWaves", "BoardwalkCrowd", "CliffSea"]:
		check(snd.players.has(n), "sound at %s" % n)
	check(snd.players.has("MonorailHum") and (snd.players["MonorailHum"] as Node).get_parent().name.begins_with("Monorail"), "monorail hum rides on the train")
	var dn := level.get_node("DayNight") as BQDayNight
	dn.set_forced_hour(23.0)
	snd._process(0.0)
	var night_vol := snd.crickets.volume_db
	dn.set_forced_hour(10.0)
	snd._process(0.0)
	check(night_vol > snd.crickets.volume_db + 20.0, "crickets at night, quiet in the day")
	check(snd.birds[0].volume_db > -20.0, "birds sing at the villas in the day")

## Moving camera (city flyover)
func _flyover_checks(level: Node) -> void:
	check(not BQCityFlyover.should_play() or DisplayServer.get_name() != "headless", "flyover is skipped in headless test runs")
	var player := level.get_node("Player") as Node3D
	var pc := player.get_node("CameraRig/Camera3D") as Camera3D
	var fly := BQCityFlyover.new()
	level.add_child(fly)
	fly.start(player)
	await process_frame
	var p0 := fly.cam.global_position
	for i in 30:
		await process_frame
	check(fly.cam.global_position.distance_to(p0) > 0.05, "flyover camera moves over the city")
	fly.finish()
	await process_frame
	check(pc.current, "after the flyover the normal follow camera is back")
