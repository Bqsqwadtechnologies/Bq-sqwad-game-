extends RefCounted
class_name BQTier44
## TIER 44 LIVE — "SIEGE OF PRECINCT 12" (owner brief 23 Dec 2026). Only players PROMOTED out of Tier 45
## (BQGameState.unlocked_features has "tier_44") can enter. 15 teams of 4 = 60 heroes per arena (T44-1, T44-2 ...).
const TEAM_SIZE := 4
const TEAMS := 15
const ARENA_SEATS := TEAM_SIZE * TEAMS   # 60
const UNLOCK := "tier_44"

static func arena_code(n: int) -> String:
	return "T44-%d" % n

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
	return {"arena": a, "code": arena_code(a), "team": tm, "side": "siege", "gate": 0, "tier": 44}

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
	return "TIER 44 — SIEGE OF PRECINCT 12. TEAM %d: GRIM KOVAČ, warlord of the IRON WOLVES, sits in the Precinct 12 cells. Four generators keep his cell locked. The Wolves attack in bigger waves every 75 seconds and their SAPPERS rappel onto the generators — kill them in 12 seconds or the generator blows. Repair blown generators (6 s, a hit restarts it). Lose all four and he walks out early; at minute 10 he breaks out anyway. Bring him down." % (int(s.get("team", 0)) + 1)
