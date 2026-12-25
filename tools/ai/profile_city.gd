extends SceneTree
## BASE-CITY FRAME COST (25 Dec). Loads the real city with no match, lists which scripts tick every frame
## (process / physics) and how many nodes each, then A/B-times turning each top script off (repeated 3x, median),
## so the costly per-frame scripts can be found without the desktop profiler.
##   godot --headless --path . -s tools/ai/profile_city.gd -- [frames_per_sample]
var _n := 120

func _initialize() -> void:
	_run.call_deferred()

func _walk(n: Node, out: Array) -> void:
	out.append(n)
	for k in n.get_children(): _walk(k, out)

func _key(n: Node) -> String:
	var s = n.get_script()
	if s != null and s.resource_path != "": return s.resource_path.get_file()
	return "<" + n.get_class() + ">"

func _cpu_avg() -> float:
	var acc := 0.0
	for i in _n:
		await process_frame
		acc += (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	return acc / _n

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: _n = int(a[0])
	change_scene_to_file("res://scenes/main.tscn")
	for i in 90: await process_frame
	var all: Array = []
	_walk(current_scene, all)
	var groups := {}
	for n in all:
		var p: bool = n.is_processing() or n.is_physics_processing()
		if not p: continue
		var k := _key(n)
		if not groups.has(k): groups[k] = []
		groups[k].append(n)
	var keys := groups.keys()
	keys.sort_custom(func(x, y): return groups[x].size() > groups[y].size())
	print("nodes %d, ticking %d" % [all.size(), keys.reduce(func(s, k): return s + groups[k].size(), 0)])
	for k in keys: print("  %5d  %s" % [groups[k].size(), k])
	# DIRECT TIMING: switch each script's own tick off and call it ourselves inside a usec timer,
	# so every script gets its real cost (no A/B noise). Order of calls stays by tree order.
	var ticks := []
	for k in keys:
		for n in groups[k]:
			ticks.append([n, k, n.is_processing() and n.has_method("_process"), n.is_physics_processing() and n.has_method("_physics_process")])
			n.set_process(false); n.set_physics_process(false)
	var cost := {}
	var total_cpu := 0.0
	for f in _n * 3:
		await physics_frame
		var d := get_root().get_physics_process_delta_time()
		var pd := get_root().get_process_delta_time()
		for t in ticks:
			var n = t[0]
			if not is_instance_valid(n): continue
			var u := Time.get_ticks_usec()
			if t[3]: n._physics_process(d)
			if t[2]: n._process(pd)
			cost[t[1]] = float(cost.get(t[1], 0.0)) + float(Time.get_ticks_usec() - u)
		total_cpu += (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
	var ks := cost.keys()
	ks.sort_custom(func(x, y): return cost[x] > cost[y])
	var sum := 0.0
	for k in ks: sum += cost[k]
	print("SCRIPT TICK COST (ms/frame avg over %d frames): scripts total %.2f ms, engine frame %.2f ms" % [_n * 3, sum / 1000.0 / (_n * 3), total_cpu / (_n * 3)])
	for k in ks: print("  %7.3f  %s" % [cost[k] / 1000.0 / (_n * 3), k])
	quit(0)
