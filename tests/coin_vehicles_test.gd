extends SceneTree
## BQ Coin for vehicles (owner 22 Dec "make coin very useful, especially vehicles"): cars, helicopters, the
## jet, the yacht and guard contracts carry a price_coins and can be paid in BQ Coins instead of credits.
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
	check(BQPriceList.coins("heli_bq") == 1500 and BQPriceList.coins("superyacht") == 7500, "helicopter 1500 coins, superyacht 7500 coins")
	check(BQPriceList.coins("hero_ep") == -1, "heroes stay credits-only")
	var heli := BQEllaCatalog.get_item("heli_bq")
	check(int(heli.get("price_coins", -1)) == 1500, "catalogue item carries the coin price")
	gs.credits = 0
	gs.bq_coins = 100
	var r: Dictionary = gs.buy_store_item("heli_bq", "coins")
	check(not r["ok"] and r["reason"] == "not_enough_coins", "not enough coins is refused")
	gs.bq_coins = 2000
	r = gs.buy_store_item("heli_bq", "coins")
	check(r["ok"] and int(gs.bq_coins) == 500 and int(gs.credits) == 0, "helicopter paid with 1500 BQ Coins, credits untouched")
	r = gs.buy_store_item("heli_bq", "credits")
	check(not r["ok"], "credits path still checks credits")
	gs.bq_coins = 5000
	var g0: int = int(gs.get_bodyguard_count())
	r = gs.buy_store_item("escort", "coins")
	check(r["ok"] and int(gs.bq_coins) == 5000 - 750 and int(gs.call("get_bodyguard_count")) == g0 + 1, "guard contract paid with 750 coins")
	gs.bq_coins = 3000
	var sn0 := int(gs.hired_agents.get("sniper", 0))
	r = gs.hire_agent("hire_agent_sniper", "coins")
	check(r.get("ok", true) != false and int(gs.bq_coins) == 1000 and int(gs.hired_agents.get("sniper", 0)) > sn0, "sniper agent hired with 2000 BQ Coins")
	gs.hired_agents["sniper"] = sn0
	# store UI
	var store: Node = (load("res://scripts/ella_store.gd") as GDScript).new()
	get_root().add_child(store)
	await process_frame
	if store.has_method("select"):
		store.select("superyacht")
		check(store.coin_button != null and store.coin_button.visible and store.coin_button.text.contains("7500"), "store shows a ◎ COINS button with the coin price")
	store.queue_free()
	gs.credits = c0; gs.bq_coins = k0
	gs.owned_items = owned0; gs.rentals = rent0
	gs.bodyguard_count = 0; gs.bodyguard_seconds_left = 0.0
	gs.save_profile()
	print("COIN VEHICLES: %d failure(s)" % failures)
	quit(failures)
