extends Node
## BQ Sqwad online play over the internet (no sign-in needed).
## Talks to the BQ Sqwad Live Server (Lovable Cloud realtime) over a secure websocket:
##  - room channel  "bq-room:<CODE>"  carries every hero's position, animation and powers (8 times a second)
##  - lobby channel "bq-lobby"         lists open rooms so QUICK MATCH can find one with space
## Up to 4 heroes per room. Remote heroes appear in Landly City as their real 3D models.
##
## SQWAD RULES (owner rule, 19 Dec 2026):
##  - PLAY LIVE puts you in a SQWAD automatically: your own sqwad when it still has a free seat, else an
##    existing sqwad that is not full (the fullest first), else a brand-new sqwad.
##  - Your sqwad is saved on the phone, so next time you PLAY LIVE you go back to the same sqwad.
##  - Any member can INVITE friends with the 5-letter sqwad code.
##  - NOBODY can remove anybody: there is no kick and no "remove member". The only way out of a sqwad is
##    falling out because of the network. When the connection comes back the game rejoins the same sqwad;
##    if its seat was taken meanwhile you are placed in another sqwad automatically.

signal status_changed(text: String)
signal room_joined(code: String)
signal room_failed(reason: String)
signal players_changed(count: int)
signal squad_changed(code: String)
## TIER 50 LIVE (docs/LIVE_TIER50_PLAN.md): seated in an arena team, and mission events from other phones.
signal tier50_seated(seat: Dictionary)
signal tier50_event(kind: String, payload: Dictionary)
## QUICK CHAT: a teammate's (or my own) short call — see quick_chat.gd.
signal quick_chat(who: String, text: String, mine: bool)

const REALTIME_URL := "wss://c--fd07a7b0-2889-4054-9a25-a3b607e59e9f-prod.lovable.cloud/realtime/v1/websocket"
## Publishable (public) key: safe to ship in the game, it only allows anonymous realtime rooms.
const PUBLISHABLE_KEY := "sb_publishable_os9Pu1BfT8OVtODPax9VRA_xvssxYYg"
const MAX_PLAYERS := 4
const SEND_INTERVAL := 0.125
const HEARTBEAT_INTERVAL := 25.0
const CODE_LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ"
const REMOTE_PLAYER := preload("res://scripts/remote_player.gd")
const T50 := preload("res://scripts/live_tier50.gd")
const T50_LOBBY := "realtime:bq-t50-lobby"
const T49_LOBBY := "realtime:bq-t49-lobby"
const T49 := preload("res://scripts/live_tier49.gd")
const T48_LOBBY := "realtime:bq-t48-lobby"
const T48 := preload("res://scripts/live_tier48.gd")
const T47_LOBBY := "realtime:bq-t47-lobby"
const T47 := preload("res://scripts/live_tier47.gd")
const T46_LOBBY := "realtime:bq-t46-lobby"
const T46 := preload("res://scripts/live_tier46.gd")
const T45_LOBBY := "realtime:bq-t45-lobby"
const T45 := preload("res://scripts/live_tier45.gd")
const T44_LOBBY := "realtime:bq-t44-lobby"
const T44 := preload("res://scripts/live_tier44.gd")
const T43_LOBBY := "realtime:bq-t43-lobby"
const T43 := preload("res://scripts/live_tier43.gd")
const T42_LOBBY := "realtime:bq-t42-lobby"
const T42 := preload("res://scripts/live_tier42.gd")
const T41_LOBBY := "realtime:bq-t41-lobby"
const T41 := preload("res://scripts/live_tier41.gd")
const T40_LOBBY := "realtime:bq-t40-lobby"
const T40 := preload("res://scripts/live_tier40.gd")
const T39_LOBBY := "realtime:bq-t39-lobby"
const T39 := preload("res://scripts/live_tier39.gd")
const T38_LOBBY := "realtime:bq-t38-lobby"
const T38 := preload("res://scripts/live_tier38.gd")
const T37_LOBBY := "realtime:bq-t37-lobby"
const T37 := preload("res://scripts/live_tier37.gd")
const T36_LOBBY := "realtime:bq-t36-lobby"
const T36 := preload("res://scripts/live_tier36.gd")
const T35_LOBBY := "realtime:bq-t35-lobby"
const T35 := preload("res://scripts/live_tier35.gd")
## Which live tier the seat below belongs to (50 = Protect the President, 49 = Take Down the Commander).
## Both use the same seating machinery; only the lobby topic, the seat rules and the mission differ.
var live_tier := 50
const T50_SEND_INTERVAL := 0.25   # 60 heroes per arena: 4 updates a second each keeps the channel light

var socket := WebSocketPeer.new()
var socket_open := false
var player_id := ""
var player_name := ""
var room_code := ""
var is_host := false
var in_room := false
var room_players: Dictionary = {}     # presence key -> meta {name, hero}
var open_rooms: Dictionary = {}       # code -> {players, host}
var _ref := 0
var _pending: Array = []
var _heartbeat := 0.0
var _send_timer := 0.0
var _lobby_joined := false
var _room_join_ref := ""
var _quick_match := false
var _join_deadline := 0.0
var _remotes: Dictionary = {}         # player id -> remote avatar
var _remote_root: Node3D
var _hud_label: Label
var _last_state: Dictionary = {}
var _reconnect_wait := 0.0
var squad_code := ""                  # your sqwad, saved on the phone (user://online.cfg [squad] code)
var lobby_members: Dictionary = {}    # lobby presence key -> {code, players}
var _join_kind := ""                  # "auto", "invite", "rejoin", "create"
var _skip_codes: Dictionary = {}      # full sqwads to skip while auto-placing
var _auto_tries := 0
var _lobby_listed := false
var _connecting := false               # a socket connect is in flight (not open yet)
var _connect_tries := 0                # failed connects in a row (phones drop the first TLS handshake often)
var _connect_retry := 0.0
const CONNECT_RETRIES := 6
const LOBBY_WAIT := 2.0
## Tier 50: your seat {arena, code, team, side, gate} ({} when not in Tier 50) and everyone in the Tier 50 lobby.
var tier50_seat: Dictionary = {}
var tier50_members: Dictionary = {}
var _t50_joined := false
var _t50_listed := false
var _t50_t := 0.0
var _t50_join_ref := ""
## Tier 50 seats are locked on the BQ Sqwad Live Server (scripts/t50_seat_lock.gd) so no two players share
## one. _t50_locked = the seat came from the server; presence seating is only the fallback when it is down.
var seat_lock: BQT50SeatLock
var _t50_locked := false
const SEAT_LOCK := preload("res://scripts/t50_seat_lock.gd")

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    var cfg := ConfigFile.new()
    cfg.load("user://online.cfg")
    player_id = String(cfg.get_value("player", "id", ""))
    player_name = String(cfg.get_value("player", "name", ""))
    if player_id.is_empty():
        var rng := RandomNumberGenerator.new()
        rng.randomize()
        player_id = "p%08x" % rng.randi()
        player_name = "Hero %04d" % rng.randi_range(1000, 9999)
        cfg.set_value("player", "id", player_id)
        cfg.set_value("player", "name", player_name)
        cfg.save("user://online.cfg")
    squad_code = String(cfg.get_value("squad", "code", ""))
    seat_lock = SEAT_LOCK.new()
    seat_lock.name = "T50SeatLock"
    add_child(seat_lock)
    seat_lock.setup(player_id, player_name)
    seat_lock.seat_changed.connect(_on_locked_seat_changed)
    seat_lock.seat_lost.connect(_on_locked_seat_lost)
    _build_hud()

# ------------------------------------------------------------------ public API
## Opens a brand-new sqwad (used by the auto placement when every sqwad is full, and by the online test).
func create_room() -> void:
    _quick_match = false
    _join_kind = "create"
    _enter_room(_new_code(), true)

## Joins a friend's sqwad from their INVITE code.
func join_room(code: String) -> void:
    code = code.strip_edges().to_upper()
    if code.length() != 5:
        room_failed.emit("SQUAD CODES HAVE 5 LETTERS")
        return
    _quick_match = false
    if in_room and code == room_code:
        room_joined.emit(room_code)
        return
    _join_kind = "invite"
    _enter_room(code, false)

## Which sqwad should a player go to? `rooms` = code -> {players}. Your own saved sqwad first while it has a
## free seat, else the fullest open sqwad that still has a seat, else "" (= open a new sqwad).
static func pick_squad(rooms: Dictionary, saved: String, max_players := MAX_PLAYERS, skip := {}) -> String:
    if not saved.is_empty() and not skip.has(saved):
        if not rooms.has(saved) or int(rooms[saved].get("players", 0)) < max_players:
            return saved
    var best := ""
    var best_n := -1
    for code in rooms:
        if skip.has(code):
            continue
        var n := int(rooms[code].get("players", 1))
        if n >= max_players or n < 1:
            continue
        if n > best_n or (n == best_n and String(code) < best):
            best = String(code)
            best_n = n
    return best

## PLAY LIVE: puts you in a sqwad automatically (see SQWAD RULES at the top).
func auto_join() -> void:
    if in_room:
        room_joined.emit(room_code)
        return
    _quick_match = true
    _skip_codes.clear()
    _auto_tries = 0
    _ensure_socket()
    _join_lobby()
    status_changed.emit("FINDING YOUR SQUAD...")
    await _wait_lobby_list()
    _auto_place()

## Waits until the server has sent the lobby list (at most 4 s), then a moment more for late entries.
func _wait_lobby_list() -> void:
    var t := 0.0
    while not _lobby_listed and t < 4.0:
        await get_tree().create_timer(0.1).timeout
        t += 0.1
    await get_tree().create_timer(0.5).timeout

## TIER 50 — PROTECT THE PRESIDENT. The server list decides your arena, team and side (protect / hunt);
## the player never picks. Arenas hold 15 teams of 4 and a new one opens whenever one is full.
func _lobby() -> String:
    if live_tier == 35:
        return T35_LOBBY
    if live_tier == 36:
        return T36_LOBBY
    if live_tier == 37:
        return T37_LOBBY
    if live_tier == 38:
        return T38_LOBBY
    if live_tier == 39:
        return T39_LOBBY
    if live_tier == 40:
        return T40_LOBBY
    if live_tier == 41:
        return T41_LOBBY
    if live_tier == 42:
        return T42_LOBBY
    if live_tier == 43:
        return T43_LOBBY
    if live_tier == 44:
        return T44_LOBBY
    if live_tier == 45:
        return T45_LOBBY
    if live_tier == 46:
        return T46_LOBBY
    if live_tier == 47:
        return T47_LOBBY
    if live_tier == 48:
        return T48_LOBBY
    return T49_LOBBY if live_tier == 49 else T50_LOBBY

## TIER 49 — TAKE DOWN THE COMMANDER: only players promoted from Tier 50. Same seating as Tier 50
## (15 teams of 4 per arena, a new arena whenever one is full).
func join_tier49() -> bool:
    if not T49.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 49 is locked — finish in the top places of Tier 50 to be promoted.")
        return false
    if live_tier != 49 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 49:
        _t50_joined = false
    live_tier = 49
    _join_tier_seat()
    return true

## TIER 48 — GOLD RUSH: only players promoted from Tier 49. Same seating (15 teams of 4 per arena).
func join_tier48() -> bool:
    if not T48.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 48 is locked — finish in the top places of Tier 49 to be promoted.")
        return false
    if live_tier != 48 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 48:
        _t50_joined = false
    live_tier = 48
    _join_tier_seat()
    return true

## TIER 47 — CASINO HOSTAGES: only players promoted from Tier 48. Same seating (15 teams of 4 per arena).
func join_tier47() -> bool:
    if not T47.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 47 is locked — finish in the top places of Tier 48 to be promoted.")
        return false
    if live_tier != 47 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 47:
        _t50_joined = false
    live_tier = 47
    _join_tier_seat()
    return true

## TIER 46 — AIRPORT LOCKDOWN: only players promoted from Tier 47. Same seating (15 teams of 4 per arena).
func join_tier46() -> bool:
    if not T46.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 46 is locked — finish in the top places of Tier 47 to be promoted.")
        return false
    if live_tier != 46 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 46:
        _t50_joined = false
    live_tier = 46
    _join_tier_seat()
    return true

## TIER 45 — KING OF LANDLY: only players promoted from Tier 46. Same seating (15 teams of 4 per arena).
func join_tier45() -> bool:
    if not T45.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 45 is locked — finish in the top places of Tier 46 to be promoted.")
        return false
    if live_tier != 45 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 45:
        _t50_joined = false
    live_tier = 45
    _join_tier_seat()
    return true

## TIER 44 — SIEGE OF PRECINCT 12: only players promoted from Tier 45. Same seating (15 teams of 4 per arena).
func join_tier44() -> bool:
    if not T44.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 44 is locked — finish in the top places of Tier 45 to be promoted.")
        return false
    if live_tier != 44 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 44:
        _t50_joined = false
    live_tier = 44
    _join_tier_seat()
    return true

## TIER 43 — BLACKOUT PROTOCOL: only players promoted from Tier 44. Same seating (15 teams of 4 per arena).
func join_tier43() -> bool:
    if not T43.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 43 is locked — finish in the top places of Tier 44 to be promoted.")
        return false
    if live_tier != 43 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 43:
        _t50_joined = false
    live_tier = 43
    _join_tier_seat()
    return true

## TIER 42 — WARLORD'S DAWN: only players promoted from Tier 43. Same seating (15 teams of 4 per arena).
func join_tier42() -> bool:
    if not T42.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 42 is locked — finish in the top places of Tier 43 to be promoted.")
        return false
    if live_tier != 42 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 42:
        _t50_joined = false
    live_tier = 42
    _join_tier_seat()
    return true

## TIER 41 — IRON CONVOY: only players promoted from Tier 42. Same seating (15 teams of 4 per arena).
func join_tier41() -> bool:
    if not T41.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 41 is locked — finish in the top places of Tier 42 to be promoted.")
        return false
    if live_tier != 41 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 41:
        _t50_joined = false
    live_tier = 41
    _join_tier_seat()
    return true

## TIER 40 — HARBOUR OF GHOSTS: only players promoted from Tier 41. Same seating (15 teams of 4 per arena).
func join_tier40() -> bool:
    if not T40.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 40 is locked — finish in the top places of Tier 41 to be promoted.")
        return false
    if live_tier != 40 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 40:
        _t50_joined = false
    live_tier = 40
    _join_tier_seat()
    return true

## TIER 39 — RED QUARANTINE: only players promoted from Tier 40. Same seating (15 teams of 4 per arena).
func join_tier39() -> bool:
    if not T39.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 39 is locked — finish in the top places of Tier 40 to be promoted.")
        return false
    if live_tier != 39 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 39:
        _t50_joined = false
    live_tier = 39
    _join_tier_seat()
    return true

## TIER 38 — SKYFALL: only players promoted from Tier 39. Same seating (15 teams of 4 per arena).
func join_tier38() -> bool:
    if not T38.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 38 is locked — finish in the top places of Tier 39 to be promoted.")
        return false
    if live_tier != 38 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 38:
        _t50_joined = false
    live_tier = 38
    _join_tier_seat()
    return true

## TIER 37 — MIRROR SQWAD: only players promoted from Tier 38. Same seating (15 teams of 4 per arena).
func join_tier37() -> bool:
    if not T37.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 37 is locked — finish in the top places of Tier 38 to be promoted.")
        return false
    if live_tier != 37 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 37:
        _t50_joined = false
    live_tier = 37
    _join_tier_seat()
    return true

## TIER 36 — JUDGMENT NIGHT: only players promoted from Tier 37. Same seating (15 teams of 4 per arena).
func join_tier36() -> bool:
    if not T36.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 36 is locked — finish in the top places of Tier 37 to be promoted.")
        return false
    if live_tier != 36 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 36:
        _t50_joined = false
    live_tier = 36
    _join_tier_seat()
    return true

## TIER 35 — CROWN OF LANDLY: only players promoted from Tier 36. Same seating (15 teams of 4 per arena).
func join_tier35() -> bool:
    if not T35.can_enter(get_node_or_null("/root/BQGameState")):
        status_changed.emit("TIER 35 is locked — finish in the top places of Tier 36 to be promoted.")
        return false
    if live_tier != 35 and (in_room or not tier50_seat.is_empty()):
        leave_room()
    if live_tier != 35:
        _t50_joined = false
    live_tier = 35
    _join_tier_seat()
    return true

func join_tier50() -> void:
    if live_tier != 50:
        if in_room or not tier50_seat.is_empty():
            leave_room()
        _t50_joined = false
        live_tier = 50
    _join_tier_seat()

func _join_tier_seat() -> void:
    if in_room and not tier50_seat.is_empty():
        room_joined.emit(room_code)
        return
    if in_room:
        leave_room()
    _quick_match = false
    _ensure_socket()
    _t50_t = Time.get_unix_time_from_system()
    if not _t50_joined:
        _t50_listed = false
        _t50_join_ref = _push(_lobby(), "phx_join", {"config": {"broadcast": {"self": false}, "presence": {"key": player_id, "enabled": true}}})
    status_changed.emit("TIER %d — FINDING YOUR TEAM..." % live_tier)
    BQTierResults.ad_break(self, "live_match")   # rewarded ad while the server finds your team (owner 22 Dec)
    var t := 0.0
    while not _t50_listed and t < 5.0:
        await get_tree().create_timer(0.1).timeout
        t += 0.1
    await get_tree().create_timer(0.4).timeout
    if (live_tier == 50 or live_tier == 49 or live_tier == 48 or live_tier == 47 or live_tier == 46 or live_tier == 45 or live_tier == 44 or live_tier == 43 or live_tier == 42 or live_tier == 41 or live_tier == 40 or live_tier == 39 or live_tier == 38 or live_tier == 37 or live_tier == 36 or live_tier == 35) and seat_lock != null:
        var want := live_tier
        if seat_lock.has_seat() and seat_lock.tier != want:
            await seat_lock.release()
        seat_lock.tier = want
        status_changed.emit("TIER %d — LOCKING YOUR SEAT..." % want)
        var s := await seat_lock.claim()
        if not s.is_empty() and live_tier == want and _t50_t > 0.0:
            _t50_apply_locked(s)
            return
    _t50_locked = false
    _t50_resettle()

## The server gave me this seat: it is mine and nobody else's, so join its arena with it.
func _t50_apply_locked(s: Dictionary) -> void:
    var old := tier50_seat
    var same_arena := not old.is_empty() and int(old["arena"]) == int(s["arena"])
    if not same_arena and not room_code.is_empty():
        _leave_room_channel()
    _t50_locked = true
    tier50_seat = s
    _t50_track()
    if not same_arena or not in_room:
        _join_kind = "tier50"
        _enter_room(String(s["code"]), false)
    tier50_seated.emit(s)
    _update_hud()

func _on_locked_seat_changed(s: Dictionary) -> void:
    if live_tier == seat_lock.tier and not tier50_seat.is_empty():
        _t50_apply_locked(s)

## Seat expired and the server could not give a new one: keep playing on presence seating.
func _on_locked_seat_lost() -> void:
    _t50_locked = false
    _t50_resettle()

## Other heroes on screen right now: player id -> avatar (remote_player.gd; .team, .in_car, global_position).
func remote_heroes() -> Dictionary:
    return _remotes

func is_tier50() -> bool:
    return not tier50_seat.is_empty() and live_tier == 50

func is_tier49() -> bool:
    return not tier50_seat.is_empty() and live_tier == 49

func is_tier48() -> bool:
    return not tier50_seat.is_empty() and live_tier == 48

func is_tier47() -> bool:
    return not tier50_seat.is_empty() and live_tier == 47

func is_tier46() -> bool:
    return not tier50_seat.is_empty() and live_tier == 46

func is_tier45() -> bool:
    return not tier50_seat.is_empty() and live_tier == 45

func is_tier44() -> bool:
    return not tier50_seat.is_empty() and live_tier == 44

func is_tier43() -> bool:
    return not tier50_seat.is_empty() and live_tier == 43

func is_tier42() -> bool:
    return not tier50_seat.is_empty() and live_tier == 42

func is_tier41() -> bool:
    return not tier50_seat.is_empty() and live_tier == 41

func is_tier40() -> bool:
    return not tier50_seat.is_empty() and live_tier == 40

func is_tier39() -> bool:
    return not tier50_seat.is_empty() and live_tier == 39

func is_tier38() -> bool:
    return not tier50_seat.is_empty() and live_tier == 38

func is_tier37() -> bool:
    return not tier50_seat.is_empty() and live_tier == 37

func is_tier36() -> bool:
    return not tier50_seat.is_empty() and live_tier == 36

func is_tier35() -> bool:
    return not tier50_seat.is_empty() and live_tier == 35

## Everyone in the Tier 50 lobby (you included) in the shape BQTier50.settle() wants.
func _t50_list() -> Array:
    var list := []
    for k in tier50_members:
        if String(k) == player_id:
            continue
        var m: Dictionary = tier50_members[k]
        list.append({"id": String(k), "t": float(m.get("t", 0.0)), "arena": int(m.get("arena", 0)), "team": int(m.get("team", -1))})
    var me := {"id": player_id, "t": _t50_t}
    if not tier50_seat.is_empty():
        me["arena"] = int(tier50_seat["arena"])
        me["team"] = int(tier50_seat["team"])
    list.append(me)
    return list

## Works your seat out again from the lobby list. A seat you hold stays yours; only a clash (two phones
## took the last seat of a team in the same instant) moves the later one.
func _t50_resettle() -> void:
    if _t50_t <= 0.0:
        return
    if _t50_locked and live_tier == seat_lock.tier:
        return   # the server owns my seat — presence changes never move me
    var seats: Dictionary = (T35.settle(_t50_list()) if live_tier == 35 else T36.settle(_t50_list()) if live_tier == 36 else T37.settle(_t50_list()) if live_tier == 37 else T38.settle(_t50_list()) if live_tier == 38 else T39.settle(_t50_list()) if live_tier == 39 else T40.settle(_t50_list()) if live_tier == 40 else T41.settle(_t50_list()) if live_tier == 41 else T42.settle(_t50_list()) if live_tier == 42 else T43.settle(_t50_list()) if live_tier == 43 else T44.settle(_t50_list()) if live_tier == 44 else T45.settle(_t50_list()) if live_tier == 45 else T46.settle(_t50_list()) if live_tier == 46 else T47.settle(_t50_list()) if live_tier == 47 else T48.settle(_t50_list()) if live_tier == 48 else (T49.settle(_t50_list()) if live_tier == 49 else T50.settle(_t50_list())))
    var mine: Dictionary = seats.get(player_id, {})
    if mine.is_empty():
        return
    var old := tier50_seat
    var same_arena := not old.is_empty() and int(old["arena"]) == int(mine["arena"])
    if same_arena and int(old["team"]) == int(mine["team"]) and in_room:
        return
    if not same_arena and not room_code.is_empty():
        # Moving to another arena (my first lobby view was not complete yet, or a clash): switch the arena
        # room only. leave_room() would also drop my Tier 50 seat and lobby presence — the load test caught
        # players ending up in arena 2 with no seat and invisible to the seating list.
        _leave_room_channel()
    tier50_seat = mine
    _t50_track()
    if not same_arena or not in_room:
        _join_kind = "tier50"
        _enter_room(String(mine["code"]), false)
    tier50_seated.emit(mine)
    _update_hud()

func _t50_track() -> void:
    if _t50_joined and not tier50_seat.is_empty():
        _push(_lobby(), "presence", {"type": "presence", "event": "track", "payload": {"t": _t50_t, "arena": int(tier50_seat["arena"]), "team": int(tier50_seat["team"]), "name": player_name, "hero": _hero_id()}})

## Mission messages to everyone in your arena (president moves, hits, bombs, boarding, take-off).
func t50_send(kind: String, payload: Dictionary) -> void:
    payload["id"] = player_id
    _broadcast("t50_" + kind, payload)

static func apply_t50_presence(members: Dictionary, map, add: bool) -> void:
    if typeof(map) != TYPE_DICTIONARY:
        return
    for key in map:
        var metas: Array = map[key].get("metas", [])
        if add and not metas.is_empty():
            members[key] = metas[metas.size() - 1]
        elif not add:
            members.erase(key)

## Old name kept for older callers.
func quick_match() -> void:
    auto_join()

func _auto_place() -> void:
    if not _quick_match or in_room:
        return
    _auto_tries += 1
    var code := pick_squad(open_rooms, squad_code, MAX_PLAYERS, _skip_codes)
    if code.is_empty() or _auto_tries > 6:
        _join_kind = "auto"
        _enter_room(_new_code(), true)
    else:
        _join_kind = "auto"
        # back to your own sqwad while nobody else in it is online: you hold it open for the others
        _enter_room(code, code == squad_code and not open_rooms.has(code))

func _remember_squad(code: String) -> void:
    if code.is_empty() or code == squad_code:
        return
    squad_code = code
    var cfg := ConfigFile.new()
    cfg.load("user://online.cfg")
    cfg.set_value("squad", "code", code)
    cfg.save("user://online.cfg")
    squad_changed.emit(code)

func get_squad_code() -> String:
    return room_code if in_room else squad_code

func free_seats() -> int:
    return maxi(0, MAX_PLAYERS - player_count()) if in_room else 0

## The message a member sends to invite friends (it is also copied to the clipboard).
func invite_text() -> String:
    var code := get_squad_code()
    if code.is_empty():
        return ""
    return "Join my SQUAD in Landly City! Open BQ SQWAD 27, tap PLAY LIVE, then JOIN WITH CODE: %s" % code

## INVITE FRIENDS: any member can invite while the sqwad has a free seat. Returns what to show the player.
func invite_friends() -> String:
    var code := get_squad_code()
    if code.is_empty():
        return "PLAY LIVE FIRST — YOU GET A SQUAD AUTOMATICALLY"
    if in_room and free_seats() <= 0:
        return "YOUR SQUAD IS FULL (4/4) — NO SEAT TO INVITE INTO"
    DisplayServer.clipboard_set(invite_text())
    return "SQUAD CODE %s COPIED — SEND IT TO YOUR FRIENDS" % code

## There is no way to remove a member (owner rule). Always refused.
func remove_member(_member_id: String) -> bool:
    return false

## Goes offline (back to the home page). Your sqwad membership stays saved: next PLAY LIVE brings you back.
func leave_room() -> void:
    _quick_match = false
    if not tier50_seat.is_empty():
        if _t50_joined:
            _push(_lobby(), "presence", {"type": "presence", "event": "untrack"})
        tier50_seat = {}
        _t50_t = 0.0
    if _t50_locked or (seat_lock != null and seat_lock.has_seat()):
        _t50_locked = false
        seat_lock.release()
    if not room_code.is_empty():
        _push("realtime:bq-room:" + room_code, "phx_leave", {})
        if _lobby_joined:
            _push("realtime:bq-lobby", "presence", {"type": "presence", "event": "untrack"})
    room_code = ""
    in_room = false
    is_host = false
    room_players.clear()
    _clear_remotes()
    _update_hud()
    status_changed.emit("OFFLINE")

## Leaves the current room channel and nothing else (keeps the Tier 50 seat, lobby presence, socket).
func _leave_room_channel() -> void:
    if not room_code.is_empty():
        _push("realtime:bq-room:" + room_code, "phx_leave", {})
    room_code = ""
    in_room = false
    is_host = false
    room_players.clear()
    _clear_remotes()

func get_room_code() -> String:
    return room_code

## Heroes in the room: everyone the server lists plus anyone already seen moving (their moves can arrive a
## moment before the server's list updates), and always yourself.
func player_count() -> int:
    if not in_room:
        return 0
    var ids := {player_id: true}
    for k in room_players:
        ids[k] = true
    for k in _remotes:
        ids[k] = true
    return ids.size()

func is_online() -> bool:
    return in_room

func set_player_name(new_name: String) -> void:
    new_name = new_name.strip_edges().left(16)
    if new_name.is_empty():
        return
    player_name = new_name
    var cfg := ConfigFile.new()
    cfg.load("user://online.cfg")
    cfg.set_value("player", "name", player_name)
    cfg.save("user://online.cfg")
    if seat_lock != null:
        seat_lock.set_player_name(player_name)

## Closing the game frees the Tier 50 seat at once (best effort; the server frees it after 30 s anyway).
func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST and seat_lock != null and seat_lock.has_seat():
        seat_lock.release()

var quick_chat_ui: Control
var _qc_last := {}   # sender id -> last call time (spam guard on receive too)

## QUICK CHAT: send short call `i` (BQQuickChat.PHRASES) to my squad / my Tier 49-50 team.
func send_quick_chat(i: int) -> bool:
    var text := BQQuickChat.phrase(i)
    if text.is_empty() or not in_room:
        return false
    _broadcast("qc", {"id": player_id, "n": player_name.left(16), "i": i, "tm": int(tier50_seat.get("team", -1))})
    quick_chat.emit("YOU", text, true)
    return true

## A received call: shown only when it is a real phrase, from my team (Tier 49/50), at most every 1.2 s.
func _on_quick_chat(inner: Dictionary) -> void:
    var text := BQQuickChat.phrase(int(inner.get("i", -1)))
    if text.is_empty():
        return
    var my_team := int(tier50_seat.get("team", -1))
    if my_team >= 0 and int(inner.get("tm", -1)) != my_team:
        return
    var pid := String(inner.get("id", ""))
    var now := Time.get_ticks_msec() / 1000.0
    if now - float(_qc_last.get(pid, -10.0)) < 1.2:
        return
    _qc_last[pid] = now
    var who := String(inner.get("n", "HERO")).strip_edges().left(16)
    quick_chat.emit(who if not who.is_empty() else "HERO", text, false)

## Tell the room which power was just used so other players see it.
func send_action(action: String) -> void:
    if in_room:
        _broadcast("act", {"id": player_id, "a": action})

# ------------------------------------------------------------------ rooms
func _new_code() -> String:
    var rng := RandomNumberGenerator.new()
    rng.randomize()
    var c := ""
    for i in 5:
        c += CODE_LETTERS[rng.randi_range(0, CODE_LETTERS.length() - 1)]
    return c

func _enter_room(code: String, host: bool) -> void:
    if in_room:
        leave_room()
    _ensure_socket()
    room_code = code
    is_host = host
    room_players.clear()
    status_changed.emit("CONNECTING TO SQUAD %s..." % code)
    _room_join_ref = _push("realtime:bq-room:" + code, "phx_join", {"config": {"broadcast": {"self": false, "ack": false}, "presence": {"key": player_id, "enabled": true}}})
    _join_deadline = Time.get_ticks_msec() / 1000.0 + 20.0   # phones on mobile data need longer than wifi

func _on_room_joined() -> void:
    in_room = true
    _join_deadline = 0.0
    _push("realtime:bq-room:" + room_code, "presence", {"type": "presence", "event": "track", "payload": {"name": player_name, "hero": _hero_id(), "host": is_host, "t": Time.get_unix_time_from_system(), "tm": int(tier50_seat.get("team", -1))}})
    if _join_kind == "tier50" or not tier50_seat.is_empty():
        # Tier 50 arenas are not squads: no 4-seat check, not listed in the squad lobby, not saved as your squad
        status_changed.emit("TIER 50 • ARENA %s" % room_code)
        room_joined.emit(room_code)
        _update_hud()
        return
    _join_lobby()   # every member lists the sqwad in the lobby, so it stays findable when anyone drops
    var kind := _join_kind
    var code := room_code
    if is_host or kind == "rejoin" or code == squad_code:
        _remember_squad(code)
    status_changed.emit("SQUAD %s" % code)
    room_joined.emit(code)
    _update_hud()
    if is_host:
        return
    # check the seats once the server has listed everyone
    await get_tree().create_timer(4.0).timeout
    if not in_room or room_code != code:
        return
    if room_players.size() > MAX_PLAYERS and _joined_last():
        # the last one in gives the seat back (nobody already inside is ever pushed out)
        leave_room()
        if kind == "invite":
            room_failed.emit("THAT SQUAD IS FULL (4/4)")
        else:
            status_changed.emit("SQUAD %s IS FULL — FINDING ANOTHER..." % code)
            _skip_codes[code] = true
            _quick_match = true
            _ensure_socket()
            _join_lobby()
            await _wait_lobby_list()
            _auto_place()
        return
    if kind == "invite" and room_players.size() <= 1:
        leave_room()
        room_failed.emit("NOBODY IS IN SQUAD %s RIGHT NOW — CHECK THE CODE" % code)
        return
    _remember_squad(code)

## True when this player has the newest seat in an over-full sqwad (presence join order by online_at).
func _joined_last() -> bool:
    var mine := float(room_players.get(player_id, {}).get("t", 0.0))
    for k in room_players:
        if k != player_id and float(room_players[k].get("t", 0.0)) > mine:
            return false
    return true

func _join_lobby() -> void:
    if _lobby_joined:
        _announce_room()
        return
    # presence "enabled" makes the server send the lobby list to a player who has not tracked anything yet
    _push("realtime:bq-lobby", "phx_join", {"config": {"broadcast": {"self": false}, "presence": {"key": player_id, "enabled": true}}})

func _announce_room() -> void:
    if in_room and _lobby_joined:
        _push("realtime:bq-lobby", "presence", {"type": "presence", "event": "track", "payload": {"code": room_code, "host": player_name, "players": player_count(), "hero": _hero_id()}})

# ------------------------------------------------------------------ socket
func _ensure_socket() -> void:
    var st := socket.get_ready_state()
    if st == WebSocketPeer.STATE_OPEN or st == WebSocketPeer.STATE_CONNECTING:
        return
    socket = WebSocketPeer.new()
    socket.inbound_buffer_size = 1 << 20
    socket.outbound_buffer_size = 1 << 20
    var err := socket.connect_to_url("%s?apikey=%s&vsn=1.0.0" % [REALTIME_URL, PUBLISHABLE_KEY])
    socket_open = false
    _connecting = err == OK
    if err != OK:
        _connect_tries += 1
        if _connect_tries <= CONNECT_RETRIES:
            _connect_retry = 1.0
        else:
            room_failed.emit("NO INTERNET CONNECTION")
    _lobby_joined = false
    _lobby_listed = false
    _t50_joined = false

func _push(topic: String, event: String, payload: Dictionary) -> String:
    _ref += 1
    var msg := JSON.stringify({"topic": topic, "event": event, "payload": payload, "ref": str(_ref)})
    if socket_open:
        socket.send_text(msg)
    else:
        _pending.append(msg)
    return str(_ref)

func _broadcast(event: String, payload: Dictionary) -> void:
    if socket_open and in_room:
        _ref += 1
        socket.send_text(JSON.stringify({"topic": "realtime:bq-room:" + room_code, "event": "broadcast", "payload": {"type": "broadcast", "event": event, "payload": payload}, "ref": str(_ref)}))

func _process(delta: float) -> void:
    socket.poll()
    var st := socket.get_ready_state()
    if st == WebSocketPeer.STATE_OPEN:
        if not socket_open:
            socket_open = true
            _connecting = false
            _connect_tries = 0
            for m in _pending:
                socket.send_text(m)
            _pending.clear()
        while socket.get_available_packet_count() > 0:
            _on_message(socket.get_packet().get_string_from_utf8())
        _heartbeat += delta
        if _heartbeat >= HEARTBEAT_INTERVAL:
            _heartbeat = 0.0
            _push("phoenix", "heartbeat", {})
    elif st == WebSocketPeer.STATE_CLOSED and _connecting and not socket_open:
        # the connect itself failed (weak signal, network switch, slow TLS on phones): try again, the
        # queued joins stay in _pending and go out as soon as a socket opens
        _connecting = false
        _connect_tries += 1
        if _connect_tries <= CONNECT_RETRIES:
            _connect_retry = minf(0.6 * _connect_tries, 3.0)
            status_changed.emit("CONNECTING TO THE BQ SERVER... (TRY %d)" % (_connect_tries + 1))
            if _join_deadline > 0.0:
                _join_deadline += _connect_retry + 2.0
        else:
            _join_deadline = 0.0
            _pending.clear()
            var c := room_code
            room_code = ""
            room_failed.emit("NO CONNECTION TO THE BQ SERVER — CHECK YOUR INTERNET AND TAP PLAY LIVE AGAIN" if c.is_empty() else "NO CONNECTION TO THE BQ SERVER (SQUAD %s) — CHECK YOUR INTERNET" % c)
    elif st == WebSocketPeer.STATE_CLOSED and socket_open:
        socket_open = false
        _lobby_joined = false
        _lobby_listed = false
        _t50_joined = false
        if in_room:
            # connection dropped: reconnect and rejoin the same room
            status_changed.emit("RECONNECTING...")
            _reconnect_wait = 2.0
    if _connect_retry > 0.0:
        _connect_retry -= delta
        if _connect_retry <= 0.0:
            _ensure_socket()
    if _reconnect_wait > 0.0:
        _reconnect_wait -= delta
        if _reconnect_wait <= 0.0 and in_room:
            var code := room_code
            in_room = false
            _join_kind = "tier50" if not tier50_seat.is_empty() else "rejoin"
            if not tier50_seat.is_empty():
                _t50_join_ref = _push(_lobby(), "phx_join", {"config": {"broadcast": {"self": false}, "presence": {"key": player_id, "enabled": true}}})
            _enter_room(code, false)
    if _join_deadline > 0.0 and Time.get_ticks_msec() / 1000.0 > _join_deadline:
        _join_deadline = 0.0
        var code := room_code
        room_code = ""
        room_failed.emit("COULD NOT REACH THE BQ SERVER (SQUAD %s)" % code)
    if in_room:
        _send_timer += delta
        if _send_timer >= (T50_SEND_INTERVAL if not tier50_seat.is_empty() else SEND_INTERVAL):
            _send_timer = 0.0
            _send_state()
        _sync_remote_root()

func _on_message(text: String) -> void:
    var data = JSON.parse_string(text)
    if typeof(data) != TYPE_DICTIONARY:
        return
    var topic := String(data.get("topic", ""))
    var event := String(data.get("event", ""))
    var payload: Dictionary = data.get("payload", {}) if typeof(data.get("payload")) == TYPE_DICTIONARY else {}
    if event == "phx_reply":
        var ok := String(payload.get("status", "")) == "ok"
        if topic == _lobby():
            # only the JOIN reply (track replies come back here too: re-tracking on them loops and the
            # server closes the channel for "presence rate limit")
            if ok and String(data.get("ref", "")) == _t50_join_ref and not _t50_joined:
                _t50_joined = true
                _t50_track()
            return
        if topic == "realtime:bq-lobby" and ok and not _lobby_joined:
            _lobby_joined = true
            _announce_room()
        elif topic == "realtime:bq-room:" + room_code and String(data.get("ref", "")) == _room_join_ref:
            if ok:
                _on_room_joined()
            else:
                var code := room_code
                room_code = ""
                _join_deadline = 0.0
                room_failed.emit("COULD NOT JOIN SQUAD %s" % code)
        return
    if topic == "realtime:bq-lobby":
        if event == "presence_state":
            _lobby_listed = true
            lobby_members.clear()
            _apply_lobby(payload, true)
        elif event == "presence_diff":
            _apply_lobby(payload.get("leaves", {}), false)
            _apply_lobby(payload.get("joins", {}), true)
        return
    if topic == _lobby():
        if OS.get_environment("T50_DEBUG") != "":
            print("T50DBG ", event, " ", text.left(400))
        if event == "presence_state":
            tier50_members.clear()
            apply_t50_presence(tier50_members, payload, true)
            _t50_listed = true
        elif event == "presence_diff":
            apply_t50_presence(tier50_members, payload.get("leaves", {}), false)
            apply_t50_presence(tier50_members, payload.get("joins", {}), true)
        if not tier50_seat.is_empty():
            _t50_resettle()
        return
    if topic != "realtime:bq-room:" + room_code:
        return
    match event:
        "presence_state":
            room_players.clear()
            _apply_room_presence(payload, true)
        "presence_diff":
            _apply_room_presence(payload.get("leaves", {}), false)
            _apply_room_presence(payload.get("joins", {}), true)
        "broadcast":
            var inner: Dictionary = payload.get("payload", {})
            var kind := String(payload.get("event", ""))
            var pid := String(inner.get("id", ""))
            if pid.is_empty() or pid == player_id:
                return
            if kind == "state":
                var was_new := not _remotes.has(pid)
                var rp := _remote_for(pid, inner)
                rp.apply_state(inner)
                if rp.has_method("set_team"):
                    rp.set_team(int(inner.get("tm", -1)), int(tier50_seat.get("team", -1)))
                if was_new:
                    players_changed.emit(player_count())
                    _update_hud()
            elif kind == "act" and _remotes.has(pid):
                _remotes[pid].play_action(String(inner.get("a", "")))
            elif kind == "qc":
                _on_quick_chat(inner)
            elif kind.begins_with("t50_"):
                tier50_event.emit(kind.substr(4), inner)

## Lobby: every online member lists {code, players}. open_rooms = code -> {players: most members seen}.
func _apply_lobby(map, add: bool) -> void:
    if typeof(map) != TYPE_DICTIONARY:
        return
    for key in map:
        var metas: Array = map[key].get("metas", [])
        if add and not metas.is_empty() and not String(metas[metas.size() - 1].get("code", "")).is_empty():
            lobby_members[key] = metas[metas.size() - 1]
        elif not add:
            lobby_members.erase(key)
    open_rooms = lobby_rooms(lobby_members)

static func lobby_rooms(members: Dictionary) -> Dictionary:
    var rooms := {}
    for key in members:
        var m: Dictionary = members[key]
        var code := String(m.get("code", ""))
        if code.is_empty():
            continue
        var r: Dictionary = rooms.get(code, {"players": 0, "members": 0, "host": m.get("host", "")})
        r["members"] = int(r["members"]) + 1
        r["players"] = maxi(int(r["players"]), maxi(int(r["members"]), int(m.get("players", 1))))
        rooms[code] = r
    return rooms

func _apply_room_presence(map, add: bool) -> void:
    if typeof(map) != TYPE_DICTIONARY:
        return
    for key in map:
        if add:
            var metas: Array = map[key].get("metas", [])
            room_players[key] = metas[0] if not metas.is_empty() else {}
        else:
            room_players.erase(key)
            if _remotes.has(key):
                _remotes[key].queue_free()
                _remotes.erase(key)
    players_changed.emit(player_count())
    _announce_room()
    _update_hud()

# ------------------------------------------------------------------ in-game sync
func _local_player() -> Node3D:
    var scene := get_tree().current_scene
    return scene.get_node_or_null("Player") as Node3D if scene != null else null

func _hero_id() -> String:
    var p := _local_player()
    if p != null:
        var cs := p.get_node_or_null("CharacterSystem")
        if cs != null:
            return String(cs.get_active_character().get("id", "ziking"))
    var gs := get_node_or_null("/root/BQGameState")
    if gs != null and gs.get("selected_character_id") != null:
        return BQStr.of(gs.get("selected_character_id"))
    return "ziking"

func _send_state() -> void:
    var p := _local_player()
    if p == null:
        return
    var anim := ""
    var pres := p.get_node_or_null("CharacterPresentation")
    if pres != null and pres.animation_player != null and is_instance_valid(pres.animation_player):
        anim = String(pres.animation_player.current_animation)
    var abil := p.get_node_or_null("AbilitySystem")
    var hp := 100
    if p.get("health") != null:
        hp = int(round(100.0 * float(p.get("health")) / maxf(1.0, float(p.get("max_health")) if p.get("max_health") != null else 100.0)))   # % of life (one damage table)
    var pos := p.global_position
    _broadcast("state", {
        "id": player_id, "n": player_name, "h": _hero_id(),
        "p": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
        "r": snappedf(p.rotation.y, 0.01), "a": anim,
        "hid": abil != null and abil.get("hidden") == true,
        "fly": abil != null and abil.get("flying") == true,
        "hp": hp,
        "tm": int(tier50_seat.get("team", -1)),
        "car": p.get("in_vehicle") == true,
        "veh": _veh_state(p),
        "g": _guard_state(p)
    })

## Tier 50: the car you sit in (model, where, your seat, its body %) so other phones draw it and can hit it.
func _veh_state(p: Node) -> Variant:
    var ci := p.get_node_or_null("CityInteract")
    var car = ci.get("in_car") if ci != null else null
    if car == null or not is_instance_valid(car):
        return null
    var cp: Vector3 = car.global_position
    var mid: String = String(car.get_meta("model_id")) if car.has_meta("model_id") else (car.model.scene_file_path.get_file().get_basename() if car.get("model") != null and car.model.scene_file_path != "" else "suv")
    var v := {"m": mid, "p": [snappedf(cp.x, 0.01), snappedf(cp.y, 0.01), snappedf(cp.z, 0.01)], "r": snappedf(car.rotation.y, 0.01),
        "s": int(ci.get("car_seat")), "cl": int(car.get("body_life")) if car.get("body_life") != null else 100}
    if car.has_meta("remote_pid"):   # SHARED ONLINE CAR: riding in a team mate's car
        v["rid"] = String(car.get_meta("remote_pid"))
        var o: Vector3 = car.global_transform.basis.inverse() * ((p as Node3D).global_position - cp)
        v["o"] = [snappedf(o.x, 0.01), snappedf(o.y, 0.01), snappedf(o.z, 0.01)]
    return v

func _guard_state(p: Node) -> Array:
    var mc := p.get_node_or_null("T50Motorcade")
    return mc.net_guards() if mc != null and mc.has_method("net_guards") else []

func _sync_remote_root() -> void:
    var scene := get_tree().current_scene
    if scene == null or scene.get_node_or_null("Player") == null:
        return
    if _remote_root == null or not is_instance_valid(_remote_root) or _remote_root.get_parent() != scene:
        _remote_root = Node3D.new()
        _remote_root.name = "OnlinePlayers"
        scene.add_child(_remote_root)
        _remotes.clear()
        _connect_local_actions()

func _connect_local_actions() -> void:
    var p := _local_player()
    if p == null:
        return
    var abil := p.get_node_or_null("AbilitySystem")
    if abil != null and abil.has_signal("ability_used") and not abil.ability_used.is_connected(send_action):
        abil.ability_used.connect(send_action)

func _remote_for(pid: String, state: Dictionary) -> Node3D:
    if _remotes.has(pid) and is_instance_valid(_remotes[pid]):
        return _remotes[pid]
    _sync_remote_root()
    var r := REMOTE_PLAYER.new()
    r.name = "Online_" + pid
    r.pid = pid   # hits on them ("to": pid) and shared-car seats need their id (was never set)
    if _remote_root != null:
        _remote_root.add_child(r)
    else:
        add_child(r)
    _remotes[pid] = r
    return r

func _clear_remotes() -> void:
    for k in _remotes:
        if is_instance_valid(_remotes[k]):
            _remotes[k].queue_free()
    _remotes.clear()

# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 60
    add_child(layer)
    _hud_label = Label.new()
    _hud_label.anchor_left = 0.5
    _hud_label.anchor_right = 0.5
    _hud_label.offset_left = -170
    _hud_label.offset_right = 170
    _hud_label.offset_top = 8
    _hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _hud_label.add_theme_font_size_override("font_size", 16)
    _hud_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
    _hud_label.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.12))
    _hud_label.add_theme_constant_override("outline_size", 6)
    _hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _hud_label.visible = false
    layer.add_child(_hud_label)
    quick_chat_ui = BQQuickChat.new()
    quick_chat_ui.name = "QuickChat"
    quick_chat_ui.session = self
    layer.add_child(quick_chat_ui)

func _update_hud() -> void:
    if _hud_label == null:
        return
    _hud_label.visible = in_room
    if in_room and not tier50_seat.is_empty():
        var side := "ESCORT → GATE %d" % int(tier50_seat["gate"]) if String(tier50_seat["side"]) == "protect" else ("CROWN OF LANDLY" if live_tier == 35 else "JUDGMENT NIGHT" if live_tier == 36 else "MIRROR SQWAD" if live_tier == 37 else "SKYFALL" if live_tier == 38 else "RED QUARANTINE" if live_tier == 39 else "HARBOUR OF GHOSTS" if live_tier == 40 else "IRON CONVOY" if live_tier == 41 else "DAWN ☄" if live_tier == 42 else "GRID ⌁" if live_tier == 43 else "SIEGE ⚡" if live_tier == 44 else "KING ♛" if live_tier == 45 else "BOMB SQUAD ✈" if live_tier == 46 else "HOSTAGES ♠" if live_tier == 47 else "GOLD ◆" if live_tier == 48 else ("RAID ★" if live_tier == 49 else "HUNTER ●"))
        _hud_label.text = ("● TIER %d  ARENA" % live_tier) + " %s  •  TEAM %d  %s  •  %d HEROES" % [room_code, int(tier50_seat["team"]) + 1, side, player_count()]
    elif in_room:
        _hud_label.text = "● LIVE  SQUAD %s  •  %d/%d HEROES" % [room_code, player_count(), MAX_PLAYERS]
