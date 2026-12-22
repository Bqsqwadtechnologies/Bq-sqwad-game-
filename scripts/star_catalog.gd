extends RefCounted
class_name BQStarCatalog
## STAR STORE catalogue: Star's swords (by grade), her auras and her laser upgrades.
## Prices come from data/price_list.json (see BQPriceList). "cost": -1 means "price coming soon";
## while TEST_MODE is on such items are free to take.

const TEST_MODE := true
const HERO_ID := "star"
const DISPLAY_NAME := "Star"

const GRADES := ["C", "B", "A", "S", "SS", "SSS"]
const GRADE_NAMES := {"C": "COMMON", "B": "RARE", "A": "EPIC", "S": "LEGENDARY", "SS": "MYTHIC", "SSS": "DIVINE"}
const GRADE_COLORS := {
	"C": Color(0.7, 0.74, 0.8), "B": Color(0.3, 0.75, 1.0), "A": Color(0.75, 0.4, 1.0),
	"S": Color(1.0, 0.72, 0.2), "SS": Color(1.0, 0.3, 0.35), "SSS": Color(1.0, 0.95, 0.55),
}

## Swords. Star has no sword until she buys one. FIRE swings it (cut, cut, star spin).
## SKILL (G or the SKILL button) uses the sword's own power; skill kinds are the same as Ziking's.
const SWORDS := [
	{"id": "star_sword_rose_rapier", "name": "Rose Rapier", "grade": "C", "cost": -1,
		"damage": 36, "cooldown": 0.28, "range": 3.9,
		"metal": Color(0.95, 0.8, 0.88), "edge": Color(1.0, 0.95, 0.98), "glow": Color(1.0, 0.35, 0.7),
		"skill": "PETAL SPIN", "skill_kind": "ring", "skill_damage": 58, "skill_radius": 4.2, "skill_cooldown": 4.0, "stun": 0.0,
		"blurb": "A light pink rapier, fast in Star's hand. SKILL spins her in a circle of glowing petals."},
	{"id": "star_sword_comet_edge", "name": "Comet Edge", "grade": "B", "cost": -1,
		"damage": 48, "cooldown": 0.3, "range": 4.0,
		"metal": Color(0.75, 0.85, 1.0), "edge": Color(0.95, 0.98, 1.0), "glow": Color(0.45, 0.75, 1.0),
		"skill": "COMET DASH", "skill_kind": "dash", "skill_damage": 80, "skill_radius": 10.0, "skill_cooldown": 5.0, "stun": 0.0,
		"blurb": "Ice-blue blade with a comet tail. SKILL dashes Star 10 m forward, cutting through everyone in her path."},
	{"id": "star_sword_nebula_saber", "name": "Nebula Saber", "grade": "A", "cost": -1,
		"damage": 60, "cooldown": 0.27, "range": 4.2,
		"metal": Color(0.25, 0.1, 0.35), "edge": Color(0.9, 0.5, 1.0), "glow": Color(0.8, 0.3, 1.0),
		"skill": "NEBULA WAVE", "skill_kind": "cone", "skill_damage": 86, "skill_radius": 9.0, "skill_cooldown": 5.0, "stun": 0.8,
		"blurb": "Purple space-glass saber. SKILL swings a wave of nebula light 9 m ahead."},
	{"id": "star_sword_aurora_blade", "name": "Aurora Blade", "grade": "S", "cost": -1,
		"damage": 78, "cooldown": 0.28, "range": 4.5,
		"metal": Color(0.6, 1.0, 0.85), "edge": Color(0.95, 1.0, 0.97), "glow": Color(0.3, 1.0, 0.7),
		"skill": "AURORA CHAIN", "skill_kind": "chain", "skill_damage": 92, "skill_radius": 16.0, "skill_cooldown": 6.0, "stun": 1.0,
		"blurb": "Northern-lights blade. SKILL throws aurora light that jumps from enemy to enemy, up to 5."},
	{"id": "star_sword_supernova", "name": "Supernova Blade", "grade": "SS", "cost": -1,
		"damage": 108, "cooldown": 0.3, "range": 4.8,
		"metal": Color(1.0, 0.75, 0.45), "edge": Color(1.0, 0.97, 0.85), "glow": Color(1.0, 0.45, 0.75),
		"skill": "SUPERNOVA", "skill_kind": "ring", "skill_damage": 160, "skill_radius": 9.0, "skill_cooldown": 9.0, "stun": 1.5,
		"blurb": "A blade that burns like a dying star. SKILL explodes in pink-gold light around Star."},
	{"id": "star_sword_celestial_queen", "name": "Celestial Queen", "grade": "SSS", "cost": -1,
		"damage": 132, "cooldown": 0.26, "range": 5.0,
		"metal": Color(0.98, 0.98, 1.0), "edge": Color(1.0, 0.85, 0.95), "glow": Color(1.0, 0.3, 0.75),
		"skill": "STARFALL", "skill_kind": "rain", "skill_damage": 92, "skill_radius": 14.0, "skill_cooldown": 10.0, "stun": 2.0,
		"blurb": "The queen's sword of the sky. SKILL rains three waves of falling stars on every enemy within 14 m."},
]

## Auras: always on around Star. One at a time. Each has its own colours and a small bonus.
## style: halo (soft rings), galaxy (orbiting stars), flame (rising fire), prism (rainbow), storm (sparks)
const AURAS := [
	{"id": "star_aura_pink_glow", "name": "PINK GLOW", "cost": 0, "style": "halo",
		"main": Color(1.0, 0.3, 0.72), "accent": Color(1.0, 0.82, 0.95), "bonus": "none", "amount": 0.0,
		"blurb": "Star's own soft pink glow. Rings of light pulse around her feet."},
	{"id": "star_aura_galaxy_bloom", "name": "GALAXY BLOOM", "cost": -1, "style": "galaxy",
		"main": Color(0.55, 0.3, 1.0), "accent": Color(1.0, 0.5, 0.9), "bonus": "laser", "amount": 0.15,
		"blurb": "Little stars orbit Star and a purple galaxy swirls under her. Laser hits 15% harder."},
	{"id": "star_aura_solar_queen", "name": "SOLAR QUEEN", "cost": -1, "style": "flame",
		"main": Color(1.0, 0.7, 0.2), "accent": Color(1.0, 0.95, 0.7), "bonus": "sword", "amount": 0.15,
		"blurb": "Golden sun-fire rises around Star. Her sword hits 15% harder."},
	{"id": "star_aura_neon_pulse", "name": "NEON PULSE", "cost": -1, "style": "prism",
		"main": Color(0.2, 1.0, 0.9), "accent": Color(1.0, 0.2, 0.8), "bonus": "speed", "amount": 0.12,
		"blurb": "Neon rings that beat like a club light, cycling through every colour. Star moves 12% faster."},
	{"id": "star_aura_diamond_storm", "name": "DIAMOND STORM", "cost": -1, "style": "storm",
		"main": Color(0.75, 0.9, 1.0), "accent": Color(1.0, 1.0, 1.0), "bonus": "armor", "amount": 0.2,
		"blurb": "Diamond sparks and white lightning spin around her. Star takes 20% less damage."},
]

## Lasers: the beam Star points at an opponent (LASER button / L key, and automatically while she
## dives down from the sky). The first is her own.
const LASERS := [
	{"id": "star_laser_pink", "name": "STAR LASER", "cost": 0, "dps": 70.0, "range": 40.0, "width": 0.09,
		"color": Color(1.0, 0.25, 0.7), "core": Color(1.0, 0.9, 0.97), "duration": 1.6, "cooldown": 2.5, "split": 1,
		"blurb": "Star's own laser. She points and a pink beam locks onto the closest opponent."},
	{"id": "star_laser_prism", "name": "PRISM LASER", "cost": -1, "dps": 85.0, "range": 45.0, "width": 0.1,
		"color": Color(0.6, 0.4, 1.0), "core": Color(1.0, 1.0, 1.0), "duration": 1.8, "cooldown": 2.5, "split": 2,
		"blurb": "The beam splits to hit the two closest opponents at once."},
	{"id": "star_laser_supernova", "name": "SUPERNOVA LANCE", "cost": -1, "dps": 130.0, "range": 60.0, "width": 0.16,
		"color": Color(1.0, 0.55, 0.2), "core": Color(1.0, 0.97, 0.85), "duration": 2.0, "cooldown": 3.0, "split": 1,
		"blurb": "A thick gold-pink lance of light that reaches 60 m and burns hard."},
	{"id": "star_laser_constellation", "name": "CONSTELLATION RAY", "cost": -1, "dps": 75.0, "range": 45.0, "width": 0.1,
		"color": Color(0.3, 0.85, 1.0), "core": Color(0.95, 1.0, 1.0), "duration": 2.0, "cooldown": 3.5, "split": 4,
		"blurb": "Star's beam jumps across up to four opponents like a line of stars."},
]

const TABS := ["SWORDS", "AURAS", "LASERS"]
const STARTER_OWNED := ["star_aura_pink_glow", "star_laser_pink"]
const STARTER_EQUIPPED := {"sword": "", "aura": "star_aura_pink_glow", "laser": "star_laser_pink"}

static func list_for_tab(tab: String) -> Array:
	match tab:
		"SWORDS": return BQPriceList.for_sale(SWORDS)
		"AURAS": return BQPriceList.for_sale(AURAS)
		"LASERS": return BQPriceList.for_sale(LASERS)
	return []

static func find(id: String) -> Dictionary:
	for list in [SWORDS, AURAS, LASERS]:
		for item in list:
			if String(item["id"]) == id:
				return BQPriceList.apply(item)
	return {}

static func slot_of(id: String) -> String:
	if id.begins_with("star_sword_"): return "sword"
	if id.begins_with("star_aura_"): return "aura"
	if id.begins_with("star_laser_"): return "laser"
	return ""

static func sword_by_name(weapon_name: String) -> Dictionary:
	for s in SWORDS:
		if String(s["name"]) == weapon_name:
			return s
	return {}

static func price_text(item: Dictionary) -> String:
	var c := int(BQPriceList.apply(item).get("cost", -1))
	if c < 0:
		return "PRICE SOON"
	return "FREE" if c == 0 else "%d CREDITS" % c
