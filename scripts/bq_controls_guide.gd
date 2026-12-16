extends CanvasLayer
class_name BQControlsGuide
## CONTROLS GUIDE: a full-screen card that shows every touch button in the colour it has in the game,
## what it does, and its keyboard / controller key. New players are asked once, the first time they
## enter Landly City, whether they want to learn the controls (optional). The guide can be opened again
## any time from Settings → CONTROLS GUIDE, and the step-by-step tutorial can be replayed from there too.

signal closed

const SAVE_PATH := "user://bq_tutorial.cfg"
const GOLD := Color(1.0, 0.8, 0.28)

## [button text, colour, what it does, keyboard key, controller]
const BUTTONS := [
	["JOYSTICK", Color(0.25, 0.6, 1.0), "Drag on the left side to walk. Push it all the way to run.", "W A S D / arrows", "Left stick"],
	["LOOK", Color(0.6, 0.7, 0.85), "Drag on the right side of the screen to turn the camera.", "Mouse", "Right stick"],
	["JUMP", Color(0.18, 0.65, 0.95), "Jump. Tap again near a ledge to grab it. Flying heroes go UP.", "Space", "A / Cross"],
	["SPRINT", Color(0.3, 0.95, 0.85), "Hold to run faster.", "Shift", "Left stick press"],
	["DASH", Color(1.0, 0.78, 0.22), "Quick dodge out of danger. Goodshina's is BLINK.", "V / Ctrl", "B / Circle"],
	["ATTACK", Color(0.95, 0.35, 0.35), "Punch and kick the enemy in front of you.", "F", "X / Square"],
	["FIRE", Color(1.0, 0.55, 0.12), "Shoot straight ahead. Hold to keep firing. Shows SLASH with a sword.", "G / right mouse", "L1"],
	["PWR", Color(0.72, 0.42, 0.95), "Your hero's main power (EP: STORM, Ziking: CONTROL...).", "Q", "R1"],
	["SPEC", Color(0.85, 0.55, 0.98), "Your hero's special move (EP: SPEED, Ziking: GUARD...).", "R", "Y / Triangle"],
	["SURGE", Color(0.25, 0.75, 1.0), "Ultimate: a big blast when it's charged. Name changes per hero.", "X", "R2"],
	["ADV", Color(1.0, 0.32, 0.6), "Advanced hero move.", "-", "-"],
	["WEAPON", Color(0.95, 0.95, 0.95), "Switch to your next gun or weapon.", "T", "D-pad down"],
	["ACTION", Color(0.25, 0.95, 0.55), "Use what's near you: cars, doors, shops, taxis. The label changes (DRIVE, ENTER...).", "E", "D-pad up"],
	["CLIMB", Color(0.55, 1.0, 0.6), "Climb a wall or building in front of you.", "B", "-"],
	["CHARACTER", Color(0.4, 0.9, 1.0), "Switch hero.", "C", "-"],
	["MAP", Color(0.9, 0.9, 0.6), "Open the city map. The gold marker is your mission.", "M", "Select"],
	["II", Color(0.85, 0.85, 0.9), "Pause, settings and HOW TO PLAY.", "Esc", "Start"],
]

var root: Control
var ask_panel: PanelContainer
var guide_panel: PanelContainer

static func asked_before() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	return bool(cfg.get_value("tutorial", "asked", false)) or bool(cfg.get_value("tutorial", "done", false))

static func set_asked() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("tutorial", "asked", true)
	cfg.save(SAVE_PATH)

static func tips_enabled() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	return bool(cfg.get_value("tutorial", "tips", true))

static func set_tips_enabled(on: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("tutorial", "tips", on)
	cfg.save(SAVE_PATH)

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("bq_controls_guide")
	root = Control.new()
	root.name = "ControlsGuideRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.02, 0.06, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

func _panel(name_text: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = name_text
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.11, 0.96)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	p.set_anchors_preset(Control.PRESET_CENTER)
	root.add_child(p)
	return p

func _title(parent: Node, text: String, size := 24) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", GOLD)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, color: Color, cb: Callable, node_name := "") -> Button:
	var b := Button.new()
	b.text = text
	if node_name != "":
		b.name = node_name
	b.custom_minimum_size = Vector2(170, 48)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(color.r * 0.25, color.g * 0.25, color.b * 0.25, 0.95)
	sb.border_color = color
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

## First visit: ask (optional). Returns true if the player wants the tutorial.
func ask_new_player() -> bool:
	if ask_panel != null:
		ask_panel.queue_free()
	ask_panel = _panel("AskPanel")
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	ask_panel.add_child(col)
	_title(col, "WELCOME TO LANDLY CITY")
	var body := Label.new()
	body.text = "New here? Learn the controls in a quick guide.\nIt's optional. You can see every button again any time in SETTINGS → CONTROLS GUIDE."
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(420, 0)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_theme_font_size_override("font_size", 16)
	col.add_child(body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var choice := [false]
	var done := [false]
	_button(row, "YES, SHOW ME", GOLD, func(): choice[0] = true; done[0] = true, "YesButton")
	_button(row, "SEE ALL BUTTONS", Color(0.4, 0.9, 1.0), func(): choice[0] = false; done[0] = true; show_guide.call_deferred(), "AllButtonsButton")
	_button(row, "NO THANKS", Color(0.7, 0.75, 0.85), func(): choice[0] = false; done[0] = true, "NoButton")
	root.visible = true
	_center(ask_panel)
	while not done[0] and is_inside_tree():
		await get_tree().process_frame
	set_asked()
	if is_instance_valid(ask_panel):
		ask_panel.queue_free()
	ask_panel = null
	if guide_panel == null:
		root.visible = false
	return choice[0]

## The full list of buttons.
func show_guide() -> void:
	if guide_panel != null:
		guide_panel.queue_free()
	guide_panel = _panel("GuidePanel")
	var vp := get_viewport().get_visible_rect().size
	guide_panel.custom_minimum_size = Vector2(minf(vp.x - 40.0, 860.0), minf(vp.y - 40.0, 620.0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	guide_panel.add_child(col)
	_title(col, "CONTROLS GUIDE")
	var sub := Label.new()
	sub.text = "Touch button  •  what it does  •  keyboard  •  controller. Some buttons only appear for certain heroes or near cars and buildings."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.72, 0.8, 0.92))
	col.add_child(sub)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "ButtonGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for entry in BUTTONS:
		var chip := PanelContainer.new()
		chip.name = "Chip_" + String(entry[0])
		var sb := StyleBoxFlat.new()
		var c: Color = entry[1]
		sb.bg_color = Color(0.07, 0.09, 0.14, 0.95)
		sb.border_color = c
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		chip.add_theme_stylebox_override("panel", sb)
		chip.custom_minimum_size = Vector2(110, 40)
		var cl := Label.new()
		cl.text = String(entry[0])
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cl.add_theme_font_size_override("font_size", 15)
		chip.add_child(cl)
		grid.add_child(chip)
		var what := Label.new()
		what.text = String(entry[2])
		what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.custom_minimum_size = Vector2(260, 0)
		what.add_theme_font_size_override("font_size", 14)
		grid.add_child(what)
		for k in [entry[3], entry[4]]:
			var kl := Label.new()
			kl.text = String(k)
			kl.custom_minimum_size = Vector2(110, 0)
			kl.add_theme_font_size_override("font_size", 13)
			kl.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
			grid.add_child(kl)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_button(row, "PLAY THE TUTORIAL", GOLD, func(): close_guide(); start_tutorial(), "PlayTutorialButton")
	_button(row, "CLOSE", Color(0.7, 0.75, 0.85), close_guide, "CloseGuideButton")
	root.visible = true
	_center(guide_panel)

func close_guide() -> void:
	if is_instance_valid(guide_panel):
		guide_panel.queue_free()
	guide_panel = null
	if ask_panel == null:
		root.visible = false
	closed.emit()

func is_open() -> bool:
	return root.visible

func start_tutorial() -> void:
	var tutorial := get_tree().get_first_node_in_group("bq_tutorial")
	if tutorial != null and tutorial.has_method("start"):
		tutorial.start(true)
	else:
		# not in the city (e.g. home page): run it the next time the player enters Landly City
		var cfg := ConfigFile.new()
		cfg.load(SAVE_PATH)
		cfg.set_value("tutorial", "done", false)
		cfg.set_value("tutorial", "asked", true)
		cfg.set_value("tutorial", "run_next", true)
		cfg.save(SAVE_PATH)

func _center(p: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	var vp := get_viewport().get_visible_rect().size
	p.size = p.get_combined_minimum_size()
	p.position = (vp - p.size) * 0.5

func _unhandled_input(event: InputEvent) -> void:
	if root.visible and guide_panel != null and event.is_action_pressed("ui_cancel"):
		close_guide()
		get_viewport().set_input_as_handled()
