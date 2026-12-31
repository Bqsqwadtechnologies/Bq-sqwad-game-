extends Node
class_name BQWeather
## BQWeather: live weather over Landly City, the same for every player (it comes from the shared clock).
## Every 10 real minutes the sky picks CLEAR, CLOUDY, RAIN or THUNDERSTORM and blends there over ~40 s:
##   * clouds thicken, the sky turns blue-grey, the sun dims and shadows soften (sky shader `storm`, `cloud_cover`)
##   * rain: one GPU-animated mesh of streaks that follows the camera (shaders/landly_rain.gdshader); it stops under
##     a roof, in a tunnel, inside a building or a car with a roof (cheap upward ray twice a second)
##   * wet streets: road, asphalt, pavement and cobble get darker and glossy, then dry out slowly after the rain
##   * the sea gets rough, fog closes in, a rain loop plays (quieter indoors)
##   * thunderstorm: lightning bolts strike the hills and the sea, the sky and the city flash, thunder rolls in
##     after the light (delay = distance / speed of sound)
## Phone cost: one draw call for the rain, no particles, no real lights, script work 4x a second.
## Tests / missions can call force("storm") or force("") to go back to the shared schedule.

const RAIN_SHADER := preload("res://shaders/landly_rain.gdshader")
const RAIN_SOUND := "res://assets/audio/sfx/rain_loop.ogg"
const THUNDER := ["res://assets/audio/sfx/thunder_0.ogg", "res://assets/audio/sfx/thunder_1.ogg"]
const SLOT_SECONDS := 600.0
const BLEND_SECONDS := 40.0
const DROPS := 2400
const WET_ROAD_MATS := ["road", "asphalt", "sidewalk", "cobble", "paint", "dirt"]
## state -> [cloud_cover, storm darkness, rain amount, fog add, sun multiplier, sea waves]
const STATES := {
	"clear":  [0.42, 0.0, 0.0, 0.0, 1.0, 0.30],
	"cloudy": [0.72, 0.35, 0.0, 0.0003, 0.75, 0.40],
	"rain":   [0.88, 0.62, 0.65, 0.0012, 0.45, 0.55],
	"storm":  [0.97, 0.88, 1.0, 0.0020, 0.28, 0.85],
}
const LABEL := {"clear": "", "cloudy": "☁ CLOUDY", "rain": "🌧 RAIN", "storm": "⛈ STORM"}

var day_night: Node
var city: Node
var horizon: Node
var forced := ""
var state := "clear"
var cur: Array = STATES["clear"].duplicate()
var wet := 0.0               # 0 dry .. 1 soaked streets
var sheltered := false
var strikes := 0
var stats := {"drops": DROPS, "strikes": 0}

var _rain: MeshInstance3D
var _rain_mat: ShaderMaterial
var _rain_snd: AudioStreamPlayer
var _road: Array = []        # [material, base_roughness, base_albedo, base_spec]
var _tick := 0.0
var _shelter_tick := 0.0
var _next_strike := 6.0
var _flash := 0.0
var _flash_dir := Vector3(0, 0.3, -1)
var _bolt: MeshInstance3D
var _bolt_mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
var _last_applied := -1.0

func setup(p_day_night: Node, p_city: Node, p_horizon: Node) -> void:
	name = "Weather"
	day_night = p_day_night
	city = p_city
	horizon = p_horizon
	_rng.seed = int(Time.get_unix_time_from_system())
	if day_night != null and "weather" in day_night:
		day_night.weather = self
	_build_rain()
	_collect_roads()
	_rain_snd = AudioStreamPlayer.new()
	_rain_snd.name = "RainSound"
	if ResourceLoader.exists(RAIN_SOUND):
		var st := load(RAIN_SOUND) as AudioStreamOggVorbis
		if st != null:
			st.loop = true
			_rain_snd.stream = st
	_rain_snd.bus = "Environment" if AudioServer.get_bus_index("Environment") >= 0 else "Master"
	_rain_snd.volume_db = -80.0
	add_child(_rain_snd)
	var target := _target_now()
	state = target[0]
	cur = (STATES[state] as Array).duplicate()
	wet = 1.0 if cur[2] > 0.3 else 0.0
	_apply_all()

## "" = follow the shared schedule
func force(s: String) -> void:
	forced = s if STATES.has(s) else ""

func force_now(s: String) -> void:
	force(s)
	if forced != "":
		state = forced
		cur = (STATES[forced] as Array).duplicate()
		wet = 1.0 if cur[2] > 0.3 else 0.0
	_apply_all()

func label() -> String:
	return String(LABEL.get(state, ""))

func rain_amount() -> float:
	return float(cur[2])

# ---------------------------------------------------------------- schedule (same for every player)
static func state_for_slot(slot: int) -> String:
	var h := fposmod(sin(float(slot) * 12.9898 + 78.233) * 43758.5453, 1.0)
	if h < 0.45: return "clear"
	if h < 0.70: return "cloudy"
	if h < 0.90: return "rain"
	return "storm"

## [state, previous state, blend 0..1]
func _target_now() -> Array:
	if forced != "":
		return [forced, forced, 1.0]
	var unix := Time.get_unix_time_from_system()
	var slot := int(floor(unix / SLOT_SECONDS))
	var into := fmod(unix, SLOT_SECONDS)
	return [state_for_slot(slot), state_for_slot(slot - 1), clampf(into / BLEND_SECONDS, 0.0, 1.0)]

# ---------------------------------------------------------------- per frame (cheap)
func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 5.0)
		_apply_flash()
	_tick += delta
	_shelter_tick += delta
	if _shelter_tick >= 0.5:
		_shelter_tick = 0.0
		_check_shelter()
	if float(cur[1]) > 0.7 and float(cur[2]) > 0.5:
		_next_strike -= delta
		if _next_strike <= 0.0:
			_next_strike = _rng.randf_range(7.0, 22.0)
			strike()
	if _tick < 0.25:
		return
	var dt := _tick
	_tick = 0.0
	var t := _target_now()
	var want: Array = (STATES[t[0]] as Array)
	var prev: Array = (STATES[t[1]] as Array)
	var goal: Array = []
	for i in want.size():
		goal.append(lerpf(float(prev[i]), float(want[i]), float(t[2])))
	# ease towards the goal so forced changes also blend instead of snapping
	var k := clampf(dt / 6.0, 0.0, 1.0)
	for i in cur.size():
		cur[i] = lerpf(float(cur[i]), float(goal[i]), k)
	state = t[0] if float(t[2]) > 0.5 else t[1]
	# streets soak in ~40 s of rain and dry in ~4 min
	if float(cur[2]) > 0.2:
		wet = minf(1.0, wet + dt / 40.0 * float(cur[2]))
	else:
		wet = maxf(0.0, wet - dt / 240.0)
	_apply_rain()
	_apply_roads()
	var sig := float(cur[0]) + float(cur[1]) * 3.0 + float(cur[2]) * 7.0
	if absf(sig - _last_applied) > 0.03:
		_last_applied = sig
		if day_night != null and day_night.has_method("refresh"):
			day_night.refresh()      # calls back into apply_lighting()
		_apply_sea()

func _apply_all() -> void:
	_apply_rain()
	_apply_roads()
	_apply_sea()
	if day_night != null and day_night.has_method("refresh"):
		day_night.refresh()

## Called by BQDayNight.refresh() after it set the time-of-day lighting.
func apply_lighting(env: Environment, sun: DirectionalLight3D, sky_mat: ShaderMaterial, indoors: bool) -> void:
	var storm := float(cur[1])
	if sky_mat != null:
		sky_mat.set_shader_parameter("cloud_cover", float(cur[0]))
		sky_mat.set_shader_parameter("storm", storm)
	if indoors:
		return
	if env != null:
		env.fog_density += float(cur[3])
		env.fog_light_color = env.fog_light_color.lerp(Color(0.5, 0.54, 0.6) * env.fog_light_color.v, storm * 0.7)
		env.ambient_light_energy *= lerpf(1.0, 0.8, storm)
	if sun != null:
		sun.light_energy *= float(cur[4])
		if storm > 0.6:
			sun.shadow_enabled = false     # overcast: no hard shadows (also saves the phone a shadow pass)

func _apply_sea() -> void:
	if horizon == null or not ("_water_mat" in horizon) or horizon._water_mat == null:
		return
	horizon._water_mat.set_shader_parameter("wave_strength", float(cur[5]))

# ---------------------------------------------------------------- rain
func _build_rain() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 4242
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in DROPS:
		var seed := Color(r.randf(), r.randf(), r.randf(), float(i) / float(DROPS))
		var b := verts.size()
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			verts.append(Vector3.ZERO)
			uvs.append(c)
			cols.append(seed)
		idx.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 3000, 10000))   # never culled
	_rain_mat = ShaderMaterial.new()
	_rain_mat.shader = RAIN_SHADER
	_rain = MeshInstance3D.new()
	_rain.name = "Rain"
	_rain.mesh = mesh
	_rain.material_override = _rain_mat
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.visible = false
	add_child(_rain)

var _shelter_fade := 1.0
func _check_shelter() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var inside := day_night != null and "indoors" in day_night and bool(day_night.indoors)
	if cam != null and not inside and float(cur[2]) > 0.01:
		var space := cam.get_world_3d().direct_space_state
		var from := cam.global_position + Vector3(0, 0.3, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 60, 0))
		q.collide_with_areas = false
		inside = not space.intersect_ray(q).is_empty()
	sheltered = inside
	_apply_rain()

func _apply_rain() -> void:
	if _rain == null:
		return
	var a := float(cur[2])
	_shelter_fade = lerpf(_shelter_fade, 0.0 if sheltered else 1.0, 0.6)
	var shown := a * _shelter_fade
	var gfx := get_node_or_null("/root/BQGraphics")
	if gfx != null and int(gfx.quality) == 0:
		shown *= 0.5            # LOW (battery saver): half the rain drops
	_rain.visible = shown > 0.01
	_rain_mat.set_shader_parameter("amount", shown)
	_rain_mat.set_shader_parameter("wind", Vector2(1.2, 0.5) * (1.0 + float(cur[1]) * 3.0))
	if _rain_snd != null and _rain_snd.stream != null:
		var vol := a * lerpf(0.35, 1.0, _shelter_fade)
		if vol > 0.02:
			_rain_snd.volume_db = linear_to_db(vol) - 4.0
			if not _rain_snd.playing and _rain_snd.is_inside_tree():
				_rain_snd.play()
		elif _rain_snd.playing:
			_rain_snd.stop()

# ---------------------------------------------------------------- wet streets
func _collect_roads() -> void:
	if city == null or not ("_mat" in city):
		return
	for n in WET_ROAD_MATS:
		var m = city._mat.get(n)
		if m is StandardMaterial3D:
			_road.append([m, m.roughness, m.albedo_color, m.metallic_specular])

func _apply_roads() -> void:
	for r in _road:
		var m: StandardMaterial3D = r[0]
		m.roughness = lerpf(float(r[1]), 0.18, wet * 0.85)
		m.albedo_color = (r[2] as Color).lerp((r[2] as Color) * Color(0.62, 0.64, 0.68), wet)
		m.metallic_specular = lerpf(float(r[3]), 0.75, wet)

# ---------------------------------------------------------------- lightning
func strike() -> void:
	strikes += 1
	stats["strikes"] = strikes
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var origin := cam.global_position if cam != null else Vector3.ZERO
	var ang := _rng.randf() * TAU
	var dist := _rng.randf_range(450.0, 1600.0)
	var ground := origin + Vector3(cos(ang), 0, sin(ang)) * dist
	ground.y = 0.0
	_flash_dir = (ground + Vector3(0, 300, 0) - origin).normalized()
	_make_bolt(ground)
	_flash = 1.0
	_apply_flash()
	# a second flicker, like real lightning
	get_tree().create_timer(0.12).timeout.connect(func(): _flash = maxf(_flash, 0.8); _apply_flash())
	get_tree().create_timer(0.3).timeout.connect(func(): if _bolt != null: _bolt.visible = false)
	var delay := clampf(dist / 343.0, 0.6, 5.0)
	get_tree().create_timer(delay).timeout.connect(_thunder.bind(dist))

func _thunder(dist: float) -> void:
	var path: String = THUNDER[_rng.randi() % THUNDER.size()]
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.bus = _rain_snd.bus if _rain_snd != null else "Master"
	p.volume_db = lerpf(0.0, -12.0, clampf((dist - 450.0) / 1150.0, 0.0, 1.0)) - (6.0 if sheltered else 0.0)
	p.pitch_scale = _rng.randf_range(0.85, 1.05)
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)

func _apply_flash() -> void:
	if day_night == null:
		return
	var sky_mat: ShaderMaterial = day_night.sky_mat if "sky_mat" in day_night else null
	if sky_mat != null:
		sky_mat.set_shader_parameter("flash", _flash)
		sky_mat.set_shader_parameter("flash_dir", _flash_dir)
	var env: Environment = day_night.env if "env" in day_night else null
	if env != null:
		if not env.has_meta("bq_amb"):
			env.set_meta("bq_amb", env.ambient_light_energy)
		if _flash > 0.0:
			env.ambient_light_energy = float(env.get_meta("bq_amb")) + _flash * 2.2
		else:
			env.ambient_light_energy = float(env.get_meta("bq_amb"))
			env.remove_meta("bq_amb")
	if _bolt_mat != null:
		_bolt_mat.albedo_color.a = clampf(_flash * 1.4, 0.0, 1.0)

func _make_bolt(ground: Vector3) -> void:
	if _bolt == null:
		_bolt_mat = StandardMaterial3D.new()
		_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bolt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bolt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_bolt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bolt_mat.disable_fog = true
		_bolt_mat.albedo_color = Color(0.85, 0.9, 1.0, 1.0)
		_bolt = MeshInstance3D.new()
		_bolt.name = "LightningBolt"
		_bolt.material_override = _bolt_mat
		_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_bolt)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := ground + Vector3(_rng.randf_range(-60, 60), 420.0, _rng.randf_range(-60, 60))
	_branch(st, top, ground, 6.0, 0)
	_bolt.mesh = st.commit()
	_bolt.visible = true

## jagged ribbon from a to b (crossed quads so it reads from any side), with a few forks
func _branch(st: SurfaceTool, a: Vector3, b: Vector3, w: float, depth: int) -> void:
	var segs := 14 if depth == 0 else 6
	var prev := a
	for i in range(1, segs + 1):
		var f := float(i) / float(segs)
		var p := a.lerp(b, f)
		if i < segs:
			p += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 0.3), _rng.randf_range(-1, 1)) * (a.distance_to(b) / segs) * 0.55
		for side in [Vector3(w, 0, 0), Vector3(0, 0, w)]:
			st.add_vertex(prev - side); st.add_vertex(prev + side); st.add_vertex(p + side)
			st.add_vertex(prev - side); st.add_vertex(p + side); st.add_vertex(p - side)
		if depth < 1 and i > 2 and i < segs - 3 and _rng.randf() < 0.3:
			var end := p + Vector3(_rng.randf_range(-90, 90), -_rng.randf_range(60, 140), _rng.randf_range(-90, 90))
			_branch(st, p, end, w * 0.5, depth + 1)
		prev = p
