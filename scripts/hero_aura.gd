extends Node
class_name BQHeroAura
## HERO AURA — how each hero carries themselves. Not a power: presence.
##   • ARRIVAL: every hero makes an entrance when they enter Landly City or you switch to them.
##       Ziking    — black car rolls in, he steps out, draws his sword, commands the street
##       EP        — drops out of the sky, lands hard, electricity crackles, speed stance
##       Goodshina — lightning strikes, she appears in the flash, storm in her hands
##       Star      — flies in from the skyline, lands with a burst of starlight
##       Ella      — her helicopter arrival already lives in ella_entourage.gd; she gets the title card
##     Low cinematic camera, black letterbox bars, name + title card. Any key / tap skips.
##   • SIGNATURE MOMENT: stand still for a few seconds and the hero does their own move
##     (Ziking rallies, EP shakes out his speed, Goodshina charges up, Star powers up, Ella strikes a pose).
## Added to the player by main.gd. Headless test runs don't auto-play (tests call play_arrival()).

signal arrival_finished(hero_id: String)

const TITLES := {
	"ziking": ["ZIKING", "THE COMMANDER"],
	"ep": ["EP", "THE SPEEDSTER"],
	"goodshina": ["GOODSHINA", "QUEEN OF THE STORM"],
	"star": ["STAR", "THE SHOOTING STAR"],
	"ella": ["ELLA", "TECH GENIUS • CEO"],
}
const SIGNATURE := {
	"ziking": ["rally", "command_wave"],
	"ep": ["speed_burst", "victory"],
	"goodshina": ["electric_strike", "victory"],
	"star": ["energy_burst", "victory"],
	"ella": ["idle_confident", "salute"],
}
const ARRIVAL_SECONDS := 4.6
static var auto_play := DisplayServer.get_name() != "headless"

var player: CharacterBody3D
var hero_id := ""
var arriving := false
var stage := ""                 # current step of the arrival (tests read it)
var arrivals_played := 0
var signatures_played := 0
var _t := 0.0
var _cam: Camera3D
var _prev_cam: Camera3D
var _props: Array[Node] = []
var _ui: CanvasLayer
var _bars: Array[ColorRect] = []
var _title: Label
var _sub: Label
var _events: Array = []          # [time, callable] for this arrival
var _car: Node3D
var _ground := Vector3.ZERO
var _fwd := Vector3.FORWARD
var _idle := 0.0
var _move_tw: Tween
var _last_pos := Vector3.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = get_parent() as CharacterBody3D
	var cs := player.get_node_or_null("CharacterSystem") if player != null else null
	if cs != null:
		hero_id = String(cs.get_active_character().get("id", "ziking"))
		cs.character_changed.connect(_on_character_changed)
	if auto_play:
		_start_when_clear.call_deferred()

func _start_when_clear() -> void:
	# let the first-visit city flyover finish first
	var fly := get_tree().current_scene.find_child("*Flyover*", true, false) if get_tree().current_scene != null else null
	if fly != null and fly.has_signal("finished") and bool(fly.get("running")):
		await fly.finished
	await get_tree().create_timer(0.4).timeout
	play_arrival()

func _on_character_changed(character: Dictionary) -> void:
	var id := String(character.get("id", ""))
	if id == hero_id:
		return
	hero_id = id
	if auto_play and not arriving:
		play_arrival.call_deferred()

func _pres() -> Node:
	return player.get_node_or_null("CharacterPresentation") if player != null else null

func _anim(action: String, hold := -1.0) -> void:
	var p := _pres()
	if p != null and p.has_method("play_action_animation"):
		p.play_action_animation(action, hold)

func _model() -> Node3D:
	var p := _pres()
	return p.get("visual_root") as Node3D if p != null else null

# ------------------------------------------------------------------ arrival
func play_arrival() -> void:
	if player == null or arriving or not player.is_inside_tree():
		return
	arriving = true
	arrivals_played += 1
	_t = 0.0
	_events.clear()
	_ground = player.global_position
	_fwd = -player.global_transform.basis.z
	_fwd.y = 0.0
	_fwd = _fwd.normalized() if _fwd.length() > 0.1 else Vector3.FORWARD
	player.velocity = Vector3.ZERO
	player.set_physics_process(false)
	player.set_process_unhandled_input(false)
	_prev_cam = get_viewport().get_camera_3d()
	_cam = Camera3D.new()
	_cam.name = "AuraCamera"
	_cam.fov = 50.0
	get_tree().current_scene.add_child(_cam)
	_props.append(_cam)
	_cam.make_current()
	_hide_hud(true)
	_build_ui()
	match hero_id:
		"ziking": _plan_ziking()
		"ep": _plan_ep()
		"goodshina": _plan_goodshina()
		"star": _plan_star()
		_: _plan_ella()
	_events.append([2.2, _show_title])
	_events.sort_custom(func(a, b): return a[0] < b[0])
	_place_cam(0.0)

func _plan_ziking() -> void:
	stage = "car_arriving"
	_set_hero_visible(false)
	_car = _make_car()
	get_tree().current_scene.add_child(_car)
	_props.append(_car)
	var side := _fwd.cross(Vector3.UP).normalized()
	_car.global_position = _ground - _fwd * 22.0 + side * 1.8
	_car.look_at(_car.global_position + _fwd, Vector3.UP)
	var stop := _ground + side * 1.8 + _fwd * 0.6
	var tw := _car.create_tween()
	tw.tween_property(_car, "global_position", stop, 1.4).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_events.append([1.45, func():
		stage = "steps_out"
		_set_hero_visible(true)
		_sfx("door")])
	_events.append([1.75, func():
		stage = "ready"
		_anim("sword_draw")])
	_events.append([3.0, func(): _anim("command_wave")])

func _plan_ep() -> void:
	stage = "dropping"
	player.global_position = _ground + Vector3.UP * 16.0
	_anim("jump", 1.0)
	var tw := player.create_tween()
	_move_tw = tw
	tw.tween_property(player, "global_position", _ground, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_events.append([0.78, func():
		stage = "landed"
		_impact_ring(Color(0.4, 0.8, 1.0))
		_shake(0.35)
		_sfx("land")])
	_events.append([1.0, func():
		stage = "ready"
		_anim("electric_surge")])
	_events.append([2.9, func(): _anim("speed_burst")])

func _plan_goodshina() -> void:
	stage = "storm_gathers"
	_set_hero_visible(false)
	_events.append([0.7, func():
		stage = "lightning"
		_lightning(_ground)
		_flash(Color(0.75, 0.85, 1.0))
		_set_hero_visible(true)
		_anim("teleport")
		_shake(0.3)
		_sfx("thunder")])
	_events.append([1.9, func():
		stage = "ready"
		_anim("electric_strike")])

func _plan_star() -> void:
	stage = "flying_in"
	var side := _fwd.cross(Vector3.UP).normalized()
	var from := _ground - _fwd * 26.0 + side * 10.0 + Vector3.UP * 11.0
	player.global_position = from
	player.look_at(Vector3(_ground.x, from.y, _ground.z), Vector3.UP)
	_anim("fly_forward", 1.7)
	var tw := player.create_tween()
	_move_tw = tw
	tw.tween_property(player, "global_position", _ground, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_events.append([1.65, func():
		stage = "landed"
		player.rotation.y = atan2(-_fwd.x, -_fwd.z)
		_impact_ring(Color(1.0, 0.85, 0.35))
		_shake(0.2)
		_sfx("land")])
	_events.append([1.8, func():
		stage = "ready"
		_anim("energy_burst")])

func _plan_ella() -> void:
	# Ella's helicopter + rope arrival is ella_entourage.gd; here she owns the moment once she's down.
	stage = "ready"
	_anim("idle_confident", 2.0)
	_events.append([2.2, func(): _anim("salute")])

func _process(delta: float) -> void:
	if arriving:
		var real_dt := delta / maxf(Engine.time_scale, 0.01)
		_t += real_dt
		while not _events.is_empty() and _t >= float(_events[0][0]):
			var ev = _events.pop_front()
			(ev[1] as Callable).call()
		_place_cam(_t)
		var bar_h := clampf(_t / 0.4, 0.0, 1.0) * 70.0
		if _t > ARRIVAL_SECONDS - 0.4:
			bar_h = clampf((ARRIVAL_SECONDS - _t) / 0.4, 0.0, 1.0) * 70.0
		if _bars.size() == 2:
			_bars[0].size.y = bar_h
			_bars[1].size.y = bar_h
			_bars[1].position.y = _bars[1].get_viewport_rect().size.y - bar_h
		if _t >= ARRIVAL_SECONDS:
			finish_arrival()
		return
	# signature moment after standing still
	if player == null or not player.is_physics_processing():
		return
	var moved := player.global_position.distance_to(_last_pos) > 0.05
	_last_pos = player.global_position
	_idle = 0.0 if moved else _idle + delta
	if _idle > 7.0:
		_idle = -6.0
		play_signature()

func play_signature() -> void:
	signatures_played += 1
	var list: Array = SIGNATURE.get(hero_id, ["victory"])
	_anim(String(list[signatures_played % list.size()]))

func _place_cam(t: float) -> void:
	if _cam == null:
		return
	var side := _fwd.cross(Vector3.UP).normalized()
	var focus := player.global_position + Vector3.UP * 1.2
	if hero_id == "ziking" and t < 1.45 and is_instance_valid(_car):
		focus = _car.global_position + Vector3.UP * 0.8
	# low hero angle in front, slow orbit + push in
	var a := lerpf(-0.55, 0.45, clampf(t / ARRIVAL_SECONDS, 0.0, 1.0))
	var dist := lerpf(6.0, 3.3, clampf(t / ARRIVAL_SECONDS, 0.0, 1.0))
	var dir := (-_fwd * cos(a) + side * sin(a)).normalized()   # models face +Z: this is their front
	_cam.global_position = _ground + dir * dist + Vector3.UP * 0.7
	if _cam.global_position.distance_to(focus) > 0.1:
		_cam.look_at(focus, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if not arriving or _t < 0.5:
		return
	if (event is InputEventKey and event.pressed) or (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		finish_arrival()

func finish_arrival() -> void:
	if not arriving:
		return
	arriving = false
	stage = "done"
	_events.clear()
	if _move_tw != null and _move_tw.is_valid():
		_move_tw.kill()
	player.global_position = _ground
	_set_hero_visible(true)
	player.set_physics_process(true)
	player.set_process_unhandled_input(true)
	if is_instance_valid(_prev_cam):
		_prev_cam.make_current()
	for p in _props:
		if is_instance_valid(p):
			p.queue_free()
	_props.clear()
	_hide_hud(false)
	if is_instance_valid(_ui):
		_ui.queue_free()
	_bars.clear()
	_last_pos = player.global_position
	_idle = 0.0
	arrival_finished.emit(hero_id)

# ------------------------------------------------------------------ pieces
var _hidden_layers: Array = []
## Clean cinematic frame: every game HUD layer is hidden during the entrance and comes back after.
func _hide_hud(on: bool) -> void:
	if on:
		_hidden_layers.clear()
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if n == _ui or not (n as CanvasLayer).visible or n.name == "WalletFX":
				continue
			if n.get_parent() == get_tree().root and n.name == "BQCombatFeel":
				continue
			(n as CanvasLayer).visible = false
			_hidden_layers.append(n)
	else:
		for n in _hidden_layers:
			if is_instance_valid(n):
				(n as CanvasLayer).visible = true
		_hidden_layers.clear()

func _set_hero_visible(on: bool) -> void:
	var m := _model()
	if m != null:
		m.visible = on

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 60
	add_child(_ui)
	for i in 2:
		var r := ColorRect.new()
		r.color = Color.BLACK
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.anchor_right = 1.0
		r.size = Vector2(4000, 0)
		_ui.add_child(r)
		_bars.append(r)
	var t: Array = TITLES.get(hero_id, [hero_id.to_upper(), ""])
	_title = _label(String(t[0]), 78, Color.WHITE)
	_sub = _label(String(t[1]), 26, Color(1.0, 0.84, 0.35))
	_title.modulate.a = 0.0
	_sub.modulate.a = 0.0
	var skip := _label("TAP TO SKIP", 14, Color(1, 1, 1, 0.6))
	skip.anchor_left = 1.0
	skip.anchor_right = 1.0
	skip.anchor_top = 1.0
	skip.anchor_bottom = 1.0
	skip.offset_left = -170
	skip.offset_top = -50
	skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(l)
	return l

func _show_title() -> void:
	var vs := _ui.get_viewport().get_visible_rect().size
	_title.position = Vector2(70, vs.y - 230)
	_sub.position = Vector2(76, vs.y - 140)
	_title.position.x -= 60
	var tw := _title.create_tween().set_parallel(true)
	tw.tween_property(_title, "modulate:a", 1.0, 0.25)
	tw.tween_property(_title, "position:x", 70.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_sub, "modulate:a", 1.0, 0.3).set_delay(0.25)

const CAR_MODEL := "res://assets/world/landly_city/models/ella_fleet/executive_sedan.glb"

func _make_car() -> Node3D:
	if ResourceLoader.exists(CAR_MODEL):
		var ps := load(CAR_MODEL) as PackedScene
		if ps != null:
			var holder := Node3D.new()
			holder.name = "AuraCar"
			var m := ps.instantiate() as Node3D
			m.rotation.y = CAR_YAW
			holder.add_child(m)
			var l := SpotLight3D.new()
			l.position = Vector3(0, 0.8, -2.6)
			l.spot_range = 18.0
			l.light_energy = 3.0
			holder.add_child(l)
			return holder
	return _make_box_car()

const CAR_YAW := 0.0

func _make_box_car() -> Node3D:
	var root := Node3D.new()
	root.name = "AuraCar"
	var body_m := StandardMaterial3D.new()
	body_m.albedo_color = Color(0.03, 0.03, 0.04)
	body_m.metallic = 0.9
	body_m.roughness = 0.18
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.05, 0.08, 0.12)
	glass.metallic = 0.6
	glass.roughness = 0.05
	_box(root, Vector3(2.0, 0.6, 4.6), Vector3(0, 0.55, 0), body_m)
	_box(root, Vector3(1.8, 0.5, 2.4), Vector3(0, 1.08, 0.2), glass)
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1, 1, 0.95)
	lamp.emission_enabled = true
	lamp.emission = Color(1, 0.97, 0.85)
	lamp.emission_energy_multiplier = 4.0
	for x in [-0.7, 0.7]:
		_box(root, Vector3(0.45, 0.12, 0.05), Vector3(x, 0.62, -2.31), lamp)
	var tyre := StandardMaterial3D.new()
	tyre.albedo_color = Color(0.02, 0.02, 0.02)
	for x in [-0.95, 0.95]:
		for z in [-1.45, 1.45]:
			var w := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.38
			cm.bottom_radius = 0.38
			cm.height = 0.28
			w.mesh = cm
			w.material_override = tyre
			w.rotation.z = PI * 0.5
			w.position = Vector3(x, 0.38, z)
			root.add_child(w)
	var l := SpotLight3D.new()
	l.position = Vector3(0, 0.7, -2.4)
	l.spot_range = 18.0
	l.light_energy = 3.0
	root.add_child(l)
	return root

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	parent.add_child(m)

func _impact_ring(col: Color) -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.6
	tm.outer_radius = 0.8
	ring.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 3.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = m
	get_tree().current_scene.add_child(ring)
	_props.append(ring)
	ring.global_position = _ground + Vector3.UP * 0.08
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(7, 1, 7), 0.6).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.6)

func _lightning(at: Vector3) -> void:
	var bolt := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.12
	cm.bottom_radius = 0.25
	cm.height = 40.0
	bolt.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.8, 0.9, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.6, 0.8, 1.0)
	m.emission_energy_multiplier = 8.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bolt.material_override = m
	get_tree().current_scene.add_child(bolt)
	_props.append(bolt)
	bolt.global_position = at + Vector3.UP * 20.0
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 0.85, 1.0)
	light.light_energy = 8.0
	light.omni_range = 25.0
	get_tree().current_scene.add_child(light)
	_props.append(light)
	light.global_position = at + Vector3.UP * 3.0
	var tw := bolt.create_tween()
	tw.tween_interval(0.25)
	tw.tween_callback(func(): bolt.visible = false; light.light_energy = 0.0)
	_impact_ring(Color(0.55, 0.75, 1.0))

func _flash(col: Color) -> void:
	var r := ColorRect.new()
	r.color = col
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, 0.35)
	tw.tween_callback(r.queue_free)

func _shake(s: float) -> void:
	var feel := get_node_or_null("/root/BQCombatFeel")
	if feel != null:
		feel.shake(s, 0.35)

func _sfx(kind: String) -> void:
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx == null:
		return
	var tries := {"door": ["car_door", "door", "interact"], "land": ["land", "hero_landing", "impact"], "thunder": ["thunder", "electric_strike", "impact"]}
	for e in tries.get(kind, [kind]):
		if sfx.call("play", e, _ground) != null:
			return
