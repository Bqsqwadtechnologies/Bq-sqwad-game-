extends RefCounted
class_name BQTier50
## TIER 50 LIVE — "PROTECT THE PRESIDENT" (owner plan: docs/LIVE_TIER50_PLAN.md).
## Every arena holds 15 teams of 4: teams 0-4 are PROTECTORS (each escorts its own president to its own
## gate of the one airport, gates 1-5), teams 5-14 are HUNTERS (red dot over their heads, they hunt the
## presidents). The player never chooses: the server list (Realtime presence) decides, the same way on
## every phone, so everybody agrees. When an arena is full a new one opens — forever, while people play.
## Hunters can kill hunters; protectors can kill other protectors (they compete to reach the plane).

const TEAM_SIZE := 4
const PROTECTOR_TEAMS := 5
const HUNTER_TEAMS := 10
const TEAMS := PROTECTOR_TEAMS + HUNTER_TEAMS
const ARENA_SEATS := TEAM_SIZE * TEAMS   # 60
const GATES := 5

static func side_of(team: int) -> String:
	return "protect" if team < PROTECTOR_TEAMS else "hunt"

static func gate_of(team: int) -> int:
	return team + 1 if team < PROTECTOR_TEAMS else 0

static func arena_code(n: int) -> String:
	return "T50-%d" % n

## Stable tie-break so two phones that join in the same instant still agree.
static func _order(a: Dictionary, b: Dictionary) -> bool:
	var ta := float(a.get("t", 0.0))
	var tb := float(b.get("t", 0.0))
	if ta != tb:
		return ta < tb
	return String(a.get("id", "")) < String(b.get("id", ""))

## members: [{id, t (join time), arena?, team?}] — everyone listed in the Tier 50 lobby, me included.
## Seats are settled in join order: a seat someone already holds stays theirs; anyone without a valid seat
## (new, or lost a clash) is placed by place_one(). Returns id -> {arena, team, side, gate}.
static func settle(members: Array) -> Dictionary:
	var list := members.duplicate()
	list.sort_custom(_order)
	var seats := {}          # arena -> team -> count
	var out := {}
	var waiting := []
	for m in list:
		var a := int(m.get("arena", 0))
		var tm := int(m.get("team", -1))
		if a >= 1 and tm >= 0 and tm < TEAMS and _count(seats, a, tm) < TEAM_SIZE:
			_take(seats, a, tm)
			out[String(m["id"])] = _seat(a, tm)
		else:
			waiting.append(m)
	for m in waiting:
		var s := place_one(seats, String(m.get("id", "")))
		_take(seats, int(s["arena"]), int(s["team"]))
		out[String(m["id"])] = s
	return out

## Lowest arena with room. Inside it: join a team that already has players but is not full (so you get
## teammates fast), on the side that is emptier for its size (5 protector teams vs 10 hunter teams);
## otherwise open a fresh team on that side. The id picks between equal choices, so it is not "always team 0".
static func place_one(seats: Dictionary, id: String) -> Dictionary:
	var a := 1
	while _arena_total(seats, a) >= ARENA_SEATS:
		a += 1
	var prot := 0
	var hunt := 0
	for tm in TEAMS:
		if tm < PROTECTOR_TEAMS: prot += _count(seats, a, tm)
		else: hunt += _count(seats, a, tm)
	var prot_fill := float(prot) / float(PROTECTOR_TEAMS * TEAM_SIZE)
	var hunt_fill := float(hunt) / float(HUNTER_TEAMS * TEAM_SIZE)
	var side := "protect"
	if hunt_fill < prot_fill or (hunt_fill == prot_fill and (_tie(id) % 3) != 0):
		side = "hunt"   # equal fill: 2 in 3 go hunting (twice as many hunter seats)
	var first := 0 if side == "protect" else PROTECTOR_TEAMS
	var last := PROTECTOR_TEAMS if side == "protect" else TEAMS
	var best := -1
	var best_n := -1
	for tm in range(first, last):
		var n := _count(seats, a, tm)
		if n > 0 and n < TEAM_SIZE and n > best_n:
			best = tm
			best_n = n
	if best < 0:
		var empties := []
		for tm in range(first, last):
			if _count(seats, a, tm) == 0:
				empties.append(tm)
		if not empties.is_empty():
			best = int(empties[(_tie(id) + 1) % empties.size()])
		else:
			for tm in TEAMS:   # this side is full: any free seat in the arena
				if _count(seats, a, tm) < TEAM_SIZE:
					best = tm
					break
	return _seat(a, best)

## Same number on every phone and on the live server page (sum of the id's character codes).
static func _tie(id: String) -> int:
	var n := 0
	for i in id.length():
		n += id.unicode_at(i)
	return n

static func _seat(a: int, tm: int) -> Dictionary:
	return {"arena": a, "code": arena_code(a), "team": tm, "side": side_of(tm), "gate": gate_of(tm)}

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

## Who may hurt whom in Tier 50: anyone on another team (hunters fight hunters, escorts fight rival
## escorts, and of course escorts vs hunters) — never your own team.
static func can_damage(my_team: int, other_team: int) -> bool:
	return my_team != other_team

## What every player is told the moment they are seated.
static func briefing(seat: Dictionary) -> String:
	if String(seat.get("side", "")) == "protect":
		return "YOU PROTECT THE PRESIDENT — TEAM %d. Get your president to GATE %d at Landly Airport, board the jet, start the engine and fly out with your whole team. Hunters wear a RED DOT. Other escort teams are rivals too." % [int(seat["team"]) + 1, int(seat["gate"])]
	return "YOU ARE A HUNTER — TEAM %d (RED DOT). Find and take down a president before their team reaches the airport. Other hunter teams want the same kill: stop them first." % [int(seat["team"]) + 1]
