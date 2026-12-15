extends Node
## BQHomeMusic — the owner's own song(s) for the splash screen and home page ONLY.
## Songs are uploaded to the "BQ Squad Music" folder on GitHub; a GitHub robot converts them to
## assets/audio/home_music/*.ogg + playlist.json. Installed games also read that playlist from
## GitHub and download new songs into user://home_music/ so a new song works without a new build.
## The music fades out the moment a mission starts loading and never plays inside a mission.

const BUNDLED_DIR := "res://assets/audio/home_music/"
const CACHE_DIR := "user://home_music/"
const REMOTE_BASE := "https://raw.githubusercontent.com/Bqsqwadtechnologies/Bq-sqwad-game-/main/assets/audio/home_music/"
const SETTINGS_PATH := "user://bq_sqwad_settings.cfg"
const MENU_SCENES := ["res://scenes/home_page.tscn", "res://scenes/bq_splash.tscn"]
const BASE_DB := -6.0
const FADE_IN := 1.6
const FADE_OUT := 0.7

signal tracks_changed(count: int)
signal enabled_changed(on: bool)

var player: AudioStreamPlayer
var tracks: Array = []          # [{title, file, stream_path, source:"bundled"|"cache"}]
var volume := 0.8
var enabled := true
var _index := 0
var _in_menu := false
var _blocked_for_game := false
var _left_menu := false
var _fade: Tween
var _http: HTTPRequest
var _downloads: Array = []
var _remote_playlist: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = AudioStreamPlayer.new()
	player.name = "HomeSong"
	player.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	player.volume_db = -80.0
	add_child(player)
	player.finished.connect(_next_track)
	_load_settings()
	_build_playlist()
	if not OS.has_feature("editor") or OS.get_environment("BQ_HOME_MUSIC_FETCH") == "1":
		get_tree().create_timer(2.5).timeout.connect(_fetch_remote_playlist)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		volume = float(cfg.get_value("audio", "home_music_volume", 0.8))
		enabled = bool(cfg.get_value("audio", "home_music_on", true))

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "home_music_volume", volume)
	cfg.set_value("audio", "home_music_on", enabled)
	cfg.save(SETTINGS_PATH)

# ---------------------------------------------------------------- playlist
func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

func _build_playlist() -> void:
	var list: Array = []
	var seen := {}
	# downloaded (newest) first, then the ones shipped inside the app
	var cached := _read_json(CACHE_DIR + "playlist.json")
	for t in cached.get("tracks", []):
		var p := CACHE_DIR + String(t.get("file", ""))
		if FileAccess.file_exists(p) and not seen.has(t.get("file")):
			seen[t.get("file")] = true
			list.append({"title": t.get("title", t.get("file")), "file": t.get("file"), "stream_path": p, "source": "cache"})
	var bundled := _read_json(BUNDLED_DIR + "playlist.json")
	for t in bundled.get("tracks", []):
		var p2 := BUNDLED_DIR + String(t.get("file", ""))
		if ResourceLoader.exists(p2) and not seen.has(t.get("file")):
			seen[t.get("file")] = true
			list.append({"title": t.get("title", t.get("file")), "file": t.get("file"), "stream_path": p2, "source": "bundled"})
	# if the remote list says a song was deleted, respect that
	if not _remote_playlist.is_empty():
		var wanted := {}
		for t in _remote_playlist.get("tracks", []):
			wanted[t.get("file")] = true
		list = list.filter(func(e): return wanted.has(e.file))
	tracks = list
	_index = clampi(_index, 0, maxi(tracks.size() - 1, 0))
	tracks_changed.emit(tracks.size())

func has_song() -> bool:
	return not tracks.is_empty()

func current_title() -> String:
	return String(tracks[_index].title) if has_song() else ""

func _load_stream(entry: Dictionary) -> AudioStream:
	var p := String(entry.stream_path)
	var s: AudioStream = null
	if p.begins_with("user://"):
		s = AudioStreamOggVorbis.load_from_file(p)
	else:
		s = load(p) as AudioStream
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = tracks.size() == 1
	return s

# ---------------------------------------------------------------- remote sync
func _fetch_remote_playlist() -> void:
	if _http != null:
		return
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_on_playlist_fetched)
	if _http.request(REMOTE_BASE + "playlist.json?t=%d" % Time.get_unix_time_from_system()) != OK:
		_http.queue_free(); _http = null

func _on_playlist_fetched(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_http.queue_free(); _http = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not parsed is Dictionary:
		return
	_remote_playlist = parsed
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	var local := _read_json(CACHE_DIR + "playlist.json")
	var have := {}
	for t in local.get("tracks", []):
		if FileAccess.file_exists(CACHE_DIR + String(t.file)):
			have[t.file] = String(t.get("sha", ""))
	_downloads.clear()
	for t in parsed.get("tracks", []):
		var f := String(t.get("file", ""))
		if f == "" or f.contains("/") or f.contains(".."):
			continue
		var bundled_ok := ResourceLoader.exists(BUNDLED_DIR + f) and _bundled_sha(f) == String(t.get("sha", ""))
		if bundled_ok:
			continue
		if have.get(f, "") != String(t.get("sha", "")):
			_downloads.append(t)
	_write_cache_playlist()
	_download_next()

func _bundled_sha(file: String) -> String:
	for t in _read_json(BUNDLED_DIR + "playlist.json").get("tracks", []):
		if t.get("file") == file:
			return String(t.get("sha", ""))
	return ""

func _write_cache_playlist() -> void:
	# cache playlist = remote tracks whose file is already on the phone
	var out: Array = []
	for t in _remote_playlist.get("tracks", []):
		if FileAccess.file_exists(CACHE_DIR + String(t.file)) and not _downloads.has(t):
			out.append(t)
	var f := FileAccess.open(CACHE_DIR + "playlist.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"version": _remote_playlist.get("version", 0), "tracks": out}))
	_build_playlist()
	if _in_menu and not player.playing:
		_start()

func _download_next() -> void:
	if _downloads.is_empty():
		return
	var t: Dictionary = _downloads[0]
	var req := HTTPRequest.new()
	req.timeout = 120.0
	req.download_file = CACHE_DIR + String(t.file) + ".part"
	add_child(req)
	req.request_completed.connect(func(result: int, code: int, _h, _b):
		req.queue_free()
		_downloads.erase(t)
		var part := CACHE_DIR + String(t.file) + ".part"
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			DirAccess.rename_absolute(part, CACHE_DIR + String(t.file))
		else:
			DirAccess.remove_absolute(part)
		_write_cache_playlist()
		_download_next())
	if req.request(REMOTE_BASE + String(t.file).uri_encode()) != OK:
		req.queue_free(); _downloads.erase(t); _download_next()

# ---------------------------------------------------------------- playback
func _process(_d: float) -> void:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene != null else ""
	var menu := path in MENU_SCENES
	if _blocked_for_game and not menu and path != "":
		_left_menu = true
	if menu and _blocked_for_game and _left_menu and path == MENU_SCENES[0]:
		_blocked_for_game = false   # back on the home page after a mission
		_left_menu = false
	menu = menu and not _blocked_for_game
	if menu != _in_menu:
		_in_menu = menu
		if menu: _start()
		else: _stop()

func _target_db() -> float:
	return -80.0 if volume <= 0.001 else BASE_DB + linear_to_db(volume)

func _start() -> void:
	_suspend_game_music(has_song() and enabled)
	if not enabled or not has_song():
		return
	if not player.playing:
		var s := _load_stream(tracks[_index])
		if s == null:
			return
		player.stream = s
		player.volume_db = -80.0
		player.play()
	_tween_to(_target_db(), FADE_IN)

func _stop() -> void:
	if player.playing:
		_tween_to(-80.0, FADE_OUT, true)
	_suspend_game_music(false)

func _tween_to(db: float, secs: float, stop_after := false) -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(player, "volume_db", db, secs)
	if stop_after:
		_fade.tween_callback(player.stop)

func _next_track() -> void:
	if tracks.size() <= 1 or not _in_menu:
		if _in_menu and has_song(): player.play()
		return
	_index = (_index + 1) % tracks.size()
	player.stream = _load_stream(tracks[_index])
	player.play()

func _suspend_game_music(on: bool) -> void:
	var ga := get_node_or_null("/root/BQGameAudio")
	if ga != null and ga.has_method("suspend_music"):
		ga.suspend_music(on)

## Called by the home page the instant DEPLOY / PRACTICE is pressed: fade out before loading begins.
func stop_for_game() -> void:
	_blocked_for_game = true
	_left_menu = false
	_in_menu = false
	if player.playing:
		_tween_to(-80.0, 0.35, true)
	_suspend_game_music(false)

func is_playing() -> bool:
	return player.playing and player.volume_db > -70.0

func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	_save_settings()
	if player.playing:
		if _fade and _fade.is_valid(): _fade.kill()
		player.volume_db = _target_db()

func set_enabled(on: bool) -> void:
	enabled = on
	_save_settings()
	enabled_changed.emit(on)
	if on and _in_menu: _start()
	elif not on:
		if player.playing: _tween_to(-80.0, 0.4, true)
		_suspend_game_music(false)

func toggle() -> bool:
	set_enabled(not enabled)
	return enabled

func skip() -> void:
	if tracks.size() > 1 and _in_menu and enabled:
		_index = (_index + 1) % tracks.size()
		player.stream = _load_stream(tracks[_index])
		player.play()
		player.volume_db = _target_db()
