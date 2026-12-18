extends SceneTree
## Star's power effects: Hand Energy bolts + impact, Flight jets on her feet, Enhanced Speed streaks,
## Star Nova blast, and everything cleaned up when she switches hero.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()
func _count(name_part: String) -> int:
	var n := 0
	for c in get_nodes_in_group(name_part):
		if is_instance_valid(c) and not c.is_queued_for_deletion(): n += 1
	return n
func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var player := current_scene.get_node("Player") as CharacterBody3D
	player.get_node("CharacterSystem").select_character("star")
	await _frames(5)
	var ab := player.get_node("AbilitySystem")
	var hands := BQStarFX.hand_positions(player)
	_check(hands.size() == 2 and hands[0].distance_to(hands[1]) > 0.1, "both of Star's hands found on her skeleton")
	# enemy ahead
	var e: Node3D = null
	for n in get_nodes_in_group("enemies"):
		if n is Node3D and n.has_method("take_damage"):
			e = n; break
	if e != null:
		e.global_position = player.global_position + player.global_transform.basis.z * 8.0
		if "health" in e: e.health = 5000
	await _frames(3)
	var h0: int = int(e.health) if e != null and "health" in e else 0
	ab.primary_ready = true
	ab.use_primary()
	await _frames(2)
	_check(_count("StarBolt") == 2, "Hand Energy fires two bolts, one from each hand (got %d)" % _count("StarBolt"))
	_check(_count("StarFlare") >= 2, "both hands flare when she fires")
	if e != null and "health" in e:
		_check(int(e.health) < h0, "Hand Energy damages the enemy (%d -> %d)" % [h0, int(e.health)])
	var seen_sparks := 0
	var seen_ring := 0
	for i in 30:
		await _frames(1)
		seen_sparks = maxi(seen_sparks, _count("StarSparks"))
		seen_ring = maxi(seen_ring, _count("StarRing"))
	_check(seen_sparks >= 2 and seen_ring >= 1, "bolts burst on impact with sparks and a shock ring")
	await _frames(60)
	_check(_count("StarBolt") == 0, "bolts clean up after the hit")
	# flight
	ab.secondary_ready = true
	ab.use_secondary()
	await _frames(3)
	var fl := player.get_node_or_null(BQStarFX.FLIGHT_NODE)
	_check(ab.flying and fl != null, "Flight ON shows her flight effect")
	var jets := 0
	for a in (fl.get_meta("attachments", []) if fl != null else []):
		if a is BoneAttachment3D and String(a.bone_name).begins_with("foot"): jets += 1
	_check(jets == 2, "pink jets are bolted to both feet (%d)" % jets)
	ab.land()
	await _frames(3)
	_check(not BQStarFX.flight_on(player), "landing turns the jets off")
	# speed
	ab.start_speed_mode("Enhanced Speed")
	await _frames(2)
	_check(player.get_node_or_null(BQStarFX.SPEED_NODE) != null, "Enhanced Speed leaves a pink-gold streak")
	# nova
	ab.ultimate_ready = true
	ab.use_ultimate()
	await _frames(25)
	_check(_count("StarNovaShell") == 1, "Star Nova blasts out an energy shell")
	_check(_count("StarRing") >= 3, "Star Nova rolls out shock rings")
	await _frames(120)
	_check(_count("StarNovaShell") == 0, "Star Nova effects clean up")
	# switching hero clears her effects
	ab.secondary_ready = true
	ab.use_secondary()
	await _frames(2)
	player.get_node("CharacterSystem").select_character("ep")
	await _frames(5)
	_check(not BQStarFX.flight_on(player) and player.get_node_or_null(BQStarFX.SPEED_NODE) == null, "switching to EP removes Star's effects")
	print("STAR FX: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
