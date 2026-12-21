extends SceneTree
## TIER 50 SERVER SEAT LOCK against the real BQ Sqwad Live Server: two players claiming together never
## share a seat, a repeated claim returns the same seat, heartbeat works, a wrong token is refused,
## release frees the seat, reconnect gets a seat back, and the token is private and valid.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _mk(id: String, nm: String) -> BQT50SeatLock:
	var L: BQT50SeatLock = load("res://scripts/t50_seat_lock.gd").new()
	root.add_child(L)
	L.player_id = id
	L.set_player_name(nm)
	L.player_token = Crypto.new().generate_random_bytes(32).hex_encode()
	return L

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var S = load("res://scripts/t50_seat_lock.gd")
	var tok: String = S.load_or_make_token("user://seat_lock_test.cfg")
	check(tok.length() == 64 and S.valid_token(tok), "token is 32 random bytes as hex")
	check(S.load_or_make_token("user://seat_lock_test.cfg") == tok, "token is kept between launches")
	check(S.valid_id("p1a2b3c4d") and not S.valid_id("bad id!") and not S.valid_id(""), "player id rules")
	var tag := "%08x" % (randi() & 0x7fffffff)
	var a := _mk("bqtest_a_" + tag, "SeatTestA")
	var b := _mk("bqtest_b_" + tag, "SeatTestB")
	# both claim at the same instant
	var res := {}
	var fa := func(): res["a"] = await a.claim()
	var fb := func(): res["b"] = await b.claim()
	fa.call(); fb.call()
	var t := 0.0
	while (not res.has("a") or not res.has("b")) and t < 30.0:
		await create_timer(0.1).timeout
		t += 0.1
	var sa: Dictionary = res.get("a", {})
	var sb: Dictionary = res.get("b", {})
	print("A=", sa, "  B=", sb, "  err=", a.last_error, "/", b.last_error)
	check(not sa.is_empty() and not sb.is_empty(), "both players got a seat from the server")
	check(not S.same_seat(sa, sb), "two players claiming together never share a seat")
	check(String(sa.get("code", "")).begins_with("T50-") and sa.has("slot") and sa.has("gate"), "seat has arena code, slot and gate")
	var again: Dictionary = await a.claim()
	check(S.same_seat(again, sa), "claiming twice gives the same seat back")
	check(await a.heartbeat(), "heartbeat keeps the seat")
	var thief := _mk(a.player_id, "Thief")
	var stolen: Dictionary = await thief.claim()
	check(stolen.is_empty() and thief.last_error == "invalid_player_token", "wrong token for the same player is refused")
	var listed: Array = await a.list_seats(int(sa["arena"]))
	var names := []
	for x in listed: names.append(String(x.get("player_name", "")))
	check(names.has("SeatTestA"), "seat list shows the player name")
	check(JSON.stringify(listed).find(a.player_token) < 0 and JSON.stringify(listed).find(a.player_id) < 0, "seat list never shows ids or tokens")
	await a.release()
	check(not a.has_seat(), "release frees the seat locally")
	var listed2: Array = await a.list_seats(int(sa["arena"]))
	var still := false
	for x in listed2: if String(x.get("player_name", "")) == "SeatTestA": still = true
	check(not still, "release frees the seat on the server")
	# reconnect: after release the same player claims again and gets a seat
	var back: Dictionary = await a.claim()
	check(not back.is_empty(), "reconnect gets a seat again")
	# heartbeat after the server lost the seat -> reclaims by itself
	await a.release()
	a.seat = back
	var got := {}
	a.seat_changed.connect(func(s): got["s"] = s)
	var hb: bool = await a.heartbeat()
	check(hb and a.has_seat(), "heartbeat with no seat on the server (404) reclaims a seat")
	await a.release(); await b.release()
	# server down -> claim fails fast and cleanly (game falls back to presence seating)
	var off := _mk("bqtest_c_" + tag, "Off")
	off.enabled = false
	check((await off.claim()).is_empty() and off.last_error == "disabled", "no server -> claim returns empty (fallback)")
	print("T50 seat lock: %d failures" % failures)
	quit(1 if failures > 0 else 0)
