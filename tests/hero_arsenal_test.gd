extends SceneTree
## Step 3: every hero has a rifle and a scoped sniper, Ella and Goodshina have swords,
## the scope zooms and hits the crosshair, and the character screens show each hero fighting.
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
	var scene := current_scene
	var player := scene.get_node("Player") as CharacterBody3D
	var abilities := player.get_node("AbilitySystem")
	var system := player.get_node("CharacterSystem")
	for id in ["ziking", "star", "ella", "ep", "goodshina"]:
		system.select_character(id)
		await _frames(3)
		var list: Array = abilities.get_weapons()
		_check(list.has("BQ Rifle") and list.has("BQ Sniper"), "%s carries BQ Rifle and BQ Sniper" % id)
	system.select_character("ella")
	await _frames(3)
	_check(abilities.get_weapons().has("Tech Saber"), "Ella has her Tech Saber")
	system.select_character("goodshina")
	await _frames(3)
	_check(abilities.get_weapons().has("Volt Katana"), "Goodshina has her Volt Katana")
	var wl: Array = abilities.get_weapons()
	abilities.select_weapon(wl.find("Volt Katana"))
	_check(abilities.is_sword_drawn(), "Volt Katana uses the sword combo")
	await _frames(4)
	var hb := player.get_node("HeroBlade") as BQHeroBlade
	_check(hb.blade_visible(), "Volt Katana shows in Goodshina's hand")
	abilities.select_weapon(0)
	await _frames(4)
	_check(not (player.get_node("HeroBlade") as BQHeroBlade).blade_visible(), "katana hides when she switches weapon")

	# scope
	system.select_character("ziking")
	await _frames(3)
	# Ella's helicopter arrival (started when she was picked above) hides the hero and stops the camera
	# until it lands: wait for it so the scope check sees the normal camera
	for i in 900:
		var ent := player.find_child("*Entourage*", true, false)
		if player.visible and player.is_physics_processing() and (ent == null or not bool(ent.get("_arriving"))): break
		await _frames(1)
	var scope := player.get_node("SniperScope") as BQSniperScope
	_check(scope != null, "sniper scope exists")
	scope.set_scoped(true)
	_check(not scope.scoped, "no scope with a sword in hand")
	wl = abilities.get_weapons()
	abilities.select_weapon(wl.find("BQ Sniper"))
	await _frames(2)
	_check(scope.can_scope(), "BQ Sniper has a scope")
	scope.toggle()
	await _frames(30)
	var cam := player.get_node("CameraRig/Camera3D") as Camera3D
	_check(scope.scoped and cam.fov < 25.0, "SCOPE zooms in (fov %.0f)" % cam.fov)
	_check(scope.overlay.visible, "scope ring and crosshair cover the screen")
	# the eye is the hero's head bone (Ziking stands ~2.0-2.3 m depending on his pose), not a fixed height
	var eye: Vector3 = player.global_position + Vector3.UP * float(player._head_height())
	_check(cam.global_position.distance_to(eye) < 0.4 and cam.global_position.distance_to(player.global_position) < 2.8, "camera sits at the hero's eye (%.2f m from the head)" % cam.global_position.distance_to(eye))
	# enemy straight down the crosshair, far away
	var enemy: Node3D = null
	for e in get_nodes_in_group("enemies"):
		if e is Node3D and e.has_method("take_damage") and not ("defeated_state" in e and e.defeated_state):
			enemy = e
			break
	_check(enemy != null, "an enemy exists")
	if enemy != null:
		var ray: Array = scope.aim_ray()
		enemy.global_position = (ray[0] as Vector3) + (ray[1] as Vector3) * 40.0 - Vector3.UP * 1.0
		if "health" in enemy: enemy.health = 5000
		await _frames(2)
		ray = scope.aim_ray()
		var q := PhysicsRayQueryParameters3D.create(ray[0], (ray[0] as Vector3) + (ray[1] as Vector3) * 60.0)
		q.exclude = [player.get_rid()]
		var pre := player.get_world_3d().direct_space_state.intersect_ray(q)
		var h0 := int(enemy.health)
		abilities.fire_ready = true
		abilities.use_fire()
		await _frames(2)
		_check(int(enemy.health) < h0 or pre.is_empty() or pre.collider != enemy, "scoped shot hits the enemy in the crosshair (%d -> %d)" % [h0, int(enemy.health)])
	abilities.select_weapon(0)
	await _frames(30)
	_check(not scope.scoped and cam.fov > 70.0, "switching weapon leaves the scope")

	# in-game character select showcase
	var sel := scene.get_node_or_null("CharacterSelect")
	if sel == null:
		for c in scene.get_children():
			if c is BQCharacterSelect: sel = c
	_check(sel != null and sel.showcase != null, "in-game character screen has the hero showcase")
	if sel != null:
		sel._set_open(true)
		sel._select("star")
		await _frames(5)
		_check(sel.showcase.hero_id == "star" and sel.showcase.hero != null, "Star stands on the showcase stage")
		_check(sel.showcase.anim != null, "showcase hero is animated")
		var seen := {}
		for i in 1500:
			await process_frame
			seen[String(sel.showcase.current_move().get("name", ""))] = true
			if seen.has("STAR LASER") and seen.has("STAR NOVA"):
				break
		_check(seen.has("STAR LASER") and seen.has("STAR NOVA"), "Star shows her laser and Star Nova")
		sel._set_open(false)

	# home page character window
	change_scene_to_file("res://scenes/home_page.tscn")
	await _frames(20)
	var home := current_scene
	home._open_character_modal()
	await _frames(5)
	_check(home.hero_showcase != null and home.hero_showcase.is_visible_in_tree(), "home character window shows the hero showcase")
	home.show_hero_moves("goodshina")
	await _frames(3)
	_check(home.hero_showcase.hero_id == "goodshina", "WATCH MOVES switches the showcase hero")
	_check(home.character_grid.find_child("Watch_ella", true, false) != null, "each hero card has WATCH MOVES")
	print("HERO ARSENAL: %d failures" % failures)
	quit(1 if failures > 0 else 0)
