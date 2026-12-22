extends RefCounted
class_name BQPriceList
## One price list for everything players can buy: data/price_list.json.
## Each entry: {"id", "name", "type", "hero", "price_credits", "price_usd", "enabled"}.
##   price_credits: BQ credits (coins). -1 = price coming soon, 0 = free.
##   price_usd: real-money price for credit packs (0 when the item is bought with coins only).
##   enabled: false hides the item from sale.
## Catalogues call BQPriceList.apply(item) so the list wins over the price written in the code.
## The private admin dashboard can later edit this same data (or a server copy of it) without
## touching the game code. A server copy can be loaded at runtime with load_from_json().

const PATH := "res://data/price_list.json"

static var _items := {}
static var _loaded := false
static var _meta := {}
static var _overrides := {}

static func _ensure() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	load_from_json(f.get_as_text())

## Replaces the whole list from JSON text (the file, or a copy downloaded from the server).
static func load_from_json(text: String) -> bool:
	var parsed = JSON.parse_string(text)
	if not parsed is Dictionary:
		return false
	_items = {}
	_meta = {"version": parsed.get("version", 1), "currency": parsed.get("currency", "USD")}
	for e in parsed.get("items", []):
		if e is Dictionary and e.has("id"):
			_items[String(e["id"])] = e
	_loaded = true
	return true

static func entry(id: String) -> Dictionary:
	_ensure()
	var e: Dictionary = _items.get(id, {})
	if _overrides.has(id):
		e = e.duplicate()
		for k in _overrides[id]:
			e[k] = _overrides[id][k]
		e["id"] = id
	return e

## OWNER RULE (22 Dec): BQ Coins buy ONLY vehicles (type "car": cars, helicopters, jet, yacht) and the two
## starter weapons per hero (type "weapon" with a price_coins). Agents, guards, heroes, powers, suits and all other
## weapons are BQ CREDITS ONLY — credits are the game's revenue. Enforced here, so a live price override can't
## open a coin price on an agent by mistake.
const COIN_TYPES := ["car", "weapon"]
const MAX_COIN_WEAPONS_PER_HERO := 2

static func coins_allowed(e: Dictionary) -> bool:
	return not e.is_empty() and String(e.get("type", "")) in COIN_TYPES and int(e.get("price_coins", -1)) > 0

## BQ Coin price for an item id (vehicles + 2 starter weapons per hero), or -1 = credits only.
static func coins(id: String) -> int:
	var e := entry(id)
	return int(e["price_coins"]) if coins_allowed(e) else -1

## Live-server price: wins over data/price_list.json (BQLiveConfig "prices").
static func set_override(id: String, values: Dictionary) -> void:
	_overrides[id] = values.duplicate()

static func clear_overrides() -> void:
	_overrides.clear()

static func has_entry(id: String) -> bool:
	_ensure()
	return _items.has(id) or _overrides.has(id)

static func all_entries() -> Array:
	_ensure()
	return _items.values()

static func entries_of_type(type: String) -> Array:
	return all_entries().filter(func(e): return String(e.get("type", "")) == type)

static func is_enabled(id: String) -> bool:
	var e := entry(id)
	return e.is_empty() or bool(e.get("enabled", true))

## Coin price for an item id, or `fallback` when the list does not name it.
static func credits(id: String, fallback := -1) -> int:
	var e := entry(id)
	if e.is_empty():
		return fallback
	return int(e.get("price_credits", fallback))

static func usd(id: String) -> float:
	return float(entry(id).get("price_usd", 0.0))

## Copy of a catalogue item with its "cost" taken from the price list (when the list has it).
static func apply(item: Dictionary) -> Dictionary:
	var id := String(item.get("id", ""))
	if id == "" or not has_entry(id):
		return item
	var out := item.duplicate()
	var e := entry(id)
	var fallback := int(item.get("cost", item.get("price", -1))) if not (item.get("price") is String) else int(item.get("cost", 0))
	var c := int(e.get("price_credits", fallback))
	if item.has("cost") or not item.has("price"):
		out["cost"] = c
	if item.get("price") is int or item.get("price") is float:
		out["price"] = c
	elif item.get("price") is String and float(e.get("price_usd", 0.0)) > 0.0:
		out["price"] = "$%.2f" % float(e["price_usd"])
	if e.has("ammo_credits") and item.has("ammo_cost"):
		out["ammo_cost"] = int(e["ammo_credits"])
	if e.has("price_usd"):
		out["price_usd"] = float(e["price_usd"])
	if coins_allowed(e):
		out["price_coins"] = int(e["price_coins"])   # can also be paid in BQ Coins (vehicles / starter weapons)
	else:
		out.erase("price_coins")
	out["enabled"] = bool(e.get("enabled", true))
	return out

## Catalogue list with prices from the list, leaving out items switched off for sale.
static func for_sale(list: Array) -> Array:
	var out: Array = []
	for item in list:
		var a := apply(item)
		if bool(a.get("enabled", true)):
			out.append(a)
	return out
