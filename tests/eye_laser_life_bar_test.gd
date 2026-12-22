extends SceneTree
## Star's eye laser (two straight beams, one per eye, burning) + life bars above every fighter's head.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var player := current_scene.get_node("Player") as CharacterBody3D
	player.get_node("CharacterSystem").select_character("star")
	await _frames(5)
	var kit := player.get_node("StarKit") as BQStarKit
	var lb := root.get_node("/root/BQOverheadHealth")
	lb.refresh_now()
	await _frames(2)
	var foe: Node3D = null
	for e in get_nodes_in_group("enemies"):
		if e is Node3D and e.has_method("take_damage") and "health" in e:
			foe = e; break
	_check(lb.bar_for(player) != null, "hero has a life bar above the head")
	_check(foe != null and lb.bar_for(foe) != null, "enemy has a life bar above the head")
	_check(lb.bar_for(player) != null and lb.bar_for(player).position.y > 1.8, "hero bar sits above the head")
	if foe == null:
		_finish(); return
	foe.global_position = player.global_position + player.global_transform.basis.z * 6.0
	foe.health = 4000; foe.max_health = 4000
	# damage is % of life (BQDamage): give it a high mission-tier life so the burn can be watched without it dying
	foe.set_meta("tier_health", 80.0)
	lb.refresh_now()
	await _frames(3)
	var f0: float = lb.fill_for(foe)
	_check(f0 > 0.99, "enemy bar starts full (%.2f)" % f0)
	var targets: Array = kit.fire_laser()
	_check(targets.has(foe), "laser locks onto the enemy")
	await _frames(4)
	var eyes: Array = kit._eye_positions()
	_check(eyes.size() == 2 and (eyes[0] as Vector3).distance_to(eyes[1]) > 0.03, "laser comes from two eyes (left and right)")
	_check((eyes[0] as Vector3).y > player.global_position.y + 1.3, "beams start at eye height, not the hand")
	_check(kit._beams.size() >= 2, "two straight beams on one target (%d)" % kit._beams.size())
	var lights := 0
	for b in kit._beams:
		if (b["light"] as Light3D).visible: lights += 1
	_check(lights <= (kit._beams.size() + 1) / 2, "one light per pair of beams (phone-friendly)")
	var hp1: int = foe.health
	await _frames(30)
	_check(foe.health < hp1, "beam burns the enemy (%d -> %d)" % [hp1, foe.health])
	_check(kit.is_burning(foe) and foe.get_node_or_null("StarBurn") != null, "enemy catches fire")
	await _frames(3)
	_check(lb.fill_for(foe) < f0, "enemy life bar goes down (%.3f)" % lb.fill_for(foe))
	kit.stop_laser()
	var hp2: int = foe.health
	await _frames(70)
	_check(foe.health < hp2, "enemy keeps burning after the beam stops (%d -> %d)" % [hp2, foe.health])
	await _frames(120)
	_check(not kit.is_burning(foe) and foe.get_node_or_null("StarBurn") == null, "fire goes out after a moment")
	_check(not kit.laser_active and kit._beams.is_empty(), "beams are cleaned up")
	var php: int = player.health
	if player.has_method("take_damage"):
		player.take_damage(maxi(1, player.max_health / 4))
		await _frames(3)
		_check(lb.fill_for(player) < 0.99 and player.health < php, "hero life bar goes down when hit")
	_finish()

func _finish() -> void:
	print("EYE LASER + LIFE BARS: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
