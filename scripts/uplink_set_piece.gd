extends Node3D
class_name BQUplinkSetPiece
## STORY SET PIECE "Break the Jam" (career mission 13, Jan 2027).
## The hero plants a BQ uplink mast in Central Park. It needs UPLOAD_SECONDS of upload while the hero stays
## within HOLD_RADIUS; walking away pauses it. Vortex sends three waves of gunmen from different sides (they use
## cover and flank - BQTactics). At 100 % the mast fires an EMP: a bright shock ring sweeps out over the park,
## every Vortex fighter it reaches drops, the lights blink, and the jam breaks.
## Lightweight: ~6 primitive meshes, 1 light; enemies are the normal enemy_prototype scene.

signal progress_changed(pct: float, holding: bool)
signal wave_started(n: int)
signal finished

const UPLOAD_SECONDS := 75.0
const HOLD_RADIUS := 12.0
const EMP_RADIUS := 70.0
const EMP_TIME := 1.4
## upload % at which each wave arrives, the fighters in it, and the side they come from (angle)
const WAVES := [
	{"at": 0.0, "kinds": ["city_guard", "city_guard", "street_drone"], "from": 0.0},
	{"at": 0.35, "kinds": ["elite_guard", "city_guard", "city_guard"], "from": 2.2},
	{"at": 0.7, "kinds": ["elite_guard", "elite_guard", "city_guard", "street_drone"], "from": 4.2},
]
## loaded on first use (a class_name preload would compile the enemy before the autoloads exist)
const ENEMY_SCENE_PATH := "res://scenes/enemy_prototype.tscn"

var progress := 0.0          # 0..1
var holding := false
var done := false
var emp_fired := false
var wave_index := 0
var enemies: Array[Node] = []
var tier_health := 1.0
var tier_damage := 1.0
var extra_enemies := 0

var _dish: Node3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _light: OmniLight3D
var _emp_t := -1.0

func _ready() -> void:
	_build()

func _mat(c: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.5
	m.metallic = 0.4
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

func _part(mesh: Mesh, pos: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _build() -> void:
	var steel := _mat(Color(0.2, 0.23, 0.27))
	var base := CylinderMesh.new()
	base.top_radius = 1.1
	base.bottom_radius = 1.4
	base.height = 0.5
	_part(base, Vector3(0, 0.25, 0), steel)
	var mast := CylinderMesh.new()
	mast.top_radius = 0.12
	mast.bottom_radius = 0.22
	mast.height = 4.2
	_part(mast, Vector3(0, 2.6, 0), steel)
	_dish = Node3D.new()
	_dish.position = Vector3(0, 4.6, 0)
	add_child(_dish)
	var dish := CylinderMesh.new()
	dish.top_radius = 0.9
	dish.bottom_radius = 0.15
	dish.height = 0.35
	var d := _part(dish, Vector3(0, 0, 0.2), _mat(Color(0.85, 0.88, 0.92)), _dish)
	d.rotation.x = deg_to_rad(70)
	var core := SphereMesh.new()
	core.radius = 0.16
	core.height = 0.32
	_part(core, Vector3(0, 0.25, 0.45), _mat(Color(0.2, 0.85, 1.0), 4.0), _dish)
	# signal beam into the sky: visible from anywhere in the city, brighter as the upload climbs
	var beam := CylinderMesh.new()
	beam.top_radius = 0.35
	beam.bottom_radius = 0.2
	beam.height = 120.0
	beam.radial_segments = 8
	beam.rings = 1
	_beam_mat = _mat(Color(0.25, 0.8, 1.0, 0.35), 2.0)
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam = _part(beam, Vector3(0, 64.8, 0), _beam_mat)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# hold zone ring on the ground
	var zone := TorusMesh.new()
	zone.inner_radius = HOLD_RADIUS - 0.25
	zone.outer_radius = HOLD_RADIUS
	zone.rings = 48
	zone.ring_segments = 4
	var zm := _mat(Color(0.2, 0.8, 1.0, 0.55), 1.5)
	zm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	zm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var z := _part(zone, Vector3(0, 0.08, 0), zm)
	z.scale = Vector3(1, 0.15, 1)
	z.name = "HoldZone"
	z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# EMP shock ring (hidden until the end)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.0
	ring.rings = 64
	ring.ring_segments = 6
	_ring_mat = _mat(Color(0.55, 0.95, 1.0, 0.9), 6.0)
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring = _part(ring, Vector3(0, 1.0, 0), _ring_mat)
	_ring.visible = false
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 5, 0)
	_light.light_color = Color(0.4, 0.85, 1.0)
	_light.light_energy = 1.2
	_light.omni_range = 14.0
	_light.shadow_enabled = false
	add_child(_light)

## called by the mission system each frame with the hero's position
func tick(delta: float, hero_pos: Vector3) -> void:
	if done:
		return
	_dish.rotate_y(delta * (0.6 + progress * 3.0))
	_beam_mat.albedo_color.a = 0.2 + 0.5 * progress + 0.1 * sin(Time.get_ticks_msec() * 0.006)
	if emp_fired:
		_emp_step(delta)
		return
	var flat := Vector2(hero_pos.x - global_position.x, hero_pos.z - global_position.z)
	var was := holding
	holding = flat.length() <= HOLD_RADIUS
	if holding:
		progress = minf(1.0, progress + delta / UPLOAD_SECONDS)
	while wave_index < WAVES.size() and progress >= float(WAVES[wave_index]["at"]):
		_spawn_wave(wave_index)
		wave_index += 1
	progress_changed.emit(progress, holding)
	if was != holding and not holding:
		_sfx("ui_error")
	if progress >= 1.0:
		_fire_emp()

func _spawn_wave(n: int) -> void:
	var w: Dictionary = WAVES[n]
	var kinds: Array = Array(w["kinds"]).duplicate()
	if n == WAVES.size() - 1:
		for x in extra_enemies:
			kinds.append("elite_guard" if x % 2 == 0 else "city_guard")
	var from := float(w["from"])
	for i in kinds.size():
		var e := (load(ENEMY_SCENE_PATH) as PackedScene).instantiate()
		e.set("enemy_type", String(kinds[i]))
		e.set_meta("tier_health", tier_health)
		e.set_meta("tier_damage", tier_damage)
		e.name = "UplinkWave%d_%d" % [n + 1, i]
		var a := from + (float(i) - (kinds.size() - 1) * 0.5) * 0.28
		var p := global_position + Vector3(sin(a), 0, cos(a)) * 22.0
		p.y = global_position.y + 0.9
		get_parent().add_child(e)
		e.global_position = p
		if "origin" in e:
			e.origin = p
		enemies.append(e)
	wave_started.emit(n + 1)
	_sfx("electric_zap")

func alive_enemies() -> int:
	var c := 0
	for e in enemies:
		if is_instance_valid(e) and not bool(e.get("defeated_state")):
			c += 1
	return c

func _fire_emp() -> void:
	emp_fired = true
	_emp_t = 0.0
	_ring.visible = true
	_light.light_energy = 16.0
	_light.omni_range = 40.0
	_sfx("sci_explosion")
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		gs.notification_requested.emit("EMP PULSE", "The jam is broken. Every Vortex fighter in the park just went dark!")

func _emp_step(delta: float) -> void:
	_emp_t += delta
	var k := clampf(_emp_t / EMP_TIME, 0.0, 1.0)
	var r := maxf(0.5, EMP_RADIUS * (1.0 - pow(1.0 - k, 3.0)))
	_ring.scale = Vector3(r, 1.0 + 4.0 * (1.0 - k), r)
	_ring_mat.albedo_color.a = 0.9 * (1.0 - k)
	_light.light_energy = lerpf(16.0, 1.2, k)
	# the shock front knocks out every Vortex fighter it passes
	for e in enemies:
		if is_instance_valid(e) and not bool(e.get("defeated_state")):
			var fd := Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length()
			if fd <= r and e.has_method("take_damage"):
				e.take_damage(1000000)
	if k >= 1.0:
		_ring.visible = false
		done = true
		finished.emit()

func cleanup() -> void:
	for e in enemies:
		if is_instance_valid(e) and not bool(e.get("defeated_state")):
			e.queue_free()
	enemies.clear()

func _sfx(ev: String) -> void:
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null and sfx.has_method("play"):
		sfx.call("play", ev, global_position)
