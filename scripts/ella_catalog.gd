extends RefCounted
class_name BQEllaCatalog
## Everything Ella can buy or hire in her STORE, with credit prices.
##
## kind:
##   "guards"  — security contract; uses BQGameState.hire_bodyguards(tier)
##   "car"     — hired car(s) for her convoy; "cars" lists the convoy line-up (lead → tail)
##   "heli"    — hired helicopter for pick-ups and extraction
##   "jet"     — private jet (trip to her island marina)
##   "yacht"   — superyacht moored at the island marina
##   "weapon"  — owned for good; added to Ella's weapon wheel and equipped on purchase
##   "tech"    — owned for good; passive gadget (effect key)
## minutes: rental length (0 = owned for good). Buying a rental again adds time.
## To change a price, edit "price" here — the store, buttons and tests all read from this table.
const FLEET := "res://assets/world/landly_city/models/ella_fleet/"
const PEOPLE := "res://assets/world/landly_city/models/people/"
const HELI := "res://assets/world/landly_city/models/vehicles/bq_helicopter.glb"

const CATEGORIES := [
	{"id": "security", "name": "SECURITY"},
	{"id": "convoy", "name": "CONVOY & CARS"},
	{"id": "air", "name": "HELICOPTERS & JET"},
	{"id": "sea", "name": "YACHT"},
	{"id": "weapons", "name": "WEAPONS"},
	{"id": "tech", "name": "TECH"},
]

const ITEMS := [
	# ---------------------------------------------------------------- security
	{"id": "escort", "cat": "security", "kind": "guards", "tier": "escort", "name": "Escort Officer", "price": 150, "minutes": 10, "model": PEOPLE + "bodyguard_01.glb",
		"desc": "One armed close-protection officer in a tailored suit. Shadows Ella and returns fire.", "stats": "1 guard • carbine"},
	{"id": "close_protection", "cat": "security", "kind": "guards", "tier": "close_protection", "name": "Close Protection", "price": 260, "minutes": 15, "model": PEOPLE + "bodyguard_02.glb",
		"desc": "Two armed guards flank Ella, open doors and shoot anyone who attacks her.", "stats": "2 guards • carbines"},
	{"id": "elite_detail", "cat": "security", "kind": "guards", "tier": "elite_detail", "name": "Elite Detail", "price": 600, "minutes": 20, "model": PEOPLE + "bodyguard_04.glb",
		"desc": "Four-guard diamond formation with an SMG agent. Covers Ella and rushes her out under fire.", "stats": "4 guards • diamond formation"},
	{"id": "tactical_team", "cat": "security", "kind": "guards", "tier": "tactical_team", "name": "Tactical Response Team", "price": 950, "minutes": 25, "model": PEOPLE + "bodyguard_03.glb",
		"desc": "Six guards including plate-carrier operators. Rear guards hold back and suppress attackers while the rest evacuate Ella.", "stats": "6 guards • armour • suppression"},
	# ---------------------------------------------------------------- convoy & cars
	{"id": "convoy_suv", "cat": "convoy", "kind": "car", "name": "Armoured SUV", "price": 180, "minutes": 15, "model": FLEET + "convoy_suv.glb", "cars": ["convoy_suv"],
		"desc": "Black armoured SUV with emerald light bar and push bar. Drives in, a guard opens her door.", "stats": "1 car • 4 seats • armoured"},
	{"id": "executive_sedan", "cat": "convoy", "kind": "car", "name": "Executive Sedan", "price": 140, "minutes": 15, "model": FLEET + "executive_sedan.glb", "cars": ["executive_sedan"],
		"desc": "Pearl-white executive sedan for city travel in style.", "stats": "1 car • 4 seats"},
	{"id": "escort_van", "cat": "convoy", "kind": "car", "name": "Security Van", "price": 160, "minutes": 15, "model": FLEET + "escort_van.glb", "cars": ["escort_van"],
		"desc": "Blacked-out van that carries the guard team behind Ella's car.", "stats": "1 car • 6 seats"},
	{"id": "emerald_coupe", "cat": "convoy", "kind": "car", "name": "Emerald Coupe", "price": 220, "minutes": 15, "model": FLEET + "emerald_coupe.glb", "cars": ["emerald_coupe"],
		"desc": "Ella's emerald sports car. Fastest in the fleet — she drives, the convoy keeps up.", "stats": "1 car • 2 seats • fast", "speed": 1.35},
	{"id": "armored_suv", "cat": "convoy", "kind": "car", "name": "Blue-Light Interceptor", "price": 240, "minutes": 15, "model": FLEET + "armored_suv.glb", "cars": ["armored_suv"],
		"desc": "Gunmetal interceptor with blue strobes. Clears the road ahead of the convoy.", "stats": "1 car • 4 seats • armoured"},
	{"id": "tactical_pickup", "cat": "convoy", "kind": "car", "name": "Tactical Pickup", "price": 200, "minutes": 15, "model": FLEET + "tactical_pickup.glb", "cars": ["tactical_pickup"],
		"desc": "Rugged gunmetal pickup that rides at the tail of the convoy.", "stats": "1 car • 4 seats"},
	{"id": "convoy_3", "cat": "convoy", "kind": "car", "name": "Three-Car Convoy", "price": 480, "minutes": 20, "model": FLEET + "convoy_suv.glb", "cars": ["armored_suv", "convoy_suv", "escort_van"],
		"desc": "Interceptor lead, Ella's armoured SUV and the guard van behind.", "stats": "3 cars"},
	{"id": "convoy_5", "cat": "convoy", "kind": "car", "name": "Presidential Convoy", "price": 850, "minutes": 25, "model": FLEET + "executive_sedan.glb", "cars": ["armored_suv", "convoy_suv", "executive_sedan", "convoy_suv", "tactical_pickup"],
		"desc": "Five-car motorcade: two interceptors, Ella's sedan in the middle, SUV and pickup guarding the rear.", "stats": "5 cars"},
	# ---------------------------------------------------------------- air
	{"id": "heli_bq", "cat": "air", "kind": "heli", "name": "BQ Tech Copter", "price": 300, "minutes": 10, "model": HELI, "tint": Color(0.03, 0.035, 0.04),
		"desc": "Ella's black tech helicopter. Call it anywhere: it lands, she boards and flies out.", "stats": "pick-up • 4 seats"},
	{"id": "heli_vip", "cat": "air", "kind": "heli", "name": "VIP Executive Copter", "price": 420, "minutes": 10, "model": HELI, "tint": Color(0.9, 0.9, 0.92),
		"desc": "Pearl-white executive helicopter with a leather cabin.", "stats": "pick-up • 6 seats • faster", "speed": 1.3},
	{"id": "heli_stealth", "cat": "air", "kind": "heli", "name": "Stealth Gunship", "price": 650, "minutes": 10, "model": HELI, "tint": Color(0.12, 0.14, 0.12), "scale": 1.2,
		"desc": "Matte gunship. While it lands it fires on anyone attacking Ella.", "stats": "pick-up • armed • armoured", "armed": true},
	{"id": "private_jet", "cat": "air", "kind": "jet", "name": "Private Jet", "price": 1200, "minutes": 30, "model": FLEET + "private_jet.glb",
		"desc": "Ella's private jet. Fly from the airstrip to her private island marina and back.", "stats": "trip • 12 seats"},
	# ---------------------------------------------------------------- sea
	{"id": "superyacht", "cat": "sea", "kind": "yacht", "name": "Superyacht", "price": 1500, "minutes": 30, "model": FLEET + "superyacht.glb",
		"desc": "A 30 m superyacht moored at the island marina with a jacuzzi deck. Walk the decks, wade in the lagoon.", "stats": "trip • jacuzzi • lagoon"},
	# ---------------------------------------------------------------- weapons (owned)
	{"id": "w_pulse_pistol", "cat": "weapons", "kind": "weapon", "weapon": "Pulse Pistol", "name": "Pulse Pistol", "price": 250, "minutes": 0, "color": Color(0.2, 1.0, 0.5),
		"desc": "Compact emerald pulse pistol. Fast and accurate.", "stats": "DMG 26 • fast"},
	{"id": "w_arc_smg", "cat": "weapons", "kind": "weapon", "weapon": "Arc SMG", "name": "Arc SMG", "price": 450, "minutes": 0, "color": Color(0.3, 0.8, 1.0),
		"desc": "Electric-arc submachine gun. Very high fire rate.", "stats": "DMG 14 • rapid"},
	{"id": "w_rail_carbine", "cat": "weapons", "kind": "weapon", "weapon": "Rail Carbine", "name": "Rail Carbine", "price": 800, "minutes": 0, "color": Color(0.6, 0.9, 1.0),
		"desc": "Magnetic rail carbine. Long range, heavy hits.", "stats": "DMG 40 • long range"},
	{"id": "w_plasma_shotgun", "cat": "weapons", "kind": "weapon", "weapon": "Plasma Shotgun", "name": "Plasma Shotgun", "price": 900, "minutes": 0, "color": Color(1.0, 0.45, 0.2),
		"desc": "Close-range plasma blast that knocks attackers back.", "stats": "DMG 55 • close"},
	{"id": "w_emp_launcher", "cat": "weapons", "kind": "weapon", "weapon": "EMP Launcher", "name": "EMP Launcher", "price": 1100, "minutes": 0, "color": Color(0.4, 0.6, 1.0),
		"desc": "Fires an EMP charge that stuns machines and weakens soldiers.", "stats": "DMG 48 • stun"},
	{"id": "w_nano_sniper", "cat": "weapons", "kind": "weapon", "weapon": "Nano Sniper", "name": "Nano Sniper", "price": 1300, "minutes": 0, "color": Color(0.9, 0.3, 1.0),
		"desc": "Nano-round sniper rifle. One shot, huge damage, extreme range.", "stats": "DMG 90 • extreme range"},
	# ---------------------------------------------------------------- tech (owned)
	{"id": "t_drone_swarm", "cat": "tech", "kind": "tech", "effect": "drone_swarm", "name": "Recon Drone Swarm", "price": 500, "minutes": 0, "color": Color(0.2, 1.0, 0.5),
		"desc": "Her drones mark every attacker within 40 m so her guards engage sooner.", "stats": "guard range +60%"},
	{"id": "t_shield", "cat": "tech", "kind": "tech", "effect": "shield", "name": "Personal Shield Emitter", "price": 700, "minutes": 0, "color": Color(0.3, 0.8, 1.0),
		"desc": "Wrist emitter that absorbs a third of incoming damage.", "stats": "damage -33%"},
	{"id": "t_med_nano", "cat": "tech", "kind": "tech", "effect": "med_nano", "name": "Med-Nano Injector", "price": 400, "minutes": 0, "color": Color(1.0, 0.35, 0.4),
		"desc": "Regenerates Ella's health slowly while her guards cover her.", "stats": "+2 HP/s out of combat"},
	{"id": "t_hack_glove", "cat": "tech", "kind": "tech", "effect": "hack_glove", "name": "Override Glove", "price": 650, "minutes": 0, "color": Color(1.0, 0.85, 0.2),
		"desc": "Ella's hacks also make her guards' shots weaken targets for longer.", "stats": "suppression x2"},
	{"id": "t_holo_decoy", "cat": "tech", "kind": "tech", "effect": "holo_decoy", "name": "Holo Decoy", "price": 550, "minutes": 0, "color": Color(0.7, 0.4, 1.0),
		"desc": "When her health drops low, a hologram of Ella draws enemy fire for 6 seconds.", "stats": "auto decoy"},
	{"id": "t_satlink", "cat": "tech", "kind": "tech", "effect": "satlink", "name": "Satellite Uplink", "price": 800, "minutes": 0, "color": Color(0.2, 0.9, 1.0),
		"desc": "Calls arrive faster: cars and helicopters reach Ella in half the time.", "stats": "arrival x2 speed"},
]

static func get_item(id: String) -> Dictionary:
	for it in ITEMS:
		if String(it["id"]) == id:
			return BQPriceList.apply(it)
	return {}

static func items_in(cat: String) -> Array:
	var out: Array = []
	for it in ITEMS:
		if String(it["cat"]) == cat:
			out.append(it)
	return BQPriceList.for_sale(out)

static func weapon_items() -> Array:
	return items_in("weapons")
