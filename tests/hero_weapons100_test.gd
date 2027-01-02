extends SceneTree
## THE 100 HERO WEAPONS: 20 per hero from the owner's catalogue photos, in each hero's store,
## two weapon buttons, every weapon does its job.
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
		if "health" in e: e.health = 100000
		if "max_health" in e: e.max_health = 100000
		out.append(e)
		i += 1
		if out.size() >= n: break
	return out

var _saved_profile = null

func _run() -> void:
	var state := root.get_node("/root/BQGameState")
	if FileAccess.file_exists(state.SAVE_PATH):
		_saved_profile = FileAccess.get_file_as_string(state.SAVE_PATH)
	# no cloud save in this test: the test device's cloud inventory would hand back every weapon
	var cloud := root.get_node_or_null("/root/BQCloud")
	if cloud != null: cloud.set("enabled", false)
	state.ar_owned.clear(); state.ar_equipped.clear()

	# catalogue
	_check(BQArsenalCatalog.ITEMS.size() == 100, "100 weapons in the catalogue")
	var names_ok := true
	var pics_ok := true
	for h in BQArsenalCatalog.HEROES:
		var list := BQArsenalCatalog.for_hero(h)
		if list.size() != 20: names_ok = false
		for it in list:
			if BQArsenalCatalog.icon(it) == null: pics_ok = false
			if String(it["job"]).is_empty(): names_ok = false
	_check(names_ok, "every hero has 20 weapons, each with its job")
	_check(pics_ok, "every weapon has its picture cut from the catalogue photo")
	_check(String(BQArsenalCatalog.find("ar_ziking_01")["name"]) == "Ash Steel Sword" and String(BQArsenalCatalog.find("ar_goodshina_20")["name"]) == "Thunderstorm Greatsword", "names follow the photos (Ziking #1, Goodshina #20)")
	_check(String(BQArsenalCatalog.find("ar_ep_05")["name"]) == "Volt Sword", "EP #5 is the Volt Sword from the list")
	var models_ok := true
	for it in BQArsenalCatalog.ITEMS:
		var m := BQArsenalModels.build(it)
		if m == null or m.find_children("*", "MeshInstance3D", true, false).size() < 2:
			models_ok = false
			print("  thin model: ", it["name"], " ", m.get_child_count())
		m.free()
	_check(models_ok, "every weapon has a 3D model")

	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var player := current_scene.get_node("Player") as CharacterBody3D
	var ar := player.get_node("HeroArsenal") as BQHeroArsenal
	_check(ar != null, "the weapon system is on the hero")
	# the game loads the saved profile with the scene: start the shop checks from the starter weapons only
	state.ar_owned.clear(); state.ar_equipped.clear()
	# Central Park lawn: open ground, so the Portal Gun has room to throw the hero 14 m
	var home := Vector3(36, 1, 40)
	var g := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(36, 60, 40), Vector3(36, -20, 40)))
	if not g.is_empty(): home = (g["position"] as Vector3) + Vector3.UP

	for h in BQArsenalCatalog.HEROES:
		player.get_node("CharacterSystem").select_character(h)
		await _frames(4)
		_check(ar.hero_id() == h, "%s selected" % h)
		_check(String(ar.slot_item(0).get("id", "")) == BQArsenalCatalog.starter_id(h), "%s starts with weapon #1 on W1" % h)
		ar.open_store()
		await process_frame
		var store := ar.store as BQHeroArsenalStore
		_check(store.visible and store.grid.get_child_count() == 20, "%s store shows 20 weapons" % h)
		_check(store.title_label.text.begins_with(String(BQArsenalCatalog.HERO_NAMES[h]).to_upper()), "%s store title" % h)
		# buy every weapon: each one goes on a button at once
		for it in BQArsenalCatalog.for_hero(h):
			if not state.ar_owns(String(it["id"])):
				store.select_item(String(it["id"]))
				store.buy(String(it["id"]))
		var all_owned := true
		for it in BQArsenalCatalog.for_hero(h):
			if not state.ar_owns(String(it["id"])): all_owned = false
		_check(all_owned, "%s: all 20 weapons can be bought" % h)
		_check(String(ar.slot_item(1).get("id", "")) != "", "%s: a bought weapon appears on W2" % h)
		store.close()
		# fire every weapon at enemies
		var worked := 0
		var broken: Array = []
		for it in BQArsenalCatalog.for_hero(h):
			state.ar_equip(String(it["id"]), 0)
			player.global_position = home
			player.velocity = Vector3.ZERO
			player.defeated_state = false
			player.health = player.max_health
			player.get_node("AbilitySystem").invulnerable = true
			var ci := player.get_node_or_null("CityInteract")
			if ci != null and ci.has_method("close_dialog"): ci.close_dialog()
			ar._ready_at = [0, 0]
			ar._invis_until = 0
			var foes := _enemies_near(player, 3, 2.4)
			if foes.is_empty(): print("  no enemies left for ", it["name"])
			var before := 0
			for f in foes: before += int(f.health)
			var hits := ar.use_slot(0)
			await create_timer(1.3).timeout
			var after := 0
			for f in foes:
				if is_instance_valid(f): after += int(f.health)
			var kind := String(it["kind"])
			var ok := false
			match kind:
				"shield": ok = ar.shield_active()
				"buff": ok = ar.damage_multiplier() > 1.0
				"portal": ok = player.global_position.distance_to(home) > 4.0
				"drone": ok = current_scene.find_child("ArsenalBladeDrone", true, false) != null or after < before
				_: ok = after < before or hits.size() > 0
			if ok: worked += 1
			else:
				broken.append(String(it["name"]))
				var modals: Array = []
				for n in get_nodes_in_group("bq_modal"):
					if n is CanvasItem and n.is_visible_in_tree(): modals.append(n.name)
				print("  broken ", it["name"], " busy=", ar._busy(), " modals=", modals, " veh=", player.get("in_vehicle"), " foes=", foes.size(), " hits=", hits.size(), " ", before, "->", after)
		_check(worked == 20, "%s: all 20 weapons do their job (%d)%s" % [h, worked, ("" if broken.is_empty() else " broken: " + str(broken))])
	# the model goes into the hand
	player.get_node("CharacterSystem").select_character("ziking")
	await _frames(4)
	ar._ready_at = [0, 0]
	state.ar_equip("ar_ziking_14", 0)
	ar.use_slot(0)
	await _frames(2)
	_check(ar.hand_model(0) != null, "the weapon shows in the hero's hand while used")

	state.save_profile()
	state.ar_owned.clear(); state.ar_equipped.clear()
	state.load_profile()
	_check(state.ar_owns("ar_star_20") and state.ar_slots("ziking")[0] == "ar_ziking_14", "weapons survive save + load")

	if _saved_profile != null:
		var f := FileAccess.open(state.SAVE_PATH, FileAccess.WRITE)
		f.store_string(_saved_profile); f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(state.SAVE_PATH))
	print("HERO ARSENAL: %d failures" % failures)
	quit(1 if failures > 0 else 0)
