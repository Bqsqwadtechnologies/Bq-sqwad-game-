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
	return _items.get(id, {})

static func has_entry(id: String) -> bool:
	_ensure()
	return _items.has(id)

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
	out["cost"] = credits(id, int(item.get("cost", -1)))
	out["enabled"] = is_enabled(id)
	return out
