extends SceneTree
## ONLINE POWER EFFECTS: a friend's power draws its effect on their hero on my screen, light and phone-safe
## (throttled, range-limited, no effect for plain punches/shots).
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _count(n: Node) -> int:
	var c := 1
	for k in n.get_children():
		c += _count(k)
	return c

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var R = load("res://scripts/remote_player.gd")
	check(R.fx_kind("Star Nova", "star") == "star_nova", "Star Nova -> nova effect")
	check(R.fx_kind("Disappearance", "goodshina") == "gs_vanish", "Disappearance -> vanish effect")
	check(R.fx_kind("Electric Surge", "ep") == "ep_surge", "Electric Surge -> surge effect")
	check(R.fx_kind("Punch", "ziking") == "" and R.fx_kind("Fire", "ella") == "", "punches and gunshots draw nothing extra")
	check(R.fx_kind("Command Shockwave", "ziking") == "burst", "other powers -> hero-colour burst")
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	var cam := Camera3D.new()
	scene.add_child(cam)
	cam.current = true
	var rp: Node3D = R.new()
	rp.hero = "star"
	scene.add_child(rp)
	rp.global_position = Vector3(0, 0, -6)
	await process_frame
	var kinds := ["Energy Burst", "Star Nova", "Enhanced Speed", "Hand Energy", "Speed Burst", "Electric Surge",
		"Blade Shot", "Yellow Electric Strike", "Disappearance", "Reappear", "Teleport", "Command Shockwave"]
	for k in kinds:
		rp._fx_next = 0.0
		var before := _count(scene)
		rp.play_action(k)
		await process_frame
		check(_count(scene) > before, "%s draws an effect" % k)
	rp._fx_next = 0.0
	rp.play_action("Star Nova")
	var b2 := _count(scene)
	rp.play_action("Star Nova")
	check(_count(scene) == b2, "second effect within 0.25 s is skipped (phone-safe)")
	rp._fx_next = 0.0
	rp.global_position = Vector3(0, 0, -200)
	var b3 := _count(scene)
	rp.play_action("Star Nova")
	check(_count(scene) == b3, "friend 200 m away: no effect drawn")
	for i in 90:
		await process_frame
	print("REMOTE POWER FX: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
