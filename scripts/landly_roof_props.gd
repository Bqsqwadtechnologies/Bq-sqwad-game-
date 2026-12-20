class_name LandlyRoofProps
extends RefCounted
## Rooftop and shop-front props for the MegaKit city (9b-3): water tanks, solar panels, vents and shop sign
## boards. Built once in code as small vertex-coloured meshes, then drawn through the kit city's MultiMesh
## batches, so a whole skyline of props costs a handful of draw calls per chunk.

static func build_all() -> Dictionary:
	return {"Prop_WaterTank": water_tank(), "Prop_Solar": solar_panel(), "Prop_Vent": vent(),
		"Prop_SignBoard": sign_board()}

static func _mat(metal := 0.2, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.metallic = metal
	m.roughness = rough
	return m

static func _box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, rot := Basis.IDENTITY) -> void:
	st.set_color(col)
	var h := s * 0.5
	var faces := [[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP], [Vector3.LEFT, Vector3.BACK, Vector3.UP],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP]]
	for f in faces:
		var n: Vector3 = f[0]; var a: Vector3 = f[1]; var b: Vector3 = f[2]
		var o := n * h
		var ea := a * h; var eb := b * h
		var q := [o - ea - eb, o + ea - eb, o + ea + eb, o - ea + eb]
		st.set_normal(rot * n)
		for k in [0, 2, 1, 0, 3, 2]:
			st.add_vertex(c + rot * q[k])

static func _cyl(st: SurfaceTool, c: Vector3, r_bot: float, r_top: float, h: float, col: Color, seg := 12) -> void:
	st.set_color(col)
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		var b0 := c + d0 * r_bot; var b1 := c + d1 * r_bot
		var t0 := c + d0 * r_top + Vector3.UP * h; var t1 := c + d1 * r_top + Vector3.UP * h
		for v in [[b0, d0], [t1, d1], [b1, d1], [b0, d0], [t0, d0], [t1, d1]]:
			st.set_normal(v[1]); st.add_vertex(v[0])
		# top cap
		st.set_normal(Vector3.UP)
		for v in [c + Vector3.UP * h, t0, t1]:
			st.add_vertex(v)

static func water_tank() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color(0.36, 0.37, 0.38)
	for x in [-0.8, 0.8]:
		for z in [-0.8, 0.8]:
			_box(st, Vector3(x, 0.75, z), Vector3(0.12, 1.5, 0.12), steel)
	_box(st, Vector3(0, 1.5, 0), Vector3(1.9, 0.1, 1.9), steel)
	_cyl(st, Vector3(0, 1.55, 0), 1.05, 1.05, 2.1, Color(0.55, 0.42, 0.30), 14)   # timber tank
	for k in 3:
		_cyl(st, Vector3(0, 1.8 + k * 0.7, 0), 1.08, 1.08, 0.06, Color(0.2, 0.2, 0.22), 14)   # hoops
	_cyl(st, Vector3(0, 3.65, 0), 1.1, 0.05, 0.6, Color(0.30, 0.31, 0.33), 14)   # conical lid
	st.set_material(_mat(0.1, 0.8))
	return st.commit()

static func solar_panel() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tilt := Basis(Vector3.RIGHT, -0.5)
	_box(st, Vector3(0, 0.35, 0.35), Vector3(0.08, 0.7, 0.08), Color(0.6, 0.6, 0.62))
	_box(st, Vector3(0, 0.15, -0.35), Vector3(0.08, 0.3, 0.08), Color(0.6, 0.6, 0.62))
	_box(st, Vector3(0, 0.55, 0), Vector3(2.0, 0.06, 1.1), Color(0.75, 0.76, 0.78), tilt)   # frame
	_box(st, Vector3(0, 0.59, 0), Vector3(1.9, 0.03, 1.0), Color(0.07, 0.12, 0.28), tilt)  # cells
	st.set_material(_mat(0.6, 0.25))
	return st.commit()

static func vent() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cyl(st, Vector3.ZERO, 0.22, 0.22, 0.8, Color(0.62, 0.63, 0.65), 10)
	_cyl(st, Vector3(0, 0.8, 0), 0.34, 0.05, 0.22, Color(0.5, 0.51, 0.53), 10)
	st.set_material(_mat(0.7, 0.35))
	return st.commit()

static func sign_board() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, 0, 0.06), Vector3(3.4, 0.7, 0.12), Color(0.07, 0.08, 0.10))
	_box(st, Vector3(0, -0.36, 0.13), Vector3(3.4, 0.04, 0.04), Color(0.95, 0.72, 0.25))
	st.set_material(_mat(0.3, 0.5))
	return st.commit()

const SHOP_NAMES := ["LANDLY DELI", "BQ MART", "CITY PHARMACY", "NOVA CAFE", "SQWAD SPORTS", "MAMA'S KITCHEN",
	"BRIGHT OPTICS", "LANDLY BOOKS", "FRESH JUICE", "TECH HUB", "STYLE BARBER", "SUNRISE BAKERY",
	"GREEN GROCER", "PIXEL GAMES", "ROYAL TAILOR", "QUICK LAUNDRY"]
const SHOP_COLORS := [Color(1.0, 0.78, 0.3), Color(0.35, 0.8, 1.0), Color(0.45, 1.0, 0.6), Color(1.0, 0.5, 0.6),
	Color(0.85, 0.6, 1.0)]
