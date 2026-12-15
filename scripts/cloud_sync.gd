extends Node
## BQ Sqwad Cloud: shared leaderboard and cloud career saves (Lovable Cloud).
## No sign-in. Each device has a player id and a secret token made on first launch; the server stores only a
## hash of the token, so nobody else can overwrite this player's records or save.

signal leaderboard_loaded(metric: String, entries: Array, my_rank: Dictionary)
signal leaderboard_failed(reason: String)
signal career_restored

const API := "https://c--f5ffae26-f07a-4664-ad40-3d7ec568b36e-prod.lovable.cloud/rest/v1/rpc/"
## Publishable (public) key: it can only call the game's protected functions.
const PUBLISHABLE_KEY := "sb_publishable_temNcHsTyVK6dGyGfQgy6w_PQG57gzb"
const CFG := "user://online.cfg"
const SYNC_INTERVAL := 30.0
const METRICS := ["level", "missions_completed", "enemies_defeated", "damage_dealt", "bq_coins"]

var player_id := ""
var player_name := ""
var token := ""
var registered := false
var enabled := true
var _queue: Array = []
var _busy := false
var _http: HTTPRequest
var _sync_timer := 0.0
var _last_sent := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_on_done)
	_load_identity.call_deferred()

func _load_identity() -> void:
	var cfg := ConfigFile.new()
	cfg.load(CFG)
	var online := get_node_or_null("/root/BQOnline")
	player_id = String(cfg.get_value("cloud", "id", ""))
	if player_id.is_empty():
		player_id = String(online.player_id) if online != null and String(online.player_id).length() >= 8 else ""
		if player_id.is_empty():
			player_id = "p" + _random_hex(8)
	player_name = String(online.player_name) if online != null and not String(online.player_name).is_empty() else "Hero"
	token = String(cfg.get_value("cloud", "token", ""))
	if token.is_empty():
		token = _random_hex(48)
	registered = bool(cfg.get_value("cloud", "registered", false))
	_save_identity()
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null and gs.has_signal("profile_changed"):
		gs.profile_changed.connect(func(): _sync_timer = maxf(_sync_timer, SYNC_INTERVAL - 3.0))
	if not registered:
		_register()
	else:
		restore_career()

func _save_identity() -> void:
	var cfg := ConfigFile.new()
	cfg.load(CFG)
	cfg.set_value("cloud", "id", player_id)
	cfg.set_value("cloud", "token", token)
	cfg.set_value("cloud", "registered", registered)
	cfg.save(CFG)

func _random_hex(n: int) -> String:
	var c := Crypto.new()
	return c.generate_random_bytes(n / 2).hex_encode()

# ------------------------------------------------------------------ public API
## Top players for one record (level, missions_completed, enemies_defeated, damage_dealt, bq_coins).
func fetch_leaderboard(metric: String = "level", limit: int = 20) -> void:
	if metric not in METRICS:
		metric = "level"
	var body := {"p_metric": metric, "p_limit": clampi(limit, 1, 100), "p_player_id": null, "p_player_token": null}
	if registered:
		body["p_player_id"] = player_id
		body["p_player_token"] = token
	_call("get_game_leaderboard", body, func(ok: bool, data):
		if ok and data is Dictionary:
			var me = data.get("player_rank")
			leaderboard_loaded.emit(metric, Array(data.get("entries", [])), me if me is Dictionary else {})
		else:
			leaderboard_failed.emit("LEADERBOARD OFFLINE - CHECK YOUR INTERNET"))

## Sends this player's records and career save now.
func sync_now() -> void:
	if not registered:
		_register()
		return
	var gs := get_node_or_null("/root/BQGameState")
	if gs == null:
		return
	var hero := String(gs.active_character_id)
	var record := {"p_player_id": player_id, "p_player_token": token, "p_display_name": player_name.left(32),
		"p_hero": hero, "p_level": clampi(int(gs.progression_level), 1, 10000),
		"p_missions_completed": clampi(int(gs.missions_completed), 0, 1000000),
		"p_enemies_defeated": clampi(int(gs.enemies_defeated), 0, 1000000000),
		"p_damage_dealt": clampi(int(gs.damage_dealt), 0, 1000000000000),
		"p_bq_coins": clampi(int(gs.get("bq_coins") if gs.get("bq_coins") != null else 0), 0, 1000000000)}
	var career := {
		"completed_missions": Array(gs.completed_missions).map(func(i): return str(i)),
		"unlocked_content": Array(gs.unlocked_features).slice(0, 500),
		"active_hero": hero,
		"level": clampi(int(gs.progression_level), 1, 10000),
		"xp": maxi(0, int(gs.progression_total_xp)),
		"coins": maxi(0, int(gs.get("bq_coins") if gs.get("bq_coins") != null else 0)),
		"stats": {"credits": int(gs.credits), "enemies_defeated": int(gs.enemies_defeated), "damage_dealt": int(gs.damage_dealt),
			"missions_completed": int(gs.missions_completed), "play_time_seconds": int(gs.play_time_seconds),
			"selected_mission_index": int(gs.selected_mission_index), "level_xp": int(gs.progression_xp)}}
	# Store purchases ride along in unlocked_content as tagged strings so a new phone gets them back.
	var unlocked: Array = Array(gs.unlocked_features).slice(0, 500)
	unlocked.append_array(inventory_tags(gs))
	career["unlocked_content"] = unlocked.slice(0, 500)
	var snapshot := JSON.stringify([record, career])
	if snapshot == _last_sent:
		return
	_last_sent = snapshot
	_call("submit_game_record", record, func(_ok, _d): pass)
	_call("save_game_career", {"p_player_id": player_id, "p_player_token": token, "p_career": career}, func(ok, d):
		if not ok: push_warning("cloud career save refused: %s" % str(d)))

## Loads the cloud save and merges it in: nothing already earned on this device is ever lost.
func restore_career() -> void:
	if not registered:
		return
	_call("get_game_career", {"p_player_id": player_id, "p_player_token": token}, func(ok: bool, data):
		if ok and data is Dictionary:
			_merge_career(data))

func set_display_name(new_name: String) -> void:
	new_name = new_name.strip_edges().left(16)
	if not new_name.is_empty():
		player_name = new_name
		_last_sent = ""
		sync_now()

# ------------------------------------------------------------------ store purchases in the cloud save
const INV_TAG := "inv|"
const LVL_TAG := "lvl|"
## kit tag -> name of the owned-items array in BQGameState
const INV_LISTS := {"zk": "zk_owned", "st": "st_owned", "ar": "ar_owned", "ep": "ep_owned", "el": "owned_items"}

## Everything the player bought, as short tagged strings: "inv|zk|sword_frost_edge", "lvl|gs|gs_up_volt|3".
static func inventory_tags(gs: Object) -> Array:
	var out: Array = []
	for kit in INV_LISTS:
		var list = gs.get(INV_LISTS[kit])
		if list is Array:
			for id in list:
				out.append("%s%s|%s" % [INV_TAG, kit, String(id)])
	var levels = gs.get("gs_levels")
	if levels is Dictionary:
		for id in levels:
			if int(levels[id]) > 0:
				out.append("%sgs|%s|%d" % [LVL_TAG, String(id), int(levels[id])])
	return out

## Adds back purchases from a cloud save (never removes anything). True when something was added.
static func merge_inventory_tags(gs: Object, tags: Array) -> bool:
	var changed := false
	for t in tags:
		var parts := String(t).split("|")
		if String(t).begins_with(INV_TAG) and parts.size() == 3 and INV_LISTS.has(parts[1]):
			var list = gs.get(INV_LISTS[parts[1]])
			if list is Array and not list.has(parts[2]):
				list.append(parts[2])
				changed = true
		elif String(t).begins_with(LVL_TAG) and parts.size() == 4 and parts[1] == "gs":
			var levels = gs.get("gs_levels")
			var n := clampi(int(parts[3]), 0, 5)
			if levels is Dictionary and n > int(levels.get(parts[2], 0)):
				levels[parts[2]] = n
				changed = true
	return changed

# ------------------------------------------------------------------ move to a new phone
## The player's transfer code: their cloud id and secret, so another phone can take over this career.
func transfer_code() -> String:
	if player_id.is_empty() or token.is_empty():
		return ""
	return "BQ27-%s-%s" % [player_id, token]

static func parse_transfer_code(code: String) -> Dictionary:
	var c := code.strip_edges().replace(" ", "")
	var parts := c.split("-")
	if parts.size() != 3 or parts[0].to_upper() != "BQ27" or parts[1].length() < 6 or parts[2].length() < 32:
		return {}
	return {"id": parts[1], "token": parts[2]}

## Restores a career on this phone from a transfer code. cb(ok: bool, message: String)
func apply_transfer_code(code: String, cb: Callable) -> void:
	var p := parse_transfer_code(code)
	if p.is_empty():
		cb.call(false, "That code doesn't look right. It starts with BQ27-.")
		return
	_call("get_game_career", {"p_player_id": p["id"], "p_player_token": p["token"]}, func(ok: bool, data):
		if not ok or not (data is Dictionary):
			cb.call(false, "No saved career found for that code. Check it and try again.")
			return
		player_id = String(p["id"])
		token = String(p["token"])
		registered = true
		_save_identity()
		_last_sent = ""
		_merge_career(data)
		cb.call(true, "Career restored on this phone."))

# ------------------------------------------------------------------ internals
func _register() -> void:
	_call("register_game_player", {"p_player_id": player_id, "p_display_name": player_name.left(32), "p_player_token": token}, func(ok: bool, data):
		if ok:
			registered = true
			_save_identity()
			sync_now()
		elif data is Dictionary and String(data.get("message", "")) == "PLAYER_ID_ALREADY_REGISTERED":
			# that id belongs to someone else's token: take a fresh cloud id
			player_id = "c" + _random_hex(10)
			_save_identity()
			_register())

func _merge_career(c: Dictionary) -> void:
	var gs := get_node_or_null("/root/BQGameState")
	if gs == null:
		return
	var changed := false
	for m in Array(c.get("completed_missions", [])):
		var i := int(String(m))
		if not gs.completed_missions.has(i):
			gs.completed_missions.append(i)
			changed = true
	gs.completed_missions.sort()
	var inventory_changed := merge_inventory_tags(gs, Array(c.get("unlocked_content", [])))
	for u in Array(c.get("unlocked_content", [])):
		if String(u).begins_with(INV_TAG) or String(u).begins_with(LVL_TAG):
			continue
		if String(u) not in gs.unlocked_features:
			gs.unlocked_features.append(String(u))
			changed = true
	var stats: Dictionary = c.get("stats", {}) if c.get("stats") is Dictionary else {}
	if int(c.get("level", 1)) > int(gs.progression_level):
		gs.progression_level = int(c.get("level", 1))
		gs.progression_xp = int(stats.get("level_xp", 0))
		changed = true
	if int(c.get("xp", 0)) > int(gs.progression_total_xp):
		gs.progression_total_xp = int(c.get("xp", 0)); changed = true
	if int(stats.get("selected_mission_index", 0)) > int(gs.selected_mission_index):
		gs.selected_mission_index = int(stats.get("selected_mission_index", 0)); changed = true
	for k in ["enemies_defeated", "damage_dealt", "missions_completed"]:
		if int(stats.get(k, 0)) > int(gs.get(k)):
			gs.set(k, int(stats.get(k, 0))); changed = true
	if changed:
		# the hero choice only follows real career progress, not a purchases top-up
		var hero := String(c.get("active_hero", ""))
		if not hero.is_empty():
			gs.active_character_id = hero
	if changed or inventory_changed:
		gs.save_profile()
		gs.profile_changed.emit()
		career_restored.emit()

func _call(fn: String, body: Dictionary, cb: Callable) -> void:
	if not enabled:
		cb.call(false, null)
		return
	_queue.append([fn, body, cb])
	_pump()

func _pump() -> void:
	if _busy or _queue.is_empty():
		return
	var job: Array = _queue[0]
	_busy = true
	var err := _http.request(API + String(job[0]), ["apikey: " + PUBLISHABLE_KEY, "Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(job[1]))
	if err != OK:
		_queue.pop_front()
		_busy = false
		(job[2] as Callable).call(false, null)
		_pump()

func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if _queue.is_empty():          # the queue was cleared (sign-out / shutdown) while a request was in flight
		return
	var job: Array = _queue.pop_front()
	var data = JSON.parse_string(body.get_string_from_utf8()) if body.size() > 0 else null
	(job[2] as Callable).call(result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, data)
	_pump()

func _process(delta: float) -> void:
	_sync_timer += delta
	if _sync_timer >= SYNC_INTERVAL:
		_sync_timer = 0.0
		if registered:
			sync_now()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if registered:
			sync_now()
