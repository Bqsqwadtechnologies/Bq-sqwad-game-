extends SceneTree
## GOODSHINA STORE: five power upgrades with five levels each; buying a level is saved and really
## changes her powers (strike, disappearance, blink, thunder storm, agility).
var fails := 0
const SAVE := "user://bq_sqwad_profile.json"
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _initialize() -> void:
	var backup := FileAccess.get_file_as_string(SAVE) if FileAccess.file_exists(SAVE) else ""
	await _run()
	if backup != "":
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("goodshina_store_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)

func _run() -> void:
	await process_frame
	var gs = root.get_node("BQGameState")
	gs.gs_levels = {}
	_check(BQGoodshinaCatalog.UPGRADES.size() == 5, "store has 5 upgrades")
	for u in BQGoodshinaCatalog.UPGRADES:
		for l in range(1, 6):
			_check(BQPriceList.has_entry(BQGoodshinaCatalog.level_id(u["id"], l)), "price list has %s level %d" % [u["id"], l]) if not BQPriceList.has_entry(BQGoodshinaCatalog.level_id(u["id"], l)) else null
	_check(BQPriceList.has_entry("gs_up_storm_5"), "every level is in the price list")
	var packed := load("res://scenes/player.tscn") as PackedScene
	var world := Node3D.new()
	root.add_child(world)
	var player := packed.instantiate() as CharacterBody3D
	world.add_child(player)
	for i in 5: await process_frame
	player.get_node("CharacterSystem").select_character("goodshina")
	for i in 5: await process_frame
	var arsenal = player.get_node("HeroArsenal")
	var store := arsenal.goodshina_store as BQGoodshinaStore
	_check(store != null, "Goodshina has her own store")
	var btn := arsenal.find_child("GoodshinaStoreButton", true, false) as Button
	_check(btn != null and btn.visible, "GOODSHINA STORE button shows for Goodshina")
	btn.pressed.emit()
	await process_frame
	_check(store.is_open() and store.rows.size() == 5, "button opens the store with 5 upgrade rows")
	var ab = player.get_node("AbilitySystem")
	_check(ab.gs_level("gs_up_volt") == 0, "upgrades start at level 0")
	var r: Dictionary = store.buy("gs_up_volt")
	_check(bool(r.get("ok")) and gs.gs_level("gs_up_volt") == 1, "UPGRADE buys level 1 (free while testing)")
	_check((store.rows["gs_up_volt"]["pips"][0] as ColorRect).color == BQGoodshinaStore.ACCENT, "level pip lights up")
	for i in 4: store.buy("gs_up_volt")
	_check(gs.gs_level("gs_up_volt") == 5 and (store.rows["gs_up_volt"]["button"] as Button).disabled, "level 5 is the max and the button locks")
	_check(not bool(gs.gs_upgrade("gs_up_volt").get("ok")), "cannot go past level 5")
	_check(BQGoodshinaCatalog.strike_damage(5) > BQGoodshinaCatalog.strike_damage(0) and BQGoodshinaCatalog.strike_jumps(5) == 5, "strike hits harder and jumps further")
	for i in 3: store.buy("gs_up_vanish")
	ab._toggle_disappearance(player)
	_check(is_equal_approx(ab.disappear_timer, 9.0), "Disappearance level 3 lasts 9 s")
	ab._end_disappearance(false)
	for i in 2: store.buy("gs_up_blink")
	player.global_position = Vector3.ZERO
	await physics_frame
	var start := player.global_position
	ab.blink_ready = true
	ab.teleport_blink()
	var moved := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	_check(moved > 10.0, "Blink level 2 teleports further than 9 m (%.1f m)" % moved)
	store.buy("gs_up_agility")
	_check(is_equal_approx(BQGoodshinaCatalog.speed_multiplier(gs.gs_level("gs_up_agility")), 1.04), "agility level 1 = 4% faster")
	gs.save_profile()
	gs.gs_levels = {}
	gs.load_profile()
	_check(gs.gs_level("gs_up_volt") == 5 and gs.gs_level("gs_up_vanish") == 3 and gs.gs_level("gs_up_blink") == 2, "upgrades are saved and load back")
	store.weapons_button.pressed.emit()
	await process_frame
	_check(not store.is_open(), "HERO WEAPONS leaves for her weapon store")
	store.open()
	store.close_button.pressed.emit()
	_check(not store.is_open(), "CLOSE shuts the store")
	gs.gs_levels = {}
	world.queue_free()
	await process_frame
