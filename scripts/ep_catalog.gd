extends RefCounted
class_name BQEPCatalog
## EP STORE catalogue. Every price, pack size and rental length lives here so the owner can change them
## in one place. Prices are in coins (the game's credits). Real-money coin packs are not wired to a
## payment provider yet: while the game is in testing, the COINS tab adds coins for free (TEST MODE).

const TEST_MODE := true

## Blade packs: EP throws one electric blade per tap. When the count reaches 0 he falls back to fists.
const BLADE_PACKS := [
    {"id": "blades_10", "count": 10, "cost": 20},
    {"id": "blades_20", "count": 20, "cost": 35},
    {"id": "blades_30", "count": 30, "cost": 50},
    {"id": "blades_100", "count": 100, "cost": 150},
    {"id": "blades_1000", "count": 1000, "cost": 1200},
    {"id": "blades_1m", "count": 1000000, "cost": 50000},
]
## Blade subscriptions: unlimited blades for a length of real time (blades are not used up while active).
const BLADE_SUBSCRIPTIONS := [
    {"id": "bladesub_10m", "name": "BLADE PASS  10 MIN", "minutes": 10, "cost": 300},
    {"id": "bladesub_1h", "name": "BLADE PASS  1 HOUR", "minutes": 60, "cost": 1500},
    {"id": "bladesub_24h", "name": "BLADE PASS  24 HOURS", "minutes": 1440, "cost": 9000},
]
## Quick refill offered on the HUD when EP runs out of blades mid-fight.
const QUICK_REFILL_PACK := "blades_30"

## Powers. Super Speed is EP's own power and is always unlocked; the rest are bought once.
const POWERS := [
    {"id": "power_speed", "name": "SUPER SPEED", "cost": 0, "button": "SPEED (hold)",
        "blurb": "Hold SPEED and EP runs at super speed with an electric after-image trail. Let go to slow down.", "preview": "speed"},
    {"id": "power_blade_storm", "name": "BLADE STORM", "cost": 400, "button": "PWR",
        "blurb": "EP flings a fan of 8 spinning electric blades that home in on every enemy ahead. Uses no blade stock.", "preview": "blade_storm"},
    {"id": "power_surge", "name": "ELECTRIC SURGE", "cost": 900, "button": "SURGE",
        "blurb": "EP charges and explodes in a dome of lightning, hitting everyone within 10 m and stunning them.", "preview": "surge"},
    {"id": "power_rapid_strike", "name": "RAPID STRIKE", "cost": 300, "button": "ATTACK",
        "blurb": "Fists move at speed-force pace: every ATTACK lands a 5-hit lightning combo instead of one punch.", "preview": "rapid_strike"},
    {"id": "power_overdrive", "name": "SPEED OVERDRIVE", "cost": 500, "button": "SPEED (hold)",
        "blurb": "Raises super speed from 2.1x to 3.2x and leaves a damaging lightning wake behind EP.", "preview": "overdrive"},
    {"id": "power_storm_aura", "name": "STORM AURA", "cost": 600, "button": "always on",
        "blurb": "A crackling blue aura surrounds EP: takes 30% less damage and shocks enemies who get close.", "preview": "aura"},
]

## Firearms. Buying a gun includes its first ammo; ammo packs top it up.
## kind: single, double, spread, rail, auto, launcher, chain
const GUNS := [
    {"id": "gun_volt_pistol", "name": "VOLT PISTOL", "kind": "single", "cost": 250, "damage": 22, "rate": 0.2, "range": 42.0,
        "ammo": 60, "ammo_pack": 60, "ammo_cost": 25, "color": Color(0.35, 0.8, 1.0),
        "blurb": "Fast, accurate sidearm. One shock round per tap."},
    {"id": "gun_twin_arc", "name": "TWIN ARC SMGs", "kind": "double", "cost": 600, "damage": 14, "rate": 0.09, "range": 36.0,
        "ammo": 200, "ammo_pack": 200, "ammo_cost": 45, "color": Color(0.2, 0.95, 1.0),
        "blurb": "Double firearm: one SMG in each hand, firing left-right-left. Hold FIRE."},
    {"id": "gun_thunder_scatter", "name": "THUNDER SCATTER", "kind": "spread", "cost": 750, "damage": 12, "rate": 0.6, "range": 18.0,
        "ammo": 40, "ammo_pack": 40, "ammo_cost": 40, "color": Color(1.0, 0.85, 0.25),
        "blurb": "Shotgun that sprays 7 pellets in a wide cone. Hits several enemies at once."},
    {"id": "gun_rail_lance", "name": "RAIL LANCE", "kind": "rail", "cost": 1200, "damage": 90, "rate": 1.0, "range": 70.0,
        "ammo": 20, "ammo_pack": 20, "ammo_cost": 60, "color": Color(0.7, 0.5, 1.0),
        "blurb": "Charged beam that pierces through every enemy in a straight line."},
    {"id": "gun_storm_minigun", "name": "STORM MINIGUN", "kind": "auto", "cost": 1500, "damage": 11, "rate": 0.05, "range": 40.0,
        "ammo": 500, "ammo_pack": 500, "ammo_cost": 70, "color": Color(1.0, 0.55, 0.15),
        "blurb": "Spinning six-barrel gun. Hold FIRE for a non-stop stream of rounds."},
    {"id": "gun_shock_launcher", "name": "SHOCK LAUNCHER", "kind": "launcher", "cost": 1800, "damage": 80, "rate": 0.9, "range": 30.0,
        "ammo": 12, "ammo_pack": 12, "ammo_cost": 80, "color": Color(0.3, 1.0, 0.6),
        "blurb": "Lobs an electric grenade that explodes in a 5 m blast."},
    {"id": "gun_chain_rifle", "name": "CHAIN LIGHTNING RIFLE", "kind": "chain", "cost": 2200, "damage": 34, "rate": 0.35, "range": 45.0,
        "ammo": 60, "ammo_pack": 60, "ammo_cost": 75, "color": Color(0.55, 0.85, 1.0),
        "blurb": "Each shot jumps from the first enemy to 3 more nearby."},
]

## Drones rented for a length of play time. They follow EP and attack on their own.
const DRONES := [
    {"id": "drone_gun", "name": "DRONE GUN", "blurb": "A gun drone that hovers by EP's shoulder and fires at the nearest enemy.",
        "plans": [{"minutes": 1, "cost": 120}, {"minutes": 5, "cost": 500}, {"minutes": 15, "cost": 1200}]},
    {"id": "drone_blade", "name": "DRONE BLADE", "blurb": "A blade drone that flings its own spinning electric blades at enemies. Uses none of EP's blades.",
        "plans": [{"minutes": 1, "cost": 160}, {"minutes": 5, "cost": 650}, {"minutes": 15, "cost": 1600}]},
]

## Life: heal now, revive after defeat, permanent max-health boost.
const LIFE := [
    {"id": "life_refill", "name": "HEALTH REFILL", "cost": 40, "blurb": "Instantly restores EP to full health."},
    {"id": "life_revive", "name": "REVIVE", "cost": 60, "blurb": "When EP is defeated, pay to get straight back up where he fell (offered on the defeat screen)."},
    {"id": "life_max_boost", "name": "TOUGHNESS +25", "cost": 800, "blurb": "Permanently adds 25 to EP's maximum health. Can be bought up to 4 times."},
]
const REVIVE_COST := 60
const MAX_HEALTH_BOOST := 25
const MAX_HEALTH_BOOST_LIMIT := 4

## Coin packs. In TEST MODE these add coins for free; later they will be real purchases.
const COIN_PACKS := [
    {"id": "coins_500", "coins": 500, "price": "$0.99"},
    {"id": "coins_1200", "coins": 1200, "price": "$1.99"},
    {"id": "coins_3000", "coins": 3000, "price": "$4.99"},
    {"id": "coins_10000", "coins": 10000, "price": "$14.99"},
]

static func find(list: Array, id: String) -> Dictionary:
    for item in list:
        if String(item.get("id", "")) == id:
            return BQPriceList.apply(item)
    return {}

static func gun(id: String) -> Dictionary:
    return find(GUNS, id)

static func power(id: String) -> Dictionary:
    return find(POWERS, id)

static func blade_pack(id: String) -> Dictionary:
    return find(BLADE_PACKS, id)

static func format_count(n: int) -> String:
    if n >= 1000000:
        return "%dM" % (n / 1000000) if n % 1000000 == 0 else "%.1fM" % (n / 1000000.0)
    if n >= 10000:
        return "%dK" % (n / 1000)
    return str(n)
