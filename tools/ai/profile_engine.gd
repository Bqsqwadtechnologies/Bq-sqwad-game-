extends SceneTree
## BASE-CITY ENGINE COST: splits the idle-city frame into process vs physics and A/B-tests the big engine-side
## systems (animation players/trees, skeletons, physics bodies/areas, particles) by pausing each class at once.
##   godot --headless --path . -s tools/ai/profile_engine.gd
const N := 150

func _initialize() -> void:
	_run.call_deferred()

func _walk(n: Node, out: Array) -> void:
	out.append(n)
	for k in n.get_children(): _walk(k, out)

func _avg() -> Vector2:
	var p := 0.0
	var ph := 0.0
	for i in N:
		await process_frame
		p += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		ph += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	return Vector2(p, ph) / N

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 120: await process_frame
	var all: Array = []
	_walk(current_scene, all)
	var cls := {}
	for n in all:
		var c: String = n.get_class()
		cls[c] = int(cls.get(c, 0)) + 1
	var ck := cls.keys()
	ck.sort_custom(func(x, y): return cls[x] > cls[y])
	for c in ck.slice(0, 30): print("  %6d %s" % [cls[c], c])
	print("physics objects 3D: active %d  collision pairs %d  islands %d" % [Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)])
	var tests := {
		"AnimationPlayer": func(n): return n is AnimationPlayer,
		"AnimationTree": func(n): return n is AnimationTree,
		"Skeleton3D": func(n): return n is Skeleton3D,
		"Area3D": func(n): return n is Area3D,
		"CharacterBody3D": func(n): return n is CharacterBody3D,
		"RigidBody3D": func(n): return n is RigidBody3D,
		"Particles": func(n): return n is GPUParticles3D or n is CPUParticles3D,
		"NavAgent": func(n): return n is NavigationAgent3D,
		"Timer": func(n): return n is Timer,
	}
	for r in 2:
		var b := await _avg()
		print("BASE process %.2f physics %.2f" % [b.x, b.y])
		for name in tests:
			var sel: Array = all.filter(func(n): return is_instance_valid(n) and tests[name].call(n))
			if sel.is_empty(): continue
			var modes := []
			for n in sel: modes.append(n.process_mode); n.process_mode = Node.PROCESS_MODE_DISABLED
			var o := await _avg()
			for i in sel.size():
				if is_instance_valid(sel[i]): sel[i].process_mode = modes[i]
			await _avg()
			print("  %-16s x%-5d off -> process %.2f physics %.2f  (save %.2f)" % [name, sel.size(), o.x, o.y, (b.x + b.y) - (o.x + o.y)])
	quit(0)
