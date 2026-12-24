extends Node
## BQLiveConfig (autoload): every number the owner sets on the BQ SQWAD live-server admin page.
## Ranks (level 50 → level 1), XP per action, lives, mission tiers, prices, server-made missions,
## tournaments and announcements. Order of trust:
##   1. res://data/live_config.json   (defaults shipped with the game)
##   2. user://live_config_cache.json (last copy downloaded, so it works offline)
##   3. the live server: RPC get_live_config on the BQ cloud (BQCloud), polled on start + every 5 min.
## When the owner presses PUBLISH TO GAME on the admin page, the server's published copy changes and
## every running game picks it up on its next poll.

signal config_changed

const DEFAULTS_PATH := "res://data/live_config.json"
const CACHE_PATH := "user://live_config_cache.json"
const POLL_SECONDS := 300.0
const RPC := "get_live_config"

var data := {}
var version := 0
var source := "defaults"
var _poll := 0.0

func _ready() -> void:
	data = _read(DEFAULTS_PATH)
	version = int(data.get("version", 0))
	var cached := _read(CACHE_PATH)
	if not cached.is_empty():
		_merge(cached, "cache")
	_apply_prices()
	fetch_now.call_deferred()

func _process(delta: float) -> void:
	_poll += delta
	if _poll >= POLL_SECONDS:
		_poll = 0.0
		fetch_now()

func fetch_now() -> void:
	var cloud := get_node_or_null("/root/BQCloud")
	if cloud == null or not cloud.has_method("_call"):
		return
	cloud._call(RPC, {}, _on_fetched)

func _on_fetched(ok: bool, body) -> void:
	if not ok:
		return   # server not reachable / function not deployed yet: keep the copy we have
	if body is Array and not body.is_empty():
		body = body[0]
	if body is Dictionary and body.has("config"):
		body = body["config"]
	if body is String:
		body = JSON.parse_string(body)
	if body is Dictionary and not body.is_empty():
		apply_remote(body)

## Uses a published config from the server (also used by tests).
func apply_remote(cfg: Dictionary) -> void:
	_merge(cfg, "server")
	var f := FileAccess.open(CACHE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(cfg))
	_apply_prices()
	config_changed.emit()

func _merge(cfg: Dictionary, from: String) -> void:
	for k in cfg:
		data[k] = cfg[k]
	version = int(data.get("version", version))
	source = from

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var p = JSON.parse_string(f.get_as_text())
	return p if p is Dictionary else {}

## "prices": {"item_id": {"price_credits": 120, "price_usd": 0.99, "enabled": true}, ...}
func _apply_prices() -> void:
	var prices = data.get("prices", {})
	if prices is Dictionary:
		for id in prices:
			if prices[id] is Dictionary:
				BQPriceList.set_override(String(id), prices[id])
			elif prices[id] is int or prices[id] is float:
				BQPriceList.set_override(String(id), {"price_credits": int(prices[id])})

# ------------------------------------------------------------------ ranks (level 50 lowest → level 1 highest)
func ranks() -> Array:
	var r = data.get("ranks", [])
	var out: Array = r.duplicate() if r is Array else []
	out.sort_custom(func(a, b): return int(a.get("xp", 0)) < int(b.get("xp", 0)))
	return out

## {"level", "name", "xp", "next_level", "next_name", "next_xp", "progress"} for a total XP.
func rank_for_xp(total_xp: int) -> Dictionary:
	var list := ranks()
	if list.is_empty():
		return {"level": 50, "name": "Amateur Commando", "xp": 0, "next_xp": 0, "progress": 0.0}
	var cur: Dictionary = list[0]
	var nxt := {}
	for i in list.size():
		if total_xp >= int(list[i].get("xp", 0)):
			cur = list[i]
			nxt = list[i + 1] if i + 1 < list.size() else {}
	var out := {"level": int(cur.get("level", 50)), "name": String(cur.get("name", "")), "xp": int(cur.get("xp", 0)),
		"next_level": int(nxt.get("level", 0)), "next_name": String(nxt.get("name", "")), "next_xp": int(nxt.get("xp", 0)),
		"top_xp": int(list[-1].get("xp", 0))}
	var span := float(out["next_xp"] - out["xp"])
	out["progress"] = 1.0 if nxt.is_empty() else clampf(float(total_xp - out["xp"]) / maxf(1.0, span), 0.0, 1.0)
	return out

func xp_for(action: String, fallback := 0) -> int:
	var x = data.get("xp", {})
	return int(x.get(action, fallback)) if x is Dictionary else fallback

func lives_value(key: String, fallback: int) -> int:
	var l = data.get("lives", {})
	return int(l.get(key, fallback)) if l is Dictionary else fallback

func live_value(key: String, fallback):
	var l = data.get("live", {})
	return l.get(key, fallback) if l is Dictionary else fallback

## Tier 50 PROTECT THE PRESIDENT settings ("tier50" block: Red Viper Syndicate numbers).
func tier50_value(key: String, fallback):
	var t = data.get("tier50", {})
	return BQTierParts.harden(50, key, t.get(key, fallback) if t is Dictionary else fallback)

## Tier 49 live settings ("tier49" block; the live server page can change them).
func tier49_value(key: String, fallback):
	var t = data.get("tier49", {})
	return BQTierParts.harden(49, key, t.get(key, fallback) if t is Dictionary else fallback)

## Tier 48 GOLD RUSH settings ("tier48" block).
func tier48_value(key: String, fallback):
	var t = data.get("tier48", {})
	return BQTierParts.harden(48, key, t.get(key, fallback) if t is Dictionary else fallback)

## Tier 47 CASINO HOSTAGES settings ("tier47" block).
func tier47_value(key: String, fallback):
	var t = data.get("tier47", {})
	return BQTierParts.harden(47, key, t.get(key, fallback) if t is Dictionary else fallback)

## Tier 46 AIRPORT LOCKDOWN settings ("tier46" block).
func tier46_value(key: String, fallback):
	var t = data.get("tier46", {})
	return BQTierParts.harden(46, key, t.get(key, fallback) if t is Dictionary else fallback)

## Any tier's settings by number ("tier44", "tier43" ... blocks) — used by BQTierMission (Tier 44 and up).
func tier_value(t: int, key: String, fallback):
	var b = data.get("tier%d" % t, {})
	# HARDER TIERS + PARTS (BQTierParts): never softer than the hard floor, tougher each PART of a match
	return BQTierParts.harden(t, key, b.get(key, fallback) if b is Dictionary else fallback)

## Tier 45 KING OF LANDLY settings ("tier45" block).
func tier45_value(key: String, fallback):
	var t = data.get("tier45", {})
	return BQTierParts.harden(45, key, t.get(key, fallback) if t is Dictionary else fallback)

# ------------------------------------------------------------------ mission tiers
func tiers() -> Array:
	var t = data.get("mission_tiers", [])
	return t if t is Array and not t.is_empty() else [{"tier": 1, "name": "Street", "enemy_health": 1.0, "enemy_damage": 1.0, "extra_enemies": 0, "xp": 1.0, "credits": 1.0}]

func tier(n: int) -> Dictionary:
	var list := tiers()
	return list[clampi(n - 1, 0, list.size() - 1)]

func max_tier() -> int:
	return tiers().size()

# ------------------------------------------------------------------ server content
func server_missions() -> Array:
	var m = data.get("missions", [])
	return m.filter(func(x): return x is Dictionary and bool(x.get("enabled", true))) if m is Array else []

func tournaments() -> Array:
	var t = data.get("tournaments", [])
	return t.filter(func(x): return x is Dictionary and bool(x.get("enabled", true))) if t is Array else []

func announcements() -> Array:
	var a = data.get("announcements", [])
	return a if a is Array else []
