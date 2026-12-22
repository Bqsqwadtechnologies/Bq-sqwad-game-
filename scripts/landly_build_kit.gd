extends RefCounted
class_name BQBuildKit
## Small procedural build kit for the live Landly City photo districts.
## Cached materials/meshes so hundreds of props stay cheap on mobile (GL Compatibility).
## All helpers take a parent Node3D and LOCAL positions inside that parent.

const PEOPLE_DIR := "res://assets/world/landly_city/models/people/"
const HUMAN_NPC := preload("res://scripts/landly_human_npc.gd")

static var _mats := {}
static var _meshes := {}
static var _scenes := {}

## Night-glow materials register here so BQDayNight can brighten them at night.
static var night_materials: Array[StandardMaterial3D] = []

static func mat(color: Color, rough := 0.8, metal := 0.0, emit := Color(0, 0, 0, 0), emit_energy := 0.0, night := false) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s|%.2f|%s" % [color.to_html(), rough, metal, emit.to_html(), emit_energy, night]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_energy
		m.set_meta("base_emit", emit_energy)
		if night:
			night_materials.append(m)
	_mats[key] = m
	return m

static func glass(tint := Color(0.55, 0.78, 0.9, 0.55)) -> StandardMaterial3D:
	return mat(tint, 0.08, 0.6)

static func neon(color: Color, energy := 2.5) -> StandardMaterial3D:
	return mat(color, 0.4, 0.0, color, energy, true)

static func _mesh(kind: String, size: Vector3, segs := 12) -> Mesh:
	var key := "%s|%s|%d" % [kind, size, segs]
	if _meshes.has(key):
		return _meshes[key]
	var m: Mesh
	match kind:
		"box":
			var b := BoxMesh.new(); b.size = size; m = b
		"cyl":
			var c := CylinderMesh.new(); c.top_radius = size.x; c.bottom_radius = size.z; c.height = size.y
			c.radial_segments = segs; c.rings = 1; m = c
		"sphere":
			var s := SphereMesh.new(); s.radius = size.x; s.height = size.x * 2.0
			s.radial_segments = segs; s.rings = maxi(4, segs / 2); m = s
		"torus":
			var t := TorusMesh.new(); t.inner_radius = size.x; t.outer_radius = size.y
			t.rings = segs; t.ring_segments = 8; m = t
	_meshes[key] = m
	return m

static func box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, collide := false, name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh("box", size)
	mi.material_override = material
	mi.position = pos
	if name != "":
		mi.name = name
	parent.add_child(mi)
	if collide:
		_collider(parent, pos, size)
	return mi

static func _collider(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)

static func cyl(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material, collide := false, top_radius := -1.0, segs := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh("cyl", Vector3(top_radius if top_radius >= 0.0 else radius, height, radius), segs)
	mi.material_override = material
	mi.position = pos + Vector3(0, height * 0.5, 0)
	parent.add_child(mi)
	if collide:
		_collider(parent, pos + Vector3(0, height * 0.5, 0), Vector3(radius * 1.6, height, radius * 1.6))
	return mi

static func sphere(parent: Node3D, pos: Vector3, radius: float, material: Material, segs := 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh("sphere", Vector3(radius, radius, radius), segs)
	mi.material_override = material
	mi.position = pos
	parent.add_child(mi)
	return mi

## Readable 3D lettering. both_faces adds a second, back-to-back label so the text reads correctly
## (not mirrored) from behind too. Never named sign(): GDScript has a built-in sign().
static func text_sign(parent: Node3D, pos: Vector3, text: String, color: Color, size := 1.0, yaw_deg := 0.0, glow := 2.0, both_faces := true) -> Label3D:
	var l := _label(parent, pos, text, color, size, yaw_deg, glow)
	if both_faces:
		var back := _label(parent, pos, text, color, size, yaw_deg + 180.0, glow)
		back.position += Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Vector3(0, 0, -0.02)
	return l

static func _label(parent: Node3D, pos: Vector3, text: String, color: Color, size: float, yaw_deg: float, glow: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 128
	l.pixel_size = 0.01 * size
	l.outline_size = 18
	l.modulate = color
	l.outline_modulate = Color(0, 0, 0, 0.55)
	l.position = pos
	l.rotation_degrees.y = yaw_deg
	l.double_sided = false
	l.shaded = false
	l.no_depth_test = false
	l.render_priority = 1
	l.set_meta("glow", glow)
	l.add_to_group("bq_night_signs")
	parent.add_child(l)
	return l

static func palm(parent: Node3D, pos: Vector3, height := 7.0) -> void:
	if BQNature.palm(parent, pos, height):   # real Quaternius palm model (scripts/landly_nature.gd)
		return
	var trunk := mat(Color(0.52, 0.4, 0.27), 0.95)
	var leaf := mat(Color(0.16, 0.45, 0.18), 0.85)
	cyl(parent, pos, 0.28, height, trunk, true, 0.18, 8)
	var top := pos + Vector3(0, height, 0)
	for i in 7:
		var a := TAU * float(i) / 7.0
		var frond := box(parent, top + Vector3(cos(a), -0.35, sin(a)) * 1.6, Vector3(3.4, 0.08, 0.7), leaf)
		frond.rotation = Vector3(0, -a, deg_to_rad(-22.0))
	sphere(parent, top, 0.45, mat(Color(0.35, 0.28, 0.15)), 6)

static func lamp(parent: Node3D, pos: Vector3, height := 6.0, color := Color(1.0, 0.85, 0.6)) -> Node3D:
	var pole := mat(Color(0.18, 0.19, 0.21), 0.5, 0.6)
	cyl(parent, pos, 0.1, height, pole, false, 0.08, 6)
	box(parent, pos + Vector3(0.6, height, 0), Vector3(1.4, 0.12, 0.3), pole)
	var bulb := sphere(parent, pos + Vector3(1.1, height - 0.15, 0), 0.22, neon(color, 1.2), 6)
	bulb.add_to_group("bq_street_lamps")
	bulb.set_meta("lamp_color", color)
	return bulb

## A rigged Landly citizen (same models/animations as CityLifeManager).
## path_local: Array of LOCAL Vector3 points (one point = standing). mode: walk/talk/idle/wave/sit/clap/look_around/guard...
static func person(parent: Node3D, path_local: Array, mode: String, model_name: String, seed_i: int, face_local := Vector3.INF) -> Node3D:
	var path_global: Array = []
	for p in path_local:
		path_global.append(parent.to_global(p) if parent.is_inside_tree() else (parent.transform * p))
	var packed := _scene(PEOPLE_DIR + model_name + ".glb")
	if packed == null:
		packed = _scene(PEOPLE_DIR + "citizen_%02d.glb" % ((seed_i % 8) + 1))
	if packed == null:
		return null
	var n := CharacterBody3D.new()
	n.name = "LivePerson_%d" % seed_i
	n.set_script(HUMAN_NPC)
	n.set_meta("npc_model", packed)
	n.set_meta("npc_path", path_global)
	n.set_meta("npc_mode", mode)
	n.set_meta("npc_speed", 1.1 + float(seed_i % 5) * 0.1)
	n.set_meta("npc_seed", seed_i)
	if face_local != Vector3.INF:
		n.set_meta("npc_face", parent.to_global(face_local) if parent.is_inside_tree() else parent.transform * face_local)
	n.add_to_group("bq_live_people")
	# transform before entering the tree so _ready() faces/positions correctly
	n.top_level = true
	n.transform = Transform3D(Basis(), path_global[0])
	parent.add_child(n)
	return n

static func _scene(path: String) -> PackedScene:
	if _scenes.has(path):
		return _scenes[path]
	var s: PackedScene = load(path) as PackedScene if ResourceLoader.exists(path) else null
	_scenes[path] = s
	return s

static func vehicle_scene(kind: String) -> PackedScene:
	return _scene("res://assets/world/landly_city/models/vehicles/%s.glb" % kind)
