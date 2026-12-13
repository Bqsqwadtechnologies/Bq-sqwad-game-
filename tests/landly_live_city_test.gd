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
		var t := Time.get_time_dict_from_system()
		check(absf(dn.current_hour() - (float(t.hour) + float(t.minute) / 60.0)) < 0.2, "time follows the device clock")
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
	_more_checks(level)
	print("RESULT: %d failure(s)" % failures)
	quit(failures)

## Districts / sound / map checks are appended here as each part is pushed.
func _more_checks(_level: Node) -> void:
	pass
