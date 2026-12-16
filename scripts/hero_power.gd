extends RefCounted
class_name BQHeroPower
## HOW DEADLY EACH HERO IS (owner's ladder, 16 Dec 2026):
##   Goodshina = 1.5 x Ziking,  EP = 2 x Goodshina,  Star = 4 x EP,  Ella = 2 x Star.
## So against Ziking = 1:  Goodshina 1.5,  EP 3,  Star 12,  Ella 24.
## Every hit a hero lands (weapons, powers, punches, projectiles) is multiplied by RATIO[hero].
## The 20 weapons of each hero are first evened out (WEAPON_NORMALISE) so that a hero's weapons, taken
## together, are exactly RATIO times as deadly as Ziking's — the store's base numbers differ per hero.
const RATIO := {"ziking": 1.0, "goodshina": 1.5, "ep": 3.0, "star": 12.0, "ella": 24.0}

static var _avg := {}

static func ratio(hero_id: String) -> float:
	return float(RATIO.get(hero_id, 1.0))

## Average damage of a hero's 20 store weapons.
static func weapon_average(hero_id: String) -> float:
	if _avg.has(hero_id):
		return _avg[hero_id]
	var s := 0.0
	var items: Array = BQArsenalCatalog.for_hero(hero_id)
	for i in items:
		s += float(i.get("damage", 0))
	var a := s / maxf(1.0, float(items.size()))
	_avg[hero_id] = a if a > 0.0 else 1.0
	return _avg[hero_id]

## Factor on a store weapon's base damage so every hero's set averages the same as Ziking's
## (the hero RATIO is then applied on top, with everything else the hero does).
static func weapon_normalise(hero_id: String) -> float:
	return weapon_average("ziking") / weapon_average(hero_id)

## Final damage of one store weapon for its hero (used by the store card and the tests).
static func weapon_damage(item: Dictionary) -> int:
	var h := String(item.get("hero", "ziking"))
	return int(round(float(item.get("damage", 0)) * weapon_normalise(h) * ratio(h)))
