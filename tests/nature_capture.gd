extends SceneTree
## Screenshots of the real Quaternius palms / trees / bushes in Landly City (scripts/landly_nature.gd).
## xvfb-run godot --path . --rendering-driver opengl3 --script res://tests/nature_capture.gd -- /tmp/nature_shots
var out_dir := "/tmp/nature_shots"
var level: Node
var cam: Camera3D
var frame := 0
var idx := 0
var wait := 0
var spots: Array = []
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
	if frame < 90:
		return false
	if cam == null:
		var palms := get_nodes_in_group("bq_palms")
		var trees := get_nodes_in_group("bq_trees")
		print("NATURE palms=", palms.size(), " trees=", trees.size())
		for list in [palms, trees]:
			for k in 3:
				if list.size() > 0:
					var n: Node3D = list[(list.size() * k) / 3]
					var p := n.global_position
					spots.append([n.name, p + Vector3(9, 3.5, 9), p + Vector3(0, 3.0, 0)])
		cam = Camera3D.new()
		cam.far = 900.0
		cam.fov = 65.0
		level.add_child(cam)
	if idx >= spots.size():
		print("NATURE DONE")
		quit(0)
		return true
	var s: Array = spots[idx]
	if wait == 0:
		cam.global_position = s[1]
		cam.look_at(s[2], Vector3.UP)
		cam.make_current()
	wait += 1
	if wait >= 25:
		root.get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [out_dir, idx, s[0]])
		wait = 0
		idx += 1
	return false
