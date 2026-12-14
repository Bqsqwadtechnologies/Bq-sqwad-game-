extends SceneTree
## ZIKING STORE: graded swords with their own skills, powers, guns, clothes and glasses.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

func _enemies_near(player: Node3D, n: int, dist := 3.0) -> Array:
	var out: Array = []
	var i := 0
	for e in get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not (e is Node3D) or not e.has_method("take_damage"):
			continue
		if "defeated_state" in e and e.defeated_state:
			continue
		var fwd: Vector3 = player.global_transform.basis.z
		(e as Node3D).global_position = player.global_position + fwd * dist + player.global_transform.basis.x * (i - n / 2.0) * 0.8
		if "health" in e: e.health = 5000
		out.append(e)
		i += 1
		if out.size() >= n: break
	return out

var _saved_profile = null

func _run() -> void:
	var state := root.get_node("/root/BQGameState")
	# keep the player's real save untouched: back it up now, put it back at the end
	if FileAccess.file_exists(state.SAVE_PATH):
		_saved_profile = FileAccess.get_file_as_string(state.SAVE_PATH)
	state.zk_owned.clear(); state.zk_equipped.clear()
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var scene := current_scene
	var player := scene.get_node("Player") as CharacterBody3D
	player.get_node("CharacterSystem").select_character("ziking")
	await _frames(5)
	var kit := player.get_node("ZikingKit") as BQZikingKit
	var abilities := player.get_node("AbilitySystem")
	_check(kit != null and kit.store != null, "Ziking's kit and store exist")
	_check(kit.store_button.visible and kit.store_button.text == "ZIKING STORE", "ZIKING STORE button shows for Ziking")

	# catalogue: swords lined up weakest to strongest by grade, each with its own skill
	var swords := BQZikingCatalog.SWORDS
	_check(swords.size() >= 8, "at least 8 swords (%d)" % swords.size())
	var ok_order := true
	var skills := {}
	for i in range(1, swords.size()):
		if BQZikingCatalog.grade_rank(swords[i]["grade"]) < BQZikingCatalog.grade_rank(swords[i - 1]["grade"]) or int(swords[i]["damage"]) < int(swords[i - 1]["damage"]):
			ok_order = false
	for s in swords: skills[s["skill"]] = true
	_check(ok_order, "swords go up by grade and damage")
	_check(skills.size() == swords.size(), "every sword has its own skill")
	_check(BQZikingCatalog.GRADES.has(swords[-1]["grade"]) and swords[-1]["grade"] == "SSS", "top sword is grade SSS")
	_check(BQZikingCatalog.CLOTHES.size() >= 5 and BQZikingCatalog.GLASSES.size() >= 5, "clothes and glasses on sale")
	var priced := 0
	for list in [BQZikingCatalog.SWORDS, BQZikingCatalog.POWERS, BQZikingCatalog.GUNS, BQZikingCatalog.CLOTHES, BQZikingCatalog.GLASSES]:
		for it in list:
			if int(it["cost"]) > 0: priced += 1
	_check(priced == 0, "no prices set yet (owner adds them later)")

	# store UI
	kit.open_store()
	await process_frame
	var store := kit.store as BQZikingStore
	_check(store.is_open() and store.current_tab == "SWORDS", "store opens on SWORDS")
	await process_frame
	_check(store.grid.get_child_count() == swords.size(), "every sword has a card")
	_check(store.status_text(swords[0]) == "EQUIPPED", "Ash Steel Sword is equipped from the start")
	_check(store.status_text(swords[1]) == "PRICE SOON", "unpriced swords say PRICE SOON")
	for t in BQZikingCatalog.TABS:
		store.show_tab(t)
		await process_frame
		_check(store.grid.get_child_count() == BQZikingCatalog.list_for_tab(t).size(), "%s tab lists everything" % t)

	# get + equip a new sword: it becomes Ziking's sword in hand, with its own stats
	_check(store.buy_or_equip("sword_thunder_fang"), "take Thunder Fang")
	await process_frame
	_check(state.zk_equipped_id("sword") == "sword_thunder_fang", "Thunder Fang equipped")
	_check(abilities.get_weapons().has("Thunder Fang") and not abilities.get_weapons().has("Ash Steel Sword"), "weapon wheel carries the equipped sword")
	_check(int(abilities.weapon_stats("Thunder Fang")["damage"]) == 62, "Thunder Fang has its own damage")
	_check(kit.skill_name() == "CHAIN LIGHTNING", "SKILL is the sword's own: Chain Lightning")
	store.close()

	# sword model takes the sword's colours
	var model: Node3D = player.get_node("CharacterPresentation").imported_model
	var hand := model.find_child("Ziking_Sword_Hand", true, false) as MeshInstance3D if model != null else null
	if hand != null:
		var m := hand.get_surface_override_material(2) as StandardMaterial3D
		_check(m != null and m.albedo_color.is_equal_approx(swords[4]["glow"]), "sword glow recoloured for Thunder Fang")
	else:
		_check(false, "sword model found")

	# chain lightning hits several enemies
	player.global_position = Vector3(0, 1, -60)
	await _frames(3)
	var foes := _enemies_near(player, 3, 4.0)
	await _frames(3)
	var hit: Array = kit.use_skill()
	_check(foes.size() > 0 and hit.size() >= mini(3, foes.size()), "Chain Lightning jumps across enemies (%d hit of %d)" % [hit.size(), foes.size()])
	_check(kit.skill_seconds_left() > 0.0, "SKILL goes on cooldown")
	_check(kit.use_skill().is_empty(), "SKILL can't be spammed during cooldown")

	# every sword skill kind runs and hits an enemy in front
	for s in swords:
		state.zk_get_item(String(s["id"]))
		state.zk_equip(String(s["id"]))
		kit._skill_ready_at = 0
		player.global_position = Vector3(0, 1, -60)
		player.rotation = Vector3.ZERO
		await _frames(2)
		var f := _enemies_near(player, 1, 3.0)
		await _frames(2)
		var h: Array = kit.use_skill()
		await _frames(2)
		_check(f.is_empty() or h.size() >= 1, "%s: %s hits (%s)" % [s["name"], s["skill"], s["skill_kind"]])

	# powers: POWER with none equipped opens the store on POWERS
	kit.use_power()
	await process_frame
	_check(store.is_open() and store.current_tab == "POWERS", "POWER with nothing equipped opens POWERS")
	store.close()
	store.buy_or_equip("power_mind_lock")
	_check(kit.power_name() == "MIND LOCK", "Mind Lock equipped on POWER")
	player.global_position = Vector3(0, 1, -60)
	await _frames(2)
	_enemies_near(player, 5, 5.0)
	await _frames(2)
	var locked: Array = await kit.use_power()
	_check(locked.size() >= 1 and locked.size() <= 4, "Mind Lock freezes up to 4 enemies (%d)" % locked.size())
	_check(locked.is_empty() or float(locked[0].control_time_remaining) > 0.0, "locked enemies are controlled")

	# aura: passive damage reduction
	_check(is_equal_approx(kit.damage_taken_multiplier(), 1.0), "no aura yet")
	state.zk_get_item("power_commanders_aura")
	_check(is_equal_approx(kit.damage_taken_multiplier(), 0.75), "Commander's Aura: 25% less damage")

	# guns join the wheel
	state.zk_get_item("gun_royal_rail")
	_check(abilities.get_weapons().has("Royal Rail Cannon"), "bought gun joins the weapon wheel")

	# clothes + glasses appear on the model
	state.zk_get_item("cloth_bq_cape")
	state.zk_get_item("glasses_aviator")
	await _frames(2)
	model = player.get_node("CharacterPresentation").imported_model
	var gear := model.find_child(BQZikingKit.GEAR_NODE, true, false) if model != null else null
	_check(gear != null and gear.find_child("cloth_bq_cape", true, false) != null, "BQ Royal Cape is worn")
	_check(gear != null and gear.find_child("glasses_aviator", true, false) != null, "Aviator shades are worn")
	state.zk_equip("glasses_none")
	await _frames(1)
	gear = model.find_child(BQZikingKit.GEAR_NODE, true, false)
	_check(gear != null and gear.find_child("glasses_aviator", true, false) == null, "glasses come off")

	# other heroes don't see Ziking's store or gear
	player.get_node("CharacterSystem").select_character("ep")
	await _frames(3)
	_check(not kit.store_button.visible, "ZIKING STORE hidden for other heroes")

	# saved and loaded
	state.save_profile()
	state.zk_owned.clear(); state.zk_equipped.clear()
	state.load_profile()
	_check(state.zk_owns("sword_thunder_fang") and state.zk_equipped_id("cloth") == "cloth_bq_cape", "Ziking's items survive save + load")

	if _saved_profile != null:
		var f := FileAccess.open(state.SAVE_PATH, FileAccess.WRITE)
		f.store_string(_saved_profile); f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(state.SAVE_PATH))
	print("ZIKING STORE: %d failures" % failures)
	quit(1 if failures > 0 else 0)
