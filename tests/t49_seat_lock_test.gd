extends SceneTree
## TIER 49 SERVER SEAT LOCK. Offline: T49 answers normalise to raid seats. Live server: a Tier 49 claim
## either gets a T49-n seat (server with Tier 49 seats) or, on an older server that hands out a T50 seat,
## gives it straight back and reports "no_t49" so online_session falls back to presence seating.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var S = load("res://scripts/t50_seat_lock.gd")
	var n: Dictionary = S.normalize({"arena": 2, "team": 7, "slot": 3, "side": "raid", "gate": 0, "code": "T49-2", "tier": 49})
	check(n["code"] == "T49-2" and n["side"] == "raid" and int(n["gate"]) == 0 and int(n["tier"]) == 49, "T49 answer -> raid seat T49-2")
	var o: Dictionary = S.normalize({"arena": 1, "team": 2, "slot": 0})
	check(o["code"] == "T50-1" and o["side"] == "protect" and int(o["gate"]) == 3, "old T50 answer unchanged")
	var L: BQT50SeatLock = S.new()
	root.add_child(L)
	L.player_id = "bqtest_t49_%08x" % (randi() & 0x7fffffff)
	L.set_player_name("SeatTest49")
	L.player_token = Crypto.new().generate_random_bytes(32).hex_encode()
	L.tier = 49
	var s: Dictionary = await L.claim()
	if s.is_empty():
		check(L.last_error == "no_t49", "older server: Tier 50 seat refused for Tier 49 (%s)" % L.last_error)
		check(not L.has_seat(), "older server: no seat kept -> presence seating")
		L.tier = 50
		var back: Dictionary = await L.claim()
		check(not back.is_empty() and String(back["code"]).begins_with("T50"), "older server: Tier 50 still claims")
		await L.release()
	else:
		check(String(s["code"]).begins_with("T49") and s["side"] == "raid", "Tier 49 seat from the server: %s" % s["code"])
		check(int(s["team"]) >= 0 and int(s["team"]) < 15, "team 0..14")
		check(await L.heartbeat(), "Tier 49 heartbeat")
		var again: Dictionary = await L.claim()
		check(S.same_seat(again, s), "repeat claim keeps the seat")
		await L.release()
		check(not L.has_seat(), "released")
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
