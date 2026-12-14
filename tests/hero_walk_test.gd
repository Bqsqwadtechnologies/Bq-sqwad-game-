extends SceneTree
## HEROES WALK LIKE PEOPLE: each hero's walk/run clip is measured from its skeleton, the right gait is
## picked for the speed, the clip plays at the speed that keeps feet planted, no jump pose on small bumps.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var level := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	for i in 20: await process_frame
	var p = level.get_node("Player")
	var cs = p.get_node("CharacterSystem")
	for id in ["ziking", "star", "ella", "ep", "goodshina"]:
		cs.select_character(id)
		for i in 8: await process_frame
		var pres = p.get_node("CharacterPresentation")
		var w: float = pres.clip_speed["walk"]
		var r: float = pres.clip_speed["run"]
		print("  %s: walk clip %.2f m/s, run clip %.2f m/s" % [id, w, r])
		_check(w > 0.6 and r > w, "%s: walk and run speeds measured from the skeleton" % id)
		_check(pres.gait_for_speed(w) == "walk" and pres.gait_for_speed(r * 1.2) == "run" and pres.gait_for_speed(0.0) == "idle", "%s: walks slow, runs fast, stands still" % id)
	var pres2 = p.get_node("CharacterPresentation")
	p.velocity = Vector3(pres2.clip_speed["run"], 0, 0)
	for i in 3: await process_frame
	var sc: float = pres2.animation_player.speed_scale
	_check(absf(sc - 1.0) < 0.35, "running at the clip's speed plays it at normal speed (%.2f)" % sc)
	_check(p.acceleration < 40.0, "hero builds up speed (not shoved)")
	print("HERO WALK: %d failures" % failures)
	quit(1 if failures > 0 else 0)
