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
func warm_mission() -> void:
	if _started:
		return
	_started = true
	for path in MISSION_RESOURCES:
		if not ResourceLoader.exists(path):
			continue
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
		set_process(false)

func is_mission_ready() -> bool:
	return _cache.has(MISSION_SCENE)

## 0..1 progress of the background mission warm-up.
func mission_progress() -> float:
	if MISSION_RESOURCES.is_empty():
		return 1.0
	var total := 0.0
	for path in MISSION_RESOURCES:
		if _cache.has(path) or not ResourceLoader.exists(path):
			total += 1.0
		elif path in _pending:
			var p: Array = []
			ResourceLoader.load_threaded_get_status(path, p)
			total += float(p[0]) if not p.is_empty() else 0.0
	return total / float(MISSION_RESOURCES.size())

## Returns the mission scene, waiting for the background load if it is still running.
func get_mission_scene() -> PackedScene:
	if _cache.has(MISSION_SCENE):
		return _cache[MISSION_SCENE] as PackedScene
	if MISSION_SCENE in _pending:
		var res := ResourceLoader.load_threaded_get(MISSION_SCENE)
		_pending.erase(MISSION_SCENE)
		if res != null:
			_cache[MISSION_SCENE] = res
			return res as PackedScene
	return load(MISSION_SCENE) as PackedScene
