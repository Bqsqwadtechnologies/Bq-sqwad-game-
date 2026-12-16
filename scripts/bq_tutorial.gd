extends CanvasLayer
class_name BQTutorial
## First-time tutorial (Phase 2). The first time a player enters Landly City, a short guide walks
## them through the controls one step at a time. Each step finishes by itself when the player does
## the thing (moves, turns the camera, jumps...), or with NEXT. SKIP ends it. It never shows again
## after it is finished or skipped, and can be replayed from the pause menu's HOW TO PLAY.

signal finished(skipped: bool)

const SAVE_PATH := "user://bq_tutorial.cfg"
const GOLD := Color(1.0, 0.8, 0.28)

## Each step: title, text for phones, text for keyboard, and what completes it.
const STEPS := [
	{"title": "MOVE", "touch": "Drag the joystick on the left to walk around Landly City.", "keys": "Use W A S D or the arrow keys to walk around Landly City.", "done": "move"},
	{"title": "LOOK AROUND", "touch": "Drag anywhere on the right side of the screen to turn the camera.", "keys": "Move the mouse to turn the camera.", "done": "look"},
	{"title": "JUMP", "touch": "Tap JUMP. Hold SPRINT to run faster.", "keys": "Press SPACE to jump. Hold SHIFT to sprint.", "done": "jump"},
	{"title": "FIGHT", "touch": "Tap ATTACK to strike, or FIRE to shoot.", "keys": "Press F to attack, or G / right mouse to fire.", "done": "attack"},
	{"title": "HERO POWER", "touch": "Tap PWR to use your hero's power. SPEC and SURGE are stronger moves.", "keys": "Press Q for your hero's power. R is SPECIAL, X is SURGE.", "done": "power"},
	{"title": "ACTION", "touch": "Walk up to cars, doors and shops, then tap ACTION to use them.", "keys": "Walk up to cars, doors and shops, then press E to use them.", "done": "interact"},
	{"title": "FIVE HEROES", "touch": "Tap CHARACTER to switch between Goodshina, Star, Ziking, Ella and EP.", "keys": "Press C to switch between Goodshina, Star, Ziking, Ella and EP.", "done": "hero"},
	{"title": "MISSION & MAP", "touch": "Your mission is on the top left. Open the MAP to find the gold marker.", "keys": "Your mission is on the top left. Press M to open the map and find the gold marker.", "done": "map"},
	{"title": "READY", "touch": "Tap II at the top any time to pause. Replay this guide from HOW TO PLAY.", "keys": "Press ESC any time to pause. Replay this guide from HOW TO PLAY.", "done": "next"},
]

var step := -1
var active := false
var card: PanelContainer
var counter_label: Label
var title_label: Label
var body_label: Label
var next_button: Button
var skip_button: Button
var _start_pos := Vector3.ZERO
var _look_amount := 0.0
var _step_time := 0.0
var _complete_wait := -1.0
var _seen: Dictionary = {}   # actions pressed during this step (key presses, touch buttons, HUD buttons)
const WATCHED := ["jump", "attack", "fire", "ability_primary", "ability_secondary", "ability_ultimate", "interact", "character_select", "map"]

static func is_done() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	return bool(cfg.get_value("tutorial", "done", false))

static func set_done(done: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("tutorial", "done", done)
	cfg.save(SAVE_PATH)

func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("bq_tutorial")
	_build_ui()
	card.visible = false
	get_viewport().size_changed.connect(_layout)
	if (not is_done() or _run_next()) and DisplayServer.get_name() != "headless":
		_auto_start.call_deferred()

## First visit: wait for the opening city flyover and the hero's entrance, then begin.
func _auto_start() -> void:
	await get_tree().create_timer(1.5).timeout
	while is_inside_tree() and _flyover_running():
		await get_tree().create_timer(0.5).timeout
	if not is_inside_tree() or active:
		return
	# The tutorial is optional: new players are asked first (unless they chose PLAY THE TUTORIAL
	# from Settings, or turned off "Show control tips for new players").
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	if bool(cfg.get_value("tutorial", "run_next", false)):
		cfg.set_value("tutorial", "run_next", false)
		cfg.save(SAVE_PATH)
		start(false)
		return
	if not BQControlsGuide.tips_enabled() or BQControlsGuide.asked_before():
		return
	var guide := get_tree().get_first_node_in_group("bq_controls_guide")
	if guide == null:
		start(false)
		return
	var wants: bool = await guide.ask_new_player()
	if wants and is_inside_tree() and not active:
		start(false)
	elif not wants:
		set_done(true)

static func _run_next() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	return bool(cfg.get_value("tutorial", "run_next", false))

func _flyover_running() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.get_node_or_null("CityFlyover") != null

func _touch() -> bool:
	return OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()

func _build_ui() -> void:
	card = PanelContainer.new()
	card.name = "TutorialCard"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.11, 0.9)
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", sb)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(col)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", GOLD)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_label)
	counter_label = Label.new()
	counter_label.add_theme_font_size_override("font_size", 13)
	counter_label.add_theme_color_override("font_color", Color(0.7, 0.78, 0.9))
	top.add_child(counter_label)
	body_label = Label.new()
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.add_theme_font_size_override("font_size", 16)
	body_label.custom_minimum_size = Vector2(0, 44)
	col.add_child(body_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	skip_button = Button.new()
	skip_button.text = "SKIP TUTORIAL"
	skip_button.focus_mode = Control.FOCUS_NONE
	skip_button.custom_minimum_size = Vector2(130, 38)
	skip_button.pressed.connect(skip)
	row.add_child(skip_button)
	next_button = Button.new()
	next_button.text = "NEXT  ▶"
	next_button.focus_mode = Control.FOCUS_NONE
	next_button.custom_minimum_size = Vector2(110, 38)
	next_button.add_theme_color_override("font_color", GOLD)
	next_button.pressed.connect(next_step)
	row.add_child(next_button)

func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	var w: float = min(440.0, vp.x - 32.0)
	card.size = Vector2(w, 0)
	card.reset_size()
	card.size.x = w
	# Keep clear of the mission panel (top left) on wide screens, centred on narrow ones.
	var x: float = (vp.x - w) * 0.5
	if vp.x >= w + 540.0:
		x = max(x, 516.0)
	card.position = Vector2(clamp(x, 16.0, max(16.0, vp.x - w - 16.0)), 190)   # below route banner, weapon bar and wallet

## Begin (or replay) the tutorial from the first step.
func start(replay := false) -> void:
	active = true
	_go(0)
	card.visible = true
	if replay:
		next_button.grab_focus.call_deferred()

func next_step() -> void:
	if not active:
		return
	if step >= STEPS.size() - 1:
		_finish(false)
	else:
		_go(step + 1)

func skip() -> void:
	if active:
		_finish(true)

func _finish(skipped: bool) -> void:
	active = false
	step = -1
	card.visible = false
	set_done(true)
	finished.emit(skipped)

func _go(index: int) -> void:
	step = index
	_complete_wait = -1.0
	_step_time = 0.0
	_look_amount = 0.0
	_seen.clear()
	var p := _player()
	_start_pos = p.global_position if p != null else Vector3.ZERO
	var s: Dictionary = STEPS[index]
	title_label.text = String(s["title"])
	counter_label.text = "%d / %d" % [index + 1, STEPS.size()]
	body_label.text = String(s["touch"] if _touch() else s["keys"])
	next_button.text = "LET'S GO!" if index == STEPS.size() - 1 else "NEXT  ▶"
	title_label.add_theme_color_override("font_color", GOLD)
	_layout()

func current_goal() -> String:
	return String(STEPS[step]["done"]) if active and step >= 0 else ""

func _player() -> Node3D:
	var scene := get_tree().current_scene
	return scene.get_node_or_null("Player") as Node3D if scene != null else null

func _input(event: InputEvent) -> void:
	if not active or get_tree().paused:
		return
	for a in WATCHED:
		if InputMap.has_action(a) and event.is_action_pressed(a):
			_seen[a] = true
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look_amount += (event as InputEventMouseMotion).relative.length()
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask != 0:
		_look_amount += (event as InputEventMouseMotion).relative.length()
	elif event is InputEventScreenDrag:
		_look_amount += (event as InputEventScreenDrag).relative.length()

func _process(delta: float) -> void:
	if not active or get_tree().paused:
		return
	_step_time += delta
	for a in WATCHED:
		if InputMap.has_action(a) and (Input.is_action_just_pressed(a) or Input.is_action_pressed(a)):
			_seen[a] = true
	if _complete_wait >= 0.0:
		_complete_wait -= delta
		if _complete_wait <= 0.0:
			next_step()
		return
	if _step_time > 0.4 and _goal_met():
		# Show a tick, then move on by itself.
		title_label.text = String(STEPS[step]["title"]) + "  ✓"
		title_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.55))
		_complete_wait = 0.7

func _goal_met() -> bool:
	match current_goal():
		"move":
			var p := _player()
			return p != null and Vector2(p.global_position.x - _start_pos.x, p.global_position.z - _start_pos.z).length() > 3.0
		"look":
			return _look_amount > 220.0
		"jump":
			return _seen.has("jump")
		"attack":
			return _seen.has("attack") or _seen.has("fire")
		"power":
			return _seen.has("ability_primary") or _seen.has("ability_secondary") or _seen.has("ability_ultimate")
		"interact":
			return _seen.has("interact")
		"hero":
			return _seen.has("character_select")
		"map":
			return _seen.has("map")
	return false
