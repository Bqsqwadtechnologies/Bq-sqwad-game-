extends RefCounted
class_name BQTier48
## TIER 48 LIVE — "GOLD RUSH" (owner brief 22 Dec 2026, CONTINUE_HERE.md "STOPPING POINT — 22 Dec 2026").
## Only players PROMOTED out of Tier 49 (BQGameState.unlocked_features has "tier_48") can enter.
## Every arena holds 15 teams of 4 = 60 heroes; when it is full the next arena opens (T48-1, T48-2 ...).
## Story: global armed robbers have robbed LANDLY CENTRAL BANK and loaded the gold into armoured trucks.
## The Landly government — police and army — is fighting them. All 15 teams fight everyone for the gold:
## police shoot teams AND robbers, robbers shoot police AND teams. Bank gold at your getaway van; gold and
## kills decide who goes up to Tier 47 and who drops back to Tier 49.
const TEAM_SIZE := 4
const TEAMS := 15
const ARENA_SEATS := TEAM_SIZE * TEAMS   # 60
const UNLOCK := "tier_48"

static func arena_code(n: int) -> String:
	return "T48-%d" % n

static func can_enter(state: Node) -> bool:
	return state != null and "unlocked_features" in state and UNLOCK in state.unlocked_features

static func _order(a: Dictionary, b: Dictionary) -> bool:
	var ta := float(a.get("t", 0.0))
	var tb := float(b.get("t", 0.0))
	if ta != tb:
		return ta < tb
	return String(a.get("id", "")) < String(b.get("id", ""))

## Same contract as BQTier50.settle: members [{id, t, arena?, team?}] -> id -> seat. A seat already held stays.
static func settle(members: Array) -> Dictionary:
	var list := members.duplicate()
	list.sort_custom(_order)
	var seats := {}
	var out := {}
	var waiting := []
	for m in list:
		var a := int(m.get("arena", 0))
		var tm := int(m.get("team", -1))
		if a >= 1 and tm >= 0 and tm < TEAMS and _count(seats, a, tm) < TEAM_SIZE:
			_take(seats, a, tm)
			out[String(m["id"])] = seat(a, tm)
		else:
			waiting.append(m)
	for m in waiting:
		var s := place_one(seats, String(m.get("id", "")))
		_take(seats, int(s["arena"]), int(s["team"]))
		out[String(m["id"])] = s
	return out

## Lowest arena with room; join a started team that is not full (teammates fast), else a fresh team.
static func place_one(seats: Dictionary, id: String) -> Dictionary:
	var a := 1
	while _arena_total(seats, a) >= ARENA_SEATS:
		a += 1
	var best := -1
	var best_n := -1
	for tm in TEAMS:
		var n := _count(seats, a, tm)
		if n > 0 and n < TEAM_SIZE and n > best_n:
			best = tm
			best_n = n
	if best < 0:
		var empties := []
		for tm in TEAMS:
			if _count(seats, a, tm) == 0:
				empties.append(tm)
		best = int(empties[BQTier50._tie(id) % empties.size()]) if not empties.is_empty() else 0
	return seat(a, best)

static func seat(a: int, tm: int) -> Dictionary:
	return {"arena": a, "code": arena_code(a), "team": tm, "side": "gold", "gate": 0, "tier": 48}

static func _count(seats: Dictionary, a: int, tm: int) -> int:
	return int(seats.get(a, {}).get(tm, 0))

static func _take(seats: Dictionary, a: int, tm: int) -> void:
	if not seats.has(a):
		seats[a] = {}
	seats[a][tm] = _count(seats, a, tm) + 1

static func _arena_total(seats: Dictionary, a: int) -> int:
	var n := 0
	for tm in seats.get(a, {}):
		n += int(seats[a][tm])
	return n

static func briefing(s: Dictionary) -> String:
	return "TIER 48 — GOLD RUSH. TEAM %d: robbers have emptied LANDLY CENTRAL BANK into armoured trucks in the Financial District. Police and the army are fighting them. Kill the truck guards, grab the gold crates and carry them to YOUR getaway van. Gold and kills decide who goes up." % (int(s.get("team", 0)) + 1)
