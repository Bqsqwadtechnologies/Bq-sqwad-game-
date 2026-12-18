extends CanvasLayer
class_name BQDriveHUD
## Driving controls shown while a hero drives a car (phone and desktop):
##   steering wheel (drag left / right; it springs back), GAS and BRAKE pedals (hold), HORN,
##   CAMERA (cycles CHASE -> FAR -> HOOD -> COCKPIT), speedometer with gear (D / R / P).
## Keyboard: W/S or arrows = gas / brake-reverse, A/D = steer, SPACE = handbrake, C = camera, H = horn.

const VIEWS := ["CHASE", "FAR", "HOOD", "COCKPIT"]

var steer := 0.0       # -1 left .. 1 right
var gas := 0.0
var brake := 0.0
var handbrake := false
var view := 0
## Lets the camera jump to the new view at once instead of waiting for the next drawn frame.
signal view_changed(new_view: int)
var car: Node3D

var root: Control
var wheel: Control
var gas_btn: Control
var brake_btn: Control
var cam_btn: Control
var horn_btn: Control
var speed_lbl: Label
var view_lbl: Label
var _touch := {}           # finger index -> "wheel" | "gas" | "brake" | "cam" | "horn"
var _wheel_from := Vector2.ZERO
var _wheel_steer := 0.0

func _ready() -> void:
	layer = 52
	name = "DriveHUD"
	for a in [["drive_camera", KEY_C], ["drive_horn", KEY_H]]:
		if not InputMap.has_action(a[0]):
			InputMap.add_action(a[0])
			var ev := InputEventKey.new()
			ev.physical_keycode = a[1]
			InputMap.action_add_event(a[0], ev)
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	wheel = _icon_button("steer", "", Color(0.35, 0.9, 1.0), false)
	gas_btn = _icon_button("gas", "GAS", Color(0.3, 1.0, 0.5))
	brake_btn = _icon_button("brake", "BRAKE", Color(1.0, 0.35, 0.3))
	cam_btn = _icon_button("camera", "CHASE", Color(1.0, 0.85, 0.3))
	horn_btn = _icon_button("horn", "HORN", Color(0.95, 0.95, 1.0))
	speed_lbl = Label.new()
	speed_lbl.add_theme_font_size_override("font_size", 34)
	speed_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	speed_lbl.add_theme_constant_override("outline_size", 10)
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(speed_lbl)
	view_lbl = cam_btn.get_node("Caption") as Label
	get_viewport().size_changed.connect(_layout)
	_layout()

func _icon_button(kind: String, caption: String, accent: Color, framed := true) -> Control:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	if framed:
		# same modern round look as the on-foot buttons
		var skin := BQRoundSkin.new()
		skin.name = "Skin"
		skin.accent = accent
		skin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		p.add_child(skin)
	var ic := BQControlIcon.new()
	ic.name = "Icon"
	ic.kind = kind
	ic.accent = accent
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_top = 14 if framed else 0
	ic.offset_left = 16 if framed else 0
	ic.offset_right = -16 if framed else 0
	ic.offset_bottom = -30 if caption != "" else 0
	p.add_child(ic)
	var l := Label.new()
	l.name = "Caption"
	l.text = caption
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -30
	l.offset_bottom = -10
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.97, 0.99, 1.0))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	root.add_child(p)
	return p

func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var k := clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.75, 1.45)
	wheel.size = Vector2(190, 190) * k
	wheel.position = Vector2(30 * k, vp.y - 220 * k)
	# round pedals and buttons (owner: "buttons should be circle, modern")
	gas_btn.size = Vector2(124, 124) * k
	gas_btn.position = Vector2(vp.x - 148 * k, vp.y - 154 * k)
	brake_btn.size = Vector2(106, 106) * k
	brake_btn.position = Vector2(vp.x - 276 * k, vp.y - 128 * k)
	cam_btn.size = Vector2(82, 82) * k
	cam_btn.position = Vector2(vp.x - 246 * k, vp.y - 252 * k)
	horn_btn.size = Vector2(82, 82) * k
	horn_btn.position = Vector2(vp.x - 346 * k, vp.y - 252 * k)
	speed_lbl.size = Vector2(320, 50)
	speed_lbl.position = Vector2(vp.x * 0.5 - 160, vp.y - 70 * k)

func cycle_view() -> void:
	view = (view + 1) % VIEWS.size()
	view_lbl.text = VIEWS[view]
	view_changed.emit(view)

func _hit(pos: Vector2) -> String:
	for pair in [["wheel", wheel], ["gas", gas_btn], ["brake", brake_btn], ["cam", cam_btn], ["horn", horn_btn]]:
		if (pair[1] as Control).get_global_rect().grow(8.0).has_point(pos):
			return pair[0]
	return ""

func _press(idx: int, pos: Vector2) -> bool:
	var what := _hit(pos)
	if what == "":
		return false
	_touch[idx] = what
	match what:
		"wheel":
			_wheel_from = pos
			_wheel_steer = 0.0
		"cam":
			cycle_view()
		"horn":
			_honk()
	return true

func _drag(idx: int, pos: Vector2) -> void:
	if _touch.get(idx, "") == "wheel":
		_wheel_steer = clampf((pos.x - _wheel_from.x) / (wheel.size.x * 0.45), -1.0, 1.0)

func _held_glow() -> void:
	for pair in [["gas", gas_btn], ["brake", brake_btn], ["cam", cam_btn], ["horn", horn_btn]]:
		var sk := (pair[1] as Control).get_node_or_null("Skin") as BQRoundSkin
		if sk != null:
			var on: bool = _touch.values().has(pair[0])
			if sk.held != on:
				sk.held = on

func _release(idx: int) -> void:
	if _touch.get(idx, "") == "wheel":
		_wheel_steer = 0.0
	_touch.erase(idx)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _press(event.index, event.position):
				get_viewport().set_input_as_handled()
		elif _touch.has(event.index):
			_release(event.index)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _touch.has(event.index):
		_drag(event.index, event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		if event.pressed:
			if _press(-100, event.position):
				get_viewport().set_input_as_handled()
		elif _touch.has(-100):
			_release(-100)
	elif event is InputEventMouseMotion and _touch.has(-100):
		_drag(-100, event.position)
		get_viewport().set_input_as_handled()

func _honk() -> void:
	if is_instance_valid(car) and car.has_method("honk"):
		car.honk()

func _process(delta: float) -> void:
	_held_glow()
	if Input.is_action_just_pressed("drive_camera"):
		cycle_view()
	if Input.is_action_just_pressed("drive_horn"):
		_honk()
	var held := _touch.values()
	var kb := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var want := _wheel_steer if held.has("wheel") else kb.x
	steer = move_toward(steer, want, delta * (6.0 if held.has("wheel") else 3.5))
	gas = 1.0 if held.has("gas") or kb.y < -0.3 else 0.0
	brake = 1.0 if held.has("brake") or kb.y > 0.3 else 0.0
	handbrake = Input.is_action_pressed("jump")
	(wheel.get_node("Icon") as BQControlIcon).spin = steer * 1.7
	(gas_btn.get_node("Icon") as BQControlIcon).color = Color(0.4, 1.0, 0.55) if gas > 0.0 else Color(0.95, 0.98, 1.0)
	(brake_btn.get_node("Icon") as BQControlIcon).color = Color(1.0, 0.4, 0.35) if brake > 0.0 else Color(0.95, 0.98, 1.0)
	gas_btn.get_node("Icon").queue_redraw()
	brake_btn.get_node("Icon").queue_redraw()
	if is_instance_valid(car):
		var sp := float(car.get("speed"))
		var gear := "P" if absf(sp) < 0.2 and gas == 0.0 else ("R" if sp < -0.2 else "D")
		speed_lbl.text = "%d km/h   %s" % [int(round(absf(sp) * 3.6)), gear]
