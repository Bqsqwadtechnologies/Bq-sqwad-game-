extends SceneTree
## Screenshot of every Landly City traffic car lined up (visual check of the Blender models).
## xvfb-run godot --path . --rendering-driver opengl3 --script res://tests/vehicle_showroom_capture.gd -- /tmp/shots
const KINDS := ["ev_sedan", "ev_crossover", "supercar", "luxury_suv", "grand_coupe", "police_suv", "ambulance",
	"sedan", "suv", "taxi"]

func _init() -> void:
	var out := "/tmp/shots"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	var root := Node3D.new()
	get_root().add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.68, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.6, 0.62, 0.68)
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(80, 40)
	ground.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.25, 0.26, 0.28)
	ground.material_override = gm
	root.add_child(ground)
	var paints := [Color(0.75, 0.05, 0.08), Color(0.1, 0.3, 0.75), Color(0.95, 0.6, 0.05), Color(0.08, 0.08, 0.09),
		Color(0.9, 0.9, 0.92), Color(1, 1, 1), Color(1, 1, 1), Color(0.2, 0.5, 0.3), Color(0.5, 0.5, 0.55), Color(1, 1, 1)]
	for i in KINDS.size():
		var ps: PackedScene = load("res://assets/world/landly_city/models/vehicles/%s.glb" % KINDS[i])
		if ps == null:
			push_error("missing " + KINDS[i]); continue
		var car: Node3D = ps.instantiate()
		root.add_child(car)
		var col := i % 5
		var row := i / 5
		car.position = Vector3(-12 + col * 6.0, 0, -row * 7.0)
		car.rotation_degrees.y = 35
		_paint(car, paints[i])
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 6.0, 9.0), Vector3(0, 0.5, -3.5))
	cam.current = true
	for k in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_jpg(out + "/cars_2026.jpg", 0.9)
	print("saved cars")
	quit()

func _paint(n: Node, c: Color) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m != null and m.resource_name == "car_paint":
				var d: StandardMaterial3D = m.duplicate()
				d.albedo_color = c
				mi.set_surface_override_material(s, d)
	for ch in n.get_children():
		_paint(ch, c)
