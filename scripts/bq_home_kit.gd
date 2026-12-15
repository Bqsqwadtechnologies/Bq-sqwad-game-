extends RefCounted
class_name BQHomeKit
## Furniture kit for every interior (tools/interiors/build_home_kit.py -> assets/world/interiors/kit/*.glb)
## plus the realistic textured materials (tools/interiors/make_interior_textures.py): oak and walnut plank
## floors, marble, granite, woven fabric, leather, brushed steel ... with normal maps, applied triplanar so
## grain and weave keep a true real-world size on every piece.

const KIT := "res://assets/world/interiors/kit/"
const TEX := "res://assets/world/interiors/textures/"

## GLB material name -> [texture, tint, roughness, metallic, triplanar scale (tiles per metre)]
const LIB := {
	"M_oak": ["oak_veneer", Color(1, 1, 1), 0.5, 0.0, 1.4],
	"M_walnut": ["walnut_veneer", Color(1, 1, 1), 0.42, 0.0, 1.4],
	"oak_floor": ["oak_floor", Color(1, 1, 1), 0.6, 0.0, 1.2],
	"walnut_floor": ["walnut_floor", Color(1, 1, 1), 0.55, 0.0, 1.2],
	"M_fabric_grey": ["fabric_grey", Color(1, 1, 1), 0.95, 0.0, 2.2],
	"M_fabric_navy": ["fabric_navy", Color(1, 1, 1), 0.95, 0.0, 2.2],
	"M_fabric_sand": ["fabric_sand", Color(1, 1, 1), 0.95, 0.0, 2.2],
	"M_fabric_green": ["fabric_green", Color(1, 1, 1), 0.95, 0.0, 2.2],
	"M_leather_brown": ["leather_brown", Color(1, 1, 1), 0.42, 0.0, 1.6],
	"M_leather_black": ["leather_black", Color(1, 1, 1), 0.38, 0.0, 1.6],
	"M_marble": ["marble_tile", Color(1, 1, 1), 0.12, 0.0, 0.8],
	"M_granite": ["granite_dark", Color(1, 1, 1), 0.18, 0.0, 1.0],
	"M_steel": ["steel_brushed", Color(1, 1, 1), 0.32, 0.9, 2.0],
	"M_rug": ["rug_wool", Color(1, 1, 1), 1.0, 0.0, 1.0],
	"M_linen": ["fabric_sand", Color(1.25, 1.25, 1.3), 0.9, 0.0, 2.5],
}
static var _cache := {}
static var _scenes := {}

## Textured material by library key (or a bare name: "plaster", "subway_tile" ...).
static func mat(key: String, tint := Color(1, 1, 1), tiles := -1.0) -> StandardMaterial3D:
	var ck := "%s|%s|%.2f" % [key, tint.to_html(), tiles]
	if _cache.has(ck):
		return _cache[ck]
	var spec: Array = LIB.get(key, [key, Color(1, 1, 1), 0.7, 0.0, 1.0])
	var m := StandardMaterial3D.new()
	var alb := TEX + String(spec[0]) + "_albedo.png"
	var nrm := TEX + String(spec[0]) + "_normal.png"
	if ResourceLoader.exists(alb):
		m.albedo_texture = load(alb)
	if ResourceLoader.exists(nrm):
		m.normal_enabled = true
		m.normal_texture = load(nrm)
		m.normal_scale = 0.8
	var t: Color = spec[1]
	m.albedo_color = Color(t.r * tint.r, t.g * tint.g, t.b * tint.b)
	m.roughness = float(spec[2])
	m.metallic = float(spec[3])
	m.metallic_specular = 0.5
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	var s := tiles if tiles > 0.0 else float(spec[4])
	m.uv1_scale = Vector3(s, s, s)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[ck] = m
	return m

static func plain(c: Color, rough := 0.6, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var ck := "plain|%s|%.2f|%.2f|%.2f" % [c.to_html(), rough, metal, emit]
	if _cache.has(ck):
		return _cache[ck]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if c.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = emit
	_cache[ck] = m
	return m

## Swap the GLB's flat materials for the textured library ones. swaps: {"M_fabric_grey": "M_fabric_navy"}.
static func apply_materials(root: Node, swaps := {}) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for s in m3.mesh.get_surface_count():
			var sm := m3.mesh.surface_get_material(s)
			if sm == null:
				continue
			var nm := String(sm.resource_name)
			if swaps.has(nm):
				nm = String(swaps[nm])
			if LIB.has(nm):
				m3.set_surface_override_material(s, mat(nm))

## Instance a kit piece. Front of every piece is +Z; yaw turns it.
static func place(parent: Node3D, piece: String, pos: Vector3, yaw := 0.0, swaps := {}) -> Node3D:
	var path := KIT + piece + ".glb"
	if not _scenes.has(path):
		_scenes[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _scenes[path]
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	n.name = piece.capitalize().replace(" ", "")
	parent.add_child(n)
	n.position = pos
	n.rotation.y = yaw
	apply_materials(n, swaps)
	return n
