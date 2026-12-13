extends SceneTree
## Screenshots of the live Landly City photo places at set hours (morning/afternoon/night).
## xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tests/landly_live_capture.gd -- /tmp/live_shots [spot,...]
var out_dir := "/tmp/live_shots"
var level: Node
var cam: Camera3D
var frame := 0
var idx := 0
var wait := 0
var only: PackedStringArray = []
# [name, hour, camera position, look target]
var SPOTS := [
	["boulevard_day", 10.0, Vector3(-62, 3.0, 14), Vector3(-20, 7, -2)],
	["station_day", 15.0, Vector3(-58, 14, 18), Vector3(-40, 9, 0)],
	["boulevard_night", 22.0, Vector3(-62, 3.0, 14), Vector3(-20, 7, -2)],
	["cafe_day", 11.0, Vector3(30, 2.2, 4), Vector3(44, 2, 13)],
	["gate_night", 22.0, Vector3(0, 3, -125), Vector3(0, 9, -94)],
	["gate_day", 17.5, Vector3(10, 3, -118), Vector3(0, 9, -94)],
	["arch_day", 18.0, Vector3(-95, 6, -90), Vector3(-115, 8, -118)],
	["college_day", 10.0, Vector3(-60, 6, -30), Vector3(-90, 6, -40)],
	["airfield_day", 14.0, Vector3(70, 20, 108), Vector3(112, 2, 128)],
	["auto_night", 22.0, Vector3(110, 4, -110), Vector3(110, 4, -134)],
	["villas_day", 9.0, Vector3(-100, 18, 62), Vector3(-90, 0, 80)],
	["aerial_sunset", 18.6, Vector3(60, 90, -160), Vector3(-10, 0, 0)],
	["aerial_night", 23.0, Vector3(60, 90, -160), Vector3(-10, 0, 0)],
	["exp_aerial", 15.0, Vector3(0, 330, -420), Vector3(0, 0, -20)],
	["exp_ring", 11.0, Vector3(150, 4, -150), Vector3(157, 2, -60)],
	["b2_transit", 11.0, Vector3(-6, 5, -232), Vector3(20, 6, -190)],
	["b2_financial", 17.5, Vector3(168, 4, 4), Vector3(240, 30, 10)],
	["b2_cliffs", 16.0, Vector3(-262, 30, 60), Vector3(-205, 4, 190)],
	["b2_beach", 17.5, Vector3(-236, 6, -150), Vector3(-205, 4, -60)],
	["b2_casino_night", 22.0, Vector3(232, 5, 80), Vector3(200, 10, 112)],
	["b2_library", 11.0, Vector3(-70, 5, 176), Vector3(-70, 9, 240)],
	["b2_avenue_eve", 19.0, Vector3(64, 4, -205), Vector3(160, 6, -205)],
	["b2_airport", 12.0, Vector3(60, 10, 150), Vector3(110, 8, 200)],
	["b2_port", 12.0, Vector3(-80, 18, -168), Vector3(-160, 6, -228)],
	["b2_police", 11.0, Vector3(206, 4, -100), Vector3(240, 6, -115)],
	["b2_hospital", 11.0, Vector3(222, 6, -60), Vector3(186, 14, -115)],
	["b2_aerial", 15.0, Vector3(0, 380, -470), Vector3(0, 0, 0)],
	# photo batch 3 (scripts/landly_batch3.gd)
	["b3_airport", 10.0, Vector3(300, 30, -250), Vector3(372, 2, -330)],
	["b3_stadium_night", 21.5, Vector3(300, 40, 120), Vector3(362, 6, 205)],
	["b3_civic", 10.0, Vector3(300, 18, 40), Vector3(370, 6, 75)],
	["b3_harbour_sunset", 18.6, Vector3(-100, 30, -280), Vector3(-170, 4, -360)],
	["b3_park", 11.0, Vector3(160, 35, -300), Vector3(220, 0, -365)],
	["b3_railyard", 13.0, Vector3(20, 25, -280), Vector3(90, 2, -330)],
	["b3_nightlife", 22.5, Vector3(300, 6, -100), Vector3(380, 8, -100)],
	["b3_ships", 16.0, Vector3(-215, 14, -300), Vector3(-170, 4, -345)],
	["b3_aerial", 15.0, Vector3(150, 420, -620), Vector3(150, 0, -150)],
	["atrium", 11.0, Vector3(17, -197, 3), Vector3(-20, -192, -2)],
]
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	if args.size() > 1:
		only = args[1].split(",")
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
		cam.fov = 68.0
		level.add_child(cam)
	while idx < SPOTS.size() and not only.is_empty() and not (String(SPOTS[idx][0]) in only):
		idx += 1
	if idx >= SPOTS.size():
		print("LIVE CAPTURE DONE")
		quit(0)
		return true
	var s: Array = SPOTS[idx]
	if wait == 0:
		var dn = level.get_node_or_null("DayNight")
		if dn != null:
			dn.set_forced_hour(float(s[1]))
		cam.global_position = s[2]
		cam.look_at(s[3], Vector3.UP)
		cam.make_current()
		var pl := level.get_node_or_null("Player") as Node3D
		if pl != null:
			pl.global_position = Vector3(s[3].x, 0.5, s[3].z) if s[3].y < 50 else pl.global_position
	wait += 1
	if wait >= 30:
		var img := root.get_viewport().get_texture().get_image()
		img.save_jpg("%s/%02d_%s.jpg" % [out_dir, idx, s[0]], 0.85)
		wait = 0
		idx += 1
	return false
