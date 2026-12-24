extends Node
## BQ STATS + RECAP (owner brief 24 Dec 2026): "a recap ... list everything you did, your highest money, your
## highest purchase, your best gun, your longest range sniper shot, how many kills ... yearly recap in December,
## and every month around the 14th".
## Autoload BQStats. Records per YEAR and per MONTH (user://bq_stats.json, on this phone):
##   kills, kills_by_weapon, kills_by_hero, boss_kills, longest_kill_m (+ weapon), sniper_kills,
##   highest_credits, highest_coins, biggest_purchase (amount + currency), credits_spent, coins_spent,
##   credits_earned, coins_earned, matches, tier_results (promoted / stayed / relegated), best_tier, play_seconds.
## The recap card (BQRecap) opens by itself on the home page: the MONTHLY recap from the 14th of every month
## (for that month so far), the YEARLY recap from 14 December (for the whole year). Each shows once; the pause
## menu / home page can open it any time with BQStats.open_recap().

signal recorded(key: String)

const SAVE_PATH := "user://bq_stats.json"
const SNIPER_WORDS := ["sniper", "rifle", "marksman", "dmr", "railgun", "longshot"]

var data := {"years": {}, "seen": {}}
var _last_credits := -1
var _last_coins := -1
var _dirty := false
var _save_t := 0.0
var _scene_check := 0.0
var _last_scene: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	call_deferred("_hook")

func _hook() -> void:
	var es := get_node_or_null("/root/BQEnemySystem")
	if es != null and es.has_signal("enemy_defeated") and not es.enemy_defeated.is_connected(_on_enemy_defeated):
		es.enemy_defeated.connect(_on_enemy_defeated)
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		_last_credits = int(gs.get("credits"))
		_last_coins = int(gs.get("bq_coins"))
		if gs.has_signal("credits_changed") and not gs.credits_changed.is_connected(_on_credits):
			gs.credits_changed.connect(_on_credits)
		if gs.has_signal("coins_changed") and not gs.coins_changed.is_connected(_on_coins):
			gs.coins_changed.connect(_on_coins)

# ------------------------------------------------------------------ buckets
static func period_keys(d: Dictionary) -> Array:
	return ["%04d" % int(d["year"]), "%04d-%02d" % [int(d["year"]), int(d["month"])]]

func _now() -> Dictionary:
	return Time.get_date_dict_from_system()

func _bucket(key: String) -> Dictionary:
	var y: Dictionary = data["years"]
	if not y.has(key):
		y[key] = {"kills": 0, "kills_by_weapon": {}, "kills_by_hero": {}, "boss_kills": 0, "longest_kill_m": 0.0,
			"longest_kill_weapon": "", "sniper_kills": 0, "highest_credits": 0, "highest_coins": 0,
			"biggest_purchase": 0, "biggest_purchase_currency": "", "credits_spent": 0, "coins_spent": 0,
			"credits_earned": 0, "coins_earned": 0, "matches": 0, "promoted": 0, "stayed": 0, "relegated": 0,
			"best_tier": 0, "play_seconds": 0.0}
	return y[key]

func _each(fn: Callable) -> void:
	for k in period_keys(_now()):
		fn.call(_bucket(k))
	_dirty = true

func bucket_for(key: String) -> Dictionary:
	return _bucket(key)

# ------------------------------------------------------------------ recorders (also callable from tests / missions)
func record_kill(weapon: String, hero: String, distance_m: float, is_boss := false) -> void:
	var sniper := false
	for w in SNIPER_WORDS:
		if weapon.to_lower().contains(w):
			sniper = true
	_each(func(b):
		b["kills"] = int(b["kills"]) + 1
		b["kills_by_weapon"][weapon] = int(b["kills_by_weapon"].get(weapon, 0)) + 1
		b["kills_by_hero"][hero] = int(b["kills_by_hero"].get(hero, 0)) + 1
		if is_boss: b["boss_kills"] = int(b["boss_kills"]) + 1
		if sniper: b["sniper_kills"] = int(b["sniper_kills"]) + 1
		if distance_m > float(b["longest_kill_m"]):
			b["longest_kill_m"] = snappedf(distance_m, 0.1)
			b["longest_kill_weapon"] = weapon)
	recorded.emit("kill")

func record_wallet(kind: String, value: int, delta: int) -> void:
	_each(func(b):
		var hk := "highest_" + kind
		b[hk] = maxi(int(b[hk]), value)
		if delta > 0:
			b[kind + "_earned"] = int(b[kind + "_earned"]) + delta
		elif delta < 0:
			b[kind + "_spent"] = int(b[kind + "_spent"]) - delta
			if -delta > int(b["biggest_purchase"]):
				b["biggest_purchase"] = -delta
				b["biggest_purchase_currency"] = "BQ Credits" if kind == "credits" else "BQ Coins")
	recorded.emit("wallet")

func record_tier_result(tier: int, outcome: String) -> void:
	_each(func(b):
		b["matches"] = int(b["matches"]) + 1
		if outcome in ["promoted", "stayed", "relegated"]:
			b[outcome] = int(b[outcome]) + 1
		if int(b["best_tier"]) == 0 or tier < int(b["best_tier"]):
			b["best_tier"] = tier)
	recorded.emit("tier")

# ------------------------------------------------------------------ hooks
func _on_enemy_defeated(enemy: Node) -> void:
	if enemy == null or not is_instance_valid(enemy) or not (enemy is Node3D):
		return
	var p := _player()
	if p == null:
		return
	var dist := (p as Node3D).global_position.distance_to((enemy as Node3D).global_position)
	if dist > 160.0:          # someone else's kill far away (bodyguards, other phones)
		return
	var weapon := "Fists"
	var ab := p.get_node_or_null("AbilitySystem")
	if ab != null and ab.has_method("current_weapon"):
		weapon = String(ab.current_weapon())
	var hero := ""
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null and gs.get("active_character_id") != null:
		hero = String(gs.get("active_character_id"))
	record_kill(weapon, hero, dist, enemy.is_in_group("boss") or String(enemy.get("enemy_type")) == "boss")

func _on_credits(v: int) -> void:
	var d := v - _last_credits if _last_credits >= 0 else 0
	_last_credits = v
	record_wallet("credits", v, d)

func _on_coins(v: int) -> void:
	var d := v - _last_coins if _last_coins >= 0 else 0
	_last_coins = v
	record_wallet("coins", v, d)

func _player() -> Node:
	var l := get_tree().get_nodes_in_group("player")
	return l[0] if not l.is_empty() else null

func _process(delta: float) -> void:
	if _player() != null:
		var k := period_keys(_now())
		for key in k:
			var b := _bucket(key)
			b["play_seconds"] = float(b["play_seconds"]) + delta
	_save_t -= delta
	if _dirty and _save_t <= 0.0:
		_save_t = 5.0
		save()
	_scene_check -= delta
	if _scene_check <= 0.0:
		_scene_check = 1.0
		var s := get_tree().current_scene
		if s != null and s != _last_scene:
			_last_scene = s
			if s.scene_file_path.ends_with("home_page.tscn"):
				call_deferred("maybe_show_recap")

# ------------------------------------------------------------------ recap timing
## Which recap is due today: {"kind": "year"/"month", "key": "2026"/"2026-12"} or {} when none.
static func recap_due(today: Dictionary, seen: Dictionary) -> Dictionary:
	if int(today["day"]) < 14:
		return {}
	var y := "%04d" % int(today["year"])
	if int(today["month"]) == 12 and not seen.has("year:" + y):
		return {"kind": "year", "key": y}
	var m := "%04d-%02d" % [int(today["year"]), int(today["month"])]
	if not seen.has("month:" + m):
		return {"kind": "month", "key": m}
	return {}

func maybe_show_recap() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var due := recap_due(_now(), data["seen"])
	if due.is_empty():
		return
	var b := _bucket(String(due["key"]))
	if int(b["kills"]) == 0 and int(b["matches"]) == 0 and float(b["play_seconds"]) < 300.0:
		return                       # nothing to show yet; try again next time
	data["seen"]["%s:%s" % [due["kind"], due["key"]]] = true
	_dirty = true
	open_recap(String(due["kind"]), String(due["key"]))

func open_recap(kind := "", key := "") -> Node:
	if key == "":
		var k := period_keys(_now())
		kind = "year" if kind == "year" else "month"
		key = k[0] if kind == "year" else k[1]
	var r := BQRecap.new()
	r.name = "BQRecap"
	get_tree().root.add_child(r)
	r.show_recap(kind, key, recap_lines(key))
	return r

## Lines shown on the recap card (also used by the test).
func recap_lines(key: String) -> Array:
	var b := _bucket(key)
	var best_gun := _top(b["kills_by_weapon"])
	var best_hero := _top(b["kills_by_hero"])
	var mins := int(float(b["play_seconds"]) / 60.0)
	var out := [
		["ENEMIES DOWN", str(int(b["kills"]))],
		["BOSSES BEATEN", str(int(b["boss_kills"]))],
		["BEST GUN", "%s (%d kills)" % [best_gun, int(b["kills_by_weapon"].get(best_gun, 0))] if best_gun != "" else "—"],
		["TOP HERO", best_hero.capitalize() if best_hero != "" else "—"],
		["LONGEST KILL", "%.0f m%s" % [float(b["longest_kill_m"]), (" — " + String(b["longest_kill_weapon"])) if String(b["longest_kill_weapon"]) != "" else ""]],
		["SNIPER KILLS", str(int(b["sniper_kills"]))],
		["MOST BQ CREDITS HELD", str(int(b["highest_credits"]))],
		["MOST BQ COINS HELD", str(int(b["highest_coins"]))],
		["BIGGEST PURCHASE", "%d %s" % [int(b["biggest_purchase"]), b["biggest_purchase_currency"]] if int(b["biggest_purchase"]) > 0 else "—"],
		["CREDITS / COINS SPENT", "%d / %d" % [int(b["credits_spent"]), int(b["coins_spent"])]],
		["TIER MATCHES", "%d  (▲%d  ●%d  ▼%d)" % [int(b["matches"]), int(b["promoted"]), int(b["stayed"]), int(b["relegated"])]],
		["HIGHEST TIER", ("TIER %d" % int(b["best_tier"])) if int(b["best_tier"]) > 0 else "—"],
		["TIME IN LANDLY", "%dh %02dm" % [mins / 60, mins % 60]],
	]
	return out

static func _top(d: Dictionary) -> String:
	var best := ""
	var n := -1
	for k in d:
		if int(d[k]) > n:
			n = int(d[k])
			best = String(k)
	return best

# ------------------------------------------------------------------ save
func save() -> void:
	_dirty = false
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))

func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var p = JSON.parse_string(f.get_as_text())
	if p is Dictionary:
		data = p
		if not data.has("years"): data["years"] = {}
		if not data.has("seen"): data["seen"] = {}

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save()
