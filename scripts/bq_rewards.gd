extends Node
## BQ SQWAD 27 rewards: a 7-day daily gift calendar and achievements with credit rewards.
## Daily streak is kept on the phone; claimed achievements are stored as "ach_<id>" unlocks, so the
## cloud backup carries them to a new phone and they can never be claimed twice.

signal rewards_changed
signal achievement_unlocked(id: String, title: String)

const SAVE_PATH := "user://bq_rewards.cfg"

## Day 1..7. After day 7 the calendar starts again; missing a day restarts at day 1.
const DAILY := [
	{"credits": 100, "coins": 0},
	{"credits": 150, "coins": 0},
	{"credits": 0, "coins": 50},
	{"credits": 250, "coins": 0},
	{"credits": 0, "coins": 100},
	{"credits": 400, "coins": 0},
	{"credits": 1000, "coins": 250},
]

const ACHIEVEMENTS := [
	{"id": "first_blood", "title": "First Takedown", "desc": "Defeat your first enemy.", "stat": "enemies", "target": 1, "credits": 50},
	{"id": "gang_buster", "title": "Gang Buster", "desc": "Defeat 50 enemies.", "stat": "enemies", "target": 50, "credits": 300},
	{"id": "city_guardian", "title": "City Guardian", "desc": "Defeat 250 enemies.", "stat": "enemies", "target": 250, "credits": 1000},
	{"id": "first_mission", "title": "On the Job", "desc": "Complete your first story mission.", "stat": "missions", "target": 1, "credits": 100},
	{"id": "chapter_1", "title": "The Signal", "desc": "Clear Chapter 1.", "stat": "chapter_0", "target": 3, "credits": 300},
	{"id": "chapter_2", "title": "Dark Horizon", "desc": "Clear Chapter 2.", "stat": "chapter_1", "target": 3, "credits": 500},
	{"id": "chapter_3", "title": "Landly Rising", "desc": "Clear Chapter 3 and defeat Vortex for good.", "stat": "chapter_2", "target": 6, "credits": 2000},
	{"id": "level_5", "title": "Rising Hero", "desc": "Reach level 5.", "stat": "level", "target": 5, "credits": 200},
	{"id": "level_10", "title": "Veteran Hero", "desc": "Reach level 10.", "stat": "level", "target": 10, "credits": 500},
	{"id": "level_25", "title": "Legend of Landly", "desc": "Reach level 25.", "stat": "level", "target": 25, "credits": 2500},
	{"id": "heavy_hitter", "title": "Heavy Hitter", "desc": "Deal 10,000 damage.", "stat": "damage", "target": 10000, "credits": 250},
	{"id": "unstoppable", "title": "Unstoppable", "desc": "Deal 100,000 damage.", "stat": "damage", "target": 100000, "credits": 1000},
	{"id": "full_sqwad", "title": "Full Sqwad", "desc": "Play as all five heroes.", "stat": "heroes", "target": 5, "credits": 500},
	{"id": "loyal", "title": "Loyal to Landly", "desc": "Claim the daily gift 7 days in a row.", "stat": "streak", "target": 7, "credits": 500},
	{"id": "two_hours", "title": "Dedicated", "desc": "Play for 2 hours.", "stat": "minutes", "target": 120, "credits": 400},
]

var streak := 0            # days claimed in the current run (0-7)
var best_streak := 0
var last_claim_day := -1   # local calendar day number of the last claim
var heroes_used: Array = []
var day_override := -1     # tests only
var _announced: Array = []

func _ready() -> void:
	_load()
	var gs := _gs()
	if gs != null:
		gs.profile_changed.connect(_on_profile_changed)
	_on_profile_changed.call_deferred()

func _gs() -> Node:
	return get_node_or_null("/root/BQGameState")

# ------------------------------------------------------------------ daily gift
func today() -> int:
	if day_override >= 0:
		return day_override
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return int(floor((Time.get_unix_time_from_system() + bias) / 86400.0))

func can_claim_daily() -> bool:
	return today() > last_claim_day

## Which calendar day (0-6) the next claim pays.
func next_daily_index() -> int:
	if last_claim_day >= 0 and today() == last_claim_day + 1 and streak < DAILY.size():
		return streak
	if last_claim_day >= 0 and today() == last_claim_day:
		return (streak - 1) % DAILY.size()
	return 0

func claim_daily() -> Dictionary:
	if not can_claim_daily():
		return {}
	var idx := next_daily_index()
	var gift: Dictionary = DAILY[idx]
	var gs := _gs()
	if gs != null:
		gs.add_credits(int(gift["credits"]))
		gs.add_coins(int(gift["coins"]))
		gs.notification_requested.emit("DAILY GIFT  •  DAY %d" % (idx + 1), _gift_text(gift))
		gs.save_profile()
	streak = idx + 1
	best_streak = maxi(best_streak, streak)
	last_claim_day = today()
	_save()
	rewards_changed.emit()
	_on_profile_changed()
	return gift

static func _gift_text(g: Dictionary) -> String:
	var parts: Array = []
	if int(g["credits"]) > 0: parts.append("+%d BQ credits" % int(g["credits"]))
	if int(g["coins"]) > 0: parts.append("+%d BQ coins" % int(g["coins"]))
	return "  •  ".join(parts)

# ------------------------------------------------------------------ achievements
func stat_value(stat: String) -> int:
	var gs := _gs()
	if gs == null:
		return 0
	match stat:
		"enemies": return int(gs.enemies_defeated)
		"missions": return int(gs.completed_missions.size())
		"level": return int(gs.progression_level)
		"damage": return int(gs.damage_dealt)
		"heroes": return heroes_used.size()
		"streak": return best_streak
		"minutes": return int(float(gs.play_time_seconds) / 60.0)
	if stat.begins_with("chapter_"):
		var ch := int(stat.substr(8))
		var n := 0
		for i in BQMissionCatalog.count():
			if int(BQMissionCatalog.get_mission(i).get("chapter", 0)) == ch and gs.completed_missions.has(i):
				n += 1
		return n
	return 0

func is_reached(a: Dictionary) -> bool:
	return stat_value(String(a["stat"])) >= int(a["target"])

func is_claimed(id: String) -> bool:
	var gs := _gs()
	return gs != null and gs.unlocked_features.has("ach_" + id)

func claimable_count() -> int:
	var n := 0
	for a in ACHIEVEMENTS:
		if is_reached(a) and not is_claimed(String(a["id"])):
			n += 1
	return n + (1 if can_claim_daily() else 0)

func claim_achievement(id: String) -> int:
	for a in ACHIEVEMENTS:
		if String(a["id"]) == id:
			if not is_reached(a) or is_claimed(id):
				return 0
			var gs := _gs()
			gs.unlock_feature("ach_" + id)
			gs.add_credits(int(a["credits"]))
			gs.notification_requested.emit("ACHIEVEMENT REWARD", "%s  •  +%d BQ credits" % [a["title"], int(a["credits"])])
			gs.save_profile()
			var cloud := get_node_or_null("/root/BQCloud")
			if cloud != null and cloud.has_method("sync_now"):
				cloud.sync_now()
			rewards_changed.emit()
			return int(a["credits"])
	return 0

func _on_profile_changed() -> void:
	var gs := _gs()
	if gs == null:
		return
	var hero := String(gs.active_character_id)
	if not hero.is_empty() and not heroes_used.has(hero):
		heroes_used.append(hero)
		_save()
	var announced_new := false
	for a in ACHIEVEMENTS:
		var id := String(a["id"])
		if is_reached(a) and not is_claimed(id) and not _announced.has(id):
			_announced.append(id)
			announced_new = true
			gs.notification_requested.emit("🏆 ACHIEVEMENT UNLOCKED", "%s — claim +%d credits in REWARDS" % [a["title"], int(a["credits"])])
			achievement_unlocked.emit(id, String(a["title"]))
	if announced_new:
		_save()
	rewards_changed.emit()

# ------------------------------------------------------------------ save
func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	streak = int(cfg.get_value("daily", "streak", 0))
	best_streak = int(cfg.get_value("daily", "best", 0))
	last_claim_day = int(cfg.get_value("daily", "last_day", -1))
	heroes_used = Array(cfg.get_value("ach", "heroes", []))
	_announced = Array(cfg.get_value("ach", "announced", []))

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("daily", "streak", streak)
	cfg.set_value("daily", "best", best_streak)
	cfg.set_value("daily", "last_day", last_claim_day)
	cfg.set_value("ach", "heroes", heroes_used)
	cfg.set_value("ach", "announced", _announced)
	cfg.save(SAVE_PATH)
