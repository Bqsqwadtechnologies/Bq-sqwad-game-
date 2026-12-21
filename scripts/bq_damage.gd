extends RefCounted
class_name BQDamage
## ONE DAMAGE TABLE FOR CAREER AND LIVE (owner brief, 21 Dec 2026).
## Everybody has 100 % LIFE. A hit takes a PERCENT of the victim's life:
##     percent = base hit x attacker POWER x hit TYPE / victim LIFE x 100     (capped per hit)
##  - base hit  = the weapon's / power's own damage number (store weapons, powers, guns, bombs) with the
##                single-player deadliness ladder (BQHeroPower, Ella 24 x Ziking) taken back out, so a
##                hero-vs-hero fight stays fair; POWER below is the live ladder instead.
##  - LIFE      = how much a body can take: the higher, the longer it lasts. Ziking (vanguard) lasts the
##                Heroes get tougher up the ladder (Ziking < Goodshina < EP < Star < Ella, owner 21 Dec),
##                citizens and the PRESIDENT go down quickly, cars take a lot.
## The same numbers are used in career and live: there is one code path (BQTeams / BQAbilitySystem call
## this), so a change here or in data/damage_table.json changes both. The owner / EP can tune every number
## in data/damage_table.json without touching code. Full list: docs/DAMAGE_TABLE.md
## (tools/damage_table_doc.gd writes it from these numbers).

const TABLE_PATH := "res://data/damage_table.json"
const DEFAULT := {
	"life": {
		"ziking": 420.0, "goodshina": 450.0, "ep": 480.0, "star": 520.0, "ella": 560.0,
		"bodyguard": 260.0, "president": 140.0, "citizen": 110.0, "thug": 200.0,
		"car": 1000.0, "armoured_car": 1800.0,
		# career city enemies (BQEnemySystem types); a mission tier multiplies these
		"street_drone": 45.0, "city_guard": 90.0, "elite_guard": 160.0, "boss": 600.0, "overlord_vortex": 1200.0,
	},
	"power": {"ziking": 1.0, "goodshina": 1.1, "ep": 1.2, "star": 1.3, "ella": 1.4, "bodyguard": 1.0, "enemy": 1.0},
	"type": {"ballistic": 1.0, "kinetic": 1.0, "normal": 1.0, "blade": 1.1, "energy": 1.0, "electric": 1.05,
		"tech": 1.0, "fire": 0.85, "explosive": 1.5},
	"max_hit_pct": 34.0,
	"min_hit_pct": 0.5,
	"bomb_pct": {"president": 100.0, "car": 100.0, "hero": 60.0, "bodyguard": 80.0, "citizen": 100.0},
	"bodyguard_shot": 18.0,
	"car_wreck_blast_pct": 35.0,
	# most one hit can take from a career boss (so even Ella needs several hits on a boss)
	"enemy_max_hit_pct": {"boss": 12.0, "overlord_vortex": 8.0},
	# OWNER RULE: one enemy strike never takes more than this from a hero (>= 20 hits to go down)
	"hero_max_hit_pct_from_enemy": 5.0,
}
## Every hero power with its base hit (for the table and for tests). Weapons come from BQArsenalCatalog.
const POWERS := [
	["ziking", "Primary", "Control (freeze)", 0, "normal"],
	["ziking", "Ultimate", "Command Shockwave (8 m)", 60, "kinetic"],
	["ziking", "Advanced", "Gravity Command slam (14 m)", 70, "kinetic"],
	["ziking", "Fire", "Sword combo heavy spin", 62, "blade"],
	["star", "Primary", "Hand Energy shot", 48, "energy"],
	["star", "Primary", "Energy Burst (3+ near)", 40, "energy"],
	["star", "Ultimate", "Star Nova (10 m)", 75, "energy"],
	["star", "Advanced", "Starfall strike", 70, "energy"],
	["star", "Kit", "Landing impact", 55, "kinetic"],
	["ella", "Primary", "Tech Construct pulse", 42, "tech"],
	["ella", "Primary", "Systems Override hack", 32, "tech"],
	["ella", "Ultimate", "Tech Overdrive blast (14 m)", 80, "tech"],
	["ella", "Drone", "Combat drone shot", 9, "tech"],
	["ep", "Primary", "Blade Storm blade", 32, "blade"],
	["ep", "Fire", "Electric blade throw", 28, "blade"],
	["ep", "Fire", "Fists", 20, "kinetic"],
	["ep", "Ultimate", "Electric Surge (9 m)", 70, "electric"],
	["goodshina", "Primary", "Electric Strike", 45, "electric"],
	["goodshina", "Ultimate", "Thunder Storm bolt", 40, "electric"],
	["goodshina", "Advanced", "Chain Lightning", 35, "electric"],
	["bodyguard", "Gun", "Bodyguard pistol / rifle shot", 18, "ballistic"],
	["bodyguard", "Melee", "Bodyguard punch / kick", 14, "kinetic"],
	["enemy", "Gun", "Gang gun shot", 12, "ballistic"],
]

static var _t: Dictionary = {}
## Who is dealing the hit being applied right now: a hero id ("ella"), "bodyguard", "enemy" or "".
## BQAbilitySystem / guards set it around the call, so a target can work out the percent.
static var attacker := ""

static func table() -> Dictionary:
	if _t.is_empty():
		_t = DEFAULT.duplicate(true)
		if FileAccess.file_exists(TABLE_PATH):
			var d = JSON.parse_string(FileAccess.get_file_as_string(TABLE_PATH))
			if typeof(d) == TYPE_DICTIONARY:
				for k in d:
					if typeof(d[k]) == TYPE_DICTIONARY and typeof(_t.get(k)) == TYPE_DICTIONARY:
						for kk in d[k]:
							_t[k][kk] = d[k][kk]
					else:
						_t[k] = d[k]
	return _t

static func reload() -> void:
	_t = {}

static func life_of(kind: String) -> float:
	var l: Dictionary = table()["life"]
	return maxf(1.0, float(l.get(kind, l.get("thug", 200.0))))

static func power_of(who: String) -> float:
	return float(table()["power"].get(who, 1.0))

static func type_mult(kind: String) -> float:
	return float(table()["type"].get(kind, 1.0))

## Takes the single-player deadliness ladder back out of a hero's hit.
static func base_of(amount: float, who: String) -> float:
	if BQHeroPower.RATIO.has(who):
		return amount / BQHeroPower.ratio(who)
	return amount

## Percent of `victim_kind`'s life one hit takes. `amount` is the hit as the game deals it (ladder included
## for heroes); `who` = attacker (defaults to BQDamage.attacker).
static func percent(amount: float, victim_kind: String, type := "normal", who := "") -> float:
	if amount <= 0.0:
		return 0.0
	var w := who if who != "" else attacker
	var pct := base_of(amount, w) * power_of(w) * type_mult(type) / life_of(victim_kind) * 100.0
	return clampf(pct, float(table()["min_hit_pct"]), float(table()["max_hit_pct"]))

## Percent from a base hit (no ladder), for the table and the tests.
static func percent_base(base: float, victim_kind: String, type := "normal", who := "") -> float:
	var w := who if who != "" else attacker
	if base <= 0.0:
		return 0.0
	return clampf(base * power_of(w) * type_mult(type) / life_of(victim_kind) * 100.0,
		float(table()["min_hit_pct"]), float(table()["max_hit_pct"]))

static func bomb_percent(victim_kind: String) -> float:
	var b: Dictionary = table()["bomb_pct"]
	if b.has(victim_kind):
		return float(b[victim_kind])
	return float(b.get("hero", 60.0)) if BQHeroPower.RATIO.has(victim_kind) else 100.0

static func hits_to_down(pct: float) -> int:
	return int(ceil(100.0 / maxf(0.01, pct)))

## Applies a percent hit to a body that has `health` / `max_health` (heroes, guards) through its own
## take_damage, so its shields and store armour still count.
static func apply_percent(body: Node, pct: float) -> int:
	if body == null or not is_instance_valid(body) or pct <= 0.0:
		return 0
	var mx := float(body.get("max_health")) if body.get("max_health") != null else 100.0
	var amount := maxi(1, int(ceil(pct / 100.0 * mx)))
	if body.has_method("take_damage"):
		body.take_damage(amount)
	return amount

## Life kind of a body: meta "life_kind", else its hero id, else bodyguard / citizen / thug.
static func kind_of(n: Node) -> String:
	if n == null:
		return "thug"
	if n.has_meta("life_kind"):
		return String(n.get_meta("life_kind"))
	if n.is_in_group("player"):
		var cs := n.get_node_or_null("CharacterSystem")
		if cs != null and cs.has_method("get_active_character"):
			return String(cs.get_active_character().get("id", "ziking"))
	if n.is_in_group("bodyguards"):
		return "bodyguard"
	if n.is_in_group("pedestrians"):
		return "citizen"
	return "thug"

# ------------------------------------------------------------------ CAREER ENEMIES (owner brief 21 Dec)
## Career city enemies are on the same table: their life comes from "life" (by enemy type), a mission tier
## multiplies it, and every hit is a percent of that life, capped per hit for bosses.

## Life points of a career enemy type (x mission tier).
static func enemy_life(kind: String, tier_mult := 1.0) -> int:
	return maxi(1, int(round(life_of(kind) * maxf(0.05, tier_mult))))

## Percent of a career enemy's life one hit takes. `amount` = the hit as the game deals it (hero ladder in:
## in career a stronger hero is meant to hit harder); `tier_mult` = the mission tier's enemy life factor.
## Normal enemies can lose up to 100 % in one hit (one-shot by heavy weapons / ultimates); bosses are capped.
static func enemy_hit_percent(amount: float, kind: String, tier_mult := 1.0, type := "normal") -> float:
	if amount <= 0.0:
		return 0.0
	var caps: Dictionary = table().get("enemy_max_hit_pct", {})
	var cap := float(caps.get(kind, 100.0))
	var pct := amount * type_mult(type) / (life_of(kind) * maxf(0.05, tier_mult)) * 100.0
	return clampf(pct, float(table()["min_hit_pct"]), cap)

## Life points a career enemy with `max_health` loses from one hit.
static func enemy_hit_points(amount: float, kind: String, max_health: int, tier_mult := 1.0, type := "normal") -> int:
	if amount <= 0.0:
		return 0
	return maxi(1, int(round(enemy_hit_percent(amount, kind, tier_mult, type) / 100.0 * float(max_health))))

## Percent of a hero's life one enemy / boss strike takes (enemy damage already has the tier in it).
static func enemy_on_hero_percent(amount: float, hero_kind: String) -> float:
	if amount <= 0.0:
		return 0.0
	var cap := float(table().get("hero_max_hit_pct_from_enemy", 5.0))
	return clampf(amount / life_of(hero_kind) * 100.0, float(table()["min_hit_pct"]), cap)

## Life points a hero (or any body with max_health) loses from one enemy strike.
static func enemy_on_hero_points(victim: Node, amount: float) -> int:
	if amount <= 0.0:
		return 0
	var mx := float(victim.get("max_health")) if victim != null and victim.get("max_health") != null else 100.0
	return maxi(1, int(ceil(enemy_on_hero_percent(amount, kind_of(victim)) / 100.0 * mx)))
