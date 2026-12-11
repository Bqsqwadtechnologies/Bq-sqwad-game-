extends SceneTree
## Lines up the Landly City traffic vehicles and citizens and saves screenshots (needs a display).
## godot --path . --rendering-driver opengl3 --script res://tests/actor_showroom_capture.gd -- /tmp/showroom
const VEH := ["sedan", "hatchback", "suv", "taxi", "van", "pickup", "bus"]
var out_dir := "/tmp/showroom"
var cam: Camera3D
var f := 0
var players: Array = []
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.65, 0.78)
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, -35, 0); sun.light_energy = 1.6; sun.shadow_enabled = true; world.add_child(sun)
	var floor := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 40); floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.35, 0.35, 0.37); floor.material_override = fm; world.add_child(floor)
	var x := -22.0
	for k in VEH:
		var n := (load("res://assets/world/landly_city/models/vehicles/%s.glb" % k) as PackedScene).instantiate()
		world.add_child(n); n.position = Vector3(x, 0, 0); n.rotation_degrees.y = 35
		x += 6.0 if k != "bus" else 0.0
	for i in range(8):
		var p := (load("res://assets/world/landly_city/models/people/citizen_%02d.glb" % (i + 1)) as PackedScene).instantiate()
		world.add_child(p); p.position = Vector3(-7.0 + i * 2.0, 0, 6.5)
		var ap := _find_ap(p)
		if ap != null:
			print("citizen_%02d anims: %s" % [i + 1, str(ap.get_animation_list())])
			var names := ["walk", "idle", "talk", "wave"]
			ap.play(names[i % 4])
		else:
			print("citizen_%02d NO ANIMATIONPLAYER" % (i + 1))
	cam = Camera3D.new(); world.add_child(cam)
func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null: return r
	return null
func _process(_d: float) -> bool:
	f += 1
	var shots := {10: [Vector3(-4, 4, 18), Vector3(-4, 0.8, 0)], 20: [Vector3(1, 1.6, 12.5), Vector3(1, 1.0, 6.5)], 30: [Vector3(-14, 2.2, 7), Vector3(-14, 0.8, 0)], 40: [Vector3(-3, 1.4, 10.5), Vector3(-3, 1.0, 6.5)], 46: [Vector3(-3, 1.4, 10.5), Vector3(-3, 1.0, 6.5)]}
	if shots.has(f - 1):
		root.get_viewport().get_texture().get_image().save_jpg("%s/show_%02d.jpg" % [out_dir, f - 1])
	if shots.has(f):
		cam.position = shots[f][0]; cam.look_at(shots[f][1])
	if f > 50:
		quit()
	return false
