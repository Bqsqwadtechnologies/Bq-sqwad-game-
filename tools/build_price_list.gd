extends SceneTree
## Writes data/price_list.json from every shop in the game (run once after adding new items):
##   godot --headless -s tools/build_price_list.gd
## Existing entries keep the price / enabled flag already in the file, so hand edits are never lost.
## price_credits = BQ credits (coins), -1 = price coming soon, 0 = free.
## price_usd = real-money price (credit packs, and an optional direct-buy price for anything else).

const OUT := "res://data/price_list.json"
var items: Array = []
var old := {}

func _add(id: String, name: String, type: String, hero: String, credits: int, usd := 0.0, extra := {}) -> void:
	var e := {"id": id, "name": name, "type": type, "hero": hero, "price_credits": credits, "price_usd": usd, "enabled": true}
	if old.has(id):
		for k in ["price_credits", "price_usd", "enabled"]:
			if (old[id] as Dictionary).has(k): e[k] = old[id][k]
	e.merge(extra)
	for x in items:
		if x["id"] == id: return
	items.append(e)

func _initialize() -> void:
	if FileAccess.file_exists(OUT):
		var p = JSON.parse_string(FileAccess.get_file_as_string(OUT))
		if p is Dictionary:
			for e in p.get("items", []): old[String(e["id"])] = e
	# heroes
	for h in [["ziking", "Ziking"], ["ep", "EP"], ["ella", "Ella"], ["goodshina", "Goodshina"], ["star", "Star"]]:
		_add("hero_" + h[0], h[1], "hero", h[0], 0)
	# Ziking
	for l in [[BQZikingCatalog.SWORDS, "weapon"], [BQZikingCatalog.POWERS, "power"], [BQZikingCatalog.GUNS, "weapon"], [BQZikingCatalog.CLOTHES, "suit"], [BQZikingCatalog.GLASSES, "suit"]]:
		for it in l[0]: _add(it["id"], it["name"], l[1], "ziking", int(it.get("cost", -1)))
	# Star
	for l in [[BQStarCatalog.SWORDS, "weapon"], [BQStarCatalog.AURAS, "aura"], [BQStarCatalog.LASERS, "weapon"]]:
		for it in l[0]: _add(it["id"], it["name"], l[1], "star", int(it.get("cost", -1)))
	# EP
	for it in BQEPCatalog.BLADE_PACKS: _add(it["id"], "%s Electric Blades" % BQEPCatalog.format_count(int(it["count"])), "ammo", "ep", int(it["cost"]))
	for it in BQEPCatalog.BLADE_SUBSCRIPTIONS: _add(it["id"], it["name"], "boost", "ep", int(it["cost"]))
	for it in BQEPCatalog.POWERS: _add(it["id"], it["name"], "power", "ep", int(it["cost"]))
	for it in BQEPCatalog.GUNS: _add(it["id"], it["name"], "weapon", "ep", int(it["cost"]), 0.0, {"ammo_credits": int(it["ammo_cost"])})
	for it in BQEPCatalog.DRONES: _add(it["id"], it["name"], "boost", "ep", int(it["plans"][0]["cost"]))
	for it in BQEPCatalog.LIFE: _add(it["id"], it["name"], "boost", "ep", int(it["cost"]))
	# Ella (bodyguards, cars, air, sea, weapons, tech)
	var kinds := {"guards": "bodyguard", "car": "car", "heli": "car", "jet": "car", "yacht": "car", "weapon": "weapon", "tech": "boost"}
	for it in BQEllaCatalog.ITEMS: _add(it["id"], it["name"], kinds.get(String(it["kind"]), "item"), "ella", int(it["price"]))
	# shared hero weapons
	_add("shared_bq_rifle", "BQ Rifle", "weapon", "all", 0)
	_add("shared_bq_sniper", "BQ Sniper", "weapon", "all", 0)
	# credit packs (real money)
	for it in BQEPCatalog.COIN_PACKS:
		_add(it["id"], "%d BQ Credits" % int(it["coins"]), "credit_pack", "all", 0, float(String(it["price"]).trim_prefix("$")), {"credits": int(it["coins"])})
	# tournament entries (feature switched off until tournaments open)
	for t in [["tournament_daily", "Daily Cup Entry", 100], ["tournament_weekly", "Weekly League Entry", 500], ["tournament_grand", "Grand Championship Entry", 2000]]:
		if not old.has(t[0]):
			_add(t[0], t[1], "tournament", "all", t[2], 0.0, {"enabled": false})
		else:
			_add(t[0], t[1], "tournament", "all", t[2])
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "currency": "USD", "note": "One price list for the whole game. price_credits: BQ credits (-1 = coming soon, 0 = free). price_usd: real money. enabled: false hides it from sale. Rebuild with tools/build_price_list.gd; your edits are kept.", "items": items}, "  "))
	f.close()
	var counts := {}
	for e in items: counts[e["type"]] = int(counts.get(e["type"], 0)) + 1
	print("PRICE LIST: %d items %s" % [items.size(), counts])
	quit()
