extends SceneTree
## Before/after graphics screenshots: same city spots and interiors, same time (16:30).
## xvfb-run -s "-screen 0 1280x720x24" godot --path . [--rendering-method X] --script res://tools/capture/graphics_compare.gd -- /tmp/out [quality 0-2]
var out_dir := "/tmp/gfx"
var quality := 2
var only: PackedStringArray = []
var _first := true
const OUT_SPOTS := [
	["spawn_avenue", Vector3(4, 3.2, -46), Vector3(0, 4, -10)],
	["boulevard", Vector3(-8, 4.5, -10), Vector3(-30, 5, 4)],
	["cafe_row", Vector3(30, 2.6, 2), Vector3(40, 2.5, 14)],
	["gate", Vector3(6, 3, -76), Vector3(0, 6, -94)],
	["downtown", Vector3(80, 6, -12), Vector3(104, 14, 4)],
	["villas", Vector3(-86, 5, 66), Vector3(-104, 2, 82)],
	["aerial", Vector3(40, 60, -110), Vector3(0, 0, 0)],
]
const ROOMS := ["neon_club", "casino", "hotel", "hospital", "airport", "restaurant"]

func _frames(n: int) -> void:
	for i in n: await process_frame

func _shot(name: String) -> void:
	for c in root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	for w in root.find_children("*", "AcceptDialog", true, false): (w as Window).hide()
	# the sky's lighting map builds up over several frames: draw extra the first time
	for i in (10 if _first else 2):
		RenderingServer.force_draw(false)
	_first = false
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("SHOT ", name)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out_dir = a[0]
	if a.size() > 1: quality = int(a[1])
	if a.size() > 2: only = a[2].split(",")
	DirAccess.make_dir_recursive_absolute(out_dir)
	RenderingServer.render_loop_enabled = false   # software GPU in CI: draw only when taking a shot
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(60)
	var scene := current_scene
	var settings := root.find_child("*Settings*", true, false)
	for n in get_nodes_in_group("bq_game_settings"): settings = n
	if settings != null and settings.has_method("apply_quality"): settings.apply_quality(quality)
	var dn = scene.get("day_night")
	if dn != null: dn.set_forced_hour(16.5)
	var player := get_first_node_in_group("player") as Node3D
	for c in root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.fov = 62
	cam.far = 900
	scene.add_child(cam)
	for s in OUT_SPOTS:
		if not only.is_empty() and not (String(s[0]) in only): continue
		if player != null: player.global_position = s[2] + Vector3(0, 0.5, 0)
		cam.global_position = s[1]
		cam.look_at(s[2], Vector3.UP)
		cam.make_current()
		await _frames(25)
		await _shot("out_" + s[0])
	var ci := get_nodes_in_group("bq_city_interact")
	if not ci.is_empty():
		var city = ci[0]
		var inter = city.interiors
		for id in ROOMS:
			if not only.is_empty() and not (String(id) in only): continue
			player.global_position = inter.door_point(id) + Vector3(0, 1.0, 0)
			await _frames(3)
			var ctx: Dictionary = inter.context_at(player.global_position)
			city.do_action(String(ctx.get("label", "")))
			await _frames(70)
			for c in root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
			var r: Dictionary = inter.room_def(id)
			var sz: Vector3 = r["size"]
			var ctr: Vector3 = inter.room.global_position
			cam.global_position = ctr + Vector3(sz.x * 0.3, minf(sz.y * 0.55, 4.5), sz.z * 0.42)
			cam.look_at(ctr + Vector3(-sz.x * 0.1, 1.4, -sz.z * 0.2), Vector3.UP)
			cam.make_current()
			await _frames(20)
			await _shot("in_" + id)
			player.global_position = inter.exit_point(id) + Vector3(0, 1.0, 0)
			await _frames(3)
			var l: Dictionary = inter.context_at(player.global_position)
			city.do_action(String(l.get("label", "")))
			await _frames(60)
	print("CAPTURE DONE")
	quit(0)
