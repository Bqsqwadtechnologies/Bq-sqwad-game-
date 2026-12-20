class_name LandlyMegakitCity
extends Node3D
## Landly City buildings rebuilt from the Quaternius Downtown City MegaKit (CC0, https://quaternius.com/packs/downtowncitymegakit.html).
## The plots (same layout as before) come from data/landly_city_plots.json (core, tools/city_builder/build_city.py)
## and data/landly_expansion_plots.json (outer districts + Landly Avenue boutiques, build_expansion.py).
## Collision for every plot is still inside landly_city.glb / landly_expansion*.glb. Phone budget:
##  - every kit piece is drawn with one MultiMesh per 96 m chunk (a few dozen draw calls for the whole core),
##  - detail pieces are only drawn within DETAIL_RANGE; further away each block is one simple box (LOD),
##  - only the cheap box casts shadows.

const KIT_PATH := "res://assets/world/landly_city/megakit/landly_megakit.glb"
const PLOTS_PATH := "res://data/landly_city_plots.json"
const EXPANSION_PLOTS_PATH := "res://data/landly_expansion_plots.json"
const CHUNK := 96.0
const DETAIL_RANGE := 175.0
const BASE_Y := 0.08

const STYLES := {
	"brick": {"wall": "Brick_Plain_3", "windows": ["Brick_Window_Square_Single", "Brick_Window_Trim_Single", "Brick_Window_Square_Single"],
		"ground": "Brick_Window_Square_Single", "shop": "Metal_FirstFloor_Window", "corner": "Brick_CornerColumn_Center",
		"cornice": "Cornice_Brick_Center", "door": "DoorFrame_Metal_Single", "lod": Color(0.50, 0.25, 0.19)},
	"trim": {"wall": "Trim_Plain_3", "windows": ["Trim_Window", "Trim_Window", "Trim_Plain_3"],
		"ground": "Trim_FirstFloor_Wall", "shop": "Trim_FirstFloor_Window_001", "corner": "Trim_Column_Center",
		"cornice": "Cornice_Trim_Center", "door": "DoorFrame_Trim", "lod": Color(0.82, 0.77, 0.68)},
	"glass": {"wall": "Metal_Plain_3", "windows": ["Metal_FullWindow"], "ground": "Metal_FirstFloor_Window",
		"shop": "Metal_FirstFloor_Window", "corner": "Metal_Column_Center", "cornice": "Cornice_Metal_Center",
		"door": "DoorFrame_Metal_Single", "lod": Color(0.30, 0.42, 0.50)},
}

var meshes := {}            # piece name -> Mesh
var _batches := {}          # Vector2i chunk -> {piece -> Array[Transform3D]}
var _tints := {}            # Vector2i chunk -> {piece -> Array[Color]} (same order as _batches)
var _tint := Color.WHITE    # colour wash of the plot being built (beach-house pastels)

## Pastel washes for the colourful plots (multiplied over the kit's cream plaster).
const TINTS := {"facade_pink": Color(1.0, 0.80, 0.83), "facade_yellow": Color(1.0, 0.93, 0.66),
	"facade_blue": Color(0.76, 0.87, 1.0), "facade_mint": Color(0.76, 0.98, 0.85), "facade_coral": Color(1.0, 0.76, 0.68)}
var _lod := {}              # Vector2i chunk -> SurfaceTool data: Array of [Vector3 centre, Vector3 size, Color]
var _roofs := {}            # Vector2i chunk -> Array of [centre, size]
var plots: Array = []
var core_plot_count := 0
var instance_count := 0
var roof_prop_count := 0
var shop_sign_count := 0
var _signs: Array = []       # [pos, normal, text, colour, chunk]
var _rng := RandomNumberGenerator.new()

func build() -> bool:
	name = "LandlyMegakitCity"
	var kit := load(KIT_PATH) as PackedScene
	if kit == null or not FileAccess.file_exists(PLOTS_PATH):
		push_warning("Landly kit city: kit or plot file missing")
		return false
	var root := kit.instantiate()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		# only the plaster "Trim" pieces take a wash (their kit vertex colours are plain white; some
		# brick/metal pieces carry baked vertex colours that must not reach albedo)
		var tintable := String(mi.name).begins_with("Trim_") or String(mi.name) == "DoorFrame_Trim"
		for si in (m.get_surface_count() if tintable else 0):
			var sm := m.surface_get_material(si) as BaseMaterial3D
			if sm != null:
				sm = sm.duplicate() as BaseMaterial3D
				sm.vertex_color_use_as_albedo = true      # lets each instance carry a colour wash
				m.surface_set_material(si, sm)
		meshes[String(mi.name)] = m
	root.free()
	meshes.merge(LandlyRoofProps.build_all())   # 9b-3 roof tanks, solar panels, vents, sign boards
	plots = _read_plots(PLOTS_PATH)
	core_plot_count = plots.size()
	plots.append_array(_read_plots(EXPANSION_PLOTS_PATH))
	_rng.seed = 2026
	for i in plots.size():
		var p: Dictionary = plots[i]
		_tint = TINTS.get(String(p.get("facade", "")), Color.WHITE)
		if String(p.get("kind", "")) == "tower":
			_tower(p)
		else:
			_apartment(p, i)
	_flush()
	return true

# ---------------------------------------------------------------- plots
static func _read_plots(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data.get("plots", []) if data is Dictionary else []

func _style_for(p: Dictionary, i: int) -> String:
	match String(p.get("facade", "")):
		"facade_sand", "facade_terracotta", "facade_brick":
			return "brick"
		"facade_cream":
			return "brick" if i % 3 == 0 else "trim"
	return "trim"

func _apartment(p: Dictionary, i: int) -> void:
	var st := _style_for(p, i)
	var fh := float(p.get("floor_h", 3.2))
	var floors := int(p.get("floors", 3))
	var r := Rect2(Vector2(p.x0, p.z0), Vector2(p.x1 - p.x0, p.z1 - p.z0))
	var shops: Array = p.get("shops", [])
	var win := String(STYLES[st]["windows"][i % STYLES[st]["windows"].size()])
	_box_block(r, BASE_Y, floors, fh, st, win, shops, true, false, String(p.get("door_face", "front")))

func _tower(p: Dictionary) -> void:
	var fh := float(p.get("floor_h", 3.6))
	var floors := int(p.get("floors", 10))
	var pod := float(p.get("podium", 2.0))
	var r := Rect2(Vector2(p.x0, p.z0), Vector2(p.x1 - p.x0, p.z1 - p.z0))
	var podium := r.grow(pod)
	# two-storey podium (shops all round), then the glass shaft in double-height bands
	_box_block(podium, BASE_Y, 2, 3.0, "glass", "Metal_Plain_3", ["front", "back", "left", "right"], false)
	var h_shaft := floors * fh - 6.0
	var bands := maxi(1, int(round(h_shaft / 7.2)))
	_box_block(r, BASE_Y + 6.0, bands, h_shaft / bands, "glass", "Metal_FullWindow", [], true, true)

## One rectangular block: facade pieces on all four faces, corner columns, cornice, roof plate, far LOD box.
func _box_block(r: Rect2, y0: float, rows: int, fh: float, st: String, win: String, shops: Array, door: bool, no_ground := false, door_face := "front") -> void:
	var S: Dictionary = STYLES[st]
	var x0 := r.position.x; var z0 := r.position.y; var x1 := r.end.x; var z1 := r.end.y
	var faces := {
		"front": [Vector3(x0, 0, z1), Vector3(1, 0, 0), Vector3(0, 0, 1), x1 - x0],
		"back": [Vector3(x1, 0, z0), Vector3(-1, 0, 0), Vector3(0, 0, -1), x1 - x0],
		"right": [Vector3(x1, 0, z1), Vector3(0, 0, -1), Vector3(1, 0, 0), z1 - z0],
		"left": [Vector3(x0, 0, z0), Vector3(0, 0, 1), Vector3(-1, 0, 0), z1 - z0],
	}
	var centre := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	var ck := Vector2i(floori(centre.x / CHUNK), floori(centre.z / CHUNK))
	var H := rows * fh
	var fy := fh / 3.0
	for fname in faces:
		var f: Array = faces[fname]
		var p0: Vector3 = f[0]; var u: Vector3 = f[1]; var n: Vector3 = f[2]; var L: float = f[3]
		var cells := maxi(1, int(round(L / 2.0)))
		var sx := L / (2.0 * cells)
		var door_cell := cells / 2 if (door and fname == door_face) else -1
		for row in rows:
			for c in cells:
				var piece := win
				if row == 0 and not no_ground:
					piece = S["shop"] if shops.has(fname) else S["ground"]
					if c == door_cell:
						piece = S["door"]
				elif cells >= 4 and (c == 0 or c == cells - 1) and st != "glass":
					piece = S["wall"]
				var pos := p0 + u * (2.0 * sx * (c + 0.5)) + Vector3(0, y0 + row * fh, 0)
				_add(ck, piece, Transform3D(Basis(u * sx, Vector3.UP * fy, n), pos))
				if c == door_cell and row == 0:
					for k in 2:
						_add(ck, "Door_1", Transform3D(Basis(u, Vector3.UP * fy, n), pos + u * float(k) + n * 0.02))
			# corner column at this face's right-hand end
			_add(ck, S["corner"], Transform3D(Basis(u, Vector3.UP * fy, n), p0 + u * L + Vector3(0, y0 + row * fh, 0)))
		# cornice along the top
		for c in cells:
			var pos := p0 + u * (2.0 * sx * (c + 0.5)) + Vector3(0, y0 + H, 0)
			_add(ck, S["cornice"], Transform3D(Basis(u * sx, Vector3.UP, n), pos))
	# roof plate + rooftop air-con units
	_roofs.get_or_add(ck, []).append([Vector3(centre.x, y0 + H + 0.05, centre.z), Vector3(x1 - x0 - 0.1, 0.12, z1 - z0 - 0.1)])
	var acs := clampi(int((x1 - x0) * (z1 - z0) / 60.0), 1, 6)
	for k in acs:
		var ap := Vector3(_rng.randf_range(x0 + 1.5, x1 - 1.5), y0 + H + 0.1, _rng.randf_range(z0 + 1.5, z1 - 1.5))
		_add(ck, "Prop_ACUnit", Transform3D(Basis(Vector3.UP, _rng.randf_range(0, TAU)) * 1.6, ap))
	_roof_props(ck, x0, z0, x1, z1, y0 + H + 0.1, st == "glass")
	if not no_ground:
		_shop_signs(ck, faces, shops, y0 + fh * 0.92)
	_lod.get_or_add(ck, []).append([Vector3(centre.x, y0 + H * 0.5, centre.z), Vector3(x1 - x0, H, z1 - z0), (S["lod"] as Color) * _tint])

## 9b-3: water tanks, solar panels and vents on the roofs (glass towers get vents only).
func _roof_props(ck: Vector2i, x0: float, z0: float, x1: float, z1: float, y: float, glass: bool) -> void:
	var w := x1 - x0; var d := z1 - z0
	if w < 6.0 or d < 6.0:
		return
	if not glass and _rng.randf() < 0.6:
		var tp := Vector3(_rng.randf_range(x0 + 2.0, x1 - 2.0), y, _rng.randf_range(z0 + 2.0, z1 - 2.0))
		_add(ck, "Prop_WaterTank", Transform3D(Basis.IDENTITY, tp))
		roof_prop_count += 1
	if not glass and _rng.randf() < 0.55:
		var rows := clampi(int(d / 4.0), 1, 3)
		var cols := clampi(int(w / 3.0), 1, 4)
		var sx := x0 + 1.6; var sz := z0 + 1.6
		for r in rows:
			for c in cols:
				var pp := Vector3(sx + c * 2.3, y, sz + r * 1.8)
				if pp.x < x1 - 1.2 and pp.z < z1 - 1.0:
					_add(ck, "Prop_Solar", Transform3D(Basis.IDENTITY, pp))
					roof_prop_count += 1
	for k in _rng.randi_range(1, 3):
		var vp := Vector3(_rng.randf_range(x0 + 1.0, x1 - 1.0), y, _rng.randf_range(z0 + 1.0, z1 - 1.0))
		_add(ck, "Prop_Vent", Transform3D(Basis.IDENTITY, vp))
		roof_prop_count += 1

## 9b-3: a lit shop sign over each shop front (one board piece + one text label, hidden when far).
func _shop_signs(ck: Vector2i, faces: Dictionary, shops: Array, y: float) -> void:
	for fname in shops:
		if not faces.has(fname):
			continue
		var f: Array = faces[fname]
		var p0: Vector3 = f[0]; var u: Vector3 = f[1]; var n: Vector3 = f[2]; var L: float = f[3]
		if L < 5.0:
			continue
		var pos := p0 + u * (L * 0.5) + n * 0.05 + Vector3(0, y + 0.55, 0)
		_add(ck, "Prop_SignBoard", Transform3D(Basis(u, Vector3.UP, n), pos))
		var i := shop_sign_count % LandlyRoofProps.SHOP_NAMES.size()
		_signs.append([pos + n * 0.14, n, LandlyRoofProps.SHOP_NAMES[i],
			LandlyRoofProps.SHOP_COLORS[shop_sign_count % LandlyRoofProps.SHOP_COLORS.size()], ck])
		shop_sign_count += 1

func _add(ck: Vector2i, piece: String, t: Transform3D) -> void:
	if not meshes.has(piece):
		return
	var b: Dictionary = _batches.get_or_add(ck, {})
	b.get_or_add(piece, []).append(t)
	var tint := _tint if (piece.begins_with("Trim_") or piece == "DoorFrame_Trim") else Color.WHITE
	(_tints.get_or_add(ck, {}) as Dictionary).get_or_add(piece, []).append(tint)
	instance_count += 1

# ---------------------------------------------------------------- nodes
func _flush() -> void:
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.42, 0.42, 0.41)
	roof_mat.roughness = 0.95
	for ck in _batches:
		var chunk := Node3D.new()
		chunk.name = "Chunk_%d_%d" % [ck.x, ck.y]
		add_child(chunk)
		var b: Dictionary = _batches[ck]
		for piece in b:
			var arr: Array = b[piece]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = meshes[piece]
			mm.instance_count = arr.size()
			var cols: Array = _tints[ck][piece]
			for k in arr.size():
				mm.set_instance_transform(k, arr[k])
				mm.set_instance_color(k, cols[k])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = String(piece)
			mmi.multimesh = mm
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = DETAIL_RANGE
			mmi.visibility_range_end_margin = 12.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			chunk.add_child(mmi)
		# shop sign lettering (one Label3D per sign, only drawn close by)
		for sg in _signs:
			if sg[4] != ck:
				continue
			var l := Label3D.new()
			l.text = String(sg[2])
			l.font_size = 64
			l.pixel_size = 0.0045
			l.modulate = sg[3]
			l.outline_size = 0
			l.shaded = false
			l.double_sided = false
			l.no_depth_test = false
			l.visibility_range_end = 70.0
			var nn: Vector3 = sg[1]
			l.transform = Transform3D(Basis(Vector3.UP.cross(nn).normalized(), Vector3.UP, nn), sg[0])
			chunk.add_child(l)
		# roof plates (always drawn, cheap)
		var roofs := MeshInstance3D.new()
		roofs.name = "Roofs"
		roofs.mesh = _boxes_mesh(_roofs.get(ck, []), [], roof_mat)
		chunk.add_child(roofs)
		# far LOD: one box per block; it also casts every block's shadow (shadows-only while near)
		var lod_items: Array = _lod.get(ck, [])
		var lod_mat := StandardMaterial3D.new()
		lod_mat.vertex_color_use_as_albedo = true
		lod_mat.roughness = 0.8
		var far := MeshInstance3D.new()
		far.name = "FarLOD"
		far.mesh = _boxes_mesh(lod_items, lod_items.map(func(x): return x[2]), lod_mat)
		far.visibility_range_begin = DETAIL_RANGE - 6.0
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.add_child(far)
		var shadow := MeshInstance3D.new()
		shadow.name = "ShadowCaster"
		shadow.mesh = far.mesh
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shadow.visibility_range_end = DETAIL_RANGE + 60.0
		chunk.add_child(shadow)

func _boxes_mesh(items: Array, colors: Array, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in items.size():
		var c: Vector3 = items[i][0]; var s: Vector3 = items[i][1] * 0.5
		if not colors.is_empty():
			st.set_color(colors[i])
		var faces := [[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
			[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
			[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP]]
		for f in faces:
			var n: Vector3 = f[0]; var a: Vector3 = f[1]; var b: Vector3 = f[2]
			var o := c + n * s
			var ea := a * s; var eb := b * s
			var q := [o - ea - eb, o + ea - eb, o + ea + eb, o - ea + eb]
			st.set_normal(n)
			for k in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(q[k])
	st.set_material(mat)
	return st.commit()
