extends Node
## ONE INPUT SYSTEM FOR ALL 5 HEROES (autoload "BQInput").
## Every control the game uses is listed here once: keyboard keys, controller buttons/sticks, and the phone
## buttons (scripts/mobile_controls.gd presses the same actions). Hero scripts only ask for actions
## ("attack", "ability_primary" ...) — never for raw keys — so a button can never be "connected" for one
## hero and dead for another.
##   • Right stick / screen drag turns the camera, never the hero.
##   • The player can re-map keys; the map is saved in user://controls.cfg.
##   • The last control pressed shows at the top of the screen (F8 hides / shows it) so it is easy to see
##     that every button works.

signal action_pressed(action: String, device: String)

const CONFIG_PATH := "user://controls.cfg"
const STICK_DEADZONE := 0.22
const CAMERA_STICK_SPEED := 820.0

## action: [label, keys, controller buttons, controller axis ([axis, direction]) or []]
## Controller names use the PlayStation layout: Cross = bottom, Circle = right, Square = left, Triangle = top.
const ACTIONS := {
	"move_forward": ["Move forward", [KEY_W, KEY_UP], [], [JOY_AXIS_LEFT_Y, -1.0]],
	"move_back": ["Move back", [KEY_S, KEY_DOWN], [], [JOY_AXIS_LEFT_Y, 1.0]],
	"move_left": ["Move left", [KEY_A, KEY_LEFT], [], [JOY_AXIS_LEFT_X, -1.0]],
	"move_right": ["Move right", [KEY_D, KEY_RIGHT], [], [JOY_AXIS_LEFT_X, 1.0]],
	"jump": ["Jump", [KEY_SPACE], [JOY_BUTTON_A], []],
	"attack": ["Attack (Square)", [KEY_F], [JOY_BUTTON_X], []],
	"ability_secondary": ["Power 2 / Heavy (Triangle)", [KEY_R], [JOY_BUTTON_Y], []],
	"dash": ["Dodge / Dash (Circle)", [KEY_V, KEY_CTRL], [JOY_BUTTON_B], []],
	"ability_primary": ["Power 1 (R1)", [KEY_Q], [JOY_BUTTON_RIGHT_SHOULDER], []],
	"ability_ultimate": ["Ultimate (R2)", [KEY_X], [], [JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"fire": ["Fire gun (L1)", [KEY_G], [JOY_BUTTON_LEFT_SHOULDER], []],
	"sprint": ["Sprint / Super speed (L2)", [KEY_SHIFT], [], [JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"interact": ["Interact / Car door (D-pad up)", [KEY_E], [JOY_BUTTON_DPAD_UP], []],
	"arsenal_a": ["Weapon W1 (D-pad left)", [KEY_4], [JOY_BUTTON_DPAD_LEFT], []],
	"arsenal_b": ["Weapon W2 (D-pad right)", [KEY_5], [JOY_BUTTON_DPAD_RIGHT], []],
	"weapon_next": ["Next gun (D-pad down)", [KEY_T], [JOY_BUTTON_DPAD_DOWN], []],
	"map": ["Map (Select)", [KEY_M], [JOY_BUTTON_BACK], []],
	"character_select": ["Change hero", [KEY_C], [], []],
	"face_zoom": ["Face zoom (R3)", [KEY_Y], [JOY_BUTTON_RIGHT_STICK], []],
	"descend": ["Fly down (L3)", [KEY_Z], [JOY_BUTTON_LEFT_STICK], []],
	"star_laser": ["Star laser", [KEY_L], [], []],
	"ziking_skill": ["Sword skill", [KEY_J], [], []],
	"ziking_power": ["Ziking power", [KEY_H], [], []],
	"aim_scope": ["Sniper scope", [KEY_K], [], []],
	"climb": ["Climb", [KEY_B], [], []],
}

var last_action := ""
var last_device := ""
var show_last_input := true
var _layer: CanvasLayer
var _label: Label
var _label_timer := 0.0
var _last_event_device := "keyboard"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply_defaults()
	load_controls()
	_build_label()

## Puts every action into Godot's Input Map with its keys, buttons and stick directions. Keys a script
## added earlier stay; anything missing is added, so no action is ever left without a control.
func apply_defaults() -> void:
	for action in ACTIONS:
		var spec: Array = ACTIONS[action]
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		for k in spec[1]:
			if not _has_key(action, k):
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(action, ev)
		for b in spec[2]:
			if not _has_joy_button(action, b):
				var jb := InputEventJoypadButton.new()
				jb.button_index = b
				InputMap.action_add_event(action, jb)
		var ax: Array = spec[3]
		if ax.size() == 2 and not _has_axis(action, ax[0], ax[1]):
			var jm := InputEventJoypadMotion.new()
			jm.axis = ax[0]
			jm.axis_value = ax[1]
			InputMap.action_add_event(action, jm)

func _has_key(action: String, k: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and ((ev as InputEventKey).physical_keycode == k or (ev as InputEventKey).keycode == k):
			return true
	return false

func _has_joy_button(action: String, b: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == b:
			return true
	return false

func _has_axis(action: String, axis: int, dir: float) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis == axis and signf((ev as InputEventJoypadMotion).axis_value) == signf(dir):
			return true
	return false

# ------------------------------------------------------------------ re-mapping
## Gives `action` a new keyboard key (replacing its old keys) and saves it.
func remap_key(action: String, physical_key: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			InputMap.action_erase_event(action, ev)
	var nk := InputEventKey.new()
	nk.physical_keycode = physical_key
	InputMap.action_add_event(action, nk)
	save_controls()
	return true

func keys_of(action: String) -> Array:
	var out: Array = []
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				out.append(int((ev as InputEventKey).physical_keycode))
	return out

func save_controls() -> void:
	var cfg := ConfigFile.new()
	for action in ACTIONS:
		cfg.set_value("keys", action, keys_of(action))
	cfg.set_value("debug", "show_last_input", show_last_input)
	cfg.save(CONFIG_PATH)

func load_controls() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	for action in ACTIONS:
		var keys = cfg.get_value("keys", action, null)
		if keys is Array and not (keys as Array).is_empty() and InputMap.has_action(action):
			for ev in InputMap.action_get_events(action):
				if ev is InputEventKey:
					InputMap.action_erase_event(action, ev)
			for k in keys:
				var nk := InputEventKey.new()
				nk.physical_keycode = int(k)
				InputMap.action_add_event(action, nk)
	show_last_input = bool(cfg.get_value("debug", "show_last_input", true))

func reset_controls() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
	apply_defaults()
	save_controls()

# ------------------------------------------------------------------ last input + right stick camera
func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		_last_event_device = "keyboard"
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5):
		_last_event_device = "controller"
	elif event is InputEventScreenTouch:
		_last_event_device = "touch"
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_F8:
		show_last_input = not show_last_input
		save_controls()

func _process(delta: float) -> void:
	# one place notices every action from every device (phone buttons press actions directly)
	for action in ACTIONS:
		if action.begins_with("move_"):
			continue
		if InputMap.has_action(action) and Input.is_action_just_pressed(action):
			_record(action)
	_label_timer = maxf(0.0, _label_timer - delta)
	if _label != null:
		_label.visible = show_last_input and _label_timer > 0.0
	_stick_camera(delta)

func _record(action: String) -> void:
	last_action = action
	last_device = _last_event_device
	if DisplayServer.is_touchscreen_available() and _last_event_device != "controller":
		last_device = "touch" if _last_event_device != "keyboard" else last_device
	action_pressed.emit(action, last_device)
	if _label != null:
		_label.text = "LAST: %s  •  %s" % [String(ACTIONS[action][0]).to_upper(), last_device]
		_label_timer = 2.5
	if OS.is_debug_build():
		print_verbose("%s pressed" % action)

## Right stick turns the camera (never the hero).
func _stick_camera(delta: float) -> void:
	if Input.get_connected_joypads().is_empty():
		return
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if v.length() < STICK_DEADZONE:
		return
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player") if scene != null else null
	if player != null and player.has_method("_rotate_camera"):
		player._rotate_camera(v * CAMERA_STICK_SPEED * delta)

func _build_label() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_label = Label.new()
	_label.name = "LastInput"
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_label.position.y = 4
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0, 0.85))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("outline_size", 4)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.visible = false
	_layer.add_child(_label)
