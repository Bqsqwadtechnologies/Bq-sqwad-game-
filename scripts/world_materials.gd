extends RefCounted

## Landly City PBR Material Library
## Standardized PBR materials matching the Landly City cinematic visual passes.

static func make(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.78
	return mat

static func asphalt_wet() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.10, 0.12, 1.0)
	mat.roughness = 0.28
	mat.metallic = 0.08
	mat.specular = 0.65
	return mat

static func asphalt_mark_yellow() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.75, 0.12, 1.0)
	mat.roughness = 0.45
	mat.metallic = 0.0
	return mat

static func asphalt_mark_white() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.94, 0.97, 1.0)
	mat.roughness = 0.40
	mat.metallic = 0.0
	return mat

# Centre-line road markings used by the modular district builder.
static func lane_markings() -> StandardMaterial3D:
	return asphalt_mark_white()

static func sidewalk_paver() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.27, 0.32, 1.0)
	mat.roughness = 0.72
	mat.metallic = 0.05
	return mat

static func sidewalk_curb() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.20, 0.24, 1.0)
	mat.roughness = 0.65
	mat.metallic = 0.1
	return mat

static func hq_armor_plating() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.18, 0.22, 1.0)
	mat.metallic = 0.85
	mat.roughness = 0.28
	return mat

static func hq_accent_metal() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.10, 0.14, 1.0)
	mat.metallic = 0.92
	mat.roughness = 0.22
	return mat

static func hq_glass() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.32, 0.52, 0.65)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = 0.4
	mat.roughness = 0.06
	mat.refraction_enabled = true
	mat.refraction_scale = 0.03
	return mat

static func commercial_facade() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.24, 0.30, 1.0)
	mat.metallic = 0.35
	mat.roughness = 0.45
	return mat

static func storefront_glass() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.26, 0.36, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = 0.25
	mat.roughness = 0.12
	return mat

static func storefront_interior_warm() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.65, 0.45, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.85, 0.65, 0.45, 1.0)
	mat.emission_energy_multiplier = 1.4
	mat.roughness = 0.5
	return mat

static func neon_cyan(energy: float = 3.5) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.0, 0.94, 1.0, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.0, 0.94, 1.0, 1.0)
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.2
	return mat

static func neon_gold(energy: float = 3.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.72, 0.05, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.72, 0.05, 1.0)
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.2
	return mat

static func tactical_barrier() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.35, 0.38, 1.0)
	mat.roughness = 0.85
	mat.metallic = 0.05
	return mat

static func tactical_container() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.32, 0.48, 1.0)
	mat.metallic = 0.68
	mat.roughness = 0.36
	return mat

static func spawn_pad() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.22, 0.38, 1.0)
	mat.metallic = 0.75
	mat.roughness = 0.22
	mat.emission_enabled = true
	mat.emission = Color(0.0, 0.65, 0.9, 1.0)
	mat.emission_energy_multiplier = 1.2
	return mat

static func streetlamp_pole() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.22, 0.26, 1.0)
	mat.metallic = 0.88
	mat.roughness = 0.30
	return mat
