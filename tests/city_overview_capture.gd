extends SceneTree
## Saves screenshots of Landly City from fixed camera spots (buildings, traffic, landmarks).
## xvfb-run godot --path . --rendering-driver opengl3 --script res://tests/city_overview_capture.gd -- /tmp/city_shots
var out_dir := "/tmp/city_shots"
var level: Node
var cam: Camera3D
var frame := 0
var idx := 0
var wait := 0
# [name, camera position, look target]
var SPOTS := [
	["aerial_center", Vector3(60, 70, 90), Vector3(0, 0, 0)],
	["aerial_gate", Vector3(-50, 55, -110), Vector3(0, 0, -30)],
	["blvd_street", Vector3(10, 2.2, 4), Vector3(-30, 3, 0)],
	["blvd_street_east", Vector3(-10, 2.2, -4), Vector3(40, 4, -2)],
	["avenue_street", Vector3(3, 2.0, -20), Vector3(0, 4, -70)],
	["apartments", Vector3(30, 6, 20), Vector3(40, 10, 45)],
	["ring_road", Vector3(60, 3, -20), Vector3(64, 2, 30)],
	["traffic_close", Vector3(6, 1.6, 12), Vector3(-6, 0.8, 3)],
	["hq", Vector3(0, 8, 20), Vector3(0, 8, 50)],
	["outer", Vector3(100, 20, 100), Vector3(70, 5, 50)],
]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	level = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
func _process(_d: float) -> bool:
	frame += 1
	if frame < 60:
		return false
	if cam == null:
		cam = Camera3D.new()
		cam.far = 900.0
		cam.fov = 70.0
		level.add_child(cam)
	if idx >= SPOTS.size():
		print("OVERVIEW DONE")
		quit(0)
		return true
	var s: Array = SPOTS[idx]
	if wait == 0:
		cam.global_position = s[1]
		cam.look_at(s[2], Vector3.UP)
		cam.make_current()
	wait += 1
	if wait >= 25:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%02d_%s.png" % [out_dir, idx, s[0]])
		wait = 0
		idx += 1
	return false
