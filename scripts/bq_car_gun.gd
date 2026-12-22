extends CanvasLayer
class_name BQCarGun
## SHOOT FROM THE CAR. While a hero sits in a car (driving or as a passenger), the SHOOT button
## (phone) or F (keyboard, hold) makes the hero push the gun arm out of the window and fire.
##  - Hold SHOOT to keep firing at the gun's own rate (the hero's gun in hand, else the Sidearm).
##    Hero guns have unlimited bullets, so holding SHOOT never stops firing until you let go,
##    and you can keep steering / riding with the other thumb the whole time.
##  - Drag your finger on SHOOT to ROTATE the aim all the way round the car (360 degrees) and up / down;
##    the arm leaves through the window on that side. Keyboard: , and . rotate, gamepad: right stick.
##  - Not rotating: the aim stays LOCKED on one enemy (red ring + name + health bar). TARGET
##    (phone button, or TAB) switches the lock to the next enemy, nearest first; other enemies
##    in range get small white brackets so you can see what you can switch to.
##  - Real bullets (BQTeams.bullet): the first body in the line of fire is hit, walls stop them,
##    teammates are never hurt; damage goes through the hero's ability system so the
##    deadliness ladder and team rules apply exactly as on foot.

const RANGE := 60.0
const LOCK_CONE := 0.55        # cos ~57 degrees around the aim for the auto lock
const ARM_HOLD := 1.1          # seconds the arm stays out after the last shot
const KB_ROT_SPEED := 2.6
const GUN_SCALE := 1.6         # car gun drawn larger than on foot so it is visible from the chase view      # radians per second for , / . and the right stick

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
var targets: Array = []        # enemies the lock can switch to, nearest first
var manual := false            # true after the player rotated the aim by hand
var aim_yaw := 0.0             # manual aim, radians around the car (0 = driver's window)
var aim_pitch := 0.0
var _yaw_from := 0.0
var switches := 0              # for tests
var tbtn: Panel
var pbtn: Panel                # POWER: the hero's advanced power from inside the car
var plabel: Label
var tlabel: Label
var info: Label
var bar: ColorRect
var bar_bg: ColorRect
var brackets: Control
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
	# (Q / E are on-foot POWER 1 and the car door, so the aim keys are , and .)
	for a in [["car_shoot", KEY_F], ["car_aim_left", KEY_COMMA], ["car_aim_right", KEY_PERIOD], ["car_target", KEY_TAB]]:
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
	tbtn = Panel.new()
	tbtn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb2 := StyleBoxFlat.new()
	sb2.bg_color = Color(0.05, 0.05, 0.08, 0.82)
	sb2.border_color = Color(1.0, 0.85, 0.3)
	sb2.set_border_width_all(3)
	sb2.set_corner_radius_all(48)
	tbtn.add_theme_stylebox_override("panel", sb2)
	root.add_child(tbtn)
	tlabel = Label.new()
	tlabel.text = "⟳\nTARGET"
	tlabel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tlabel.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tlabel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tlabel.add_theme_font_size_override("font_size", 13)
	tlabel.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
	tlabel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tbtn.add_child(tlabel)
	pbtn = tbtn.duplicate() as Panel
	var sb3 := sb2.duplicate() as StyleBoxFlat
	sb3.border_color = Color(1.0, 0.35, 0.65)
	pbtn.add_theme_stylebox_override("panel", sb3)
	root.add_child(pbtn)
	plabel = pbtn.get_child(0) as Label
	plabel.add_theme_color_override("font_color", Color(1.0, 0.7, 0.85))
	brackets = Control.new()
	brackets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brackets.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	brackets.draw.connect(_draw_brackets)
	root.add_child(brackets)
	marker = Control.new()
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.size = Vector2(56, 56)
	marker.visible = false
	marker.draw.connect(_draw_marker)
	root.add_child(marker)
	info = Label.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", Color(1, 0.92, 0.9))
	info.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	info.add_theme_constant_override("outline_size", 5)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.size = Vector2(220, 22)
	info.visible = false
	root.add_child(info)
	bar_bg = ColorRect.new()
	bar_bg.color = Color(0, 0, 0, 0.7)
	bar_bg.size = Vector2(90, 7)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.visible = false
	root.add_child(bar_bg)
	bar = ColorRect.new()
	bar.color = Color(1, 0.25, 0.2)
	bar.size = Vector2(90, 7)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_bg.add_child(bar)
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
	tbtn.size = Vector2(84, 84) * k
	tbtn.position = btn.position + Vector2(-100 * k, 22 * k)
	pbtn.size = tbtn.size
	pbtn.position = tbtn.position + Vector2(-96 * k, 0)

func _draw_brackets() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for t in targets:
		if t == lock or not is_instance_valid(t):
			continue
		var wp: Vector3 = (t as Node3D).global_position + Vector3.UP * 1.0
		if cam.is_position_behind(wp):
			continue
		var c := cam.unproject_position(wp)
		var r := 13.0
		for sx in [-1, 1]:
			for sy in [-1, 1]:
				var corner := c + Vector2(sx, sy) * r
				brackets.draw_line(corner, corner - Vector2(sx * 6, 0), Color(1, 1, 1, 0.85), 2.0)
				brackets.draw_line(corner, corner - Vector2(0, sy * 6), Color(1, 1, 1, 0.85), 2.0)

func _draw_marker() -> void:
	var c := marker.size * 0.5
	marker.draw_arc(c, 22.0, 0, TAU, 32, Color(1, 0.2, 0.15, 0.95), 3.0)
	for a in 4:
		var d := Vector2.RIGHT.rotated(a * PI * 0.5)
		marker.draw_line(c + d * 14.0, c + d * 28.0, Color(1, 0.25, 0.2), 2.5)

# ------------------------------------------------------------------ input
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("car_target"):
		switch_target()
		get_viewport().set_input_as_handled()
		return
	if (event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and not DisplayServer.is_touchscreen_available())) and event.pressed and pbtn.get_global_rect().grow(8).has_point(event.position):
		use_power()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and event.pressed and tbtn.get_global_rect().grow(8).has_point(event.position):
		switch_target()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			and not DisplayServer.is_touchscreen_available() and tbtn.get_global_rect().grow(8).has_point(event.position):
		switch_target()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch == -999 and btn.get_global_rect().grow(10).has_point(event.position):
			_touch = event.index
			_from = event.position
			_drag = Vector2.ZERO
			_yaw_from = aim_yaw if manual else _yaw_of(aim_dir)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _touch:
			_touch = -999
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index == _touch:
		var d: Vector2 = (event.position - _from) / (btn.size.x * 1.6)
		_drag = Vector2(clampf(d.x, -1, 1), clampf(d.y, -1, 1))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		if event.pressed and btn.get_global_rect().grow(10).has_point(event.position):
			_touch = -100
			_from = event.position
			_drag = Vector2.ZERO
			_yaw_from = aim_yaw if manual else _yaw_of(aim_dir)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch == -100:
			_touch = -999
	elif event is InputEventMouseMotion and _touch == -100:
		var d2: Vector2 = (event.position - _from) / (btn.size.x * 1.6)
		_drag = Vector2(clampf(d2.x, -1, 1), clampf(d2.y, -1, 1))

## Tests / other code can hold the trigger directly.
func set_trigger(on: bool, swing := Vector2.ZERO) -> void:
	if on and not holding:
		_yaw_from = aim_yaw if manual else 0.0
	holding = on
	_drag = swing

func _advanced() -> Node:
	return player.get_node_or_null("HeroAdvanced") if player != null else null

## POWER button in the car (U on a keyboard works too, through BQHeroAdvanced itself).
func use_power() -> bool:
	var adv := _advanced()
	return adv != null and adv.use_advanced()

## TARGET / TAB: lock the next enemy (nearest first, wrapping round). Ends hand-rotated aim.
func switch_target() -> Node3D:
	_refresh_targets()
	manual = false
	if targets.is_empty():
		lock = null
		return null
	var i := targets.find(lock)
	lock = targets[(i + 1) % targets.size()]
	switches += 1
	if is_instance_valid(btn) and player != null:
		var a := _abilities()
		if a != null:
			a._sfx("_on_button", [])
	return lock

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

func _car_left() -> Vector3:
	# the window next to the hero's own seat: the driver sits on the car's local -X side, the
	# front / back right seats on +X (BQCityCar.seat_local). With no target the arm goes out of THAT window.
	var side := Vector3.UP.cross(_car_fwd()).normalized()   # = the car's local +X
	if car != null and is_instance_valid(car) and player != null and car.to_local(player.global_position).x < 0.0:
		side = -side
	return side

## yaw of a world direction around the car, 0 = straight out of the driver's window
func _yaw_of(dir: Vector3) -> float:
	var left := _car_left()
	var fwd := _car_fwd()
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() < 0.01:
		return 0.0
	flat = flat.normalized()
	return atan2(flat.dot(fwd), flat.dot(left))

func _dir_from_yaw(yaw: float, pitch: float) -> Vector3:
	var base := (_car_left() * cos(yaw) + _car_fwd() * sin(yaw)).normalized()
	return (base * cos(pitch) + Vector3.UP * sin(pitch)).normalized()

func _alive(n) -> bool:
	if n == null or not is_instance_valid(n) or not n.is_inside_tree() or not n.is_visible_in_tree():
		return false
	if n.get("defeated_state") == true or n.get("dead") == true:
		return false
	return BQTeams.can_hurt(player, n)

func _refresh_targets() -> void:
	var from := player.global_position + Vector3.UP * 1.2
	var found: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if not _alive(n):
			continue
		var d := (n.global_position + Vector3.UP - from).length()
		if d > 1.0 and d < RANGE:
			found.append([d, n])
	found.sort_custom(func(a, b): return a[0] < b[0])
	targets = found.map(func(x): return x[1])

func _compute_aim(delta: float) -> void:
	_refresh_targets()
	var dragging := (_touch != -999 or holding) and _drag.length() > 0.08
	var stick := 0.0
	if Input.get_connected_joypads().size() > 0:
		stick = Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
		if absf(stick) < 0.25:
			stick = 0.0
	var rate := _kb_aim + stick
	if dragging:
		# a full drag (1.6 button widths) turns the aim half way round; keep dragging = all the way round
		manual = true
		aim_yaw = wrapf(_yaw_from - _drag.x * PI, -PI, PI)
		aim_pitch = clampf(-_drag.y, -1, 1) * deg_to_rad(35.0)
	elif absf(rate) > 0.05:
		if not manual:
			aim_yaw = _yaw_of(aim_dir)
			aim_pitch = 0.0
		manual = true
		aim_yaw = wrapf(aim_yaw - rate * KB_ROT_SPEED * delta, -PI, PI)
	if manual:
		lock = null
		aim_dir = _dir_from_yaw(aim_yaw, aim_pitch)
		return
	# sticky lock: keep the chosen enemy until it falls or leaves range, then take the nearest
	if not _alive(lock) or not targets.has(lock):
		lock = targets[0] if not targets.is_empty() else null
	var from := player.global_position + Vector3.UP * 1.2
	if lock != null:
		aim_dir = (lock.global_position + Vector3.UP * 1.0 - from).normalized()
	else:
		aim_dir = _car_left()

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
	inner.scale = Vector3.ONE * GUN_SCALE   # bigger so it reads clearly from the chase camera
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
	var muzzle := _hand_point() + aim_dir * 0.35 * GUN_SCALE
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
	_compute_aim(delta)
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
	info.visible = false
	bar_bg.visible = false
	brackets.queue_redraw()
	var n := targets.size()
	var adv := _advanced()
	pbtn.visible = adv != null
	if adv != null:
		plabel.text = "★ POWER\n" + String(adv.button_text())
	tlabel.text = "⟳ TARGET\n%d / %d" % [targets.find(lock) + 1, n] if lock != null else ("⟳ TARGET\n%d" % n if n > 0 else "TARGET\n—")
	if lock != null and cam != null:
		var wp := lock.global_position + Vector3.UP * 1.0
		if not cam.is_position_behind(wp):
			var sp := cam.unproject_position(wp)
			marker.position = sp - marker.size * 0.5
			marker.visible = true
			marker.queue_redraw()
			var dist := player.global_position.distance_to(lock.global_position)
			info.text = "LOCKED  %s  %d m" % [lock_name(lock), int(dist)]
			info.position = sp + Vector2(-110, -58)
			info.visible = true
			var hp = lock.get("health")
			var mhp = lock.get("max_health")
			if hp != null and mhp != null and float(mhp) > 0.0:
				bar_bg.position = sp + Vector2(-45, -34)
				bar.size.x = 90.0 * clampf(float(hp) / float(mhp), 0.0, 1.0)
				bar_bg.visible = true

static func lock_name(n: Node) -> String:
	var dn = n.get("display_name")
	if dn != null and String(dn) != "":
		return String(dn).to_upper()
	var t = n.get("enemy_type")
	if t != null:
		return String(t).replace("_", " ").to_upper()
	return "ENEMY"
