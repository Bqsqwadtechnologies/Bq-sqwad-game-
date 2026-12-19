extends Node

const CITY_ASSET := "res://assets/world/landly_city/modkit/ModKit_Industrial_Outpost.glb"

var _injected := false

var _requested := false
var _checked_exists := false

## Anti-hang (19 Dec): the district GLB is loaded on a background thread instead of in one frame,
## and this node stops ticking once it is done (it used to check every frame forever).
func _process(_delta: float) -> void:
    if _injected:
        set_process(false)
        return
    var scene := get_tree().current_scene
    if scene == null:
        return
    var city := scene.get_node_or_null("LandlyCity") as Node3D
    if city == null:
        return
    if not _checked_exists:
        _checked_exists = true
        if not ResourceLoader.exists(CITY_ASSET):
            set_process(false)
            return
    if not _requested:
        _requested = ResourceLoader.load_threaded_request(CITY_ASSET) == OK
        if not _requested:
            set_process(false)
        return
    var st := ResourceLoader.load_threaded_get_status(CITY_ASSET)
    if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
        return
    if st != ResourceLoader.THREAD_LOAD_LOADED:
        set_process(false)
        return
    var packed := ResourceLoader.load_threaded_get(CITY_ASSET) as PackedScene
    if packed == null:
        set_process(false)
        return
    var district := packed.instantiate()
    if not district is Node3D:
        district.queue_free()
        return

    var root := Node3D.new()
    root.name = "LandlyProfessional3DDistrict"
    root.position = Vector3(0, 0, -52)
    root.scale = Vector3(0.78, 0.78, 0.78)
    city.add_child(root)
    root.add_child(district)
    _injected = true
