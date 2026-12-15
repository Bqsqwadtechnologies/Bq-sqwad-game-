extends Node
class_name BQWaterLook
## Real-looking water everywhere: replaces the flat colour on every sea / harbour / fountain / pool mesh in
## Landly City with shaders/landly_water.gdshader (moving waves, sky reflection, sun glint). Night and the
## sky colour follow BQDayNight. Runs once after the city is built, then rechecks for late-built pieces.

const SHADER := preload("res://shaders/landly_water.gdshader")
const KEYWORDS := ["_sea", "_water", "_pool", "sea", "water", "pool", "fountain"]

var sea_mat: ShaderMaterial
var pool_mat: ShaderMaterial
var day_night: Node
var applied := 0
var _t := 0.0

func setup(city: Node, dn: Node) -> void:
	day_night = dn
	sea_mat = ShaderMaterial.new()
	sea_mat.shader = SHADER
	pool_mat = ShaderMaterial.new()
	pool_mat.shader = SHADER
	pool_mat.set_shader_parameter("shallow_color", Color(0.18, 0.62, 0.78))
	pool_mat.set_shader_parameter("deep_color", Color(0.05, 0.38, 0.62))
	pool_mat.set_shader_parameter("wave_scale", 1.1)
	pool_mat.set_shader_parameter("wave_strength", 0.25)
	pool_mat.set_shader_parameter("reflection", 0.35)
	apply_to(city)

func apply_to(root: Node) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.material_override is ShaderMaterial or mi.has_meta("bq_water"):
			continue
		var n := String(mi.name).to_lower()
		var hit := false
		for k in KEYWORDS:
			if n.ends_with(k) or n.contains(k + "_") or n == k:
				hit = true
				break
		if not hit or n.contains("bottle") or n.contains("tower") or n.contains("cooler"):
			continue
		mi.material_override = pool_mat if (n.contains("pool") or n.contains("fountain")) else sea_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("bq_water", true)
		applied += 1

func _process(delta: float) -> void:
	_t += delta
	if _t < 1.0:
		return
	_t = 0.0
	if day_night == null or not is_instance_valid(day_night):
		return
	var night := float(day_night.get("night"))
	var sky := Color(0.55, 0.72, 0.92)
	var sm = day_night.get("sky_mat")
	if sm is ShaderMaterial:
		var hz = (sm as ShaderMaterial).get_shader_parameter("horizon_color")
		var top = (sm as ShaderMaterial).get_shader_parameter("top_color")
		if hz is Color and top is Color:
			sky = (hz as Color).lerp(top, 0.45)
	for m in [sea_mat, pool_mat]:
		m.set_shader_parameter("night", night)
		m.set_shader_parameter("sky_color", sky)
