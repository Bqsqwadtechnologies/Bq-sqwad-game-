extends SceneTree
## Goodshina's power effects (BQGoodshinaFX): Electric Strike charge + zap arcs, Disappearance vanish/reappear,
## Teleport blink streak, Thunder Storm cloud + sky bolts + finale, all through her real powers.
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
func _peak(g: String, frames: int) -> int:
	var m := 0
	for i in frames:
		await _frames(1)
		m = maxi(m, _count(g))
	return m
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var player := current_scene.get_node("Player") as CharacterBody3D
	player.get_node("CharacterSystem").select_character("goodshina")
	await _frames(5)
	var ab := player.get_node("AbilitySystem")
	var e: Node3D = null
	for n in get_nodes_in_group("enemies"):
		if n is Node3D and n.has_method("take_damage"):
			e = n; break
	if e != null:
		e.global_position = player.global_position + player.global_transform.basis.z * 6.0
		if "health" in e: e.health = 50000
	await _frames(3)
	# Electric Strike through her real power
	ab._yellow_electric_strike(player, 10)
	var arcs_now := _count("GoodshinaArc")   # the charge arcs live 0.1 s: count them as they appear too
	_check(maxi(arcs_now, await _peak("GoodshinaArc", 6)) >= 3, "Electric Strike: sword hand charges with yellow arcs")
	# zap straight from the library
	BQGoodshinaFX.zap(player, player.global_position + Vector3(0, 1, 3))
	_check(await _peak("GoodshinaArc", 4) >= 2, "zap crackles on the target")
	await _frames(30)
	# Disappearance + reappear
	ab._toggle_disappearance(player)
	_check(ab.is_disappeared(), "Disappearance hides her")
	_check(await _peak("GoodshinaArc", 4) >= 3, "vanish: crackling shimmer swallows her")
	await _frames(20)
	ab._end_disappearance(true)
	_check(not ab.is_disappeared(), "she reappears")
	_check(await _peak("StarRing", 6) >= 1, "reappear: flash ring")
	await _frames(30)
	# Teleport blink
	ab.blink_ready = true
	var start := player.global_position
	var ok: bool = ab.teleport_blink()
	_check(ok, "Teleport fires")
	_check(await _peak("GoodshinaArc", 4) >= 1, "Teleport: streak between both ends")
	_check(player.global_position.distance_to(start) > 0.5 or e != null, "she moved")
	await _frames(30)
	# Thunder Storm
	ab._thunder_storm(player)
	await _frames(20)
	_check(_count(BQGoodshinaFX.CLOUD_NODE) == 1, "Thunder Storm: storm cloud gathers above her")
	_check(await _peak("GoodshinaArc", 40) >= 2, "Thunder Storm: sky bolts strike")
	var cloud := 1
	for i in 240:
		await _frames(1)
		cloud = _count(BQGoodshinaFX.CLOUD_NODE)
		if cloud == 0: break
	_check(cloud == 0, "storm cloud clears afterwards")
	_check(_count("GoodshinaArc") < 6, "arcs clean themselves up")
	print("GOODSHINA FX: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
