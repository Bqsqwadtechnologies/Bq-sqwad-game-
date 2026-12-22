extends SceneTree
## Star's kit: STAR STORE, the vibey aura, the laser she points at opponents (also while diving down),
## the Starfall landing and her swords.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

func _enemies_near(player: Node3D, n: int, dist := 3.0, up := 0.0) -> Array:
	var out: Array = []
	var i := 0
	for e in get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node3D) or not e.has_method("take_damage"):
			continue
		if "defeated_state" in e and e.defeated_state:
			continue
		var fwd: Vector3 = player.global_transform.basis.z
		(e as Node3D).global_position = player.global_position + fwd * dist + player.global_transform.basis.x * (i - n / 2.0) * 1.2 + Vector3.DOWN * up
		if "health" in e: e.health = 50000
		if "max_health" in e: e.max_health = 50000
		out.append(e)
		i += 1
		if out.size() >= n: break
	return out

func _hp(e) -> int:
	return int(e.health) if "health" in e else 0

var _saved_profile = null

func _run() -> void:
	var state := root.get_node("/root/BQGameState")
	if FileAccess.file_exists(state.SAVE_PATH):
		_saved_profile = FileAccess.get_file_as_string(state.SAVE_PATH)
	state.st_owned.clear(); state.st_equipped.clear()
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var scene := current_scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.get_node("CharacterSystem").select_character("star")
	await _frames(5)
	var kit := player.get_node("StarKit") as BQStarKit
	var abilities := player.get_node("AbilitySystem")
	_check(kit != null and kit.store != null, "Star's kit and STAR STORE exist")
	_check(kit.store_button.visible and kit.store_button.text == "STAR STORE", "STAR STORE button shows for Star")

	# aura
	_check(kit.aura_visible(), "Star's aura is on")
	var aura := player.get_node_or_null(BQStarKit.AURA_NODE)
	_check(aura != null and aura.get_node_or_null("AuraFloor") != null and aura.get_node_or_null("AuraShell") != null \
		and aura.get_node_or_null("AuraSparkles") != null and aura.get_node_or_null("AuraOrbit") != null and aura.get_node_or_null("AuraLight") != null,
		"aura has floor rings, body glow, sparkles, orbiting stars and a beating light")
	var e0: float = (aura.get_node("AuraLight") as OmniLight3D).light_energy
	await _frames(12)
	_check(not is_equal_approx(e0, (aura.get_node("AuraLight") as OmniLight3D).light_energy), "aura light pulses")
	state.st_get_item("star_aura_neon_pulse")
	await _frames(2)
	_check(String(kit.equipped_aura()["id"]) == "star_aura_neon_pulse", "Neon Pulse aura equipped")
	_check(kit.speed_multiplier() > 1.05, "Neon Pulse makes Star faster")
	state.st_get_item("star_aura_diamond_storm")
	await _frames(2)
	_check(kit.damage_taken_multiplier() < 0.9, "Diamond Storm cuts damage taken")

	# laser points at the opponent
	var foes := _enemies_near(player, 1, 8.0)
	_check(foes.size() == 1, "an opponent is in front of Star")
	if foes.size() == 1:
		player.rotation.y += 1.4   # look away: the laser still finds the opponent and turns her round
		var hp0 := _hp(foes[0])
		var targets := kit.fire_laser()
		_check(targets.has(foes[0]), "LASER locks onto the opponent")
		_check(kit.laser_active, "laser beam is on")
		await _frames(30)
		_check(_hp(foes[0]) < hp0, "laser burns the opponent (%d -> %d)" % [hp0, _hp(foes[0])])
		var to: Vector3 = (foes[0] as Node3D).global_position - player.global_position
		var fwd := player.global_transform.basis.z
		_check(Vector2(fwd.x, fwd.z).normalized().dot(Vector2(to.x, to.z).normalized()) > 0.95, "Star turns to point at the opponent")
		_check(kit.fire_laser().is_empty(), "laser has a cooldown")
		await _frames(140)
		_check(not kit.laser_active, "laser switches off after its time")

	# dive laser: flying and coming down fires the beam by itself
	abilities._set_flying(true)
	player.global_position += Vector3.UP * 12.0
	await _frames(3)
	foes = _enemies_near(player, 1, 6.0, 11.0)
	var hp1 := _hp(foes[0]) if foes.size() > 0 else 0
	Input.action_press("descend")
	# under a busy CI machine the dive can take more frames: wait for it (up to ~1.5 s) instead of a fixed count
	var dive_fired := false
	for i in 90:
		await physics_frame
		if kit.laser_active and kit.laser_from_dive:
			dive_fired = true
			if foes.size() > 0 and _hp(foes[0]) < hp1:
				break
	_check(dive_fired, "diving down fires the laser at the opponent below")
	_check(foes.size() > 0 and _hp(foes[0]) < hp1, "dive laser hurts the opponent")
	# land
	var near := _enemies_near(player, 1, 2.0, 0.0)
	for i in 200:
		await physics_frame
		if player.is_on_floor() and not abilities.flying:
			break
		if near.size() > 0:
			(near[0] as Node3D).global_position = player.global_position + player.global_transform.basis.z * 2.0
			(near[0] as Node3D).global_position.y = player.global_position.y
	Input.action_release("descend")
	await _frames(3)
	_check(not abilities.flying, "Star lands")
	_check(not kit.laser_active, "dive laser stops after landing")
	# the dive laser may already have finished off that opponent (damage is % of life since BQDamage):
	# put a fresh one next to her for the landing blast
	_enemies_near(player, 1, 2.0, 0.0)
	await _frames(2)
	var hit := kit.starfall_landing()
	_check(hit.size() >= 1, "Starfall landing hits the opponent next to her")

	# swords
	_check(not kit.has_sword(), "Star has no sword until she buys one")
	_check(kit.use_skill().is_empty() and kit.store.is_open(), "SKILL with no sword opens STAR STORE")
	kit.store.close()
	_check(BQStarCatalog.SWORDS.size() >= 6, "STAR STORE sells %d swords" % BQStarCatalog.SWORDS.size())
	var res: Dictionary = state.st_get_item("star_sword_nebula_saber")
	_check(bool(res.get("ok", false)), "Star gets the Nebula Saber")
	await _frames(2)
	_check(abilities.get_weapons().has("Nebula Saber"), "Nebula Saber is on her weapon wheel")
	var list: Array = abilities.get_weapons()
	abilities.select_weapon(list.find("Nebula Saber"))
	await _frames(2)
	_check(abilities.is_sword_drawn(), "Star draws her sword")
	_check(kit.sword_visible(), "sword shows in her hand")
	foes = _enemies_near(player, 1, 2.0)
	if foes.size() > 0:
		var h := _hp(foes[0])
		abilities.use_fire()
		await _frames(2)
		_check(_hp(foes[0]) < h, "FIRE cuts the opponent with the sword")
		await create_timer(0.5).timeout
		var h2 := _hp(foes[0])
		var hs := kit.use_skill()
		_check(hs.has(foes[0]) and _hp(foes[0]) < h2, "SKILL uses Nebula Wave")
	abilities.select_weapon(0)
	await _frames(2)
	_check(not kit.sword_visible(), "sword hides when she switches to Hand Energy")

	# store UI
	kit.open_store()
	await process_frame
	var store := kit.store as BQStarStore
	for t in BQStarCatalog.TABS:
		store.show_tab(t)
		await process_frame
		_check(store.grid.get_child_count() == BQStarCatalog.list_for_tab(t).size(), "%s tab lists everything" % t)
	store.close()

	# other heroes
	player.get_node("CharacterSystem").select_character("ziking")
	await _frames(3)
	_check(not kit.store_button.visible and not kit.aura_visible(), "STAR STORE and aura hidden for other heroes")

	state.save_profile()
	state.st_owned.clear(); state.st_equipped.clear()
	state.load_profile()
	_check(state.st_owns("star_sword_nebula_saber") and state.st_equipped_id("aura") == "star_aura_diamond_storm", "Star's items survive save + load")

	if _saved_profile != null:
		var f := FileAccess.open(state.SAVE_PATH, FileAccess.WRITE)
		f.store_string(_saved_profile); f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(state.SAVE_PATH))
	print("STAR KIT: %d failures" % failures)
	quit(1 if failures > 0 else 0)
