extends Node
class_name BQT50SeatLock
## TIER 50 + TIER 49 SERVER SEAT LOCK (BQ Sqwad Live Server, https://bq-sqwad-open-arena.lovable.app).
## The server holds every Tier 50 seat in a table with UNIQUE (arena, team, slot) and UNIQUE player_id,
## so two phones can never be given the same seat. The game:
##   claim      before joining an arena (the returned seat is THE seat — not the local guess),
##   heartbeat  every 10 s (a seat unseen for 30 s is freed by the server); 404 no_seat -> claim again,
##   release    when leaving Tier 50 or closing the game.
## The private player_token is made once per install and kept only in user://online.cfg. It is never
## broadcast. If the server cannot be reached the game falls back to the old presence seating, so
## Tier 50 still works offline-of-server (online_session.gd decides that).
## Movement, animations and powers stay on the realtime broadcast/presence channels — never here.

signal seat_changed(seat: Dictionary)   # heartbeat lost the seat and the reclaim gave a different one
signal seat_lost()                      # heartbeat lost the seat and the reclaim failed

const BASE_URL := "https://bq-sqwad-open-arena.lovable.app/api/public/t50/"
const HEARTBEAT_EVERY := 10.0
const REQUEST_TIMEOUT := 6.0
const CLAIM_TRIES := 4
const CFG := "user://online.cfg"

var player_id := ""
var player_name := ""
var player_token := ""
var seat: Dictionary = {}       # {arena, team, slot, side, gate, code} while held
var last_error := ""
var enabled := true             # tests may switch the network off
## Which live tier the seat is for (50, or a raid tier 49 … 35). The server keeps them all in one table; an
## old server that does not know `tier` answers with a T50 seat (claim() hands it back, "no_t49") and a server
## without that tier answers 400 (claim() returns {}); either way the game falls back to presence seating.
var tier := 50
var _beat := 0.0
var _beating := false

func setup(id: String, name: String) -> void:
	player_id = id
	set_player_name(name)
	player_token = load_or_make_token()

func set_player_name(name: String) -> void:
	player_name = name.strip_edges().substr(0, 24)
	if player_name.is_empty():
		player_name = "Hero"

## 32 random bytes as hex (64 chars), saved once per install. Never sent anywhere except these routes.
static func load_or_make_token(path := CFG) -> String:
	var cfg := ConfigFile.new()
	cfg.load(path)
	var tok := String(cfg.get_value("player", "seat_token", ""))
	if valid_token(tok):
		return tok
	tok = Crypto.new().generate_random_bytes(32).hex_encode()
	cfg.set_value("player", "seat_token", tok)
	cfg.save(path)
	return tok

static func valid_token(tok: String) -> bool:
	if tok.length() < 32 or tok.length() > 128:
		return false
	for i in tok.length():
		var c := tok.unicode_at(i)
		var ok := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 45 or c == 95
		if not ok:
			return false
	return true

static func valid_id(id: String) -> bool:
	return id.length() >= 1 and id.length() <= 64 and valid_token(id + "0".repeat(maxi(0, 32 - id.length())))

func has_seat() -> bool:
	return not seat.is_empty()

## Asks the server for a seat. Returns the seat {arena, team, slot, side, gate, code} or {} on failure
## (last_error says why). Calling it again while holding a seat returns the same seat.
func claim() -> Dictionary:
	if not enabled or not valid_id(player_id):
		last_error = "disabled" if not enabled else "bad_id"
		return {}
	for i in CLAIM_TRIES:
		var r := await _call("claim", {"player_id": player_id, "player_name": player_name, "player_token": player_token, "tier": tier})
		var code := int(r["code"])
		var body = r["body"]
		if code == 200 and typeof(body) == TYPE_DICTIONARY and body.has("arena") and body.has("team"):
			if tier != 50 and not String(body.get("code", "")).begins_with("T%d-" % tier):
				# server without Tier 49 seats gave a Tier 50 seat: give it back, use presence seating
				await _call("release", {"player_id": player_id, "player_token": player_token})
				last_error = "no_t49"
				return {}
			seat = normalize(body)
			_beat = 0.0
			last_error = ""
			return seat
		last_error = String(body.get("error", "http_%d" % code)) if typeof(body) == TYPE_DICTIONARY else "http_%d" % code
		if code == 503 or code == 0 or code >= 500:
			await get_tree().create_timer(0.4 + 0.4 * i).timeout   # seat race or network blip: try again
			continue
		break   # 400 invalid_input / 403 invalid_player_token: retrying will not help
	return {}

## {"ok":true} -> true. 404 no_seat -> reclaims (emits seat_changed / seat_lost).
func heartbeat() -> bool:
	if seat.is_empty() or _beating:
		return false
	_beating = true
	var r := await _call("heartbeat", {"player_id": player_id, "player_token": player_token, "tier": tier})
	_beating = false
	var code := int(r["code"])
	if code == 200:
		return true
	if code == 404:
		var old := seat
		seat = {}
		var s := await claim()
		if s.is_empty():
			seat_lost.emit()
		elif not same_seat(s, old):
			seat_changed.emit(s)
		return not s.is_empty()
	return false   # network blip: the next beat (10 s, inside the 30 s grace) tries again

func release() -> void:
	if seat.is_empty():
		return
	seat = {}
	if enabled:
		await _call("release", {"player_id": player_id, "player_token": player_token, "tier": tier})

## Everyone seated in an arena (names only — the server never returns ids or tokens).
func list_seats(arena: int) -> Array:
	var r := await _call("seats?arena=%d&tier=%d" % [arena, tier], null)
	var body = r["body"]
	if int(r["code"]) == 200 and typeof(body) == TYPE_DICTIONARY:
		return body.get("seats", [])
	return []

func _process(delta: float) -> void:
	if seat.is_empty():
		return
	_beat += delta
	if _beat >= HEARTBEAT_EVERY:
		_beat = 0.0
		heartbeat()

static func normalize(b: Dictionary) -> Dictionary:
	var a := int(b.get("arena", 1))
	var tm := int(b.get("team", 0))
	var code := String(b.get("code", ""))
	var t := int(b.get("tier", 50))
	if t == 50 and code.begins_with("T") and not code.begins_with("T50") and code.contains("-"):
		t = int(code.substr(1, code.find("-") - 1))   # an older server answer with only the code
	if t >= 35 and t <= 49:
		return {"arena": a, "team": tm, "slot": int(b.get("slot", 0)), "side": "raid", "gate": 0,
			"code": code if not code.is_empty() else "T%d-%d" % [t, a], "tier": t}
	return {"arena": a, "team": tm, "slot": int(b.get("slot", 0)),
		"side": String(b.get("side", "protect" if tm < 5 else "hunt")),
		"gate": int(b.get("gate", tm + 1 if tm < 5 else 0)),
		"code": String(b.get("code", "T50-%d" % a))}

static func same_seat(a: Dictionary, b: Dictionary) -> bool:
	return not a.is_empty() and not b.is_empty() and int(a["arena"]) == int(b["arena"]) and int(a["team"]) == int(b["team"]) and int(a.get("slot", 0)) == int(b.get("slot", 0))

## One request on its own HTTPRequest (claim, heartbeat and release never wait for each other).
## Returns {code: int (0 = no answer), body: Variant}.
func _call(route: String, body) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = REQUEST_TIMEOUT
	add_child(http)
	var method := HTTPClient.METHOD_GET if body == null else HTTPClient.METHOD_POST
	var err := http.request(BASE_URL + route, ["Content-Type: application/json", "Accept: application/json"], method, "" if body == null else JSON.stringify(body))
	if err != OK:
		http.queue_free()
		return {"code": 0, "body": {"error": "request_failed"}}
	var res: Array = await http.request_completed
	http.queue_free()
	var code := int(res[1]) if int(res[0]) == HTTPRequest.RESULT_SUCCESS else 0
	var parsed = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	return {"code": code, "body": parsed if parsed != null else {}}
