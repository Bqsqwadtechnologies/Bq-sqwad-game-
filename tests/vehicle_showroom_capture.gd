extends SceneTree
## Close-up photos of every Landly City traffic vehicle (needs a display).
## godot --path . --rendering-driver opengl3 --script res://tests/vehicle_showroom_capture.gd -- /tmp/vehicles
const VEH := ["sedan", "hatchback", "suv", "taxi", "van", "pickup", "bus"]
var out_dir := "/tmp/vehicles"
var cam: Camera3D
var f := 0
var cars: Array = []
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.70, 0.80)
	env.environment.ambient_light_color = Color(0.55, 0.58, 0.65); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, -40, 0); sun.light_energy = 1.5; sun.shadow_enabled = true; world.add_child(sun)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 60); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.32, 0.32, 0.34); fl.material_override = fm; world.add_child(fl)
	var paints := [Color(0.7, 0.08, 0.06), Color(0.08, 0.18, 0.4), Color(0.9, 0.9, 0.92), Color(1, 1, 1), Color(0.1, 0.1, 0.12), Color(0.12, 0.3, 0.2), Color(1, 1, 1)]
	for i in range(VEH.size()):
		var n := (load("res://assets/world/landly_city/models/vehicles/%s.glb" % VEH[i]) as PackedScene).instantiate()
		world.add_child(n); n.position = Vector3(i * 16.0, 0, 0)
		var mat := StandardMaterial3D.new(); mat.albedo_color = paints[i]; mat.metallic = 0.55; mat.roughness = 0.28
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for s in range(m.mesh.get_surface_count()):
				var sm := m.mesh.surface_get_material(s)
				if sm != null and sm.resource_name == "car_paint":
					m.set_surface_override_material(s, mat)
		var wheels := n.find_children("wheel_*", "", true, false)
		print(VEH[i], " wheels=", wheels.size())
		cars.append(n)
	cam = Camera3D.new(); cam.fov = 50; world.add_child(cam)
func _process(_d: float) -> bool:
	f += 1
	var i := (f - 5) / 12
	var k := (f - 5) % 12
	if f < 5: return false
	if i >= VEH.size():
		quit(); return true
	var big := 2.2 if VEH[i] == "bus" else 1.0
	if k == 0:
		cam.position = Vector3(i * 16.0 + 3.6 * big, 1.7 * big, 4.4 * big); cam.look_at(Vector3(i * 16.0, 0.7 * big, 0))
	elif k == 6:
		root.get_viewport().get_texture().get_image().save_jpg("%s/%s_front.jpg" % [out_dir, VEH[i]])
		cam.position = Vector3(i * 16.0 - 3.8 * big, 1.6 * big, -4.2 * big); cam.look_at(Vector3(i * 16.0, 0.7 * big, 0))
	elif k == 11:
		root.get_viewport().get_texture().get_image().save_jpg("%s/%s_rear.jpg" % [out_dir, VEH[i]])
	return false
