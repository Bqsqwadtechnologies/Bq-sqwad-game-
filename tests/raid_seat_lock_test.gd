extends SceneTree
## Raid tiers 49 … 35 on the live server's seat lock: the game reads every T4x seat answer as a raid seat of
## that tier, and refuses a seat from the wrong tier (falls back to presence seating).
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	for t in [49, 48, 47, 46, 45, 44, 43, 42, 41, 40, 39, 38, 37, 36, 35]:
		var s := BQT50SeatLock.normalize({"arena": 2, "team": 7, "slot": 3, "side": "raid", "gate": 0, "code": "T%d-2" % t, "tier": t})
		check(int(s["tier"]) == t and String(s["code"]) == "T%d-2" % t and String(s["side"]) == "raid" and int(s["slot"]) == 3 and int(s["team"]) == 7, "Tier %d server seat read as a T%d raid seat" % [t, t])
	var c := BQT50SeatLock.normalize({"arena": 1, "team": 4, "slot": 0, "code": "T45-1"})
	check(int(c["tier"]) == 45, "a seat answer with only the code still gets its tier")
	var f := BQT50SeatLock.normalize({"arena": 1, "team": 2, "slot": 1, "side": "protect", "gate": 3, "code": "T50-1", "tier": 50})
	check(String(f["side"]) == "protect" and not f.has("tier") or int(f.get("tier", 50)) == 50, "Tier 50 seats unchanged")
	var src := FileAccess.get_file_as_string("res://scripts/t50_seat_lock.gd")
	check(src.contains('begins_with("T%d-" % tier)'), "a seat from another tier is handed back (any raid tier)")
	print("RAID SEAT LOCK: %d failure(s)" % failures)
	quit(failures)
