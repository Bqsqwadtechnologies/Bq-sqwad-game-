extends SceneTree
## PHONE-HANG PROFILE of a live tier match (25 Dec). Loads the real city, starts tier N, runs the match with the
## clock sped up (Engine.time_scale) and every SAMPLE game-seconds prints: nodes, enemies alive, enemies dead
## but not freed, frame CPU ms (process + physics), and which top-level children of the scene grew most.
##   godot --headless --path . -s tools/ai/profile_tier.gd -- <tier> <game_minutes> <time_scale>
## Look for: node count that only ever goes up (leak), enemies over ~40, frame CPU over ~25 ms.
## NOTE: the run unlocks the tier in the local save (user://) — delete the app_userdata folder before running tests.
const SAMPLE := 30.0

func _initialize() -> void:
	_run.call_deferred()

func _count(n: Node) -> int:
	var c := 1
	for k in n.get_children():
		c += _count(k)
	return c

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var tier := int(a[0]) if a.size() > 0 else 48
	var minutes := float(a[1]) if a.size() > 1 else 6.0
	var ts := float(a[2]) if a.size() > 2 else 4.0
	var bo := get_root().get_node("BQOnline")
	var gs := get_root().get_node("BQGameState")
	bo.live_tier = tier
	bo.tier50_seat = {"arena": 1, "team": 0, "code": "T%d-1" % tier, "role": "escort"}
	if not ("tier_%d" % tier) in gs.unlocked_features:
		gs.unlocked_features.append("tier_%d" % tier)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 45: await process_frame
	var m := current_scene.get_node_or_null("Tier%dMission" % tier)
	if m == null:
		print("no mission for tier %d" % tier); quit(1); return
	var pl := current_scene.get_node_or_null("Player")
	if pl != null and "max_health" in pl:
		pl.set("max_health", 1e9); pl.set("health", 1e9)   # stay alive the whole match
	var base := {}
	for c in current_scene.get_children(): base[String(c.name)] = _count(c)
	Engine.time_scale = ts
	var next := SAMPLE
	var worst := 0.0
	var acc := 0.0
	var frames := 0
	var spikes := 0
	var t0 := Time.get_ticks_msec()
	print("tier %d  start nodes %d" % [tier, _count(current_scene)])
	while true:
		await process_frame
		var cpu := (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		worst = maxf(worst, cpu); acc += cpu; frames += 1
		if cpu > 50.0: spikes += 1
		if pl != null and "health" in pl: pl.set("health", 1e9)
		var el := float(m.elapsed()) if m.has_method("elapsed") else (Time.get_ticks_msec() - t0) * 0.001 * ts
		if el >= next or el >= minutes * 60.0 or not is_instance_valid(m):
			var alive := 0
			var dead := 0
			for e in get_nodes_in_group("enemies"):
				if not is_instance_valid(e): continue
				if e.get("defeated_state") == true: dead += 1
				else: alive += 1
			var grow := []
			for c in current_scene.get_children():
				var d := _count(c) - int(base.get(String(c.name), 0))
				if absi(d) >= 20: grow.append("%s%+d" % [c.name, d])
			print("t=%4ds nodes=%6d foes=%3d dead=%3d cpu avg %.1f ms worst %.1f >50ms:%d  %s" % [int(el), _count(current_scene), alive, dead, acc / maxf(1, frames), worst, spikes, " ".join(grow)])
			worst = 0.0; acc = 0.0; frames = 0; spikes = 0
			next += SAMPLE
			if el >= minutes * 60.0 or not is_instance_valid(m):
				break
	Engine.time_scale = 1.0
	quit(0)
