extends Node
## BQGraphics (autoload): one place that sets how good Landly City looks on each device.
##
## Renderers (project.godot):  PC = Forward+,  phones = Mobile (Vulkan),  web = Compatibility.
## Phones without Vulkan drop to Compatibility automatically (rendering_device/fallback_to_opengl3).
## Settings > Graphics quality:
##   LOW    battery saver. Restarts on the Compatibility renderer (user://bq_render_override.cfg),
##          small shadows, no screen effects — runs on older/cheaper phones.
##   MEDIUM default on phones: Mobile renderer, filmic colour, glow, 2-split sun shadows, reflection probes indoors.
##   HIGH   default on PC: + ambient occlusion, indirect light bounce, screen reflections, soft shadows,
##          light volumetric haze, 4-split sun shadows, shadowed ceiling lights in interiors.
## Every WorldEnvironment, DirectionalLight3D and interior added to any scene is tuned as it appears,
## so city, homes, interiors, showcases and menus all follow the same setting.

const SETTINGS_PATH := "user://bq_sqwad_settings.cfg"
const OVERRIDE_PATH := "user://bq_render_override.cfg"
const QUALITY_LOW := 0
const QUALITY_MEDIUM := 1
const QUALITY_HIGH := 2

var quality := QUALITY_MEDIUM
var method := "gl_compatibility"

func _ready() -> void:
	method = str(RenderingServer.get_current_rendering_method())
	_auto_pick_first_run()
	quality = saved_quality()
	get_tree().node_added.connect(_on_node_added)

static func saved_quality() -> int:
	var cfg := ConfigFile.new()
	var fallback := QUALITY_MEDIUM if (OS.has_feature("mobile") or OS.has_feature("web")) else QUALITY_HIGH
	if cfg.load(SETTINGS_PATH) != OK:
		return fallback
	return clampi(int(cfg.get_value("display", "quality", fallback)), 0, 2)

## First launch on a phone (no saved setting yet): weak phones (4 GB RAM or less, 4 CPU cores or fewer)
## start on LOW so the game does not hang; the Compatibility renderer takes over from the next launch.
## Phones that lack Vulkan are already on Compatibility (fallback_to_opengl3) and also start on LOW.
var auto_low := false
func _auto_pick_first_run() -> void:
	if not OS.has_feature("mobile"):
		return
	var cfg := ConfigFile.new()
	var had := cfg.load(SETTINGS_PATH) == OK
	if had and cfg.has_section_key("display", "quality"):
		return
	if not weak_device(method):
		return
	cfg.set_value("display", "quality", QUALITY_LOW)
	cfg.save(SETTINGS_PATH)
	_write_override(true)
	auto_low = true

## Entry-level Android GPUs that struggle with the Vulkan Mobile renderer in a 3D open world
## (Mali-G52/G57/G51/T-series, Adreno 3xx-5xx and 610/612/613/619, PowerVR GE/GM): start on LOW.
const WEAK_GPUS := ["mali-g31", "mali-g51", "mali-g52", "mali-g57", "mali-t", "mali-4", "adreno (tm) 3", "adreno (tm) 4",
	"adreno (tm) 5", "adreno (tm) 610", "adreno (tm) 612", "adreno (tm) 613", "adreno (tm) 619", "powervr", "ge8", "img bxm"]
static func weak_gpu(adapter: String) -> bool:
	var a := adapter.to_lower()
	for w in WEAK_GPUS:
		if a.contains(w):
			return true
	return false

static func weak_device(render_method: String) -> bool:
	if render_method == "gl_compatibility":
		return true
	if weak_gpu(RenderingServer.get_video_adapter_name()):
		return true
	var mem := int(OS.get_memory_info().get("physical", -1))
	if mem > 0 and mem < int(4.5 * 1024.0 * 1024.0 * 1024.0):
		return true
	return OS.get_processor_count() > 0 and OS.get_processor_count() <= 4

## LOW draws the city to ~65 % of the normal distance (buildings 310 m instead of 480 m; the far
## skyline boxes take over sooner). Used by BQCity and BQHorizon when they build.
func view_scale() -> float:
	return 0.65 if quality == QUALITY_LOW else 1.0

## Sun/moon shadows allowed right now (LOW: never; the perf guard may also have cut them).
func shadows_allowed() -> bool:
	if quality == QUALITY_LOW:
		return false
	var guard := get_node_or_null("/root/BQPerfGuard")
	return guard == null or not bool(guard.get("shadows_cut"))

func _write_override(compat: bool) -> void:
	if compat:
		var f := FileAccess.open(OVERRIDE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string('[rendering]\n\nrenderer/rendering_method="gl_compatibility"\nrenderer/rendering_method.mobile="gl_compatibility"\n')
	elif FileAccess.file_exists(OVERRIDE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OVERRIDE_PATH))

func is_compat() -> bool:
	return method == "gl_compatibility" or method == "dummy"

func is_forward_plus() -> bool:
	return method == "forward_plus"

## Called by Settings when the player picks a level. Returns true when a restart is needed
## (LOW switches to the Compatibility renderer, MEDIUM/HIGH back to the Vulkan renderers).
func set_quality(level: int) -> bool:
	quality = clampi(level, 0, 2)
	var want_compat := quality == QUALITY_LOW
	_write_override(want_compat)
	refresh_scene()
	if OS.has_feature("web"):
		return false
	var running_compat := method == "gl_compatibility"
	return want_compat != running_compat and method != "dummy"

func refresh_scene() -> void:
	if not is_inside_tree():
		return
	for n in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		tune_environment((n as WorldEnvironment).environment)
	for n in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		tune_sun(n as DirectionalLight3D)

func _on_node_added(n: Node) -> void:
	if n is MeshInstance3D:
		_queue_detail(n as MeshInstance3D)
		return
	if n is WorldEnvironment or n is DirectionalLight3D:
		_tune_later.call_deferred(n)

func _tune_later(n: Node) -> void:
	if not is_instance_valid(n):
		return
	if n is WorldEnvironment:
		tune_environment((n as WorldEnvironment).environment)
	elif n is DirectionalLight3D:
		tune_sun(n as DirectionalLight3D)

## Colour + screen effects. Safe to call again after BQDayNight changes exposure/fog.
func tune_environment(env: Environment) -> void:
	if env == null:
		return
	var hi := quality == QUALITY_HIGH
	var med_up := quality >= QUALITY_MEDIUM
	# filmic colour on every renderer: ACES keeps bright sky/white walls from clipping; a touch more
	# contrast and colour gives the city the punchy "photo" look of the Landly reference pictures
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	if method == "mobile":
		# the phone renderer stores light only up to 2.0: a white point of 6 made whites grey and rooms dim
		env.tonemap_white = 2.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.08 if med_up else 1.04
	env.adjustment_saturation = 1.12 if med_up else 1.06
	env.glow_enabled = med_up or not is_compat()
	env.glow_normalized = true
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# Forward+ only effects (the Mobile renderer ignores them anyway; skip to save work)
	var fp := is_forward_plus()
	env.ssao_enabled = fp and med_up
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	env.ssil_enabled = fp and hi
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.7
	env.ssr_enabled = fp and hi
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.5
	env.ssr_depth_tolerance = 0.3
	env.volumetric_fog_enabled = fp and hi
	if env.volumetric_fog_enabled:
		env.volumetric_fog_density = 0.0035
		env.volumetric_fog_albedo = Color(0.92, 0.88, 0.84)
		env.volumetric_fog_length = 120.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_ambient_inject = 0.25
		env.volumetric_fog_sky_affect = 0.05
		env.volumetric_fog_temporal_reprojection_enabled = true

## Sun/moon shadows: splits, distance, softness and bias per quality.
func tune_sun(sun: DirectionalLight3D) -> void:
	if sun == null or not sun.shadow_enabled and sun.name != "Sun":
		return
	if quality == QUALITY_LOW:
		sun.shadow_enabled = false     # LOW: no sun shadows at all (the biggest single saving on cheap GPUs)
	match quality:
		QUALITY_LOW:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_max_distance = 45.0
			sun.shadow_blur = 1.0
		QUALITY_MEDIUM:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			sun.directional_shadow_max_distance = 80.0
			sun.directional_shadow_split_1 = 0.18
			sun.shadow_blur = 1.2
		_:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			sun.directional_shadow_max_distance = 140.0
			sun.directional_shadow_split_1 = 0.07
			sun.directional_shadow_split_2 = 0.18
			sun.directional_shadow_split_3 = 0.42
			sun.directional_shadow_blend_splits = true
			sun.shadow_blur = 1.0
	# soft, sun-sized penumbra (Forward+ only; elsewhere it is ignored)
	sun.light_angular_distance = 0.6 if (quality == QUALITY_HIGH and is_forward_plus()) else 0.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.shadow_opacity = 1.0
	sun.directional_shadow_fade_start = 0.85

## Interiors: a reflection probe so floors, glass and metal pick up the room, and on HIGH the
## two lights nearest the room centre cast real shadows. Called when any room / home is built.
func tune_interior(room: Node3D, size: Vector3) -> void:
	if room == null or quality == QUALITY_LOW:
		return
	if room.get_node_or_null("BQRoomProbe") == null:
		var probe := ReflectionProbe.new()
		probe.name = "BQRoomProbe"
		probe.size = Vector3(maxf(size.x, 2.0), maxf(size.y, 2.0), maxf(size.z, 2.0)) + Vector3(0.6, 0.6, 0.6)
		probe.position = Vector3(0, size.y * 0.5, 0)
		probe.box_projection = true
		probe.interior = true
		probe.enable_shadows = false
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
		probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
		if method == "mobile":
			# the phone renderer lights each mesh with at most 8 lamps, so big walls and floors only
			# catch a few of the ceiling lights: give the room a warm neutral fill so walls keep their colour
			probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
			probe.ambient_color = Color(1.0, 0.95, 0.88)
			probe.ambient_color_energy = 0.6
		probe.max_distance = maxf(size.x, size.z) + 4.0
		probe.mesh_lod_threshold = 4.0
		room.add_child(probe)
	if quality == QUALITY_HIGH and not is_compat():
		var lights: Array = room.find_children("*", "OmniLight3D", true, false)
		lights.sort_custom(func(a, b): return (a as Node3D).position.length_squared() < (b as Node3D).position.length_squared())
		for i in mini(2, lights.size()):
			var l := lights[i] as OmniLight3D
			l.shadow_enabled = true
			l.shadow_bias = 0.08
			l.shadow_blur = 1.5

## Same as tune_interior for rooms whose size is not stored (homes, offices, the club):
## the probe box is fitted around the room's meshes.
func tune_interior_auto(room: Node3D) -> void:
	if room == null or quality == QUALITY_LOW or not room.is_inside_tree():
		return
	var box := AABB()
	var first := true
	for m in room.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		var b := mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		return
	box.size = box.size.min(Vector3(90, 30, 90))
	var size := box.size
	tune_interior(room, size)
	var probe := room.get_node_or_null("BQRoomProbe") as ReflectionProbe
	if probe != null:
		probe.global_position = box.get_center()
		probe.size = size + Vector3(0.6, 0.6, 0.6)

# ------------------------------------------------------------------ surface detail
## Report step 3 (normal/roughness maps): every flat, untextured surface in the city and interiors
## (concrete, asphalt, plaster, painted walls, furniture) gets a tiling bump + roughness grain so light
## catches it like a real surface instead of flat plastic. Two shared generated textures, object-space
## triplanar mapping (no UVs needed, does not slide on moving cars). Skipped on LOW.
var _detail_queue: Array = []   # untyped: queued meshes may be freed before their turn
var _done_mats := {}
var _tex := {}
const DETAIL_PER_FRAME := 250

func _noise_tex(kind: String) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = 27
	var t := NoiseTexture2D.new()
	var px := 256 if OS.has_feature("mobile") else 512
	t.width = px
	t.height = px
	t.seamless = true
	t.noise = n
	match kind:
		"grain_n":        # concrete / asphalt / pavers grain
			n.frequency = 0.09
			n.fractal_octaves = 4
			t.as_normal_map = true
			t.bump_strength = 6.0
		"soft_n":         # plaster, paint, polished floors: gentle waviness
			n.frequency = 0.025
			n.fractal_octaves = 3
			t.as_normal_map = true
			t.bump_strength = 3.0
		"rough":          # roughness variation (scuffs, wear)
			n.frequency = 0.02
			n.fractal_octaves = 5
			t.color_ramp = Gradient.new()
			t.color_ramp.set_color(0, Color(0.72, 0.72, 0.72))
			t.color_ramp.set_color(1, Color(1, 1, 1))
	_tex[kind] = t
	return t

func _process(_d: float) -> void:
	if _detail_queue.is_empty():
		return
	var n := 0
	var t_end := Time.get_ticks_usec() + 2500   # anti-hang: at most 2.5 ms per frame
	while not _detail_queue.is_empty() and n < DETAIL_PER_FRAME and Time.get_ticks_usec() < t_end:
		var mi = _detail_queue.pop_back()
		n += 1
		if is_instance_valid(mi):
			_detail_mesh(mi as MeshInstance3D)

func _queue_detail(mi: MeshInstance3D) -> void:
	if quality == QUALITY_LOW:
		return
	_detail_queue.append(mi)

func _detail_mesh(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	if mi.get_node_or_null(mi.skeleton) is Skeleton3D:
		_people_mesh(mi)
		return
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s) as StandardMaterial3D
		if m != null:
			add_detail(m)

## Adds bump + roughness grain to one material (once). Leaves textured, glass, glowing and
## unshaded materials alone.
func add_detail(m: StandardMaterial3D) -> void:
	var id := m.get_instance_id()
	if _done_mats.has(id):
		return
	_done_mats[id] = true
	if m.albedo_texture != null or m.normal_enabled or m.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
		return
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.albedo_color.a < 0.99:
		return
	if m.emission_enabled and m.emission_energy_multiplier > 0.5:
		return
	if m.metallic >= 0.4 and m.roughness <= 0.45:
		# car paint / lacquered metal: a glossy clear coat on top instead of grain (report step 6)
		if m.metallic < 0.9:
			m.clearcoat_enabled = true
			m.clearcoat = 0.7
			m.clearcoat_roughness = 0.12
		return
	var gritty := m.roughness >= 0.7
	m.normal_enabled = true
	m.normal_texture = _noise_tex("grain_n" if gritty else "soft_n")
	m.normal_scale = 0.55 if gritty else 0.18
	m.roughness_texture = _noise_tex("rough")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3.ONE * (0.6 if gritty else 0.25)

## People (heroes, citizens, guards, enemies): soft rim light so they stand out from the street and read as
## rounded bodies (their colours and faces are not changed). Skinned meshes skip the triplanar grain
## (it would slide over moving limbs).
func _people_mesh(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s) as StandardMaterial3D
		if m == null:
			continue
		var id := m.get_instance_id()
		if _done_mats.has(id):
			continue
		_done_mats[id] = true
		if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
			continue
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.6
