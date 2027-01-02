extends Node
## BQPreloader — warms the heavy Landly City mission resources on background threads while the
## splash screen and home page are on screen, so DEPLOY / PRACTICE switch to the mission fast
## instead of freezing while ~45 MB of city models load on the main thread.

const MISSION_SCENE := "res://scenes/main.tscn"
## LOADING-SPEED FIX (2 Jan 2027): DEPLOY froze ~1.1 s on desktop (6-9 s on a phone) because the mission
## loaded ~130 cars, gang / citizen models, animation libraries and city photos on the MAIN thread while it
## set up. data/mission_preload.txt lists them (re-record with tools/ai/record_preload.sh); they now load
## here, in the background, while the player is on the home page. Plus the chosen hero's own files.
const PRELOAD_LIST := "res://data/mission_preload.txt"
var MISSION_RESOURCES: Array[String] = [MISSION_SCENE]

func _collect() -> void:
	MISSION_RESOURCES = [MISSION_SCENE]
	var hero := "ziking"
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		hero = String(gs.get("active_character_id"))
	for p in ["res://assets/characters/%s/%s.glb" % [hero, hero], "res://assets/animations/retarget/%s.res" % hero]:
		MISSION_RESOURCES.append(p)
	var f := FileAccess.open(PRELOAD_LIST, FileAccess.READ)
	if f != null:
		while not f.eof_reached():
			var line := f.get_line().strip_edges()
			if line != "" and not line.begins_with("#") and not MISSION_RESOURCES.has(line):
				MISSION_RESOURCES.append(line)

var _pending: Array[String] = []
## Strong references keep the warmed resources in Godot's cache until the mission uses them.
var _cache: Dictionary = {}
var _started := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)

## Starts the background loads once. Safe to call many times.
## Loads run ONE AT A TIME (scene first, then each city model) so two threads never build the same
## meshes at once, and quitting mid-load waits for the current file instead of crashing.
var _queue: Array[String] = []
const PARALLEL := 3

func warm_mission() -> void:
	if _started:
		return
	_started = true
	_collect()
	for path in MISSION_RESOURCES:
		if ResourceLoader.exists(path):
			_queue.append(path)
	# the mission scene first: it is the one DEPLOY needs
	if _queue.has(MISSION_SCENE):
		_queue.erase(MISSION_SCENE)
		var at := 0
		while at < _queue.size() and _home_paths.has(_queue[at]):
			at += 1   # home page pictures (splash) still go first
		_queue.insert(at, MISSION_SCENE)
	_start_next()

func _start_next() -> void:
	# the mission scene loads alone; after it, up to PARALLEL small files load side by side
	while not _queue.is_empty() and (_pending.is_empty() or (_pending.size() < PARALLEL and not _pending.has(MISSION_SCENE) and _queue[0] != MISSION_SCENE)):
		var path: String = _queue.pop_front()
		if ResourceLoader.load_threaded_request(path, "", false) == OK:
			_pending.append(path)
	set_process(not _pending.is_empty())

func _process(_delta: float) -> void:
	for path in _pending.duplicate():
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_cache[path] = ResourceLoader.load_threaded_get(path)
			_pending.erase(path)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_pending.erase(path)
			_failed[path] = true
	_start_next()

## Wait for the file still loading before the game closes (a half-loaded thread crashes on exit).
func _drain() -> void:
	_queue.clear()
	for path in _pending.duplicate():
		ResourceLoader.load_threaded_get(path)
	_pending.clear()
	set_process(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE or what == NOTIFICATION_EXIT_TREE:
		_drain()

## HOME PICTURES (2 Jan 2027): the home page decoded ~20 photos (hero portraits, tiles, mission cards) on
## the main thread in _build_ui = a 0.4 s freeze on desktop when the splash switched to it. The splash now
## calls warm_home() first, so they decode in the background behind the splash's loading bar.
const HOME_LIST := "res://data/home_preload.txt"
var _home_paths: Array[String] = []
var _home_started := false
var _failed := {}

func warm_home() -> void:
	if _home_started:
		return
	_home_started = true
	var f := FileAccess.open(HOME_LIST, FileAccess.READ)
	if f == null:
		return
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line != "" and not line.begins_with("#") and ResourceLoader.exists(line) and not _cache.has(line):
			_home_paths.append(line)
			_queue.append(line)
	_start_next()

## 0..1 share of the home pictures already decoded.
func home_progress() -> float:
	if _home_paths.is_empty():
		return 1.0
	var n := 0
	for p in _home_paths:
		if _cache.has(p) or _failed.has(p):
			n += 1
	return float(n) / float(_home_paths.size())

func is_mission_ready() -> bool:
	return _cache.has(MISSION_SCENE)

## True once the scene AND every city model are in memory. DEPLOY waits for this: switching scene
## earlier made scripts/main.gd load the 45 MB of models again on the main thread, so the ring sat
## frozen at 92% (owner report, 19 Dec 2026: "taking too long, not counting accurately").
func is_all_ready() -> bool:
	return _queue.is_empty() and _pending.is_empty() and _started

## Rough share of the loading time per file (by file size), so the percentage moves evenly.
const WEIGHTS := {
	"res://scenes/main.tscn": 25.0,
}

## 0..1 progress of the background mission warm-up (weighted by file size).
func mission_progress() -> float:
	if MISSION_RESOURCES.is_empty():
		return 1.0
	var total := 0.0
	var all := 0.0
	for path in MISSION_RESOURCES:
		var w: float = WEIGHTS.get(path, 1.0)
		all += w
		if _cache.has(path) or not ResourceLoader.exists(path):
			total += w
		elif path in _pending:
			var p: Array = []
			ResourceLoader.load_threaded_get_status(path, p)
			total += w * (float(p[0]) if not p.is_empty() else 0.0)
	return total / all

## Returns the mission scene, waiting for the background load if it is still running.
func get_mission_scene() -> PackedScene:
	if _cache.has(MISSION_SCENE):
		return _cache[MISSION_SCENE] as PackedScene
	_queue.erase(MISSION_SCENE)
	if MISSION_SCENE in _pending:
		var res := ResourceLoader.load_threaded_get(MISSION_SCENE)
		_pending.erase(MISSION_SCENE)
		_start_next.call_deferred()
		if res != null:
			_cache[MISSION_SCENE] = res
			return res as PackedScene
	return load(MISSION_SCENE) as PackedScene
