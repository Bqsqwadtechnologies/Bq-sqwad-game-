extends SceneTree
## Owner rule 22 Dec: escort team fills first, then two hunter teams, then the next escort team, … ; each team
## reaches 4 before the next opens; a freed seat is refilled in the same order. Prints the 130-player sequence
## the live server test (bq-sqwad-live-server src/test/tier50.test.ts GAME_SEQUENCE) must match.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	var members := []
	var seq := []
	for i in 130:
		var me := {"id": "u%d" % (i * 7 + 3), "t": float(i)}
		members.append(me)
		var s: Dictionary = BQTier50.settle(members)[me["id"]]
		me["arena"] = s["arena"]
		me["team"] = s["team"]
		seq.append("%d:%d" % [s["arena"], s["team"]])
	check(seq.slice(0, 4) == ["1:0", "1:0", "1:0", "1:0"], "players 1-4 fill escort team 1")
	check(seq.slice(4, 12) == ["1:5", "1:5", "1:5", "1:5", "1:6", "1:6", "1:6", "1:6"], "players 5-12 fill two hunter teams")
	check(seq[12] == "1:1", "player 13 opens escort team 2")
	check(seq[60] == "2:0", "player 61 opens arena 2")
	# someone in escort team 1 leaves: the next joiner takes that seat
	var left := members.duplicate()
	left.remove_at(1)
	left.append({"id": "late", "t": 999.0})
	var s2: Dictionary = BQTier50.settle(left)["late"]
	check(int(s2["arena"]) == 1 and int(s2["team"]) == 0, "a freed escort seat is filled first")
	print("GAME_SEQUENCE=" + ",".join(seq))
	print("TIER50 FILL ORDER: %d failure(s)" % failures)
	quit(failures)
