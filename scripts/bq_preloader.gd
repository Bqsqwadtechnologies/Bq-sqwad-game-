extends Node
## BQPreloader — warms the heavy Landly City mission resources on background threads while the
## splash screen and home page are on screen, so DEPLOY / PRACTICE switch to the mission fast
## instead of freezing while ~45 MB of city models load on the main thread.

const MISSION_SCENE := "res://scenes/main.tscn"
const MISSION_RESOURCES: Array[String] = [
	"res://assets/world/landly_city/models/landly_city.glb",
	"res://assets/world/landly_city/models/landly_expansion.glb",
	"res://assets/world/landly_city/models/landly_expansion_east.glb",
	MISSION_SCENE,
]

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

func warm_mission() -> void:
	if _started:
		return
	_started = true
	for path in MISSION_RESOURCES:
		if ResourceLoader.exists(path):
			_queue.append(path)
	# the mission scene first: it is the one DEPLOY needs
	if _queue.has(MISSION_SCENE):
		_queue.erase(MISSION_SCENE)
		_queue.push_front(MISSION_SCENE)
	_start_next()

func _start_next() -> void:
	while not _queue.is_empty() and _pending.is_empty():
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
	if _pending.is_empty():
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

func is_mission_ready() -> bool:
	return _cache.has(MISSION_SCENE)

## True once the scene AND every city model are in memory. DEPLOY waits for this: switching scene
## earlier made scripts/main.gd load the 45 MB of models again on the main thread, so the ring sat
## frozen at 92% (owner report, 19 Dec 2026: "taking too long, not counting accurately").
func is_all_ready() -> bool:
	return _queue.is_empty() and _pending.is_empty() and _started

## Rough share of the loading time per file (by file size), so the percentage moves evenly.
const WEIGHTS := {
	"res://scenes/main.tscn": 4.0,
	"res://assets/world/landly_city/models/landly_city.glb": 14.0,
	"res://assets/world/landly_city/models/landly_expansion.glb": 20.0,
	"res://assets/world/landly_city/models/landly_expansion_east.glb": 11.0,
}

## 0..1 progress of the background mission warm-up (weighted by file size).
func mission_progress() -> float:
	if MISSION_RESOURCES.is_empty():
		return 1.0
	var total := 0.0
	var all := 0.0
	for path in MISSION_RESOURCES:
		var w: float = WEIGHTS.get(path, 5.0)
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
