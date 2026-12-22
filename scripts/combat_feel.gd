extends Node
## BQCombatFeel (autoload): the fighting aura — the game feels heavy and cinematic.
##   • hit-stop: a tiny freeze when a strong hit lands
##   • camera shake on heavy hits, ultimates and kills
##   • SLOW MOTION on the last enemy of a fight, every boss kill, every ultimate and a close dodge
##   • kill-cam: during slow motion the camera pushes in (FOV) and the screen edges darken
## In an online room time never slows (that would desync friends): you get the push-in,
## darkened edges and shake only.
## Headless test runs keep it off unless a test turns it on (enabled = true).

signal slow_motion_started(reason: String)

var enabled := DisplayServer.get_name() != "headless"
var slow_active := false
var last_reason := ""
var _restore_at := 0.0           # real-time msec when time_scale returns to 1
var _target_scale := 1.0
var _shake_time := 0.0
var _shake_strength := 0.0
var _cam: Camera3D
var _cam_fov := -1.0
var _fov_push := 0.0
var _vignette: ColorRect
var _layer: CanvasLayer

const ULTIMATES := ["Command Shockwave", "Thunder Storm", "Star Nova", "Tech Overdrive", "Starfall Landing", "Electric Surge"]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000   # after the camera/scope scripts each frame
	get_tree().node_added.connect(_on_node_added)
	var es := get_node_or_null("/root/BQEnemySystem")
	if es != null and es.has_signal("enemy_defeated"):
		es.enemy_defeated.connect(_on_enemy_defeated)
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float amount = 0.0;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
void fragment() {
	vec2 d = UV - vec2(0.5);
	float v = smoothstep(0.25, 0.75, length(d) * 1.25);
	COLOR = vec4(tint.rgb, v * amount);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_vignette.material = m
	_vignette.visible = false
	_layer.add_child(_vignette)

func _on_node_added(n: Node) -> void:
	if n.has_signal("ability_used") and n.has_method("use_ultimate"):
		if not n.ability_used.is_connected(_on_ability):
			n.ability_used.connect(_on_ability)
	if n is BQPlayer:
		if not n.dashed.is_connected(_on_dash.bind(n)):
			n.dashed.connect(_on_dash.bind(n))

func _online() -> bool:
	var o := get_node_or_null("/root/BQOnline")
	return o != null and bool(o.get("in_room"))

# ------------------------------------------------------------------ public API
## Freeze the action for `seconds` of real time (impact frames).
func hit_stop(seconds: float) -> void:
	if not enabled or _online() or slow_active:
		return
	Engine.time_scale = 0.05
	_target_scale = 0.05
	_restore_at = Time.get_ticks_msec() + seconds * 1000.0

func shake(strength: float, seconds: float) -> void:
	if not enabled:
		return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_time = maxf(_shake_time, seconds)

## Slow motion: time runs at `scale` for `seconds` of real time, camera pushes in, edges darken.
func slow_motion(scale: float, seconds: float, reason := "") -> void:
	if not enabled:
		return
	last_reason = reason
	slow_active = true
	slow_motion_started.emit(reason)
	if not _online():
		Engine.time_scale = scale
		_target_scale = scale
	_restore_at = Time.get_ticks_msec() + seconds * 1000.0
	_fov_push = 9.0
	_vignette.visible = true

# ------------------------------------------------------------------ hooks
## Called by enemy_prototype.take_damage.
func on_enemy_hit(enemy: Node, amount: int) -> void:
	if amount >= 25:
		hit_stop(0.07)
		shake(0.12, 0.18)
	elif amount >= 10:
		hit_stop(0.035)
		shake(0.05, 0.1)

func _on_enemy_defeated(enemy: Node) -> void:
	if not enabled or enemy == null:
		return
	var boss := BQStr.of(enemy.get("enemy_type")) == "boss"
	var others := 0
	var es := get_node_or_null("/root/BQEnemySystem")
	if es != null and enemy is Node3D:
		for e in es.active_enemies:
			if is_instance_valid(e) and e != enemy and e is Node3D and (e as Node3D).global_position.distance_to((enemy as Node3D).global_position) < 30.0:
				others += 1
	if boss:
		slow_motion(0.2, 1.6, "boss down")
		shake(0.3, 0.5)
	elif others == 0:
		slow_motion(0.25, 1.1, "last enemy")
		shake(0.18, 0.35)
	else:
		hit_stop(0.09)
		shake(0.15, 0.25)

func _on_ability(ability_name: String) -> void:
	if ability_name in ULTIMATES:
		slow_motion(0.35, 0.9, "ultimate")
		shake(0.25, 0.6)

func _on_dash(p: Node) -> void:
	if not (p is Node3D):
		return
	var es := get_node_or_null("/root/BQEnemySystem")
	if es == null:
		return
	for e in es.active_enemies:
		if is_instance_valid(e) and e is Node3D and (e as Node3D).global_position.distance_to((p as Node3D).global_position) < 3.2:
			slow_motion(0.4, 0.5, "close dodge")
			return

# ------------------------------------------------------------------ per frame (real time)
func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.01)
	var now := Time.get_ticks_msec()
	if _restore_at > 0.0 and now >= _restore_at:
		_restore_at = 0.0
		slow_active = false
		_target_scale = 1.0
	# ease time back to normal so it never snaps
	if _target_scale >= 1.0 and Engine.time_scale < 1.0:
		Engine.time_scale = minf(1.0, Engine.time_scale + real_dt * 4.0)
	var cam := get_viewport().get_camera_3d()
	if cam != _cam:
		_release_cam()
		_cam = cam
	if _cam == null:
		return
	# kill-cam push-in + vignette (fov only touched while pushing; restored exactly after)
	# relative: undo last frame's push, then apply this frame's (works with the sniper scope,
	# which writes fov every frame, and with cameras nobody else touches)
	var want_push := 9.0 if slow_active else 0.0
	_fov_push = move_toward(_fov_push, want_push, real_dt * (40.0 if slow_active else 18.0))
	var base := _cam.fov
	if is_equal_approx(_cam.fov, _fov_written):
		base += _fov_applied          # nobody touched it since our last write
	_cam.fov = base - _fov_push
	_fov_applied = _fov_push
	_fov_written = _cam.fov
	var amt := clampf(_fov_push / 9.0, 0.0, 1.0) * 0.65
	(_vignette.material as ShaderMaterial).set_shader_parameter("amount", amt)
	_vignette.visible = amt > 0.01
	# shake: additive, so the player's own shoulder offset is kept
	var off := Vector2.ZERO
	if _shake_time > 0.0:
		_shake_time -= real_dt
		var s := _shake_strength * clampf(_shake_time / 0.3, 0.0, 1.0)
		off = Vector2(randf_range(-s, s), randf_range(-s, s))
		if _shake_time <= 0.0:
			_shake_strength = 0.0
			off = Vector2.ZERO
	_cam.h_offset += off.x - _applied.x
	_cam.v_offset += off.y - _applied.y
	_applied = off

var _applied := Vector2.ZERO
var _fov_applied := 0.0
var _fov_written := -1.0

func _release_cam() -> void:
	if is_instance_valid(_cam):
		_cam.h_offset -= _applied.x
		_cam.v_offset -= _applied.y
		if is_equal_approx(_cam.fov, _fov_written):
			_cam.fov += _fov_applied
	_applied = Vector2.ZERO
	_fov_applied = 0.0
	_cam_fov = -1.0
	_fov_push = 0.0
