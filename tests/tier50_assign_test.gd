extends SceneTree
## Tier 50 seating: 15 teams of 4 (5 protector + 10 hunter), new arenas open forever, nobody moved once
## seated, every phone computes the same seats, briefing text for both sides.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	var T = load("res://scripts/live_tier50.gd")
	check(T.TEAMS == 15 and T.ARENA_SEATS == 60 and T.GATES == 5, "15 teams x 4 per arena, 5 gates")
	check(T.side_of(0) == "protect" and T.side_of(4) == "protect" and T.side_of(5) == "hunt" and T.side_of(14) == "hunt", "teams 1-5 protect, 6-15 hunt")
	check(T.gate_of(2) == 3 and T.gate_of(9) == 0, "each protector team has its own gate")
	# 200 players join one by one, each keeping their seat
	var members := []
	for i in 200:
		var me := {"id": "p%03d" % i, "t": float(i)}
		members.append(me)
		var seats: Dictionary = T.settle(members)
		var s: Dictionary = seats[me["id"]]
		me["arena"] = s["arena"]; me["team"] = s["team"]
	var final: Dictionary = T.settle(members)
	var moved := 0
	var per := {}
	var sides := {}
	for m in members:
		var s: Dictionary = final[m["id"]]
		if int(s["arena"]) != int(m["arena"]) or int(s["team"]) != int(m["team"]): moved += 1
		var k := "%d/%d" % [s["arena"], s["team"]]
		per[k] = int(per.get(k, 0)) + 1
		var sk := "%d/%s" % [s["arena"], s["side"]]
		sides[sk] = int(sides.get(sk, 0)) + 1
	check(moved == 0, "nobody is moved once seated")
	var over := 0
	for k in per: if int(per[k]) > 4: over += 1
	check(over == 0, "no team ever has more than 4")
	check(int(sides.get("1/protect", 0)) == 20 and int(sides.get("1/hunt", 0)) == 40, "arena 1 fills to 20 protectors + 40 hunters (%s)" % str(sides))
	check(int(sides.get("3/protect", 0)) + int(sides.get("3/hunt", 0)) == 60 and int(sides.get("4/protect", 0)) + int(sides.get("4/hunt", 0)) == 20, "arenas 2,3 full, arena 4 opened for the rest")
	# early players get teammates (teams fill up instead of 15 lonely players)
	var early := []
	for i in 8: early.append({"id": "q%d" % i, "t": float(i)})
	var seq := []
	for i in 8:
		var s2: Dictionary = T.settle(early.slice(0, i + 1))
		var mm: Dictionary = early[i]; mm["arena"] = s2[mm["id"]]["arena"]; mm["team"] = s2[mm["id"]]["team"]
	var teams := {}
	for m in early: teams[int(m["team"])] = true
	check(teams.size() <= 3, "first 8 players form at most 3 teams (%d)" % teams.size())
	# same instant, two phones: same answer whatever order the list arrives in
	var a := [{"id": "x1", "t": 5.0}, {"id": "x2", "t": 5.0}, {"id": "x3", "t": 5.0}]
	var b := [a[2], a[0], a[1]]
	check(JSON.stringify(T.settle(a)) == JSON.stringify(T.settle(b)), "every phone computes the same seats")
	# clash: two claim the last seat of a full team; the earlier one keeps it
	var clash := []
	for i in 4: clash.append({"id": "c%d" % i, "t": float(i), "arena": 1, "team": 7})
	clash.append({"id": "late", "t": 9.0, "arena": 1, "team": 7})
	var cs: Dictionary = T.settle(clash)
	check(int(cs["c3"]["team"]) == 7 and int(cs["late"]["team"]) != 7, "the later claimer of a full team is re-seated")
	check(T.can_damage(6, 9) and T.can_damage(1, 3) and T.can_damage(0, 8) and not T.can_damage(4, 4), "rival teams on the same side can fight, own team cannot")
	check(T.briefing(T._seat(1, 2)).contains("GATE 3") and T.briefing(T._seat(1, 11)).contains("RED DOT"), "both sides get a clear briefing")
	print("TIER50 ASSIGN: %d failure(s)" % failures)
	quit(failures)
