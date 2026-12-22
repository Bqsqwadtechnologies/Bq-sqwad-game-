extends SceneTree
## OWNER RULE (22 Dec): BQ Coins buy ONLY vehicles (cars, helicopters, jet, yacht) and the 2 starter weapons per
## hero. Agents, guards, heroes and every other weapon are BQ CREDITS only (credits = revenue).
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gs := get_root().get_node("BQGameState")
	var c0 := int(gs.credits); var k0 := int(gs.bq_coins)
	var owned0: Array[String] = gs.owned_items.duplicate()
	var rent0: Dictionary = gs.rentals.duplicate()
	var ep0: Array = gs.ep_owned.duplicate()
	var ammo0: Dictionary = gs.ep_ammo.duplicate()
	check(BQPriceList.coins("heli_bq") == 1500 and BQPriceList.coins("superyacht") == 7500, "helicopter 1500 coins, superyacht 7500 coins")
	check(BQPriceList.coins("hero_ep") == -1, "heroes stay credits-only")
	for id in ["escort", "close_protection", "elite_detail", "tactical_team", "hire_guard_2games", "hire_convoy_5games", "hire_agent_bomber", "hire_agent_sniper"]:
		check(BQPriceList.coins(id) == -1, "%s is BQ Credits only" % id)
	# 2 starter weapons per priced hero, everything else credits
	check(BQPriceList.coins("w_pulse_pistol") > 0 and BQPriceList.coins("w_arc_smg") > 0, "Ella's 2 starter guns take coins")
	check(BQPriceList.coins("w_rail_carbine") == -1 and BQPriceList.coins("w_nano_sniper") == -1, "Ella's better guns are credits only")
	check(BQPriceList.coins("gun_volt_pistol") > 0 and BQPriceList.coins("gun_twin_arc") > 0, "EP's 2 starter guns take coins")
	check(BQPriceList.coins("gun_storm_minigun") == -1 and BQPriceList.coins("shared_bq_sniper") == -1, "expensive guns are credits only")
	# a live override can't open coins on an agent
	BQPriceList.set_override("hire_agent_sniper", {"price_coins": 10})
	check(BQPriceList.coins("hire_agent_sniper") == -1, "a price override can't make an agent coin-buyable")
	BQPriceList.set_override("hire_agent_sniper", {})
	var heli := BQEllaCatalog.get_item("heli_bq")
	check(int(heli.get("price_coins", -1)) == 1500, "catalogue item carries the coin price")
	gs.credits = 0
	gs.bq_coins = 100
	var r: Dictionary = gs.buy_store_item("heli_bq", "coins")
	check(not r["ok"] and r["reason"] == "not_enough_coins", "not enough coins is refused")
	gs.bq_coins = 2000
	r = gs.buy_store_item("heli_bq", "coins")
	check(r["ok"] and int(gs.bq_coins) == 500 and int(gs.credits) == 0, "helicopter paid with 1500 BQ Coins, credits untouched")
	gs.bq_coins = 50000
	gs.credits = 0
	r = gs.buy_store_item("escort", "coins")
	check(not r["ok"] and int(gs.bq_coins) == 50000, "guard contract refuses coins")
	r = gs.hire_agent("hire_agent_sniper", "coins")
	check(not r.get("ok", false) and r.get("reason", "") == "credits_only" and int(gs.bq_coins) == 50000, "sniper agent refuses coins")
	gs.owned_items.erase("w_rail_carbine")
	r = gs.buy_store_item("w_rail_carbine", "coins")
	check(not r["ok"] and r["reason"] == "credits_only", "Rail Carbine refuses coins")
	gs.owned_items.erase("w_pulse_pistol")
	r = gs.buy_store_item("w_pulse_pistol", "coins")
	check(r["ok"] and int(gs.bq_coins) == 50000 - 1250, "Pulse Pistol bought with 1250 coins")
	gs.ep_owned.erase("gun_volt_pistol")
	var k1 := int(gs.bq_coins)
	r = gs.ep_buy_gun("gun_volt_pistol", "coins")
	check(r["ok"] and int(gs.bq_coins) == k1 - 1250 and gs.ep_owns("gun_volt_pistol"), "EP Volt Pistol bought with coins")
	r = gs.ep_buy_gun("gun_storm_minigun", "coins")
	check(not r["ok"] and r["reason"] == "credits_only", "EP Storm Minigun refuses coins")
	# store UI
	var store: Node = (load("res://scripts/ella_store.gd") as GDScript).new()
	get_root().add_child(store)
	await process_frame
	store.select("superyacht")
	check(store.coin_button != null and store.coin_button.visible and store.coin_button.text.contains("7500"), "Ella's store shows ◎ COINS for the yacht")
	store.select("escort")
	check(not store.coin_button.visible, "no coin button on guard contracts")
	store.select("w_nano_sniper")
	check(not store.coin_button.visible, "no coin button on an expensive gun")
	store.queue_free()
	var ag: Node = (load("res://scripts/bq_agents_store.gd") as GDScript).new()
	get_root().add_child(ag)
	await process_frame
	check(ag.find_child("HireCoinsButton", true, false) == null, "agents page has no coin button")
	ag.queue_free()
	gs.credits = c0; gs.bq_coins = k0
	gs.owned_items = owned0; gs.rentals = rent0
	gs.ep_owned = ep0; gs.ep_ammo = ammo0
	gs.bodyguard_count = 0; gs.bodyguard_seconds_left = 0.0
	gs.save_profile()
	print("COIN RULE: %d failure(s)" % failures)
	quit(failures)
