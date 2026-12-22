extends RefCounted
class_name BQGoodshinaCatalog
## GOODSHINA STORE: power upgrades for Goodshina (Goodness Umogane). Each upgrade has 5 levels.
## Level prices come from data/price_list.json (ids "<upgrade id>_<level>", e.g. gs_up_volt_1).
## "cost": -1 means "price coming soon"; while TEST_MODE is on those levels are free to take.

const TEST_MODE := true
const HERO_ID := "goodshina"
const DISPLAY_NAME := "Goodshina"
const MAX_LEVEL := 5
const ACCENT := Color(1.0, 0.8, 0.08)

const UPGRADES := [
	{"id": "gs_up_volt", "name": "YELLOW ELECTRICITY", "button": "PWR",
		"blurb": "Her lightning strike hits 15% harder per level and jumps to one more enemy at levels 3 and 5.",
		"costs": [-1, -1, -1, -1, -1]},
	{"id": "gs_up_vanish", "name": "DISAPPEARANCE", "button": "SPEC",
		"blurb": "She stays invisible 1 second longer per level, and her ambush hit grows by 10% per level.",
		"costs": [-1, -1, -1, -1, -1]},
	{"id": "gs_up_blink", "name": "QUANTUM BLINK", "button": "DASH",
		"blurb": "Each level lets her teleport 1.5 m further and blink again sooner.",
		"costs": [-1, -1, -1, -1, -1]},
	{"id": "gs_up_storm", "name": "THUNDER STORM", "button": "SURGE",
		"blurb": "Each level adds a lightning bolt, reaches 1 m wider and hits 15% harder.",
		"costs": [-1, -1, -1, -1, -1]},
	{"id": "gs_up_agility", "name": "SHADOW AGILITY", "button": "ALWAYS ON",
		"blurb": "Each level makes her 4% faster and she takes 4% less damage.",
		"costs": [-1, -1, -1, -1, -1]},
]

static func find(id: String) -> Dictionary:
	for u in UPGRADES:
		if String(u["id"]) == id:
			return u
	return {}

static func level_id(id: String, level: int) -> String:
	return "%s_%d" % [id, level]

## Coin price of buying `level` (1..5) of upgrade `id`; -1 = price coming soon.
static func level_cost(id: String, level: int) -> int:
	var u := find(id)
	if u.is_empty() or level < 1 or level > MAX_LEVEL:
		return -1
	return BQPriceList.credits(level_id(id, level), int(u["costs"][level - 1]))

static func level_enabled(id: String, level: int) -> bool:
	var lid := level_id(id, level)
	return not BQPriceList.has_entry(lid) or BQPriceList.is_enabled(lid)

static func price_text(id: String, level: int) -> String:
	var c := level_cost(id, level)
	if c < 0:
		return "FREE (TEST)" if TEST_MODE else "PRICE SOON"
	return "FREE" if c == 0 else "%d CREDITS" % c

## What one upgrade does at `level`, in plain words for the store.
static func effect_text(id: String, level: int) -> String:
	match id:
		"gs_up_volt": return "Strike %d dmg, %d jumps" % [strike_damage(level), strike_jumps(level)]
		"gs_up_vanish": return "%.0f s invisible, ambush x%.1f" % [disappear_seconds(level), ambush_multiplier(level)]
		"gs_up_blink": return "%.1f m blink, %.2f s recharge" % [blink_distance(level), blink_cooldown(level)]
		"gs_up_storm": return "%d bolts, %d m, %d dmg each" % [storm_bolts(level), int(storm_radius(level)), storm_bolt_damage(level)]
		"gs_up_agility": return "+%d%% speed, -%d%% damage taken" % [level * 4, level * 4]
	return ""

# ---- the numbers the powers use (ability_system.gd / player.gd read these) ----
static func strike_damage(level: int) -> int: return int(round(45.0 * (1.0 + 0.15 * level)))
static func strike_jumps(level: int) -> int: return 3 + (1 if level >= 3 else 0) + (1 if level >= 5 else 0)
static func disappear_seconds(level: int) -> float: return 6.0 + level
static func ambush_multiplier(level: int) -> float: return 1.5 + 0.1 * level
static func blink_distance(level: int) -> float: return 9.0 + 1.5 * level
static func blink_cooldown(level: int) -> float: return 1.2 - 0.12 * level
static func storm_bolts(level: int) -> int: return 8 + level
static func storm_radius(level: int) -> float: return 14.0 + level
static func storm_bolt_damage(level: int) -> int: return int(round(30.0 * (1.0 + 0.15 * level)))
static func speed_multiplier(level: int) -> float: return 1.0 + 0.04 * level
static func damage_taken_multiplier(level: int) -> float: return 1.0 - 0.04 * level
