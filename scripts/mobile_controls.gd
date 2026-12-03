extends CanvasLayer
class_name BQMobileControls

## Tuned mobile touch overlay for BQ Sqwad / Landly City.
## Provides left-thumb dynamic joystick, right-thumb action button cluster
## (Jump, Dash, Action, Attack, Abilities), and seamless right-screen camera orbit swipe.

const JOYSTICK := preload("res://scripts/touch_joystick.gd")

var camera_touch_index := -1
var player_ref: Node3D

func _ready() -> void:
	layer = 50
	# Enable on mobile or touchscreen, or in debug web mode
	var is_touch := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	if not is_touch and not OS.is_debug_build():
		visible = false
		return
	_build_controls()

func _exit_tree() -> void:
	_release_all()

func _build_controls() -> void:
	var root := Control.new()
	root.name = "MobileRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 1. Right-side touch orbit drag area for camera look
	var touch_look_zone := Control.new()
	touch_look_zone.name = "TouchLookZone"
	touch_look_zone.anchor_left = 0.35
	touch_look_zone.anchor_right = 1.0
	touch_look_zone.anchor_top = 0.0
	touch_look_zone.anchor_bottom = 0.72 # Leaves lower corner for action buttons
	touch_look_zone.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(touch_look_zone)
	touch_look_zone.gui_input.connect(_on_touch_look_input)

	# 2. Movement Joystick (Bottom-Left)
	var joystick := JOYSTICK.new()
	joystick.name = "LeftJoystick"
	joystick.position = Vector2(32, -195)
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	root.add_child(joystick)

	# 3. Action Buttons Cluster (Bottom-Right)
	# Jump (Primary movement)
	_create_action_button(root, "JUMP", Vector2(-155, -125), Vector2(95, 75), "jump", Color(0.18, 0.65, 0.95))
	# Dash / Dodge
	_create_action_button(root, "DASH", Vector2(-265, -125), Vector2(95, 75), "dash", Color(1.0, 0.78, 0.22))
	# Action / Interact ([E] / Objectives)
	_create_action_button(root, "ACTION", Vector2(-65, -215), Vector2(100, 68), "interact", Color(0.25, 0.95, 0.55))
	# Attack
	_create_action_button(root, "ATTACK", Vector2(-175, -215), Vector2(95, 68), "attack", Color(0.95, 0.35, 0.35))
	# Abilities (Primary & Secondary)
	_create_action_button(root, "PWR", Vector2(-280, -215), Vector2(90, 68), "ability_primary", Color(0.72, 0.42, 0.95))
	_create_action_button(root, "SPEC", Vector2(-375, -170), Vector2(85, 60), "ability_secondary", Color(0.85, 0.55, 0.98))
	# Character Select (Top Right)
	_create_action_button(root, "HERO", Vector2(-125, 20), Vector2(100, 44), "character_select", Color(0.35, 0.55, 0.75), false)

func _create_action_button(parent: Control, caption: String, pos: Vector2, btn_size: Vector2, action: String, accent_color: Color, bottom_right := true) -> Button:
	var btn := Button.new()
	btn.text = caption
	if bottom_right:
		btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.position = pos
	btn.size = btn_size
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	
	# Styling: Cyberpunk semi-transparent button with neon outline
	btn.add_theme_font_size_override("font_size", 17)
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	btn.add_theme_color_override("font_hover_color", accent_color)
	btn.add_theme_color_override("font_pressed_color", accent_color.lightened(0.3))

	var style_normal := StyleBoxFlat.new()
	style_normal.bg_color = Color(0.06, 0.12, 0.18, 0.78)
	style_normal.border_width_bottom = 2
	style_normal.border_width_top = 2
	style_normal.border_width_left = 2
	style_normal.border_width_right = 2
	style_normal.border_color = accent_color * 0.75
	style_normal.corner_radius_top_left = 8
	style_normal.corner_radius_top_right = 8
	style_normal.corner_radius_bottom_left = 8
	style_normal.corner_radius_bottom_right = 8
	btn.add_theme_stylebox_override("normal", style_normal)

	var style_pressed := StyleBoxFlat.new()
	style_pressed.bg_color = Color(accent_color.r * 0.4, accent_color.g * 0.4, accent_color.b * 0.4, 0.92)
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

	parent.add_child(btn)

	# Button press / release actions
	btn.button_down.connect(func():
		Input.action_press(action)
		btn.scale = Vector2(0.95, 0.95)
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
		player_ref._rotate_camera(relative * 1.35)

func _release_all() -> void:
	for action in ["move_left", "move_right", "move_forward", "move_back", "jump", "dash", "sprint", "attack", "interact", "ability_primary", "ability_secondary", "character_select"]:
		Input.action_release(action)
