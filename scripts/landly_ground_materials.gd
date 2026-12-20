class_name LandlyGroundMaterials
extends RefCounted
## 9b-3: swaps the flat generated road / pavement / plaza colours in the Blender city for real CC0
## photo-scanned materials from Poly Haven (https://polyhaven.com, asphalt_02, concrete_pavers_02,
## patterned_paving). 1k colour + 512 normal/roughness each, shared by every surface, so it stays phone-light.

const DIR := "res://assets/world/landly_city/polyhaven/"
## generated texture name inside the city GLBs -> [polyhaven set, uv repeat per original tile]
const MAP := {"asphalt_albedo": ["road", 2.0], "sidewalk_albedo": ["sidewalk", 2.0], "plaza_albedo": ["plaza", 1.5]}

static var _cache := {}

static func material_for(key: String) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var set_name: String = MAP[key][0]
	var m := StandardMaterial3D.new()
	m.resource_name = "pbr_" + set_name
	m.albedo_texture = load(DIR + set_name + "_diff.jpg")
	var nrm := load(DIR + set_name + "_nor_gl.jpg") as Texture2D
	if nrm != null:
		m.normal_enabled = true
		m.normal_texture = nrm
		m.normal_scale = 0.8
	var rough := load(DIR + set_name + "_rough.jpg") as Texture2D
	if rough != null:
		m.roughness_texture = rough
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	m.roughness = 1.0
	var rep: float = MAP[key][1]
	m.uv1_scale = Vector3(rep, rep, 1.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[key] = m
	return m

## Walks the city models once and swaps matching surfaces. Returns how many surfaces changed.
static func apply(root: Node) -> int:
	var changed := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for si in mesh.get_surface_count():
			var sm := mesh.surface_get_material(si) as BaseMaterial3D
			if sm == null or sm.albedo_texture == null:
				continue
			var path := sm.albedo_texture.resource_path.get_file().get_basename()
			for key in MAP:
				if path.ends_with(key):
					(mi as MeshInstance3D).set_surface_override_material(si, material_for(key))
					changed += 1
					break
	return changed
