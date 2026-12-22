extends SceneTree
## Step 6: one price list drives every shop. Changing a price or switching an item off in the list
## changes the shops without touching game code.
var failures := 0
func _ok(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c: failures += 1
const SAVE := "user://bq_sqwad_profile.json"
func _initialize() -> void:
	var backup := FileAccess.get_file_as_string(SAVE) if FileAccess.file_exists(SAVE) else ""
	await _run()
	# leave the player's save exactly as it was
	if backup != "":
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	elif FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("PRICE LIST: %d failures" % failures)
	quit(1 if failures > 0 else 0)

func _run() -> void:
	await process_frame
	var all := BQPriceList.all_entries()
	_ok(all.size() >= 100, "price list has every item (%d)" % all.size())
	var types := {}
	for e in all:
		types[e["type"]] = true
		_ok(e.has("price_credits") and e.has("price_usd") and e.has("enabled"), "%s has credits, real-money price and on/off" % e["id"]) if not (e.has("price_credits") and e.has("price_usd") and e.has("enabled")) else null
	for t in ["hero", "suit", "weapon", "car", "bodyguard", "boost", "tournament", "credit_pack"]:
		_ok(types.has(t), "list covers %s" % t)
	_ok(BQPriceList.usd("coins_500") > 0.0, "credit pack has a real-money price ($%.2f)" % BQPriceList.usd("coins_500"))
	_ok(BQPriceList.credits("gun_volt_pistol") == 250, "EP Volt Pistol reads 250 from the list")
	# owner edits the list (as the dashboard will later)
	var text := FileAccess.get_file_as_string(BQPriceList.PATH)
	var data: Dictionary = JSON.parse_string(text)
	for e in data["items"]:
		match String(e["id"]):
			"gun_volt_pistol": e["price_credits"] = 333
			"sword_frost_edge": e["price_credits"] = 777
			"star_aura_galaxy_bloom": e["price_credits"] = 450
			"heli_bq": e["price_credits"] = 999
			"escort": e["price_credits"] = 175
			"coins_500": e["price_usd"] = 1.49
			"sword_inferno": e["enabled"] = false
			"w_arc_smg": e["enabled"] = false
	_ok(BQPriceList.load_from_json(JSON.stringify(data)), "edited list loads")
	_ok(int(BQEPCatalog.gun("gun_volt_pistol")["cost"]) == 333, "EP store price follows the list (333)")
	_ok(int(BQZikingCatalog.find("sword_frost_edge")["cost"]) == 777, "Ziking store price follows the list (777)")
	_ok(BQZikingCatalog.price_text(BQZikingCatalog.find("sword_frost_edge")) .to_upper() == "777 CREDITS", "Ziking price label shows 777 credits")
	_ok(int(BQStarCatalog.find("star_aura_galaxy_bloom")["cost"]) == 450, "Star store price follows the list (450)")
	_ok(int(BQEllaCatalog.get_item("heli_bq")["price"]) == 999, "Ella store price follows the list (999)")
	var swords := BQZikingCatalog.list_for_tab("SWORDS").map(func(x): return x["id"])
	_ok(not swords.has("sword_inferno") and swords.has("sword_frost_edge"), "switched-off sword is hidden from Ziking's store")
	var ella_w := BQEllaCatalog.items_in("weapons").map(func(x): return x["id"])
	_ok(not ella_w.has("w_arc_smg") and ella_w.has("w_pulse_pistol"), "switched-off weapon is hidden from Ella's store")
	_ok(BQPriceList.apply({"id": "coins_500", "coins": 500, "price": "$0.99"})["price"] == "$1.49", "credit pack shows the new real-money price")
	# buying charges the list price
	var gs = root.get_node_or_null("BQGameState")
	if gs != null:
		gs.credits = 5000
		var before := int(gs.credits)
		gs.hire_bodyguards("escort")
		_ok(before - int(gs.credits) == 175, "hiring Escort charges the list price (175, paid %d)" % (before - int(gs.credits)))
		gs.credits = 5000
		var r: Dictionary = gs.zk_get_item("sword_frost_edge")
		if not r.is_empty():
			_ok(5000 - int(gs.credits) == 777, "buying Frost Edge charges 777 (paid %d)" % (5000 - int(gs.credits)))
