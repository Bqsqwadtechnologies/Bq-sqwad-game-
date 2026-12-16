extends CanvasLayer
class_name BQCarGun
## SHOOT FROM THE CAR. While a hero sits in a car (driving or as a passenger), the SHOOT button
## (phone) or F (keyboard, hold) makes the hero push the gun arm out of the window and fire.
##  - Hold SHOOT to keep firing at the gun's own rate (the hero's gun in hand, else the Sidearm).
##  - Drag your finger on SHOOT to swing the aim around the car (left / right) and up / down;
##    the arm leaves through the window on that side (driver's window or across the passenger window).
##  - Not dragging: the aim locks on the nearest enemy in range (a red ring marks the lock),
##    otherwise it points out of the driver's window.
##  - Real bullets (BQTeams.bullet): the first body in the line of fire is hit, walls stop them,
##    teammates are never hurt; damage goes through the hero's ability system so the
##    deadliness ladder and team rules apply exactly as on foot.

const RANGE := 60.0
const LOCK_CONE := 0.55        # cos ~57 degrees around the aim for the auto lock
const ARM_HOLD := 1.1          # seconds the arm stays out after the last shot

var player: CharacterBody3D
var car: Node3D
var interact: Node

var root: Control
var btn: Panel
var marker: Control
var _touch := -999
var _from := Vector2.ZERO
var _drag := Vector2.ZERO      # -1..1 aim swing from the finger
var _kb_aim := 0.0             # Q / E swing on keyboard
var holding := false
var cooldown := 0.0
var arm_t := 0.0
var aim_dir := Vector3.FORWARD
var lock: Node3D
var gun: Node3D
var shots := 0                 # for tests
var last_hit: Node = null

func setup(p: CharacterBody3D, c: Node3D, it: Node) -> void:
	player = p
	car = c
	interact = it

func _ready() -> void:
	layer = 53
	name = "CarGun"
	for a in [["car_shoot", KEY_F], ["car_aim_left", KEY_Q], ["car_aim_right", KEY_E]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var ev := InputEventKey.new()
			ev.physical_keycode = a[1]
			InputMap.action_add_event(a[0], ev)
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	btn = Panel.new()
	btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.03, 0.03, 0.82)
	sb.border_color = Color(1.0, 0.35, 0.25)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(64)
	btn.add_theme_stylebox_override("panel", sb)
	root.add_child(btn)
	var ic := BQControlIcon.new()
	ic.kind = "fire"
	ic.accent = Color(1.0, 0.45, 0.3)
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_bottom = -20
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(ic)
	var l := Label.new()
	l.text = "SHOOT"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -26
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color(1.0, 0.8, 0.7))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(l)
	marker = Control.new()
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.size = Vector2(56, 56)
	marker.visible = false
	marker.draw.connect(_draw_marker)
	root.add_child(marker)
	get_viewport().size_changed.connect(_layout)
	_layout()
	gun = _build_gun()
	gun.visible = false

func _exit_tree() -> void:
	_set_arm(0.0)
	if is_instance_valid(gun):
		gun.queue_free()

func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var k := clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.75, 1.45)
	btn.size = Vector2(124, 124) * k
	btn.position = Vector2(vp.x - 300 * k, vp.y - 382 * k)

func _draw_marker() -> void:
	var c := marker.size * 0.5
	marker.draw_arc(c, 22.0, 0, TAU, 32, Color(1, 0.2, 0.15, 0.95), 3.0)
	for a in 4:
		var d := Vector2.RIGHT.rotated(a * PI * 0.5)
		marker.draw_line(c + d * 14.0, c + d * 28.0, Color(1, 0.25, 0.2), 2.5)

# ------------------------------------------------------------------ input
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch == -999 and btn.get_global_rect().grow(10).has_point(event.position):
			_touch = event.index
			_from = event.position
			_drag = Vector2.ZERO
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _touch:
			_touch = -999
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _touch:
		var d: Vector2 = (event.position - _from) / (btn.size.x * 0.9)
		_drag = Vector2(clampf(d.x, -1, 1), clampf(d.y, -1, 1))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		if event.pressed and btn.get_global_rect().grow(10).has_point(event.position):
			_touch = -100
			_from = event.position
			_drag = Vector2.ZERO
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch == -100:
			_touch = -999
	elif event is InputEventMouseMotion and _touch == -100:
		var d2: Vector2 = (event.position - _from) / (btn.size.x * 0.9)
		_drag = Vector2(clampf(d2.x, -1, 1), clampf(d2.y, -1, 1))

## Tests / other code can hold the trigger directly.
func set_trigger(on: bool, swing := Vector2.ZERO) -> void:
	holding = on
	_drag = swing

func _abilities() -> Node:
	return player.get_node_or_null("AbilitySystem") if player != null else null

func _weapon() -> String:
	var a := _abilities()
	if a == null:
		return "Sidearm"
	var w := String(a.current_weapon())
	var st: Dictionary = a.weapon_stats(w)
	if bool(st.get("melee", false)) or a.is_ziking_sword(w):
		for g in a.get_weapons():
			var s2: Dictionary = a.weapon_stats(String(g))
			if not bool(s2.get("melee", false)) and not a.is_ziking_sword(String(g)):
				return String(g)
		return "Sidearm"
	return w

# ------------------------------------------------------------------ aim
func _car_fwd() -> Vector3:
	var f: Vector3 = car.global_transform.basis.z
	f.y = 0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD

func _compute_aim() -> void:
	var fwd := _car_fwd()
	var left := Vector3.UP.cross(fwd).normalized()   # +X of the car when it faces +Z
	var swinging := (_touch != -999 and _drag.length() > 0.12) or absf(_kb_aim) > 0.05 or (holding and _drag.length() > 0.12)
	lock = null
	if swinging:
		var sx := _drag.x if absf(_drag.x) > 0.05 else _kb_aim
		# centre = straight out of the driver's window; full drag swings 150 degrees either way
		var yaw := -sx * deg_to_rad(150.0)
		var base := left.rotated(Vector3.UP, yaw)
		var pitch := clampf(-_drag.y, -1, 1) * deg_to_rad(35.0)
		aim_dir = (base * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
		return
	var from := player.global_position + Vector3.UP * 1.2
	var best_d := RANGE
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n == null or not n.is_inside_tree() or not n.is_visible_in_tree():
			continue
		if n.get("defeated_state") == true or n.get("dead") == true:
			continue
		if not BQTeams.can_hurt(player, n):
			continue
		var off := n.global_position + Vector3.UP * 1.0 - from
		var d := off.length()
		if d < best_d and d > 1.0:
			best_d = d
			lock = n
	if lock != null:
		aim_dir = (lock.global_position + Vector3.UP * 1.0 - from).normalized()
	else:
		aim_dir = left

# ------------------------------------------------------------------ arm + gun
func _pose() -> BQPoseModifier:
	if interact != null and interact.has_method("pose_supported") and interact.pose_supported():
		return interact.get("pose") as BQPoseModifier
	return null

func _set_arm(amount: float) -> void:
	var p := _pose()
	if p == null:
		return
	p.aim = amount
	p.aim_dir = aim_dir
	# the arm leaves through the window on the side the hero aims at
	var right: Vector3 = -Vector3.UP.cross(_car_fwd()).normalized() if car != null else Vector3.RIGHT
	p.aim_side = "r" if aim_dir.dot(right) > 0.0 else "l"

func _hand_point() -> Vector3:
	var p := _pose()
	if p != null and p.has_method("hand_global"):
		var h: Vector3 = p.hand_global()
		if h != Vector3.INF:
			return h
	return player.global_position + Vector3.UP * 1.3 + aim_dir * 0.8

func _build_gun() -> Node3D:
	var g := Node3D.new()
	g.name = "CarGunModel"
	var m := {"metal": BQArsenalModels._mat(Color(0.18, 0.19, 0.21), 0.85, 0.3),
		"dark": BQArsenalModels._mat(Color(0.06, 0.06, 0.07), 0.3, 0.6),
		"glow": BQArsenalModels._mat(Color(1.0, 0.55, 0.15), 0.6, 0.3)}
	var inner := Node3D.new()
	BQArsenalModels._gun(inner, m, 0.3, 0.05, false)
	inner.rotation = Vector3(0, 0, 0)
	g.add_child(inner)
	var flash := OmniLight3D.new()
	flash.name = "Flash"
	flash.light_color = Color(1.0, 0.7, 0.3)
	flash.omni_range = 4.0
	flash.light_energy = 0.0
	flash.position = Vector3(0, 0.34, 0.07)
	g.add_child(flash)
	var sc := get_tree().current_scene if get_tree() != null else null
	if sc != null:
		sc.add_child(g)
	else:
		add_child(g)
	return g

func _place_gun() -> void:
	if not is_instance_valid(gun):
		return
	gun.visible = arm_t > 0.0
	if not gun.visible:
		return
	var hp := _hand_point()
	# barrel along +Y of the model -> along the aim
	var y := aim_dir.normalized()
	var x := y.cross(Vector3.UP)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var z := x.cross(y).normalized()
	gun.global_transform = Transform3D(Basis(x, y, z), hp)
	var fl := gun.get_node_or_null("Flash") as OmniLight3D
	if fl != null:
		fl.light_energy = maxf(0.0, fl.light_energy - get_process_delta_time() * 40.0)

# ------------------------------------------------------------------ fire
func fire_once() -> Node:
	var a := _abilities()
	var weapon := _weapon()
	var stats: Dictionary = a.weapon_stats(weapon) if a != null else {"damage": 18, "cooldown": 0.22, "range": 40.0, "color": Color(1, 0.6, 0.2)}
	var reach := minf(float(stats.get("range", 40.0)) * 1.2, 120.0)
	var muzzle := _hand_point() + aim_dir * 0.35
	var start := muzzle + aim_dir * 0.6
	var end := start + aim_dir * reach
	var hit_actor := BQTeams.bullet(player, start, end, reach)
	var end_point := end
	var q := PhysicsRayQueryParameters3D.create(start, end)
	var ex: Array[RID] = [player.get_rid()]
	var body = car.get("body") if car != null else null
	if body is CollisionObject3D:
		ex.append((body as CollisionObject3D).get_rid())
	q.exclude = ex
	var wall := player.get_world_3d().direct_space_state.intersect_ray(q)
	if not wall.is_empty():
		end_point = wall["position"]
	if hit_actor != null and hit_actor is Node3D:
		end_point = (hit_actor as Node3D).global_position + Vector3.UP * 1.0
		if a != null and a.has_method("_deal"):
			a._deal(hit_actor, int(stats.get("damage", 18)), "ballistic")
		else:
			BQTeams.hurt(hit_actor, int(stats.get("damage", 18)), "ballistic")
	last_hit = hit_actor
	if a != null:
		a._sfx("weapon_fired", [weapon, muzzle])
		a._spawn_tracer(muzzle, end_point, stats.get("color", Color(1, 0.6, 0.2)))
	var fl := gun.get_node_or_null("Flash") as OmniLight3D if is_instance_valid(gun) else null
	if fl != null:
		fl.light_energy = 6.0
	cooldown = maxf(0.12, float(stats.get("cooldown", 0.22)))
	shots += 1
	return hit_actor

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(car):
		return
	_kb_aim = Input.get_action_strength("car_aim_right") - Input.get_action_strength("car_aim_left")
	var trigger := holding or _touch != -999 or Input.is_action_pressed("car_shoot")
	cooldown = maxf(0.0, cooldown - delta)
	_compute_aim()
	if trigger:
		arm_t = ARM_HOLD
		# give the arm a moment to come out before the first shot
		var p := _pose()
		var ready := p == null or p.aim > 0.6
		if cooldown <= 0.0 and ready:
			fire_once()
	else:
		arm_t = maxf(0.0, arm_t - delta)
	var p2 := _pose()
	var want := 1.0 if arm_t > 0.0 else 0.0
	var cur := p2.aim if p2 != null else want
	_set_arm(move_toward(cur, want, delta * 6.0))
	_place_gun()
	(btn.get_child(0) as BQControlIcon).color = Color(1.0, 0.5, 0.35) if trigger else Color(0.95, 0.98, 1.0)
	btn.get_child(0).queue_redraw()
	var cam := get_viewport().get_camera_3d()
	marker.visible = false
	if lock != null and cam != null:
		var wp := lock.global_position + Vector3.UP * 1.0
		if not cam.is_position_behind(wp):
			marker.position = cam.unproject_position(wp) - marker.size * 0.5
			marker.visible = true
			marker.queue_redraw()
