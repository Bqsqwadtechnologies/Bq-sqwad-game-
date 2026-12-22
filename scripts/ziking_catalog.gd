extends RefCounted
class_name BQZikingCatalog
## ZIKING STORE catalogue: Ziking's swords (by grade), powers, guns, clothes and glasses.
## Internal hero id stays "ziking" so old saves keep working; players only ever see "Ziking".
##
## PRICES: not set yet. Every item has "cost": -1 which means "price coming soon"; while
## TEST_MODE is on such items are free to take. When the owner sets prices, put the coin cost in
## "cost" (0 = always free) and set TEST_MODE to false.

const TEST_MODE := true
const HERO_ID := "ziking"
const DISPLAY_NAME := "Ziking"

## Grades from weakest to strongest. Each grade has its own badge colour.
const GRADES := ["C", "B", "A", "S", "SS", "SSS"]
const GRADE_NAMES := {"C": "COMMON", "B": "RARE", "A": "EPIC", "S": "LEGENDARY", "SS": "MYTHIC", "SSS": "DIVINE"}
const GRADE_COLORS := {
	"C": Color(0.7, 0.74, 0.8), "B": Color(0.3, 0.75, 1.0), "A": Color(0.75, 0.4, 1.0),
	"S": Color(1.0, 0.72, 0.2), "SS": Color(1.0, 0.3, 0.35), "SSS": Color(1.0, 0.95, 0.55),
}

## Swords. FIRE swings (cut, cut, heavy spin). SKILL uses the sword's own power.
## skill kinds: ring (hits all around), cone (wave ahead), line (long strike ahead), chain (jumps
## enemy to enemy), dash (charges through enemies), pull (drags enemies in), rain (blades from the sky).
## metal/edge/glow recolour the sword model's steel, edge and glowing fuller.
const SWORDS := [
	{"id": "sword_ash_steel", "name": "Ash Steel Sword", "grade": "C", "cost": 0,
		"damage": 38, "cooldown": 0.34, "range": 3.8,
		"metal": Color(0.77, 0.79, 0.8), "edge": Color(0.94, 0.95, 0.96), "glow": Color(0.27, 0.7, 1.0),
		"skill": "SPIN SLASH", "skill_kind": "ring", "skill_damage": 62, "skill_radius": 4.0, "skill_cooldown": 4.0, "stun": 0.0,
		"blurb": "Ziking's own blade. Steel-ash with a BQ-blue fuller. SKILL spins him in a full circle, cutting everyone around."},
	{"id": "sword_iron_warden", "name": "Iron Warden", "grade": "C", "cost": -1,
		"damage": 44, "cooldown": 0.38, "range": 4.0,
		"metal": Color(0.45, 0.47, 0.5), "edge": Color(0.8, 0.8, 0.82), "glow": Color(0.95, 0.95, 1.0),
		"skill": "SHIELD BASH", "skill_kind": "cone", "skill_damage": 55, "skill_radius": 5.0, "skill_cooldown": 4.0, "stun": 1.5,
		"blurb": "Heavy guard's blade. SKILL slams the flat of the sword forward and stuns everyone in front for 1.5 s."},
	{"id": "sword_frost_edge", "name": "Frost Edge", "grade": "B", "cost": -1,
		"damage": 50, "cooldown": 0.33, "range": 4.0,
		"metal": Color(0.7, 0.88, 1.0), "edge": Color(0.92, 0.98, 1.0), "glow": Color(0.45, 0.9, 1.0),
		"skill": "ICE RING", "skill_kind": "ring", "skill_damage": 58, "skill_radius": 6.0, "skill_cooldown": 5.0, "stun": 2.5,
		"blurb": "Ice-forged steel. SKILL stabs the ground and a ring of frost freezes every enemy within 6 m for 2.5 s."},
	{"id": "sword_inferno", "name": "Inferno Blade", "grade": "B", "cost": -1,
		"damage": 54, "cooldown": 0.34, "range": 4.0,
		"metal": Color(0.35, 0.12, 0.08), "edge": Color(1.0, 0.55, 0.2), "glow": Color(1.0, 0.35, 0.05),
		"skill": "FLAME WAVE", "skill_kind": "cone", "skill_damage": 78, "skill_radius": 9.0, "skill_cooldown": 5.0, "stun": 0.0,
		"blurb": "Burning red steel. SKILL swings a wave of fire 9 m ahead that hits every enemy in front."},
	{"id": "sword_thunder_fang", "name": "Thunder Fang", "grade": "A", "cost": -1,
		"damage": 62, "cooldown": 0.3, "range": 4.2,
		"metal": Color(0.2, 0.22, 0.3), "edge": Color(1.0, 0.95, 0.5), "glow": Color(1.0, 0.9, 0.2),
		"skill": "CHAIN LIGHTNING", "skill_kind": "chain", "skill_damage": 80, "skill_radius": 16.0, "skill_cooldown": 6.0, "stun": 1.0,
		"blurb": "Storm blade. SKILL fires lightning that jumps from enemy to enemy, up to 5 of them."},
	{"id": "sword_shadow_katana", "name": "Shadow Katana", "grade": "A", "cost": -1,
		"damage": 66, "cooldown": 0.26, "range": 4.2,
		"metal": Color(0.08, 0.08, 0.1), "edge": Color(0.65, 0.4, 1.0), "glow": Color(0.55, 0.2, 1.0),
		"skill": "SHADOW DASH", "skill_kind": "dash", "skill_damage": 95, "skill_radius": 10.0, "skill_cooldown": 5.0, "stun": 0.0,
		"blurb": "The fastest blade. SKILL dashes Ziking 10 m forward, cutting through everyone in his path."},
	{"id": "sword_gale_reaver", "name": "Gale Reaver", "grade": "S", "cost": -1,
		"damage": 76, "cooldown": 0.3, "range": 4.5,
		"metal": Color(0.75, 1.0, 0.85), "edge": Color(0.95, 1.0, 0.97), "glow": Color(0.3, 1.0, 0.65),
		"skill": "TORNADO PULL", "skill_kind": "pull", "skill_damage": 70, "skill_radius": 11.0, "skill_cooldown": 7.0, "stun": 2.0,
		"blurb": "Wind-cut steel. SKILL spins up a tornado that drags every enemy within 11 m to Ziking and holds them."},
	{"id": "sword_titan_cleaver", "name": "Titan Cleaver", "grade": "S", "cost": -1,
		"damage": 95, "cooldown": 0.55, "range": 4.6,
		"metal": Color(0.5, 0.38, 0.26), "edge": Color(0.95, 0.8, 0.55), "glow": Color(1.0, 0.6, 0.15),
		"skill": "EARTH SPLITTER", "skill_kind": "line", "skill_damage": 135, "skill_radius": 15.0, "skill_cooldown": 7.0, "stun": 1.2,
		"blurb": "A massive two-hand cleaver. SKILL smashes the ground and splits it 15 m ahead, hitting everything on the line."},
	{"id": "sword_solar_crown", "name": "Solar Crown Blade", "grade": "SS", "cost": -1,
		"damage": 110, "cooldown": 0.3, "range": 4.8,
		"metal": Color(1.0, 0.85, 0.4), "edge": Color(1.0, 0.98, 0.85), "glow": Color(1.0, 0.75, 0.2),
		"skill": "SUN JUDGEMENT", "skill_kind": "ring", "skill_damage": 165, "skill_radius": 9.0, "skill_cooldown": 9.0, "stun": 1.5,
		"blurb": "Golden royal blade. SKILL calls a blast of sunlight around Ziking that burns every enemy within 9 m."},
	{"id": "sword_bq_sovereign", "name": "BQ Sovereign", "grade": "SSS", "cost": -1,
		"damage": 135, "cooldown": 0.28, "range": 5.0,
		"metal": Color(0.1, 0.25, 0.6), "edge": Color(0.85, 0.95, 1.0), "glow": Color(0.2, 0.6, 1.0),
		"skill": "THOUSAND BLADES", "skill_kind": "rain", "skill_damage": 95, "skill_radius": 14.0, "skill_cooldown": 10.0, "stun": 2.0,
		"blurb": "The king's sword of BQ Sqwad. SKILL rains three waves of glowing blades on every enemy within 14 m."},
]

## Powers. The first three are Ziking's own and always unlocked (PWR, GUARD, ULT buttons).
## Bought powers are equipped on the POWER button (one at a time); Commander's Aura is passive.
const POWERS := [
	{"id": "power_control", "name": "CONTROL", "cost": 0, "button": "PWR", "kind": "own",
		"blurb": "Ziking takes control of the closest enemy for 3 s: they stop fighting."},
	{"id": "power_control_guard", "name": "CONTROL GUARD", "cost": 0, "button": "GUARD", "kind": "own",
		"blurb": "A shield of control: Ziking takes no damage for 3 s."},
	{"id": "power_command_shockwave", "name": "COMMAND SHOCKWAVE", "cost": 0, "button": "ULT", "kind": "own",
		"blurb": "A shockwave of command hits everyone within 8 m and controls them for 2.5 s."},
	{"id": "power_mind_lock", "name": "MIND LOCK", "cost": -1, "button": "POWER", "kind": "mind_lock",
		"damage": 0, "radius": 14.0, "cooldown": 9.0, "stun": 4.0,
		"blurb": "Locks the minds of up to 4 enemies within 14 m. They freeze for 4 s."},
	{"id": "power_gravity_crush", "name": "GRAVITY CRUSH", "cost": -1, "button": "POWER", "kind": "gravity",
		"damage": 85, "radius": 8.0, "cooldown": 8.0, "stun": 1.5,
		"blurb": "Pulls every enemy within 8 m together and crushes them to the ground."},
	{"id": "power_royal_leap", "name": "ROYAL LEAP", "cost": -1, "button": "POWER", "kind": "leap",
		"damage": 80, "radius": 6.0, "cooldown": 6.0, "stun": 1.0,
		"blurb": "Ziking leaps high into the air and slams down, hitting everyone within 6 m of where he lands."},
	{"id": "power_time_freeze", "name": "TIME FREEZE", "cost": -1, "button": "POWER", "kind": "freeze",
		"damage": 0, "radius": 20.0, "cooldown": 15.0, "stun": 3.5,
		"blurb": "Stops time for every enemy within 20 m for 3.5 s."},
	{"id": "power_commanders_aura", "name": "COMMANDER'S AURA", "cost": -1, "button": "always on", "kind": "aura",
		"blurb": "Always on: Ziking takes 25% less damage and his sword hits 15% harder."},
]
const AURA_DAMAGE_TAKEN := 0.75
const AURA_SWORD_BONUS := 1.15

## Guns. The first two are Ziking's own. Bought guns join his weapon wheel (WEAPON button).
const GUNS := [
	{"id": "gun_advanced_sidearm", "name": "Advanced Sidearm", "grade": "C", "cost": 0, "damage": 24, "cooldown": 0.2, "range": 45.0,
		"color": Color(0.35, 0.75, 1.0), "blurb": "Ziking's own pistol. Quick and accurate."},
	{"id": "gun_advanced_heavy", "name": "Advanced Heavy Weapon", "grade": "B", "cost": 0, "damage": 46, "cooldown": 0.75, "range": 60.0,
		"color": Color(1.0, 0.35, 0.15), "blurb": "Ziking's own heavy gun. Slow, hard-hitting rounds."},
	{"id": "gun_sovereign_revolver", "name": "Sovereign Revolver", "grade": "B", "cost": -1, "damage": 52, "cooldown": 0.45, "range": 50.0,
		"color": Color(1.0, 0.8, 0.3), "blurb": "Gold-plated six-shooter. Big damage per shot."},
	{"id": "gun_command_rifle", "name": "Command Rifle", "grade": "A", "cost": -1, "damage": 20, "cooldown": 0.09, "range": 55.0,
		"color": Color(0.3, 0.8, 1.0), "blurb": "Automatic rifle. Hold FIRE for a steady stream."},
	{"id": "gun_kingsguard_shotgun", "name": "Kingsguard Shotgun", "grade": "A", "cost": -1, "damage": 70, "cooldown": 0.8, "range": 16.0,
		"color": Color(1.0, 0.5, 0.2), "blurb": "Close-range blast. Devastating up close."},
	{"id": "gun_royal_rail", "name": "Royal Rail Cannon", "grade": "S", "cost": -1, "damage": 120, "cooldown": 1.2, "range": 100.0,
		"color": Color(0.6, 0.6, 1.0), "blurb": "Long-range beam cannon that hits from 100 m."},
]

## Clothes: worn over Ziking's suit. One at a time.
## kind: cape (hangs from the shoulders), coat (long coat panels), sash (diagonal across the chest)
const CLOTHES := [
	{"id": "cloth_none", "name": "NO EXTRA", "cost": 0, "kind": "none", "color": Color(0, 0, 0), "trim": Color(0, 0, 0),
		"blurb": "Just Ziking's suit."},
	{"id": "cloth_bq_cape", "name": "BQ ROYAL CAPE", "cost": -1, "kind": "cape", "color": Color(0.08, 0.3, 0.75), "trim": Color(1.0, 0.82, 0.3),
		"blurb": "Deep BQ-blue cape with gold trim."},
	{"id": "cloth_crimson_cape", "name": "CRIMSON CAPE", "cost": -1, "kind": "cape", "color": Color(0.6, 0.05, 0.08), "trim": Color(0.1, 0.1, 0.1),
		"blurb": "Blood-red cape with a black hem."},
	{"id": "cloth_gold_cape", "name": "GOLD COMMANDER CAPE", "cost": -1, "kind": "cape", "color": Color(0.95, 0.72, 0.2), "trim": Color(1.0, 1.0, 1.0),
		"blurb": "Shining gold cape for a commander."},
	{"id": "cloth_shadow_coat", "name": "SHADOW LONG COAT", "cost": -1, "kind": "coat", "color": Color(0.06, 0.06, 0.08), "trim": Color(0.3, 0.55, 1.0),
		"blurb": "Long black coat tails with blue piping."},
	{"id": "cloth_white_coat", "name": "WHITE KING COAT", "cost": -1, "kind": "coat", "color": Color(0.92, 0.92, 0.95), "trim": Color(1.0, 0.8, 0.3),
		"blurb": "Long white coat tails with gold piping."},
	{"id": "cloth_royal_sash", "name": "ROYAL SASH", "cost": -1, "kind": "sash", "color": Color(0.75, 0.1, 0.2), "trim": Color(1.0, 0.82, 0.3),
		"blurb": "A red and gold sash across the chest."},
]

## Glasses: worn on Ziking's face. One at a time.
## kind: aviator, visor, round, wrap
const GLASSES := [
	{"id": "glasses_none", "name": "NO GLASSES", "cost": 0, "kind": "none", "lens": Color(0, 0, 0), "frame": Color(0, 0, 0),
		"blurb": "No glasses."},
	{"id": "glasses_aviator", "name": "AVIATOR SHADES", "cost": -1, "kind": "aviator", "lens": Color(0.05, 0.05, 0.07), "frame": Color(0.85, 0.7, 0.3),
		"blurb": "Dark aviators with gold frames."},
	{"id": "glasses_tactical_visor", "name": "TACTICAL VISOR", "cost": -1, "kind": "visor", "lens": Color(0.2, 0.7, 1.0), "frame": Color(0.15, 0.15, 0.18),
		"blurb": "One-piece glowing blue combat visor."},
	{"id": "glasses_gold_round", "name": "GOLD ROUND FRAMES", "cost": -1, "kind": "round", "lens": Color(0.15, 0.1, 0.05), "frame": Color(1.0, 0.8, 0.3),
		"blurb": "Round tinted lenses in gold frames."},
	{"id": "glasses_neon_wrap", "name": "NEON WRAP SHADES", "cost": -1, "kind": "wrap", "lens": Color(1.0, 0.2, 0.6), "frame": Color(0.08, 0.08, 0.1),
		"blurb": "Wrap-around shades with pink neon lenses."},
	{"id": "glasses_red_visor", "name": "RED HUD VISOR", "cost": -1, "kind": "visor", "lens": Color(1.0, 0.15, 0.1), "frame": Color(0.1, 0.1, 0.12),
		"blurb": "Red heads-up visor."},
]

const TABS := ["SWORDS", "POWERS", "GUNS", "CLOTHES", "GLASSES"]

## Items every save starts with.
const STARTER_OWNED := ["sword_ash_steel", "power_control", "power_control_guard", "power_command_shockwave",
	"gun_advanced_sidearm", "gun_advanced_heavy", "cloth_none", "glasses_none"]
const STARTER_EQUIPPED := {"sword": "sword_ash_steel", "power": "", "cloth": "cloth_none", "glasses": "glasses_none"}

static func list_for_tab(tab: String) -> Array:
	match tab:
		"SWORDS": return BQPriceList.for_sale(SWORDS)
		"POWERS": return BQPriceList.for_sale(POWERS)
		"GUNS": return BQPriceList.for_sale(GUNS)
		"CLOTHES": return BQPriceList.for_sale(CLOTHES)
		"GLASSES": return BQPriceList.for_sale(GLASSES)
	return []

static func find(id: String) -> Dictionary:
	for list in [SWORDS, POWERS, GUNS, CLOTHES, GLASSES]:
		for item in list:
			if String(item["id"]) == id:
				return BQPriceList.apply(item)
	return {}

## Which equip slot an item uses ("" when it is not equippable on its own).
static func slot_of(id: String) -> String:
	if id.begins_with("sword_"): return "sword"
	if id.begins_with("cloth_"): return "cloth"
	if id.begins_with("glasses_"): return "glasses"
	if id.begins_with("power_"):
		var p := find(id)
		return "power" if String(p.get("button", "")) == "POWER" else ""
	return ""

static func sword_by_name(weapon_name: String) -> Dictionary:
	for s in SWORDS:
		if String(s["name"]) == weapon_name:
			return s
	return {}

static func gun_by_name(weapon_name: String) -> Dictionary:
	for g in GUNS:
		if String(g["name"]) == weapon_name:
			return g
	return {}

## Weapon stats in the same shape as BQAbilitySystem.WEAPON_STATS, or {} when not a Ziking weapon.
static func weapon_stats(weapon_name: String) -> Dictionary:
	var s := sword_by_name(weapon_name)
	if not s.is_empty():
		return {"damage": s["damage"], "cooldown": s["cooldown"], "range": s["range"], "color": s["glow"], "melee": true}
	var g := gun_by_name(weapon_name)
	if not g.is_empty():
		return {"damage": g["damage"], "cooldown": g["cooldown"], "range": g["range"], "color": g["color"], "melee": false}
	return {}

static func grade_rank(grade: String) -> int:
	return GRADES.find(grade)

static func price_text(item: Dictionary) -> String:
	var c := int(BQPriceList.apply(item).get("cost", -1))
	if c == 0:
		return "FREE"
	if c < 0:
		return "PRICE SOON"
	return "%d credits" % c
