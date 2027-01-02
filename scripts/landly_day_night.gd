extends Node
class_name BQDayNight
## Landly City time of day follows the PLAYER'S DEVICE CLOCK: morning, afternoon, evening, night.
## Sky (shaders/landly_sky.gdshader), sun angle/colour, ambient light, fog, glowing windows/neon,
## street lamps that light up at night, and a soft light around the hero so nobody gets lost in the dark.
## Settings > Night Mode forces night. Tests can set forced_hour.

signal phase_changed(phase: String)

const SKY_SHADER := preload("res://shaders/landly_sky.gdshader")
const UPDATE_EVERY := 2.0          # seconds between full refreshes (cheap on mobile)
const LAMP_LIGHTS := 6             # real OmniLights moved to the lamps nearest the hero

## hour, sky_top, horizon, sun colour, sun energy, ambient colour, ambient energy, fog colour, fog density, night
const KEYS := [
	[0.0,  Color(0.02, 0.03, 0.09), Color(0.07, 0.10, 0.20), Color(0.45, 0.55, 0.85), 0.12, Color(0.16, 0.20, 0.34), 0.75, Color(0.05, 0.07, 0.14), 0.0030, 1.0],
	[5.0,  Color(0.03, 0.05, 0.12), Color(0.12, 0.14, 0.26), Color(0.45, 0.55, 0.85), 0.12, Color(0.18, 0.22, 0.36), 0.75, Color(0.07, 0.09, 0.17), 0.0030, 1.0],
	[6.3,  Color(0.20, 0.32, 0.58), Color(0.98, 0.66, 0.46), Color(1.0, 0.70, 0.48), 0.8, Color(0.50, 0.50, 0.58), 0.75, Color(0.80, 0.66, 0.58), 0.0022, 0.25],
	[8.0,  Color(0.20, 0.44, 0.84), Color(0.70, 0.84, 0.97), Color(1.0, 0.92, 0.80), 1.6, Color(0.50, 0.57, 0.68), 0.6, Color(0.66, 0.78, 0.92), 0.00058, 0.0],
	[12.0, Color(0.16, 0.42, 0.88), Color(0.66, 0.82, 0.98), Color(1.0, 0.98, 0.92), 2.0, Color(0.52, 0.58, 0.70), 0.6, Color(0.64, 0.77, 0.93), 0.0005, 0.0],
	[16.0, Color(0.20, 0.44, 0.84), Color(0.76, 0.84, 0.94), Color(1.0, 0.92, 0.78), 1.75, Color(0.54, 0.56, 0.64), 0.6, Color(0.72, 0.76, 0.86), 0.00058, 0.0],
	[18.0, Color(0.27, 0.42, 0.74), Color(0.98, 0.72, 0.48), Color(1.0, 0.76, 0.52), 1.35, Color(0.60, 0.54, 0.54), 0.8, Color(0.88, 0.70, 0.56), 0.0016, 0.1],
	[19.4, Color(0.10, 0.12, 0.30), Color(0.78, 0.40, 0.36), Color(0.95, 0.50, 0.40), 0.45, Color(0.30, 0.28, 0.40), 0.75, Color(0.30, 0.22, 0.30), 0.0024, 0.6],
	[20.6, Color(0.03, 0.04, 0.11), Color(0.09, 0.12, 0.24), Color(0.45, 0.55, 0.85), 0.12, Color(0.16, 0.20, 0.34), 0.75, Color(0.05, 0.07, 0.14), 0.0030, 1.0],
	[24.0, Color(0.02, 0.03, 0.09), Color(0.07, 0.10, 0.20), Color(0.45, 0.55, 0.85), 0.12, Color(0.16, 0.20, 0.34), 0.75, Color(0.05, 0.07, 0.14), 0.0030, 1.0],
]

var forced_hour := -1.0
var force_night := false
var hour := 12.0
var night := 0.0
var phase := ""
var weather: Node = null   # BQWeather (scripts/bq_weather.gd) adjusts clouds, fog and sun after the clock
var indoors := false        # set by interiors (College atrium / Club Verde) to skip sun updates

var sun: DirectionalLight3D
var fill: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial
var player: Node3D
var hero_light: OmniLight3D
var lamp_lights: Array[OmniLight3D] = []
var _t := 0.0

func setup(p_sun: DirectionalLight3D, p_fill: DirectionalLight3D, p_env: Environment, p_player: Node3D) -> void:
	sun = p_sun; fill = p_fill; env = p_env; player = p_player
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	if env != null:
		env.sky = sky
		env.background_mode = Environment.BG_SKY
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.fog_enabled = true
		env.fog_sky_affect = 0.2
		env.glow_bloom = 0.05
		# Filmic tone mapping: bright sidewalks, white walls and glass no longer clip to flat white at noon
		# (the "washed out" daytime look). Colours keep their depth from the street up to the aerial view.
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_white = 6.0
	var cfg := ConfigFile.new()
	if cfg.load("user://bq_sqwad_settings.cfg") == OK:
		force_night = bool(cfg.get_value("display", "night_mode", false))
	if player != null:
		hero_light = OmniLight3D.new()
		hero_light.name = "HeroNightLight"
		hero_light.omni_range = 9.0
		hero_light.light_color = Color(0.85, 0.9, 1.0)
		hero_light.position = Vector3(0, 2.6, 0)
		hero_light.shadow_enabled = false
		player.add_child(hero_light)
	for i in LAMP_LIGHTS:
		var l := OmniLight3D.new()
		l.name = "LampPool_%d" % i
		l.omni_range = 11.0
		l.light_energy = 0.0
		l.shadow_enabled = false
		add_child(l)
		lamp_lights.append(l)
	refresh()

func set_forced_hour(h: float) -> void:
	forced_hour = h
	refresh()

func set_force_night(on: bool) -> void:
	force_night = on
	refresh()

func current_hour() -> float:
	if forced_hour >= 0.0:
		return fposmod(forced_hour, 24.0)
	if force_night:
		return 22.0
	return game_hour_at(Time.get_unix_time_from_system())

## LANDLY CITY TIME — one clock for every player. It is worked out from world (UTC) time, so 6:00 in the city
## is 6:00 on every phone at the same moment, whatever country the player is in. A city day lasts
## 48 real minutes: three parts light (morning → afternoon → evening, 36 min) for one part dark (night, 12 min),
## so roughly every three ~12-minute games in daylight are followed by one at night.
const GAME_DAY_SECONDS := 48.0 * 60.0
static func game_hour_at(unix: float) -> float:
	var f := fmod(unix, GAME_DAY_SECONDS) / GAME_DAY_SECONDS
	if f < 0.75:
		return 5.0 + f / 0.75 * 15.0              # 05:00 → 20:00 daylight
	return fposmod(20.0 + (f - 0.75) / 0.25 * 9.0, 24.0)   # 20:00 → 05:00 night

static func clock_text(h: float) -> String:
	var hh := int(h) % 24
	var mm := int((h - floorf(h)) * 60.0)
	return "%02d:%02d" % [hh, mm]

static func phase_for(h: float) -> String:
	if h >= 5.0 and h < 12.0:
		return "morning"
	if h >= 12.0 and h < 17.0:
		return "afternoon"
	if h >= 17.0 and h < 20.0:
		return "evening"
	return "night"

func is_night() -> bool:
	return night > 0.5

func _process(delta: float) -> void:
	_t += delta
	if _t >= UPDATE_EVERY:
		_t = 0.0
		refresh()

func _sample(h: float) -> Array:
	for i in range(KEYS.size() - 1):
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if h >= a[0] and h <= b[0]:
			var f := (h - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0]))
			var out := [h]
			for k in range(1, a.size()):
				if a[k] is Color:
					out.append((a[k] as Color).lerp(b[k], f))
				else:
					out.append(lerpf(float(a[k]), float(b[k]), f))
			return out
	return KEYS[0]

func refresh() -> void:
	hour = current_hour()
	var k := _sample(hour)
	night = float(k[9])
	var new_phase := phase_for(hour)
	if new_phase != phase:
		phase = new_phase
		phase_changed.emit(phase)
	if sky_mat != null:
		sky_mat.set_shader_parameter("top_color", k[1])
		sky_mat.set_shader_parameter("horizon_color", k[2])
		sky_mat.set_shader_parameter("sun_tint", k[3])
		sky_mat.set_shader_parameter("night", night)
		var moon_a := (hour - 18.0) / 12.0 * PI
		sky_mat.set_shader_parameter("moon_dir", Vector3(cos(moon_a) * 0.6, 0.35 + sin(moon_a) * 0.5, -0.6))
	if env != null and indoors:
		pass          # inside a room / home: the interior owns ambient light and fog
	elif env != null:
		env.ambient_light_color = k[5]
		# ambient mixes the flat colour with the sky dome: tops of things catch blue sky, undersides fall
		# darker, so buildings read as solid 3D shapes instead of a flat, washed-out painting
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if not indoors else Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_sky_contribution = lerpf(0.55, 0.25, night)
		env.ambient_light_energy = float(k[6]) * lerpf(1.1, 1.45, night)
		env.fog_light_color = k[7]
		env.fog_density = k[8]
		env.tonemap_exposure = lerpf(0.92, 1.25, night)   # midday whites no longer clip to flat white
		env.glow_intensity = lerpf(0.25, 1.0, night)
		env.glow_bloom = lerpf(0.0, 0.08, night)
	if sun != null and not indoors:
		# sun climbs from the east (morning) to the west (evening); at night it becomes soft moonlight
		var day_f := clampf((hour - 6.0) / 13.5, 0.0, 1.0)
		var elev := sin(day_f * PI) * 62.0 + 6.0
		if night > 0.9:
			elev = 50.0
		sun.rotation_degrees = Vector3(-elev, lerpf(-100.0, 100.0, day_f) - 180.0, 0.0)
		sun.light_color = k[3]
		sun.light_energy = k[4]
		var gfx := get_node_or_null("/root/BQGraphics")
		sun.shadow_enabled = night < 0.8 and (gfx == null or gfx.shadows_allowed())
		if fill != null:
			fill.light_energy = lerpf(0.7, 0.35, night)
	if weather != null and weather.has_method("apply_lighting"):
		weather.apply_lighting(env, sun, sky_mat, indoors)
	# night glow: windows, neon, lamp bulbs

	if hero_light != null:
		hero_light.light_energy = 1.3 * night
		hero_light.visible = night > 0.05
	_update_lamp_pool()
	_update_clock()

## City clock at the top of the screen (same time for everyone).
var clock_label: Label
func _update_clock() -> void:
	if clock_label == null:
		if not is_inside_tree():
			return
		var layer := CanvasLayer.new()
		layer.layer = 40
		layer.name = "CityClock"
		add_child(layer)
		clock_label = Label.new()
		clock_label.name = "ClockLabel"
		clock_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		clock_label.offset_left = -250
		clock_label.offset_right = -20
		clock_label.offset_top = 232   # under the city map, so the top-centre route / weapon / wallet stack stays clear
		clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clock_label.add_theme_font_size_override("font_size", 16)
		clock_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		clock_label.add_theme_constant_override("outline_size", 5)
		layer.add_child(clock_label)
	var icon: String = {"morning": "🌅", "afternoon": "☀", "evening": "🌇", "night": "🌙"}.get(phase, "🕒")
	var wx: String = weather.label() if weather != null and weather.has_method("label") else ""
	clock_label.text = "%s %s  %s%s" % [icon, clock_text(hour), phase.to_upper(), ("\n" + wx) if wx != "" else ""]

func _update_lamp_pool() -> void:
	if lamp_lights.is_empty():
		return
	var on := night > 0.3
	if not on or player == null or not is_inside_tree():
		for l in lamp_lights:
			l.light_energy = 0.0
			l.visible = false
		return
	var pp := player.global_position
	var lamps := get_tree().get_nodes_in_group("bq_street_lamps")
	lamps.sort_custom(func(a, b): return (a as Node3D).global_position.distance_squared_to(pp) < (b as Node3D).global_position.distance_squared_to(pp))
	for i in lamp_lights.size():
		var l := lamp_lights[i]
		if i < lamps.size():
			var lamp := lamps[i] as Node3D
			l.global_position = lamp.global_position + Vector3(0, -0.4, 0)
			l.light_color = lamp.get_meta("lamp_color", Color(1, 0.85, 0.6))
			l.light_energy = 1.6 * night
			l.visible = true
		else:
			l.visible = false
