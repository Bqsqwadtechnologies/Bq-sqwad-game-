extends LandlyMegakitCity
class_name BQTier49District
## TIER 49 MAP — KADE MILITARY BASE (plan item 4, owner brief 21 Dec 2026).
## A new walled district SOUTH of Landly City's south edge (z -436 .. -650, x -150 .. 150 = 300 x 214 m),
## built only while a Tier 49 match runs, so normal play and Tier 50 load nothing extra.
##  • Main gate on Avenue South (x = 0): the old south city wall gets a 20 m gap there.
##  • Concrete blast-wall perimeter with razor wire, 6 guard towers (glowing searchlight cones, no extra lights).
##  • Buildings from the same Quaternius Downtown City MegaKit as the city (CC0): Command HQ (brick, 4 floors),
##    4 barracks (plaster), armoury + comms block (metal/glass). Box collision for each.
##  • Aircraft hangar, helipad, motor pool with olive trucks, fuel farm, rotating radar, flags.
##  • The parade ground in the middle is where the Commander's Container Fort stands (tier49_mission.gd).
## Everything solid has collision; static boxes are merged per material (few draw calls on phones).

const K := preload("res://scripts/landly_build_kit.gd")
const X0 := -150.0
const X1 := 150.0
const Z_NORTH := -436.0          # just south of the city's south wall (z = -430.5)
const Z_SOUTH := -650.0
const GROUND_Y := 0.1
const GATE_HALF := 10.0
const CITY_SOUTH_WALL_Z := -430.5
const CENTRE := Vector3(0.0, 0.0, -540.0)   # parade ground = Container Fort centre
const HQ_RECT := Rect2(-26.0, -632.0, 52.0, 22.0)

## Kit plots: [kind, x0, z0, x1, z1, floors, style]
const KIT_PLOTS := [
	["hq", -26.0, -632.0, 26.0, -610.0, 4, "brick"],
	["barracks", -138.0, -480.0, -104.0, -466.0, 2, "trim"],
	["barracks", -138.0, -515.0, -104.0, -501.0, 2, "trim"],
	["barracks", -138.0, -550.0, -104.0, -536.0, 2, "trim"],
	["barracks", -138.0, -585.0, -104.0, -571.0, 2, "trim"],
	["armoury", -70.0, -632.0, -44.0, -612.0, 2, "glass"],
	["comms", 44.0, -632.0, 66.0, -614.0, 3, "glass"],
]

var built := false
var solid_boxes := 0
var towers: Array[Vector3] = []          # tower platform tops (SP snipers stand here)
var radar: Node3D
var _merge := {}                         # material -> Array of [centre, size]
var _mats := {}

func build_base(parent: Node) -> bool:
	name = "KadeMilitaryBase"
	if not is_inside_tree():
		parent.add_child(self)
	_m()
	_ground()
	_perimeter()
	_gate()
	_roads()
	_kit_buildings()
	_hangar()
	_helipad()
	_motor_pool()
	_fuel_farm()
	_radar_and_flags()
	_cover()
	_containers()
	_merge_flush()
	open_city_gate()
	built = true
	return true

func _process(delta: float) -> void:
	if is_instance_valid(radar):
		radar.rotate_y(delta * 0.9)

## Cut a 20 m gate into the city's south wall where Avenue South ends.
func open_city_gate() -> bool:
	var walls := get_tree().current_scene.find_child("Batch3Walls", true, false) if get_tree().current_scene else null
	if walls == null:
		return false
	for b in walls.get_children():
		if b is StaticBody3D and absf(b.position.z - CITY_SOUTH_WALL_Z) < 0.6 and not b.has_meta("t49_split"):
			var cs := b.get_child(0) as CollisionShape3D
			var size: Vector3 = (cs.shape as BoxShape3D).size
			var wx0: float = b.position.x - size.x * 0.5
			var wx1: float = b.position.x + size.x * 0.5
			for seg in [[wx0, -GATE_HALF], [GATE_HALF, wx1]]:
				if seg[1] - seg[0] < 1.0:
					continue
				var nb := StaticBody3D.new()
				nb.set_meta("t49_split", true)
				var ncs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = Vector3(seg[1] - seg[0], size.y, size.z)
				ncs.shape = bs
				nb.add_child(ncs)
				walls.add_child(nb)
				nb.position = Vector3((seg[0] + seg[1]) * 0.5, b.position.y, b.position.z)
			b.queue_free()
			return true
	return false

# ------------------------------------------------------------------ materials
func _m() -> void:
	_mats["ground"] = K.mat(Color(0.42, 0.41, 0.37), 0.95)
	_mats["tarmac"] = K.mat(Color(0.14, 0.15, 0.16), 0.85)
	_mats["line"] = K.mat(Color(0.95, 0.85, 0.25), 0.6)
	_mats["white"] = K.mat(Color(0.92, 0.92, 0.9), 0.6)
	_mats["concrete"] = K.mat(Color(0.6, 0.59, 0.55), 0.9)
	_mats["olive"] = K.mat(Color(0.27, 0.31, 0.19), 0.75)
	_mats["olive_dark"] = K.mat(Color(0.18, 0.21, 0.13), 0.7)
	_mats["steel"] = K.mat(Color(0.33, 0.35, 0.36), 0.45, 0.65)
	_mats["sand"] = K.mat(Color(0.63, 0.56, 0.41), 0.97)
	_mats["hangar"] = K.mat(Color(0.47, 0.5, 0.48), 0.55, 0.5)
	_mats["tank"] = K.mat(Color(0.82, 0.83, 0.8), 0.4, 0.5)
	_mats["wire"] = K.mat(Color(0.55, 0.57, 0.6), 0.35, 0.9)
	_mats["glass_dark"] = K.mat(Color(0.08, 0.1, 0.12), 0.1, 0.4)
	_mats["red"] = K.mat(Color(0.75, 0.08, 0.06), 0.8)
	_mats["beam"] = K.neon(Color(1.0, 0.95, 0.75), 1.2)
	(_mats["beam"] as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	(_mats["beam"] as StandardMaterial3D).albedo_color.a = 0.18
	(_mats["beam"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED

## Queue a static box into the merged mesh for `mat_key`; `solid` adds a collider.
func _b(pos: Vector3, size: Vector3, mat_key: String, solid := true) -> void:
	_merge.get_or_add(mat_key, []).append([pos, size])
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		add_child(body)
		body.position = pos
		solid_boxes += 1

func _merge_flush() -> void:
	for key in _merge:
		var mi := MeshInstance3D.new()
		mi.name = "Merged_" + String(key)
		mi.mesh = _boxes_mesh(_merge[key], [], _mats[key])
		add_child(mi)
	_merge.clear()

# ------------------------------------------------------------------ layout
func _ground() -> void:
	var cz := (Z_NORTH + Z_SOUTH) * 0.5
	# slab reaches the city wall so the gate road is continuous
	_b(Vector3(0, GROUND_Y - 0.5, (CITY_SOUTH_WALL_Z + Z_SOUTH) * 0.5), Vector3(X1 - X0, 1.0, CITY_SOUTH_WALL_Z - Z_SOUTH), "ground")
	# parade ground
	_b(Vector3(CENTRE.x, GROUND_Y + 0.02, CENTRE.z), Vector3(96.0, 0.04, 70.0), "tarmac", false)
	for k in 9:
		_b(Vector3(CENTRE.x - 40.0 + k * 10.0, GROUND_Y + 0.05, CENTRE.z + 33.0), Vector3(0.25, 0.02, 3.0), "white", false)
	# edges of the land drop off into the sea: invisible stop walls outside the blast walls
	for w in [[Vector3(X0 - 1.0, 5.0, cz), Vector3(1.0, 10.0, Z_NORTH - Z_SOUTH + 8.0)], [Vector3(X1 + 1.0, 5.0, cz), Vector3(1.0, 10.0, Z_NORTH - Z_SOUTH + 8.0)], [Vector3(0, 5.0, Z_SOUTH - 1.0), Vector3(X1 - X0 + 4.0, 10.0, 1.0)]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = w[1]
		cs.shape = sh
		body.add_child(cs)
		add_child(body)
		body.position = w[0]

## Concrete T-walls all round with razor wire on top; one long collider per side.
func _perimeter() -> void:
	var h := 4.2
	var sides := [
		[Vector3(X0 + 2.0, 0, Z_SOUTH + 2.0), Vector3(X1 - 2.0, 0, Z_SOUTH + 2.0)],
		[Vector3(X0 + 2.0, 0, Z_NORTH - 2.0), Vector3(X0 + 2.0, 0, Z_SOUTH + 2.0)],
		[Vector3(X1 - 2.0, 0, Z_NORTH - 2.0), Vector3(X1 - 2.0, 0, Z_SOUTH + 2.0)],
		[Vector3(X0 + 2.0, 0, Z_NORTH - 2.0), Vector3(-GATE_HALF - 6.0, 0, Z_NORTH - 2.0)],
		[Vector3(GATE_HALF + 6.0, 0, Z_NORTH - 2.0), Vector3(X1 - 2.0, 0, Z_NORTH - 2.0)],
	]
	for s in sides:
		var a: Vector3 = s[0]; var b: Vector3 = s[1]
		var along_x := absf(b.x - a.x) > absf(b.z - a.z)
		var L := a.distance_to(b)
		var mid := (a + b) * 0.5
		var col_size := Vector3(L, h, 1.0) if along_x else Vector3(1.0, h, L)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = col_size
		cs.shape = sh
		body.add_child(cs)
		add_child(body)
		body.position = mid + Vector3(0, GROUND_Y + h * 0.5, 0)
		var n := int(L / 1.6)
		for i in n:
			var p := a.lerp(b, (i + 0.5) / float(n))
			var seg := Vector3(1.5, h, 0.35) if along_x else Vector3(0.35, h, 1.5)
			var foot := Vector3(1.5, 0.5, 1.4) if along_x else Vector3(1.4, 0.5, 1.5)
			_b(p + Vector3(0, GROUND_Y + h * 0.5, 0), seg, "concrete", false)
			_b(p + Vector3(0, GROUND_Y + 0.25, 0), foot, "concrete", false)
		# razor wire: two thin rails + coil boxes
		var wire := Vector3(L, 0.5, 0.5) if along_x else Vector3(0.5, 0.5, L)
		_b(mid + Vector3(0, GROUND_Y + h + 0.3, 0), wire, "wire", false)
	# 6 guard towers: corners + middle of the long sides
	for tp in [Vector3(X0 + 6, 0, Z_NORTH - 6), Vector3(X1 - 6, 0, Z_NORTH - 6), Vector3(X0 + 6, 0, Z_SOUTH + 6),
			Vector3(X1 - 6, 0, Z_SOUTH + 6), Vector3(X0 + 6, 0, CENTRE.z), Vector3(X1 - 6, 0, CENTRE.z)]:
		_guard_tower(tp)

func _guard_tower(p: Vector3) -> void:
	var top := 9.0
	for lx in [-1.6, 1.6]:
		for lz in [-1.6, 1.6]:
			_b(p + Vector3(lx, GROUND_Y + top * 0.5, lz), Vector3(0.3, top, 0.3), "steel")
	_b(p + Vector3(0, GROUND_Y + top, 0), Vector3(4.2, 0.3, 4.2), "olive_dark")
	for f in [Vector3(0, 0, 2.0), Vector3(0, 0, -2.0), Vector3(2.0, 0, 0), Vector3(-2.0, 0, 0)]:
		var sz := Vector3(4.2, 1.1, 0.15) if f.x == 0.0 else Vector3(0.15, 1.1, 4.2)
		_b(p + f + Vector3(0, GROUND_Y + top + 0.7, 0), sz, "olive")
	for lx in [-1.9, 1.9]:
		for lz in [-1.9, 1.9]:
			_b(p + Vector3(lx, GROUND_Y + top + 1.9, lz), Vector3(0.15, 2.4, 0.15), "steel", false)
	_b(p + Vector3(0, GROUND_Y + top + 3.2, 0), Vector3(4.8, 0.25, 4.8), "olive_dark", false)
	# ladder
	_b(p + Vector3(0, GROUND_Y + top * 0.5, 2.0), Vector3(0.6, top, 0.08), "steel", false)
	# searchlight + glowing cone sweeping (no real light: phone light budget)
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = p + Vector3(0, GROUND_Y + top + 1.6, 0)
	K.cyl(pivot, Vector3.ZERO, 0.35, 0.5, _mats["steel"], false, -1.0, 10)
	var cone := K.cyl(pivot, Vector3(0, 0, -9.0), 0.25, 18.0, _mats["beam"], false, 3.2, 12)
	cone.rotation.x = -PI * 0.5 + 0.35
	cone.position = Vector3(0, -3.0, -8.5)
	var tw := pivot.create_tween().set_loops()
	tw.tween_property(pivot, "rotation:y", 1.3, 5.0 + p.x * 0.003).from(-1.3)
	tw.tween_property(pivot, "rotation:y", -1.3, 5.0)
	towers.append(p + Vector3(0, GROUND_Y + top + 0.2, 0))

func _gate() -> void:
	var z := Z_NORTH - 2.0
	for sx in [-1.0, 1.0]:
		var gp := Vector3(sx * (GATE_HALF + 3.0), 0, z)
		_b(gp + Vector3(0, GROUND_Y + 3.0, 0), Vector3(6.0, 6.0, 4.0), "concrete")
		_b(gp + Vector3(0, GROUND_Y + 6.2, 0), Vector3(6.6, 0.4, 4.6), "olive_dark", false)
		_b(gp + Vector3(0, GROUND_Y + 2.4, 2.05), Vector3(3.6, 1.0, 0.05), "glass_dark", false)
	# striped barrier arms (raised: the gate is open for the race in)
	for sx in [-1.0, 1.0]:
		var arm := Node3D.new()
		add_child(arm)
		arm.position = Vector3(sx * GATE_HALF, GROUND_Y + 1.1, z + 3.0)
		K.box(arm, Vector3(-sx * 4.0, 0, 0), Vector3(8.0, 0.18, 0.18), _mats["white"])
		for k in 4:
			K.box(arm, Vector3(-sx * (1.0 + k * 2.0), 0, 0), Vector3(0.8, 0.2, 0.2), _mats["red"])
		arm.rotation.z = sx * 1.25
	K.text_sign(self, Vector3(0, GROUND_Y + 7.4, z + 2.4), "KADE MILITARY BASE", Color(1.0, 0.25, 0.2), 2.2, 0.0, 2.0, true)
	K.text_sign(self, Vector3(0, GROUND_Y + 6.6, z + 2.4), "RESTRICTED — TIER 49", Color(1.0, 0.85, 0.3), 1.0, 0.0, 1.5, true)
	# hedgehog anti-tank obstacles in front of the gate (cover on the way in)
	for k in 6:
		var hp := Vector3(-16.0 + k * 6.4, 0, Z_NORTH + 4.0 + (k % 2) * 2.0)
		_b(hp + Vector3(0, GROUND_Y + 0.6, 0), Vector3(1.8, 0.25, 0.25), "steel", false)
		_b(hp + Vector3(0, GROUND_Y + 0.6, 0), Vector3(0.25, 0.25, 1.8), "steel", false)
		_b(hp + Vector3(0, GROUND_Y + 0.6, 0), Vector3(0.3, 1.2, 0.3), "steel")

func _roads() -> void:
	# entry road from the city gate to the parade ground, inner ring road
	_b(Vector3(0, GROUND_Y + 0.015, (CITY_SOUTH_WALL_Z + CENTRE.z - 35.0) * 0.5), Vector3(16.0, 0.03, CENTRE.z - 35.0 - CITY_SOUTH_WALL_Z).abs(), "tarmac", false)
	var ring := [[Vector3(-90, 0, CENTRE.z), Vector3(8, 0.03, 150)], [Vector3(90, 0, CENTRE.z), Vector3(8, 0.03, 150)],
		[Vector3(0, 0, -463.0), Vector3(188, 0.03, 8)], [Vector3(0, 0, -603.0), Vector3(188, 0.03, 8)]]
	for r in ring:
		_b(r[0] + Vector3(0, GROUND_Y + 0.015, 0), r[1], "tarmac", false)
	for k in 24:
		_b(Vector3(0, GROUND_Y + 0.04, CITY_SOUTH_WALL_Z - 4.0 - k * 6.0), Vector3(0.2, 0.02, 2.6), "line", false)

func _kit_buildings() -> void:
	var kit := load(KIT_PATH) as PackedScene
	if kit != null:
		var root := kit.instantiate()
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			meshes[String(mi.name)] = (mi as MeshInstance3D).mesh
		root.free()
	meshes.merge(LandlyRoofProps.build_all())
	_rng.seed = 4949
	for p in KIT_PLOTS:
		var r := Rect2(Vector2(p[1], p[2]), Vector2(p[3] - p[1], p[4] - p[2]))
		var st: String = p[6]
		var fh := 3.4
		if kit != null:
			_tint = Color(0.86, 0.9, 0.78) if p[0] == "barracks" else Color.WHITE
			var win := String(STYLES[st]["windows"][0])
			_box_block(r, GROUND_Y - 0.02, int(p[5]), fh, st, win, [], true, false, "front" if p[2] < CENTRE.z else "back")
		else:
			_b(Vector3(r.get_center().x, GROUND_Y + p[5] * fh * 0.5, r.get_center().y), Vector3(r.size.x, p[5] * fh, r.size.y), "concrete", false)
		# collision for the whole block (kit pieces have none)
		_solid_only(Vector3(r.get_center().x, GROUND_Y + p[5] * fh * 0.5, r.get_center().y), Vector3(r.size.x - 0.2, p[5] * fh, r.size.y - 0.2))
		var label: String = {"hq": "COMMAND HQ", "barracks": "BARRACKS", "armoury": "ARMOURY", "comms": "COMMS"}[p[0]]
		var face_z: float = p[4] + 0.15 if p[2] < CENTRE.z else p[2] - 0.15
		K.text_sign(self, Vector3(r.get_center().x, GROUND_Y + fh * 1.05, face_z), label, Color(0.95, 0.9, 0.7), 1.3, 0.0 if p[2] < CENTRE.z else 180.0, 1.0, false)
	if kit != null:
		_flush()

func _solid_only(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	add_child(body)
	body.position = pos
	solid_boxes += 1

func _hangar() -> void:
	# open-front aircraft hangar (east), curved roof made of stepped panels
	var c := Vector3(112.0, 0, -495.0)
	var w := 44.0; var d := 36.0; var h := 11.0
	_b(c + Vector3(0, GROUND_Y + h * 0.5, -d * 0.5), Vector3(w, h, 0.5), "hangar")
	_b(c + Vector3(-w * 0.5, GROUND_Y + h * 0.5, 0), Vector3(0.5, h, d), "hangar")
	_b(c + Vector3(w * 0.5, GROUND_Y + h * 0.5, 0), Vector3(0.5, h, d), "hangar")
	for k in 7:
		var t := (k - 3) / 3.0
		var y := h + (1.0 - t * t) * 4.0
		_b(c + Vector3(t * w * 0.46, GROUND_Y + y, 0), Vector3(w / 7.0 + 0.6, 0.35, d + 0.4), "hangar")
	# half-open sliding doors on the front (west)
	_b(c + Vector3(-w * 0.32, GROUND_Y + h * 0.5, d * 0.5), Vector3(w * 0.3, h, 0.35), "steel")
	_b(c + Vector3(w * 0.32, GROUND_Y + h * 0.5, d * 0.5), Vector3(w * 0.3, h, 0.35), "steel")
	K.text_sign(self, c + Vector3(0, GROUND_Y + h + 1.0, d * 0.5 + 0.3), "HANGAR 2", Color(1, 0.9, 0.6), 2.0, 0.0, 1.0, false)
	# parked military helicopter mock-up inside
	var hc := c + Vector3(0, GROUND_Y, -2.0)
	_b(hc + Vector3(0, 1.6, 0), Vector3(3.0, 2.6, 8.0), "olive")
	_b(hc + Vector3(0, 1.9, 6.5), Vector3(0.7, 0.7, 6.0), "olive", false)
	_b(hc + Vector3(0, 3.3, 0), Vector3(0.3, 0.5, 0.3), "steel", false)
	_b(hc + Vector3(0, 3.6, 0), Vector3(14.0, 0.08, 0.5), "steel", false)
	_b(hc + Vector3(0, 3.6, 0), Vector3(0.5, 0.08, 14.0), "steel", false)
	_b(hc + Vector3(0, 1.9, -4.1), Vector3(2.6, 1.6, 0.1), "glass_dark", false)

func _helipad() -> void:
	var c := Vector3(112.0, 0, -585.0)
	K.cyl(self, c + Vector3(0, GROUND_Y + 0.05, 0), 13.0, 0.1, _mats["tarmac"], false, -1.0, 32)
	K.cyl(self, c + Vector3(0, GROUND_Y + 0.08, 0), 11.0, 0.04, _mats["white"], false, -1.0, 32)
	K.cyl(self, c + Vector3(0, GROUND_Y + 0.1, 0), 10.3, 0.04, _mats["tarmac"], false, -1.0, 32)
	_b(c + Vector3(-2.5, GROUND_Y + 0.13, 0), Vector3(1.0, 0.02, 7.0), "white", false)
	_b(c + Vector3(2.5, GROUND_Y + 0.13, 0), Vector3(1.0, 0.02, 7.0), "white", false)
	_b(c + Vector3(0, GROUND_Y + 0.13, 0), Vector3(4.0, 0.02, 1.0), "white", false)

func _motor_pool() -> void:
	# carport roof + 6 olive army trucks (west of the HQ)
	var c := Vector3(-80.0, 0, -470.0)
	for k in 4:
		_b(c + Vector3(-18.0 + k * 12.0, GROUND_Y + 2.5, -6.0), Vector3(0.3, 5.0, 0.3), "steel")
		_b(c + Vector3(-18.0 + k * 12.0, GROUND_Y + 2.5, 6.0), Vector3(0.3, 5.0, 0.3), "steel")
	_b(c + Vector3(0, GROUND_Y + 5.1, 0), Vector3(42.0, 0.25, 14.0), "steel", false)
	for k in 6:
		var tp := c + Vector3(-17.5 + k * 7.0, GROUND_Y, 0.5)
		_b(tp + Vector3(0, 1.4, 2.2), Vector3(2.4, 1.8, 1.8), "olive")          # cab
		_b(tp + Vector3(0, 1.9, -1.2), Vector3(2.5, 2.4, 4.6), "olive_dark")    # canvas back
		_b(tp + Vector3(0, 1.7, 3.15), Vector3(2.0, 0.8, 0.05), "glass_dark", false)
		for wz in [2.2, -0.6, -2.6]:
			for wx in [-1.25, 1.25]:
				K.cyl(self, tp + Vector3(wx, 0.5, wz), 0.5, 0.35, _mats["tarmac"], false, -1.0, 10).rotation.z = PI * 0.5

func _fuel_farm() -> void:
	for k in 3:
		var p := Vector3(118.0, 0, -625.0 + k * 0.0) + Vector3(-16.0 + k * 11.0, 0, 0)
		K.cyl(self, p + Vector3(0, GROUND_Y + 3.5, 0), 4.2, 7.0, _mats["tank"], false, -1.0, 20)
		K.cyl(self, p + Vector3(0, GROUND_Y + 7.1, 0), 4.3, 0.3, _mats["steel"], false, 3.0, 20)
		_solid_only(p + Vector3(0, GROUND_Y + 3.5, 0), Vector3(6.0, 7.0, 6.0))
	_b(Vector3(118.0, GROUND_Y + 0.5, -625.0), Vector3(40.0, 1.0, 0.4), "sand")   # spill bund

func _radar_and_flags() -> void:
	# radar on the HQ roof
	var top := Vector3(HQ_RECT.get_center().x + 14.0, GROUND_Y + 4 * 3.4, HQ_RECT.get_center().y)
	K.cyl(self, top + Vector3(0, 1.5, 0), 0.4, 3.0, _mats["steel"], false, -1.0, 8)
	radar = Node3D.new()
	add_child(radar)
	radar.position = top + Vector3(0, 3.2, 0)
	K.box(radar, Vector3(0, 0.9, 0), Vector3(5.0, 1.8, 0.25), _mats["white"])
	K.box(radar, Vector3(0, 0.9, 0.3), Vector3(0.3, 0.3, 0.6), _mats["steel"])
	# flagpoles in front of the HQ: two red Commander flags
	for sx in [-8.0, 8.0]:
		var fp := Vector3(sx, 0, HQ_RECT.end.y + 8.0)
		K.cyl(self, fp + Vector3(0, GROUND_Y + 6.0, 0), 0.09, 12.0, _mats["steel"], false, -1.0, 8)
		var fl := K.box(self, fp + Vector3(1.2, GROUND_Y + 11.0, 0), Vector3(2.4, 1.4, 0.04), _mats["red"])
		var tw := fl.create_tween().set_loops()
		tw.tween_property(fl, "rotation:y", 0.25, 1.4)
		tw.tween_property(fl, "rotation:y", -0.25, 1.4)

## Cover across the open ground: concrete jersey barriers + sandbag nests (teams move between them).
func _cover() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 49
	for k in 28:
		var p := Vector3(rng.randf_range(-80.0, 80.0), 0, rng.randf_range(-600.0, -455.0))
		if absf(p.x - CENTRE.x) < 50.0 and absf(p.z - CENTRE.z) < 38.0:
			continue          # the fort (tier49_mission) owns the parade ground
		if absf(p.x) < 9.0:
			continue          # keep the entry road clear for cars
		var yaw := (k % 2) * 1.0
		var size := Vector3(3.2, 1.0, 0.6) if yaw == 0.0 else Vector3(0.6, 1.0, 3.2)
		_b(p + Vector3(0, GROUND_Y + 0.5, 0), size, "concrete" if k % 3 else "sand")

## Shipping-container stacks round the parade ground: the Commander's "Container Fort" walls.
func _containers() -> void:
	var cols := ["red", "olive", "steel", "sand"]
	var spots := [Vector3(-46, 0, -512), Vector3(-46, 0, -540), Vector3(-46, 0, -568), Vector3(46, 0, -512),
		Vector3(46, 0, -540), Vector3(46, 0, -568), Vector3(-22, 0, -574), Vector3(22, 0, -574)]
	for i in spots.size():
		var p: Vector3 = spots[i]
		var levels := 1 + (i % 3)
		for lvl in levels:
			var size := Vector3(2.5, 2.6, 6.1) if absf(p.x) > 30.0 else Vector3(6.1, 2.6, 2.5)
			_b(p + Vector3(0, GROUND_Y + 1.3 + lvl * 2.6, 0), size, cols[(i + lvl) % cols.size()])

## Spots on the tower platforms for the SP snipers (fallback: parade ground).
func sniper_perches() -> Array[Vector3]:
	return towers.duplicate()

## Where the teams gather before the race in (outside the gate, inside the city).
func staging_spot(team: int) -> Vector3:
	var t := maxi(0, team - 1)
	return Vector3(20.0 + float(t % 5) * 8.0, GROUND_Y, -395.0 - float(t / 5) * 8.0)
