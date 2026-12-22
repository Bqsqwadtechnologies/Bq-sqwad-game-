extends RefCounted
class_name BQArsenalCatalog
## THE 100 HERO WEAPONS — 20 per hero, taken from the owner's five weapon catalogue photos
## (docs/weapon_catalogs/<hero>_weapon_catalog.jpg). Each item's store picture is cut from that photo:
## assets/ui/arsenal/<hero>/<NN>.jpg. What each weapon does comes from
## docs/source_prompts/all_100_weapons_jobs.txt ("job").
##
## kind = how the weapon works in the city (scripts/hero_arsenal.gd runs it):
##   melee  – hits in front (params: hits, arc, range, burn, stun, freeze, chain, heal, blind, lift, knock,
##            back (from-behind multiplier), boss, breaker, tp, invis, mark, dash, fire_ground, wave, explode ...)
##   shot   – energy bolts / arrows / beams (count, range, beam, pierce, explode, homing, friendly, disarm, tp ...)
##   throw  – thrown weapon (count, returns, freeze, stun, lightning)
##   area   – ground slam / sky strike (radius, stun, knock, strikes, sky, emp, ahead)
##   shield – blocks damage in front (secs, block, heal)
##   buff   – team damage buff (secs, mult)
##   whip   – pull enemy in (pull) or pull the hero to the enemy (self)
##   decoy  – hologram copy that enemies chase
##   drone  – a blade drone that fights next to the hero
##   portal – opens a portal and steps through it
## PRICES: cost -1 = price coming soon (free to take while TEST_MODE is on); #1 of every hero is free.
## data/price_list.json overrides the cost (BQPriceList.apply).

const TEST_MODE := true
const SLOTS := 2
const HEROES := ["ziking", "star", "ella", "ep", "goodshina"]
const HERO_NAMES := {"ziking": "Ziking", "star": "Star", "ella": "Ella", "ep": "EP", "goodshina": "Goodshina"}
const HERO_TITLES := {"ziking": "LEADER / VANGUARD", "star": "AERIAL COMBAT", "ella": "TECHNOLOGY / TELEPORT",
	"ep": "SPEED / STRIKER", "goodshina": "STEALTH / RECON"}
const GRADES := ["C", "B", "A", "S", "SS", "SSS"]
const GRADE_NAMES := {"C": "COMMON", "B": "RARE", "A": "EPIC", "S": "LEGENDARY", "SS": "MYTHIC", "SSS": "DIVINE"}
const GRADE_COLORS := {
	"C": Color(0.72, 0.76, 0.82), "B": Color(0.3, 0.75, 1.0), "A": Color(0.75, 0.4, 1.0),
	"S": Color(1.0, 0.72, 0.2), "SS": Color(1.0, 0.3, 0.35), "SSS": Color(1.0, 0.95, 0.55),
}
## Colours of each hero's catalogue photo, used by the 3D models and the effects.
const PALETTES := {
	"ziking": {"metal": Color(0.62, 0.64, 0.66), "dark": Color(0.12, 0.13, 0.15), "trim": Color(0.78, 0.62, 0.3), "glow": Color(0.3, 0.6, 1.0), "ui": Color(0.85, 0.88, 0.92), "bg": Color(0.07, 0.08, 0.1)},
	"star": {"metal": Color(0.86, 0.84, 0.92), "dark": Color(0.25, 0.12, 0.35), "trim": Color(1.0, 0.8, 0.35), "glow": Color(1.0, 0.4, 0.85), "ui": Color(1.0, 0.55, 0.9), "bg": Color(0.13, 0.07, 0.2)},
	"ella": {"metal": Color(0.42, 0.46, 0.5), "dark": Color(0.08, 0.1, 0.12), "trim": Color(0.6, 0.66, 0.7), "glow": Color(0.2, 1.0, 0.95), "ui": Color(0.3, 1.0, 0.95), "bg": Color(0.03, 0.09, 0.11)},
	"ep": {"metal": Color(0.75, 0.8, 0.88), "dark": Color(0.1, 0.14, 0.28), "trim": Color(1.0, 0.88, 0.25), "glow": Color(1.0, 0.92, 0.3), "ui": Color(1.0, 0.9, 0.3), "bg": Color(0.05, 0.08, 0.18)},
	"goodshina": {"metal": Color(0.2, 0.2, 0.22), "dark": Color(0.05, 0.05, 0.06), "trim": Color(1.0, 0.85, 0.15), "glow": Color(1.0, 0.9, 0.15), "ui": Color(1.0, 0.88, 0.2), "bg": Color(0.06, 0.06, 0.05)},
}
## Weapons whose photo shows a different colour from the rest of the hero's set.
const GLOW_OVERRIDES := {
	"ar_ziking_01": Color(1.0, 0.45, 0.15), "ar_ziking_10": Color(0.55, 0.75, 1.0), "ar_ziking_11": Color(0.9, 0.1, 0.15),
	"ar_ziking_12": Color(1.0, 0.5, 0.15), "ar_ziking_15": Color(0.25, 0.55, 1.0), "ar_ziking_20": Color(1.0, 0.8, 0.35),
	"ar_star_04": Color(1.0, 0.8, 0.25), "ar_star_07": Color(1.0, 0.45, 0.3), "ar_star_09": Color(0.75, 0.55, 1.0),
	"ar_star_11": Color(1.0, 0.85, 0.4), "ar_star_20": Color(0.5, 0.45, 1.0),
	"ar_ella_09": Color(0.45, 0.5, 0.3), "ar_ep_01": Color(0.5, 0.8, 1.0), "ar_goodshina_02": Color(0.3, 0.3, 0.35),
	"ar_goodshina_09": Color(0.85, 0.88, 0.95), "ar_goodshina_18": Color(0.25, 0.25, 0.28),
}

const ITEMS := [
	{"id": "ar_ziking_01", "hero": "ziking", "n": 1, "name": "Ash Steel Sword", "model": "sword", "grade": "C", "kind": "melee", "damage": 40, "cooldown": 0.45, "params": {"hits": 3, "burn": 6}, "job": "Main sword, 3-hit combo, burns enemy", "cost": 0},
	{"id": "ar_ziking_02", "hero": "ziking", "n": 2, "name": "Command Blade", "model": "sword_short", "grade": "B", "kind": "buff", "damage": 30, "cooldown": 12.0, "params": {"secs": 5, "mult": 1.35, "team": true, "strike": true}, "job": "Orders team buff, +damage for 5s", "cost": -1},
	{"id": "ar_ziking_03", "hero": "ziking", "n": 3, "name": "Guardian Shield", "model": "shield_round", "grade": "B", "kind": "shield", "damage": 0, "cooldown": 10.0, "params": {"secs": 5, "block": 1.0}, "job": "Blocks all front damage", "cost": -1},
	{"id": "ar_ziking_04", "hero": "ziking", "n": 4, "name": "Shockwave Hammer", "model": "hammer", "grade": "A", "kind": "area", "damage": 70, "cooldown": 6.0, "params": {"radius": 6, "knock": 7}, "job": "Slam ground, knocks all nearby enemies down", "cost": -1},
	{"id": "ar_ziking_05", "hero": "ziking", "n": 5, "name": "Control Spear", "model": "spear", "grade": "A", "kind": "throw", "damage": 55, "cooldown": 5.0, "params": {"freeze": 2}, "job": "Throws and freezes enemy 2s", "cost": -1},
	{"id": "ar_ziking_06", "hero": "ziking", "n": 6, "name": "Vanguard Axe", "model": "axe", "grade": "B", "kind": "melee", "damage": 85, "cooldown": 1.1, "params": {"breaker": true, "knock": 3}, "job": "Heavy slow hit, breaks shield", "cost": -1},
	{"id": "ar_ziking_07", "hero": "ziking", "n": 7, "name": "BQ Blaster", "model": "blaster", "grade": "B", "kind": "shot", "damage": 24, "cooldown": 0.25, "params": {"count": 1, "color": "blue"}, "job": "Shoots blue energy bolts", "cost": -1},
	{"id": "ar_ziking_08", "hero": "ziking", "n": 8, "name": "Leader Katana", "model": "katana", "grade": "A", "kind": "melee", "damage": 34, "cooldown": 0.28, "params": {"hits": 4}, "job": "Fast slash, builds combo fast", "cost": -1},
	{"id": "ar_ziking_09", "hero": "ziking", "n": 9, "name": "Stone Breaker", "model": "hammer_stone", "grade": "A", "kind": "melee", "damage": 95, "cooldown": 1.2, "params": {"breaker": true, "knock": 5, "armor": 2.0}, "job": "Smashes walls / armored enemies", "cost": -1},
	{"id": "ar_ziking_10", "hero": "ziking", "n": 10, "name": "Thunder Mace", "model": "mace", "grade": "A", "kind": "melee", "damage": 50, "cooldown": 0.7, "params": {"stun": 1.5}, "job": "Stuns enemy on hit", "cost": -1},
	{"id": "ar_ziking_11", "hero": "ziking", "n": 11, "name": "Royal Dagger", "model": "dagger", "grade": "B", "kind": "melee", "damage": 36, "cooldown": 0.3, "params": {"back": 2.5, "range": 2.6}, "job": "Quick stab from behind, extra damage", "cost": -1},
	{"id": "ar_ziking_12", "hero": "ziking", "n": 12, "name": "Ash Bow", "model": "bow", "grade": "A", "kind": "shot", "damage": 48, "cooldown": 0.8, "params": {"count": 1, "burn": 8, "arrow": true, "range": 45}, "job": "Long-range fire arrows", "cost": -1},
	{"id": "ar_ziking_13", "hero": "ziking", "n": 13, "name": "War Gauntlets", "model": "gauntlets", "grade": "B", "kind": "melee", "damage": 22, "cooldown": 0.2, "params": {"hits": 5, "range": 2.4}, "job": "Punch combo, no weapon needed", "cost": -1},
	{"id": "ar_ziking_14", "hero": "ziking", "n": 14, "name": "Titan Sword", "model": "greatsword", "grade": "S", "kind": "melee", "damage": 150, "cooldown": 1.6, "params": {"arc": 200, "range": 4.6}, "job": "Very heavy, very high damage, slow", "cost": -1},
	{"id": "ar_ziking_15", "hero": "ziking", "n": 15, "name": "Blue Flame Blade", "model": "sword_flame", "grade": "S", "kind": "melee", "damage": 60, "cooldown": 0.5, "params": {"fire_ground": 4, "burn": 10}, "job": "Leaves fire on ground", "cost": -1},
	{"id": "ar_ziking_16", "hero": "ziking", "n": 16, "name": "Commander Rifle", "model": "rifle", "grade": "S", "kind": "shot", "damage": 70, "cooldown": 1.0, "params": {"count": 1, "range": 70, "team_fire": 3}, "job": "Long-range, calls team fire", "cost": -1},
	{"id": "ar_ziking_17", "hero": "ziking", "n": 17, "name": "Justice Sword", "model": "sword_scales", "grade": "S", "kind": "melee", "damage": 70, "cooldown": 0.55, "params": {"boss": 2.5}, "job": "Strong vs bosses", "cost": -1},
	{"id": "ar_ziking_18", "hero": "ziking", "n": 18, "name": "Crown Shield", "model": "shield_kite", "grade": "SS", "kind": "shield", "damage": 0, "cooldown": 12.0, "params": {"secs": 6, "block": 0.8, "heal": 25}, "job": "Shield + heals Ziking small", "cost": -1},
	{"id": "ar_ziking_19", "hero": "ziking", "n": 19, "name": "Earthquake Staff", "model": "staff_rock", "grade": "SS", "kind": "area", "damage": 60, "cooldown": 9.0, "params": {"radius": 10, "stun": 2.5, "quake": true}, "job": "Shakes ground, stuns all", "cost": -1},
	{"id": "ar_ziking_20", "hero": "ziking", "n": 20, "name": "Founder Greatsword", "model": "greatsword_gold", "grade": "SSS", "kind": "melee", "damage": 220, "cooldown": 1.8, "params": {"arc": 240, "range": 5.2, "wave": true}, "job": "Ultimate sword, biggest damage", "cost": -1},
	{"id": "ar_star_01", "hero": "star", "n": 1, "name": "Twin Blades", "model": "twin", "grade": "C", "kind": "melee", "damage": 30, "cooldown": 0.3, "params": {"hits": 2, "air": 1.5}, "job": "Main, fast double slash in air", "cost": 0},
	{"id": "ar_star_02", "hero": "star", "n": 2, "name": "Star Nova Sword", "model": "sword", "grade": "S", "kind": "area", "damage": 120, "cooldown": 8.0, "params": {"radius": 7, "charge": 0.8}, "job": "Charges nova explosion", "cost": -1},
	{"id": "ar_star_03", "hero": "star", "n": 3, "name": "Energy Bow", "model": "bow", "grade": "A", "kind": "shot", "damage": 40, "cooldown": 0.6, "params": {"count": 1, "arrow": true, "range": 45}, "job": "Shoots energy arrows while flying", "cost": -1},
	{"id": "ar_star_04", "hero": "star", "n": 4, "name": "Solar Dagger", "model": "dagger_sun", "grade": "A", "kind": "throw", "damage": 42, "cooldown": 1.6, "params": {"returns": true}, "job": "Throws and returns like boomerang", "cost": -1},
	{"id": "ar_star_05", "hero": "star", "n": 5, "name": "Sky Katana", "model": "katana", "grade": "A", "kind": "melee", "damage": 48, "cooldown": 0.45, "params": {"lift": true}, "job": "Air slash, lifts enemy up", "cost": -1},
	{"id": "ar_star_06", "hero": "star", "n": 6, "name": "Laser Lance", "model": "spear", "grade": "S", "kind": "shot", "damage": 65, "cooldown": 1.2, "params": {"beam": true, "range": 16, "pierce": true}, "job": "Long laser thrust", "cost": -1},
	{"id": "ar_star_07", "hero": "star", "n": 7, "name": "Phoenix Blades", "model": "twin_fire", "grade": "SS", "kind": "melee", "damage": 55, "cooldown": 0.4, "params": {"hits": 2, "burn": 10, "revive": true}, "job": "Burns enemy, revives Star once", "cost": -1},
	{"id": "ar_star_08", "hero": "star", "n": 8, "name": "Comet Staff", "model": "staff_orb", "grade": "S", "kind": "area", "damage": 110, "cooldown": 7.0, "params": {"radius": 5, "sky": true}, "job": "Drops comet from sky", "cost": -1},
	{"id": "ar_star_09", "hero": "star", "n": 9, "name": "Aurora Blade", "model": "sword_curved", "grade": "A", "kind": "melee", "damage": 45, "cooldown": 0.45, "params": {"freeze": 1.5, "slow": true}, "job": "Freezes + slows enemy", "cost": -1},
	{"id": "ar_star_10", "hero": "star", "n": 10, "name": "Starlight Pistol", "model": "pistol", "grade": "B", "kind": "shot", "damage": 16, "cooldown": 0.14, "params": {"count": 1}, "job": "Fast energy shots", "cost": -1},
	{"id": "ar_star_11", "hero": "star", "n": 11, "name": "Divine Sword", "model": "sword_gold", "grade": "SSS", "kind": "melee", "damage": 160, "cooldown": 0.6, "params": {"golden": true, "arc": 160}, "job": "Highest grade, golden damage", "cost": -1},
	{"id": "ar_star_12", "hero": "star", "n": 12, "name": "Mythic Blade", "model": "sword_rune", "grade": "SS", "kind": "melee", "damage": 90, "cooldown": 0.8, "params": {"tp": true, "range": 12}, "job": "Teleports Star to enemy on hit", "cost": -1},
	{"id": "ar_star_13", "hero": "star", "n": 13, "name": "Legendary Saber", "model": "saber", "grade": "S", "kind": "melee", "damage": 80, "cooldown": 0.9, "params": {"arc": 360, "range": 4.5}, "job": "Wide spin attack", "cost": -1},
	{"id": "ar_star_14", "hero": "star", "n": 14, "name": "Epic Twin Swords", "model": "twin", "grade": "A", "kind": "melee", "damage": 40, "cooldown": 0.35, "params": {"hits": 2, "air": 2.0}, "job": "Double damage in air", "cost": -1},
	{"id": "ar_star_15", "hero": "star", "n": 15, "name": "Rare Blade", "model": "sword", "grade": "B", "kind": "melee", "damage": 36, "cooldown": 0.4, "params": {"hits": 2}, "job": "Balanced starter upgrade", "cost": -1},
	{"id": "ar_star_16", "hero": "star", "n": 16, "name": "Common Sword", "model": "sword", "grade": "C", "kind": "melee", "damage": 28, "cooldown": 0.4, "params": {}, "job": "Basic starter sword", "cost": -1},
	{"id": "ar_star_17", "hero": "star", "n": 17, "name": "Cosmic Whip", "model": "whip", "grade": "A", "kind": "whip", "damage": 30, "cooldown": 3.0, "params": {"pull": true}, "job": "Pulls enemy close", "cost": -1},
	{"id": "ar_star_18", "hero": "star", "n": 18, "name": "Nova Blaster", "model": "blaster", "grade": "S", "kind": "shot", "damage": 50, "cooldown": 0.7, "params": {"count": 1, "explode": 3.5}, "job": "Shoots exploding stars", "cost": -1},
	{"id": "ar_star_19", "hero": "star", "n": 19, "name": "Feather Daggers", "model": "dagger_pair", "grade": "A", "kind": "throw", "damage": 22, "cooldown": 1.5, "params": {"count": 5}, "job": "5 fast throws", "cost": -1},
	{"id": "ar_star_20", "hero": "star", "n": 20, "name": "Galaxy Sword", "model": "greatsword_galaxy", "grade": "SSS", "kind": "shot", "damage": 90, "cooldown": 1.4, "params": {"beam": true, "count": 3, "range": 28, "pierce": true}, "job": "Ultimate, shoots star beams", "cost": -1},
	{"id": "ar_ella_01", "hero": "ella", "n": 1, "name": "Tech Saber", "model": "saber", "grade": "C", "kind": "melee", "damage": 36, "cooldown": 0.38, "params": {"hits": 2, "hack": 1.0}, "job": "Main, cuts + hacks enemy", "cost": 0},
	{"id": "ar_ella_02", "hero": "ella", "n": 2, "name": "Hack Blaster", "model": "blaster", "grade": "S", "kind": "shot", "damage": 20, "cooldown": 6.0, "params": {"friendly": 3}, "job": "Hacks enemy, turns it friendly 3s", "cost": -1},
	{"id": "ar_ella_03", "hero": "ella", "n": 3, "name": "Drone Blade", "model": "drone_blade", "grade": "A", "kind": "drone", "damage": 30, "cooldown": 8.0, "params": {"secs": 8}, "job": "Blade flies with drone", "cost": -1},
	{"id": "ar_ella_04", "hero": "ella", "n": 4, "name": "Plasma Rifle", "model": "rifle", "grade": "A", "kind": "shot", "damage": 46, "cooldown": 0.5, "params": {"armor": 2.0, "burn": 6}, "job": "Shoots plasma, melts armor", "cost": -1},
	{"id": "ar_ella_05", "hero": "ella", "n": 5, "name": "Circuit Dagger", "model": "dagger", "grade": "B", "kind": "melee", "damage": 30, "cooldown": 0.3, "params": {"stun": 1.5, "robot": true}, "job": "Stuns robots / tech enemies", "cost": -1},
	{"id": "ar_ella_06", "hero": "ella", "n": 6, "name": "Nano Sword", "model": "sword_crystal", "grade": "A", "kind": "melee", "damage": 44, "cooldown": 0.45, "params": {"heal": 6}, "job": "Heals Ella on hit", "cost": -1},
	{"id": "ar_ella_07", "hero": "ella", "n": 7, "name": "Override Staff", "model": "staff_orb", "grade": "S", "kind": "shot", "damage": 25, "cooldown": 7.0, "params": {"disarm": 4}, "job": "Disables enemy weapon", "cost": -1},
	{"id": "ar_ella_08", "hero": "ella", "n": 8, "name": "Cyber Katana", "model": "katana", "grade": "A", "kind": "melee", "damage": 36, "cooldown": 0.26, "params": {"hits": 3}, "job": "Fast tech slash", "cost": -1},
	{"id": "ar_ella_09", "hero": "ella", "n": 9, "name": "EMP Grenade", "model": "grenade", "grade": "S", "kind": "area", "damage": 40, "cooldown": 9.0, "params": {"radius": 8, "stun": 3, "ahead": 8, "emp": true}, "job": "Shuts down all electronics nearby", "cost": -1},
	{"id": "ar_ella_10", "hero": "ella", "n": 10, "name": "Laser Pistol", "model": "pistol", "grade": "B", "kind": "shot", "damage": 40, "cooldown": 0.6, "params": {"range": 60, "precise": true}, "job": "Precise long shot", "cost": -1},
	{"id": "ar_ella_11", "hero": "ella", "n": 11, "name": "Data Blade", "model": "sword_data", "grade": "S", "kind": "melee", "damage": 50, "cooldown": 0.5, "params": {"reveal": 10}, "job": "Steals enemy data, reveals map", "cost": -1},
	{"id": "ar_ella_12", "hero": "ella", "n": 12, "name": "Mech Gauntlet", "model": "gauntlet", "grade": "A", "kind": "melee", "damage": 90, "cooldown": 1.1, "params": {"breaker": true, "knock": 6, "range": 2.6}, "job": "Big punch, breaks walls", "cost": -1},
	{"id": "ar_ella_13", "hero": "ella", "n": 13, "name": "Quantum Bow", "model": "bow", "grade": "SS", "kind": "shot", "damage": 55, "cooldown": 4.0, "params": {"arrow": true, "tp": true, "range": 40}, "job": "Arrow teleports Ella to target", "cost": -1},
	{"id": "ar_ella_14", "hero": "ella", "n": 14, "name": "Firewall Shield", "model": "shield_tech", "grade": "S", "kind": "shield", "damage": 0, "cooldown": 10.0, "params": {"secs": 6, "block": 1.0}, "job": "Blocks hacks + bullets", "cost": -1},
	{"id": "ar_ella_15", "hero": "ella", "n": 15, "name": "Tech Whip", "model": "whip", "grade": "A", "kind": "whip", "damage": 28, "cooldown": 3.0, "params": {"pull": true, "items": true}, "job": "Grabs items / enemies", "cost": -1},
	{"id": "ar_ella_16", "hero": "ella", "n": 16, "name": "Hologram Sword", "model": "sword_holo", "grade": "SS", "kind": "decoy", "damage": 40, "cooldown": 12.0, "params": {"secs": 6}, "job": "Creates fake Ella to confuse enemy", "cost": -1},
	{"id": "ar_ella_17", "hero": "ella", "n": 17, "name": "AI Blaster", "model": "blaster", "grade": "S", "kind": "shot", "damage": 26, "cooldown": 0.3, "params": {"homing": true}, "job": "Auto-aims at enemy", "cost": -1},
	{"id": "ar_ella_18", "hero": "ella", "n": 18, "name": "Portal Gun", "model": "blaster_portal", "grade": "SS", "kind": "portal", "damage": 0, "cooldown": 5.0, "params": {"dist": 14}, "job": "Opens teleport portal", "cost": -1},
	{"id": "ar_ella_19", "hero": "ella", "n": 19, "name": "Cyber Axe", "model": "axe", "grade": "A", "kind": "melee", "damage": 80, "cooldown": 1.0, "params": {"breaker": true}, "job": "Heavy tech chop", "cost": -1},
	{"id": "ar_ella_20", "hero": "ella", "n": 20, "name": "Overdrive Cannon", "model": "cannon", "grade": "SSS", "kind": "shot", "damage": 180, "cooldown": 6.0, "params": {"explode": 7, "buff": {"secs": 6, "mult": 1.3}}, "job": "Ultimate, huge blast + buffs team", "cost": -1},
	{"id": "ar_ep_01", "hero": "ep", "n": 1, "name": "Glove Blades", "model": "gauntlet_blades", "grade": "C", "kind": "melee", "damage": 24, "cooldown": 0.18, "params": {"hits": 4, "range": 2.6}, "job": "Main, super-fast punches + slashes", "cost": 0},
	{"id": "ar_ep_02", "hero": "ep", "n": 2, "name": "Speed Katana", "model": "katana", "grade": "A", "kind": "melee", "damage": 42, "cooldown": 0.3, "params": {"run": true}, "job": "Slash while running, no slow down", "cost": -1},
	{"id": "ar_ep_03", "hero": "ep", "n": 3, "name": "Electric Dagger", "model": "dagger", "grade": "B", "kind": "melee", "damage": 30, "cooldown": 0.3, "params": {"stun": 1.2}, "job": "Stuns on hit", "cost": -1},
	{"id": "ar_ep_04", "hero": "ep", "n": 4, "name": "Blade Shot Pistol", "model": "pistol", "grade": "A", "kind": "shot", "damage": 34, "cooldown": 0.35, "params": {"blade": true}, "job": "Shoots energy blades", "cost": -1},
	{"id": "ar_ep_05", "hero": "ep", "n": 5, "name": "Volt Sword", "model": "sword", "grade": "A", "kind": "melee", "damage": 48, "cooldown": 0.45, "params": {"chain": 2}, "job": "Electric slash, chains to 2 enemies", "cost": -1},
	{"id": "ar_ep_06", "hero": "ep", "n": 6, "name": "Lightning Spear", "model": "spear", "grade": "S", "kind": "throw", "damage": 70, "cooldown": 3.0, "params": {"stun": 1.0, "lightning": true}, "job": "Throws lightning spear", "cost": -1},
	{"id": "ar_ep_07", "hero": "ep", "n": 7, "name": "Turbo Axe", "model": "axe", "grade": "A", "kind": "melee", "damage": 55, "cooldown": 1.2, "params": {"arc": 360, "dash": 8}, "job": "Spin attack while dashing", "cost": -1},
	{"id": "ar_ep_08", "hero": "ep", "n": 8, "name": "Surge Blaster", "model": "blaster", "grade": "A", "kind": "shot", "damage": 45, "cooldown": 0.8, "params": {"knock": 6}, "job": "Electric blast, knocks back", "cost": -1},
	{"id": "ar_ep_09", "hero": "ep", "n": 9, "name": "Rapid Blades", "model": "twin", "grade": "S", "kind": "melee", "damage": 20, "cooldown": 1.0, "params": {"hits": 4, "rapid": true}, "job": "4 hits in 1 second", "cost": -1},
	{"id": "ar_ep_10", "hero": "ep", "n": 10, "name": "Storm Bow", "model": "bow", "grade": "S", "kind": "shot", "damage": 44, "cooldown": 0.6, "params": {"arrow": true, "lightning": true, "chain": 1}, "job": "Shoots lightning arrows", "cost": -1},
	{"id": "ar_ep_11", "hero": "ep", "n": 11, "name": "Flash Saber", "model": "saber", "grade": "A", "kind": "melee", "damage": 40, "cooldown": 0.6, "params": {"blind": 1.0}, "job": "Blinds enemy 1s", "cost": -1},
	{"id": "ar_ep_12", "hero": "ep", "n": 12, "name": "Thunder Gauntlet", "model": "gauntlet", "grade": "S", "kind": "melee", "damage": 60, "cooldown": 1.0, "params": {"explode": 4, "range": 2.6}, "job": "Punch = thunder explosion", "cost": -1},
	{"id": "ar_ep_13", "hero": "ep", "n": 13, "name": "Speed Rifle", "model": "rifle", "grade": "S", "kind": "shot", "damage": 22, "cooldown": 0.12, "params": {"run": true}, "job": "Shoots while running fast", "cost": -1},
	{"id": "ar_ep_14", "hero": "ep", "n": 14, "name": "Energy Claws", "model": "claws", "grade": "A", "kind": "melee", "damage": 34, "cooldown": 0.3, "params": {"hits": 2, "climb": true, "range": 2.6}, "job": "Climb walls + slash", "cost": -1},
	{"id": "ar_ep_15", "hero": "ep", "n": 15, "name": "Hyper Blade", "model": "sword_thin", "grade": "B", "kind": "melee", "damage": 18, "cooldown": 0.12, "params": {}, "job": "Fastest sword, low damage", "cost": -1},
	{"id": "ar_ep_16", "hero": "ep", "n": 16, "name": "Electric Whip", "model": "whip", "grade": "A", "kind": "whip", "damage": 30, "cooldown": 2.5, "params": {"self": true}, "job": "Pulls EP to enemy fast", "cost": -1},
	{"id": "ar_ep_17", "hero": "ep", "n": 17, "name": "Dash Dagger", "model": "dagger", "grade": "S", "kind": "melee", "damage": 60, "cooldown": 2.0, "params": {"dash": 7}, "job": "Dash + stab combo", "cost": -1},
	{"id": "ar_ep_18", "hero": "ep", "n": 18, "name": "Sonic Sword", "model": "sword_sonic", "grade": "S", "kind": "melee", "damage": 40, "cooldown": 1.2, "params": {"wave": true, "knock": 8}, "job": "Sound wave pushes enemies", "cost": -1},
	{"id": "ar_ep_19", "hero": "ep", "n": 19, "name": "Striker Pistol", "model": "pistol", "grade": "B", "kind": "shot", "damage": 18, "cooldown": 0.18, "params": {"run": true}, "job": "Quick shots while sprinting", "cost": -1},
	{"id": "ar_ep_20", "hero": "ep", "n": 20, "name": "Lightning Greatsword", "model": "greatsword", "grade": "SSS", "kind": "area", "damage": 170, "cooldown": 6.0, "params": {"radius": 9, "strikes": 6, "slash": true}, "job": "Ultimate, lightning storm slash", "cost": -1},
	{"id": "ar_goodshina_01", "hero": "goodshina", "n": 1, "name": "Volt Katana", "model": "katana", "grade": "C", "kind": "melee", "damage": 36, "cooldown": 0.34, "params": {"hits": 2, "chain": 1}, "job": "Main, yellow lightning slash", "cost": 0},
	{"id": "ar_goodshina_02", "hero": "goodshina", "n": 2, "name": "Shadow Dagger", "model": "dagger_shadow", "grade": "A", "kind": "melee", "damage": 40, "cooldown": 0.4, "params": {"back": 4.0, "silent": true}, "job": "Silent kill from behind", "cost": -1},
	{"id": "ar_goodshina_03", "hero": "goodshina", "n": 3, "name": "Thunder Blade", "model": "sword", "grade": "A", "kind": "melee", "damage": 46, "cooldown": 0.45, "params": {"bolt": 12}, "job": "Thunder on every hit", "cost": -1},
	{"id": "ar_goodshina_04", "hero": "goodshina", "n": 4, "name": "Stealth Bow", "model": "bow", "grade": "A", "kind": "shot", "damage": 55, "cooldown": 0.9, "params": {"arrow": true, "silent": true, "range": 50}, "job": "Silent long-range arrow", "cost": -1},
	{"id": "ar_goodshina_05", "hero": "goodshina", "n": 5, "name": "Yellow Lightning Sword", "model": "sword_glow", "grade": "S", "kind": "melee", "damage": 50, "cooldown": 0.5, "params": {"chain": 3}, "job": "Chains lightning to 3 enemies", "cost": -1},
	{"id": "ar_goodshina_06", "hero": "goodshina", "n": 6, "name": "Ghost Pistol", "model": "pistol_ghost", "grade": "B", "kind": "shot", "damage": 30, "cooldown": 0.35, "params": {"silent": true}, "job": "Silent shot, no sound", "cost": -1},
	{"id": "ar_goodshina_07", "hero": "goodshina", "n": 7, "name": "Night Katana", "model": "katana", "grade": "A", "kind": "melee", "damage": 42, "cooldown": 0.4, "params": {"night": 1.6}, "job": "Stronger at night / in dark", "cost": -1},
	{"id": "ar_goodshina_08", "hero": "goodshina", "n": 8, "name": "Storm Daggers", "model": "dagger_pair", "grade": "A", "kind": "throw", "damage": 30, "cooldown": 1.6, "params": {"count": 3, "lightning": true}, "job": "Throw 3 lightning daggers", "cost": -1},
	{"id": "ar_goodshina_09", "hero": "goodshina", "n": 9, "name": "Vanish Blade", "model": "sword_curved", "grade": "S", "kind": "melee", "damage": 44, "cooldown": 3.0, "params": {"invis": 2.0}, "job": "Hit = Goodshina turns invisible 2s", "cost": -1},
	{"id": "ar_goodshina_10", "hero": "goodshina", "n": 10, "name": "Electric Shuriken", "model": "shuriken", "grade": "A", "kind": "throw", "damage": 28, "cooldown": 0.8, "params": {"count": 2, "spin": true}, "job": "Throws spinning electric stars", "cost": -1},
	{"id": "ar_goodshina_11", "hero": "goodshina", "n": 11, "name": "Silent Rifle", "model": "rifle", "grade": "S", "kind": "shot", "damage": 80, "cooldown": 1.4, "params": {"silent": true, "range": 80}, "job": "Long shot, no noise, no alert", "cost": -1},
	{"id": "ar_goodshina_12", "hero": "goodshina", "n": 12, "name": "Ambush Axe", "model": "axe", "grade": "S", "kind": "melee", "damage": 70, "cooldown": 1.0, "params": {"ambush": 1.5}, "job": "+50% damage from invisibility", "cost": -1},
	{"id": "ar_goodshina_13", "hero": "goodshina", "n": 13, "name": "Thunder Staff", "model": "staff_orb", "grade": "S", "kind": "area", "damage": 100, "cooldown": 6.0, "params": {"radius": 4, "strikes": 1, "sky": true}, "job": "Calls 1 lightning from sky", "cost": -1},
	{"id": "ar_goodshina_14", "hero": "goodshina", "n": 14, "name": "Phantom Whip", "model": "whip", "grade": "A", "kind": "whip", "damage": 30, "cooldown": 3.0, "params": {"pull": true, "silent": true}, "job": "Grabs enemy silently", "cost": -1},
	{"id": "ar_goodshina_15", "hero": "goodshina", "n": 15, "name": "Yellow Spear", "model": "spear", "grade": "A", "kind": "throw", "damage": 50, "cooldown": 2.0, "params": {"lightning": true}, "job": "Throws yellow bolt", "cost": -1},
	{"id": "ar_goodshina_16", "hero": "goodshina", "n": 16, "name": "Recon Blade", "model": "sword_recon", "grade": "B", "kind": "melee", "damage": 36, "cooldown": 0.45, "params": {"mark": 20}, "job": "Marks enemies on map on hit", "cost": -1},
	{"id": "ar_goodshina_17", "hero": "goodshina", "n": 17, "name": "Lightning Claws", "model": "claws", "grade": "A", "kind": "melee", "damage": 32, "cooldown": 0.28, "params": {"hits": 2, "climb": true, "range": 2.6}, "job": "Fast climb + slash", "cost": -1},
	{"id": "ar_goodshina_18", "hero": "goodshina", "n": 18, "name": "Shadow Sword", "model": "sword_shadow", "grade": "SS", "kind": "melee", "damage": 65, "cooldown": 0.5, "params": {"unblockable": true}, "job": "Invisible sword, enemy can't block", "cost": -1},
	{"id": "ar_goodshina_19", "hero": "goodshina", "n": 19, "name": "Storm Blaster", "model": "blaster", "grade": "S", "kind": "shot", "damage": 40, "cooldown": 0.6, "params": {"explode": 3, "lightning": true}, "job": "Shoots thunder balls", "cost": -1},
	{"id": "ar_goodshina_20", "hero": "goodshina", "n": 20, "name": "Thunderstorm Greatsword", "model": "greatsword", "grade": "SSS", "kind": "area", "damage": 160, "cooldown": 7.0, "params": {"radius": 12, "strikes": 5}, "job": "Ultimate, 5 lightning strikes at once", "cost": -1},]

static func for_hero(hero_id: String) -> Array:
	var out: Array = []
	for it in ITEMS:
		if String(it["hero"]) == hero_id:
			out.append(it)
	return out

static func find(item_id: String) -> Dictionary:
	for it in ITEMS:
		if String(it["id"]) == item_id:
			return it
	return {}

static func starter_id(hero_id: String) -> String:
	return "ar_%s_01" % hero_id

static func icon_path(item: Dictionary) -> String:
	return "res://assets/ui/arsenal/%s/%02d.jpg" % [item["hero"], int(item["n"])]

static func icon(item: Dictionary) -> Texture2D:
	var p := icon_path(item)
	return load(p) as Texture2D if ResourceLoader.exists(p) else null

static func palette(item: Dictionary) -> Dictionary:
	var pal: Dictionary = (PALETTES.get(String(item.get("hero", "ziking")), PALETTES["ziking"]) as Dictionary).duplicate()
	if GLOW_OVERRIDES.has(String(item.get("id", ""))):
		pal["glow"] = GLOW_OVERRIDES[String(item["id"])]
	return pal

static func grade_color(item: Dictionary) -> Color:
	return GRADE_COLORS.get(String(item.get("grade", "C")), Color.WHITE)

static func grade_rank(item: Dictionary) -> int:
	return GRADES.find(String(item.get("grade", "C")))

static func cost(item: Dictionary) -> int:
	return BQPriceList.credits(String(item["id"]), int(item.get("cost", -1)))

static func on_sale(item: Dictionary) -> bool:
	return BQPriceList.is_enabled(String(item["id"]))

static func price_text(item: Dictionary) -> String:
	var c := cost(item)
	if c == 0:
		return "FREE"
	if c < 0:
		return "PRICE SOON"
	return "%d CREDITS" % c

## Short "what it does" line under the name, from the kind and the params.
static func stat_line(item: Dictionary) -> String:
	var k := String(item["kind"])
	var d := int(item["damage"])
	var cd := float(item["cooldown"])
	match k:
		"shield":
			return "SHIELD %ds" % int(item["params"].get("secs", 5))
		"buff":
			return "TEAM +%d%% DMG %ds" % [int((float(item["params"].get("mult", 1.3)) - 1.0) * 100.0), int(item["params"].get("secs", 5))]
		"portal":
			return "TELEPORT %dm" % int(item["params"].get("dist", 12))
		"decoy":
			return "DECOY %ds" % int(item["params"].get("secs", 6))
	return "DMG %d  •  %s" % [d, ("%.1fs" % cd) if cd >= 1.0 else ("%.2fs" % cd)]
