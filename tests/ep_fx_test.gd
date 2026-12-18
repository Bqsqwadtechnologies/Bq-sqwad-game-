extends SceneTree
## EP's power effects: Blade Storm launch arcs + electric blade trails, Speed Burst streaks that last
## while SPEED runs and end with it, Electric Surge dome + rings + sky bolts, all cleaned up on hero switch.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()
func _count(g: String) -> int:
	var n := 0
	for c in get_nodes_in_group(g):
		if is_instance_valid(c) and not c.is_queued_for_deletion(): n += 1
	return n
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var player := current_scene.get_node("Player") as CharacterBody3D
	player.get_node("CharacterSystem").select_character("ep")
	await _frames(5)
	var ab := player.get_node("AbilitySystem")
	var kit = ab.ep_kit()
	_check(kit != null, "EP kit present")
	var st = root.get_node_or_null("/root/GameState")
	for id in ["power_blade_storm", "power_surge"]:
		if kit.has_method("grant"): kit.grant(id)
		elif st != null and st.has_method("ep_grant"): st.ep_grant(id)
	var e: Node3D = null
	for n in get_nodes_in_group("enemies"):
		if n is Node3D and n.has_method("take_damage"):
			e = n; break
	if e != null:
		e.global_position = player.global_position + player.global_transform.basis.z * 6.0
		if "health" in e: e.health = 5000
	await _frames(3)
	# Electric Surge FX straight from the effect library (store ownership is tested elsewhere)
	BQEPFX.surge(player, 9.0, [e] if e != null else [])
	var dome := 0
	var arcs := 0
	var rings := 0
	for i in 25:
		await _frames(1)
		dome = maxi(dome, _count("EPSurgeDome"))
		arcs = maxi(arcs, _count("EPArc"))
		rings = maxi(rings, _count("StarRing"))
	_check(dome == 1, "Electric Surge throws an energy dome")
	_check(arcs >= 6, "Electric Surge crackles with lightning arcs (peak %d)" % arcs)
	_check(rings >= 3, "Electric Surge sends shock rings across the ground (peak %d)" % rings)
	await _frames(90)
	_check(_count("EPSurgeDome") == 0 and _count("EPArc") == 0, "surge effects clean themselves up")
	# Blade Storm launch
	BQEPFX.blade_storm(player, player.global_position + Vector3.UP * 1.3, player.global_transform.basis.z)
	await _frames(2)
	_check(_count("EPArc") >= 3 and _count("StarFlare") >= 1, "Blade Storm launch flashes the hand with arcs")
	var b = kit.spawn_blade(player.global_position + Vector3.UP * 1.3, player.global_transform.basis.z, e, 10)
	await _frames(2)
	_check(b != null and b.get_node_or_null("EPBladeTrail") != null, "each thrown blade carries an electric trail")
	await _frames(60)
	# Speed Burst
	ab.start_speed_mode("Speed Burst")
	await _frames(3)
	_check(BQEPFX.speed_on(player), "Speed Burst lights EP's feet and hips with electric streaks")
	var seen_arc := 0
	for i in 20:
		await _frames(1)
		seen_arc = maxi(seen_arc, _count("EPArc"))
	_check(seen_arc >= 1, "arcs crackle off EP while he runs")
	ab.speed_mode_timer = 0.01
	await _frames(6)
	_check(not BQEPFX.speed_on(player), "streaks end when super speed ends")
	ab.start_speed_mode("Speed Burst")
	await _frames(3)
	player.get_node("CharacterSystem").select_character("star")
	await _frames(4)
	_check(not BQEPFX.speed_on(player), "switching hero clears EP's effects")
	print("ep_fx_test: %d failures" % failures)
	quit(1 if failures > 0 else 0)
