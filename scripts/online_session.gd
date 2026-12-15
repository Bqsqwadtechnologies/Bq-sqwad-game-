extends Node
## BQ Sqwad online play over the internet (no sign-in needed).
## Talks to the BQ Sqwad Live Server (Lovable Cloud realtime) over a secure websocket:
##  - room channel  "bq-room:<CODE>"  carries every hero's position, animation and powers (8 times a second)
##  - lobby channel "bq-lobby"         lists open rooms so QUICK MATCH can find one with space
## Up to 4 heroes per room. Remote heroes appear in Landly City as their real 3D models.

signal status_changed(text: String)
signal room_joined(code: String)
signal room_failed(reason: String)
signal players_changed(count: int)

const REALTIME_URL := "wss://c--fd07a7b0-2889-4054-9a25-a3b607e59e9f-prod.lovable.cloud/realtime/v1/websocket"
## Publishable (public) key: safe to ship in the game, it only allows anonymous realtime rooms.
const PUBLISHABLE_KEY := "sb_publishable_os9Pu1BfT8OVtODPax9VRA_xvssxYYg"
const MAX_PLAYERS := 4
const SEND_INTERVAL := 0.125
const HEARTBEAT_INTERVAL := 25.0
const CODE_LETTERS := "ABCDEFGHJKLMNPQRSTUVWXYZ"
const REMOTE_PLAYER := preload("res://scripts/remote_player.gd")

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
    _build_hud()

# ------------------------------------------------------------------ public API
func create_room() -> void:
    _quick_match = false
    _enter_room(_new_code(), true)

func join_room(code: String) -> void:
    code = code.strip_edges().to_upper()
    if code.length() != 5:
        room_failed.emit("ROOM CODES HAVE 5 LETTERS")
        return
    _quick_match = false
    _enter_room(code, false)

## Joins an open room that still has space, or opens a new one when none does.
func quick_match() -> void:
    _quick_match = true
    _ensure_socket()
    _join_lobby()
    status_changed.emit("FINDING A SQUAD...")
    await get_tree().create_timer(2.0).timeout
    if not _quick_match:
        return
    var best := ""
    for code in open_rooms:
        var n := int(open_rooms[code].get("players", 1))
        if n < MAX_PLAYERS and (best.is_empty() or n > int(open_rooms[best].get("players", 1))):
            best = code
    if best.is_empty():
        _enter_room(_new_code(), true)
    else:
        _enter_room(best, false)

func leave_room() -> void:
    if not room_code.is_empty():
        _push("realtime:bq-room:" + room_code, "phx_leave", {})
        if is_host:
            _push("realtime:bq-lobby", "presence", {"type": "presence", "event": "untrack"})
    room_code = ""
    in_room = false
    is_host = false
    room_players.clear()
    _clear_remotes()
    _update_hud()
    status_changed.emit("OFFLINE")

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
    status_changed.emit("CONNECTING TO ROOM %s..." % code)
    _room_join_ref = _push("realtime:bq-room:" + code, "phx_join", {"config": {"broadcast": {"self": false, "ack": false}, "presence": {"key": player_id}}})
    _join_deadline = Time.get_ticks_msec() / 1000.0 + 10.0

func _on_room_joined() -> void:
    in_room = true
    _join_deadline = 0.0
    _push("realtime:bq-room:" + room_code, "presence", {"type": "presence", "event": "track", "payload": {"name": player_name, "hero": _hero_id(), "host": is_host}})
    if is_host:
        _join_lobby()
    status_changed.emit("ROOM %s" % room_code)
    room_joined.emit(room_code)
    _update_hud()
    # a guest checks that somebody is actually in the room
    if not is_host:
        await get_tree().create_timer(4.0).timeout
        if in_room and room_players.size() <= 1 and not is_host:
            var code := room_code
            leave_room()
            room_failed.emit("ROOM %s IS EMPTY OR CLOSED" % code)
        elif in_room and room_players.size() > MAX_PLAYERS:
            leave_room()
            room_failed.emit("THAT ROOM IS FULL (4 HEROES)")

func _join_lobby() -> void:
    if _lobby_joined:
        _announce_room()
        return
    _push("realtime:bq-lobby", "phx_join", {"config": {"broadcast": {"self": false}, "presence": {"key": player_id}}})

func _announce_room() -> void:
    if is_host and in_room:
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
    if err != OK:
        room_failed.emit("NO INTERNET CONNECTION")
    socket_open = false
    _lobby_joined = false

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
            for m in _pending:
                socket.send_text(m)
            _pending.clear()
        while socket.get_available_packet_count() > 0:
            _on_message(socket.get_packet().get_string_from_utf8())
        _heartbeat += delta
        if _heartbeat >= HEARTBEAT_INTERVAL:
            _heartbeat = 0.0
            _push("phoenix", "heartbeat", {})
    elif st == WebSocketPeer.STATE_CLOSED and socket_open:
        socket_open = false
        _lobby_joined = false
        if in_room:
            # connection dropped: reconnect and rejoin the same room
            status_changed.emit("RECONNECTING...")
            _reconnect_wait = 2.0
    if _reconnect_wait > 0.0:
        _reconnect_wait -= delta
        if _reconnect_wait <= 0.0 and in_room:
            var code := room_code
            var host := is_host
            in_room = false
            _enter_room(code, host)
    if _join_deadline > 0.0 and Time.get_ticks_msec() / 1000.0 > _join_deadline:
        _join_deadline = 0.0
        var code := room_code
        room_code = ""
        room_failed.emit("COULD NOT REACH THE BQ SERVER (ROOM %s)" % code)
    if in_room:
        _send_timer += delta
        if _send_timer >= SEND_INTERVAL:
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
                room_failed.emit("COULD NOT JOIN ROOM %s" % code)
        return
    if topic == "realtime:bq-lobby":
        if event == "presence_state":
            open_rooms.clear()
            _apply_lobby(payload, true)
        elif event == "presence_diff":
            _apply_lobby(payload.get("leaves", {}), false)
            _apply_lobby(payload.get("joins", {}), true)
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
                _remote_for(pid, inner).apply_state(inner)
                if was_new:
                    players_changed.emit(player_count())
                    _update_hud()
            elif kind == "act" and _remotes.has(pid):
                _remotes[pid].play_action(String(inner.get("a", "")))

func _apply_lobby(map, add: bool) -> void:
    if typeof(map) != TYPE_DICTIONARY:
        return
    for key in map:
        var metas: Array = map[key].get("metas", [])
        for m in metas:
            var code := String(m.get("code", ""))
            if code.is_empty():
                continue
            if add:
                open_rooms[code] = m
            else:
                open_rooms.erase(code)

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
        return String(gs.get("selected_character_id"))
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
        hp = int(p.get("health"))
    var pos := p.global_position
    _broadcast("state", {
        "id": player_id, "n": player_name, "h": _hero_id(),
        "p": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
        "r": snappedf(p.rotation.y, 0.01), "a": anim,
        "hid": abil != null and abil.get("hidden") == true,
        "fly": abil != null and abil.get("flying") == true,
        "hp": hp
    })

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

func _update_hud() -> void:
    if _hud_label == null:
        return
    _hud_label.visible = in_room
    if in_room:
        _hud_label.text = "● LIVE  ROOM %s  •  %d/%d HEROES" % [room_code, player_count(), MAX_PLAYERS]
