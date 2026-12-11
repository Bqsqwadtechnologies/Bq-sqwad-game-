extends CanvasLayer
class_name BQMobileControls

## Responsive, safe-area-aware mobile touch overlay for BQ Sqwad / Landly City.
## Automatically adapts to varied mobile aspect ratios (16:9, 19.5:9, 21:9, 4:3 tablets),
## respects notch/display cutouts, provides tactile button press feedback,
## and offers dedicated right-half camera orbit drag control.

const JOYSTICK := preload("res://scripts/touch_joystick.gd")

var camera_touch_index := -1
var player_ref: Node3D
var root_control: Control
var joystick_instance: BQTouchJoystick
var buttons_dict: Dictionary = {}

func _ready() -> void:
	layer = 50
	var is_touch := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if not is_touch and not OS.is_debug_build():
		visible = false
		return

	_build_controls()
	get_viewport().size_changed.connect(_on_viewport_resized)
	_on_viewport_resized()

func _exit_tree() -> void:
	_release_all()

func _build_controls() -> void:
	root_control = Control.new()
	root_control.name = "MobileRoot"
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_control)

	# 1. Right-side touch orbit swipe zone for camera look
	var touch_look_zone := Control.new()
	touch_look_zone.name = "TouchLookZone"
	touch_look_zone.anchor_left = 0.35
	touch_look_zone.anchor_right = 1.0
	touch_look_zone.anchor_top = 0.0
	touch_look_zone.anchor_bottom = 0.68
	touch_look_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	root_control.add_child(touch_look_zone)
	touch_look_zone.gui_input.connect(_on_touch_look_input)

	# 2. Movement Joystick (Bottom-Left)
	joystick_instance = JOYSTICK.new()
	joystick_instance.name = "LeftJoystick"
	joystick_instance.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	root_control.add_child(joystick_instance)

	# 3. Action Buttons Cluster (Bottom-Right)
	buttons_dict["jump"] = _create_action_button("JUMP", "jump", Color(0.18, 0.65, 0.95))
	buttons_dict["dash"] = _create_action_button("DASH", "dash", Color(1.0, 0.78, 0.22))
	buttons_dict["action"] = _create_action_button("ACTION", "interact", Color(0.25, 0.95, 0.55))
	buttons_dict["attack"] = _create_action_button("ATTACK", "attack", Color(0.95, 0.35, 0.35))
	buttons_dict["pwr"] = _create_action_button("PWR", "ability_primary", Color(0.72, 0.42, 0.95))
	buttons_dict["spec"] = _create_action_button("SPEC", "ability_secondary", Color(0.85, 0.55, 0.98))
	buttons_dict["fire"] = _create_action_button("FIRE", "fire", Color(1.0, 0.55, 0.12))
	buttons_dict["ultimate"] = _create_action_button("SURGE", "ability_ultimate", Color(0.25, 0.75, 1.0))
	# Hero switching lives on the HUD's CHARACTER button (no duplicate button over the minimap).

func _on_viewport_resized() -> void:
	if root_control == null:
		return

	var vp := get_viewport().get_visible_rect().size
	var scale_factor := clampf(minf(vp.x / 1280.0, vp.y / 720.0), 0.75, 1.45)

	# Safe area offset (for phone notches / cutouts)
	var safe := DisplayServer.get_display_safe_area()
	var safe_left := maxf(20.0, float(safe.position.x))
	var safe_right := maxf(20.0, float(vp.x - (safe.position.x + safe.size.x)))
	var safe_bottom := maxf(18.0, float(vp.y - (safe.position.y + safe.size.y)))

	# Position Joystick
	if joystick_instance != null:
		joystick_instance.position = Vector2(safe_left + 15.0 * scale_factor, vp.y - safe_bottom - 210.0 * scale_factor)

	# Position Action Buttons ergonomically
	_position_btn(buttons_dict.get("jump"), Vector2(vp.x - safe_right - 145.0 * scale_factor, vp.y - safe_bottom - 110.0 * scale_factor), Vector2(90, 72) * scale_factor)
	_position_btn(buttons_dict.get("dash"), Vector2(vp.x - safe_right - 250.0 * scale_factor, vp.y - safe_bottom - 110.0 * scale_factor), Vector2(90, 72) * scale_factor)
	_position_btn(buttons_dict.get("action"), Vector2(vp.x - safe_right - 70.0 * scale_factor, vp.y - safe_bottom - 195.0 * scale_factor), Vector2(92, 65) * scale_factor)
	_position_btn(buttons_dict.get("attack"), Vector2(vp.x - safe_right - 170.0 * scale_factor, vp.y - safe_bottom - 195.0 * scale_factor), Vector2(88, 65) * scale_factor)
	_position_btn(buttons_dict.get("pwr"), Vector2(vp.x - safe_right - 270.0 * scale_factor, vp.y - safe_bottom - 195.0 * scale_factor), Vector2(85, 65) * scale_factor)
	_position_btn(buttons_dict.get("spec"), Vector2(vp.x - safe_right - 365.0 * scale_factor, vp.y - safe_bottom - 150.0 * scale_factor), Vector2(82, 58) * scale_factor)
	_position_btn(buttons_dict.get("fire"), Vector2(vp.x - safe_right - 120.0 * scale_factor, vp.y - safe_bottom - 285.0 * scale_factor), Vector2(100, 76) * scale_factor)
	_position_btn(buttons_dict.get("ultimate"), Vector2(vp.x - safe_right - 230.0 * scale_factor, vp.y - safe_bottom - 280.0 * scale_factor), Vector2(98, 70) * scale_factor)
	_refresh_ultimate_label()

func _process(_delta: float) -> void:
	_refresh_ultimate_label()

## The SURGE button shows the active hero's signature move name.
func _refresh_ultimate_label() -> void:
	var btn: Button = buttons_dict.get("ultimate")
	if btn == null:
		return
	var scene := get_tree().current_scene
	var system := scene.get_node_or_null("Player/CharacterSystem") if scene != null else null
	var label := "SURGE"
	if system != null and system.has_method("get_active_character"):
		var id := String(system.get_active_character().get("id", ""))
		label = {"ep": "SURGE", "ziking": "SHOCK", "goodshina": "STORM", "star": "NOVA", "ella": "OVERDRIVE"}.get(id, "ULT")
	if btn.text != label:
		btn.text = label

func _position_btn(btn: Button, pos: Vector2, b_size: Vector2) -> void:
	if btn == null:
		return
	btn.position = pos
	btn.size = b_size

func _create_action_button(caption: String, action: String, accent_color: Color, _bottom_right := true) -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	btn.add_theme_color_override("font_hover_color", accent_color)
	btn.add_theme_color_override("font_pressed_color", accent_color.lightened(0.3))

	var style_normal := StyleBoxFlat.new()
	style_normal.bg_color = Color(0.05, 0.10, 0.16, 0.82)
	style_normal.border_width_bottom = 2
	style_normal.border_width_top = 2
	style_normal.border_width_left = 2
	style_normal.border_width_right = 2
	style_normal.border_color = accent_color * 0.8
	style_normal.corner_radius_top_left = 8
	style_normal.corner_radius_top_right = 8
	style_normal.corner_radius_bottom_left = 8
	style_normal.corner_radius_bottom_right = 8
	btn.add_theme_stylebox_override("normal", style_normal)

	var style_pressed := StyleBoxFlat.new()
	style_pressed.bg_color = Color(accent_color.r * 0.45, accent_color.g * 0.45, accent_color.b * 0.45, 0.95)
	style_pressed.border_width_bottom = 3
	style_pressed.border_width_top = 3
	style_pressed.border_width_left = 3
	style_pressed.border_width_right = 3
	style_pressed.border_color = accent_color
	style_pressed.corner_radius_top_left = 8
	style_pressed.corner_radius_top_right = 8
	style_pressed.corner_radius_bottom_left = 8
	style_pressed.corner_radius_bottom_right = 8
	btn.add_theme_stylebox_override("pressed", style_pressed)

	root_control.add_child(btn)

	btn.button_down.connect(func():
		Input.action_press(action)
		btn.scale = Vector2(0.94, 0.94)
	)
	btn.button_up.connect(func():
		Input.action_release(action)
		btn.scale = Vector2(1.0, 1.0)
	)
	return btn

func _on_touch_look_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			camera_touch_index = event.index
		elif event.index == camera_touch_index:
			camera_touch_index = -1
	elif event is InputEventScreenDrag and event.index == camera_touch_index:
		_apply_camera_drag(event.relative)

func _apply_camera_drag(relative: Vector2) -> void:
	if player_ref == null or not is_instance_valid(player_ref):
		player_ref = get_tree().current_scene.get_node_or_null("Player")
	if player_ref != null and player_ref.has_method("_rotate_camera"):
		player_ref._rotate_camera(relative * 1.3)

func _release_all() -> void:
	for action in ["move_left", "move_right", "move_forward", "move_back", "jump", "dash", "sprint", "attack", "interact", "ability_primary", "ability_secondary", "ability_ultimate", "fire", "character_select"]:
		Input.action_release(action)
