extends CanvasLayer
class_name BQPauseMenu
## In-mission pause menu (Phase 2). A small pause button sits at the top centre of the screen;
## pressing it (or ESC / the phone's Back button) freezes the mission and shows:
## RESUME · RESTART MISSION · SETTINGS · HOW TO PLAY · HOMEPAGE.
## In an online room the world keeps running for the other players, so the menu opens without
## freezing the game. Leaving the app (home button, phone call) pauses automatically.

signal pause_changed(paused: bool)

const GOLD := Color(1.0, 0.8, 0.28)
const NAVY := Color(0.02, 0.05, 0.11, 0.94)
const HOME_SCENE := "res://scenes/home_page.tscn"

var is_open := false
var pause_button: Button
## Owner: "buttons to reduce in-game background noise". One tap steps the city's background noise
## (traffic, crowds, birds, club / TV / place sounds) 100% > 60% > 30% > OFF; it moves the Settings
## "AREA SOUNDS / AMBIENCE" slider too, so the choice is saved. Music and fight sounds are not touched.
const NOISE_LEVELS := [1.0, 0.6, 0.3, 0.0]
var noise_button: Button
var backdrop: ColorRect
var panel: PanelContainer
var title_label: Label
var note_label: Label
var buttons: Dictionary = {}
var _froze_tree := false

func _ready() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("bq_pause_menu")
	_build_ui()
	_show_menu(false)
	get_viewport().size_changed.connect(_layout)
	_layout()
	get_tree().quit_on_go_back = false

func _build_ui() -> void:
	pause_button = Button.new()
	pause_button.name = "PauseButton"
	pause_button.text = "II"
	pause_button.tooltip_text = "Pause (ESC)"
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.custom_minimum_size = Vector2(58, 46)
	pause_button.size = Vector2(58, 46)
	pause_button.add_theme_font_size_override("font_size", 22)
	pause_button.add_theme_color_override("font_color", GOLD)
	pause_button.add_theme_stylebox_override("normal", _box(Color(0.02, 0.05, 0.11, 0.72), GOLD, 2))
	pause_button.add_theme_stylebox_override("hover", _box(Color(0.06, 0.1, 0.2, 0.9), GOLD, 2))
	pause_button.add_theme_stylebox_override("pressed", _box(Color(0.2, 0.15, 0.04, 0.95), GOLD, 2))
	pause_button.pressed.connect(open_menu)
	add_child(pause_button)

	noise_button = Button.new()
	noise_button.name = "NoiseButton"
	noise_button.tooltip_text = "Background noise (tap to lower)"
	noise_button.focus_mode = Control.FOCUS_NONE
	noise_button.custom_minimum_size = Vector2(112, 46)
	noise_button.size = Vector2(112, 46)
	noise_button.add_theme_font_size_override("font_size", 15)
	noise_button.add_theme_color_override("font_color", GOLD)
	noise_button.add_theme_stylebox_override("normal", _box(Color(0.02, 0.05, 0.11, 0.72), GOLD, 2))
	noise_button.add_theme_stylebox_override("hover", _box(Color(0.06, 0.1, 0.2, 0.9), GOLD, 2))
	noise_button.add_theme_stylebox_override("pressed", _box(Color(0.2, 0.15, 0.04, 0.95), GOLD, 2))
	noise_button.pressed.connect(cycle_noise)
	add_child(noise_button)
	_refresh_noise_label.call_deferred()

	backdrop = ColorRect.new()
	backdrop.name = "PauseBackdrop"
	backdrop.color = Color(0.0, 0.01, 0.03, 0.72)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.add_to_group("bq_modal")
	add_child(backdrop)

	panel = PanelContainer.new()
	panel.name = "PausePanel"
	panel.add_theme_stylebox_override("panel", _box(NAVY, GOLD, 3, 18))
	panel.add_to_group("bq_modal")
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 26)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	title_label = Label.new()
	title_label.text = "PAUSED"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 34)
	title_label.add_theme_color_override("font_color", GOLD)
	column.add_child(title_label)
	var brand := Label.new()
	brand.text = "BQ SQWAD 27  •  LANDLY CITY"
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand.add_theme_font_size_override("font_size", 13)
	brand.add_theme_color_override("font_color", Color(0.8, 0.86, 0.95))
	column.add_child(brand)
	note_label = Label.new()
	note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.add_theme_font_size_override("font_size", 12)
	note_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	column.add_child(note_label)

	_add_button(column, "resume", "▶  RESUME", resume)
	_add_button(column, "restart", "↻  RESTART MISSION", restart_mission)
	_add_button(column, "settings", "⚙  SETTINGS", open_settings)
	_add_button(column, "tutorial", "?  HOW TO PLAY", open_tutorial)
	_add_button(column, "home", "⌂  HOMEPAGE", go_home)

func _add_button(parent: Control, key: String, caption: String, callback: Callable) -> void:
	var b := Button.new()
	b.name = key.capitalize().replace(" ", "") + "Button"
	b.text = caption
	b.custom_minimum_size = Vector2(0, 50)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_stylebox_override("normal", _box(Color(0.07, 0.12, 0.22, 0.95), Color(0.3, 0.42, 0.62), 1, 10))
	b.add_theme_stylebox_override("hover", _box(Color(0.1, 0.17, 0.3, 1.0), GOLD, 2, 10))
	b.add_theme_stylebox_override("focus", _box(Color(0.1, 0.17, 0.3, 1.0), GOLD, 2, 10))
	b.add_theme_stylebox_override("pressed", _box(Color(0.25, 0.18, 0.05, 1.0), GOLD, 2, 10))
	b.pressed.connect(callback)
	parent.add_child(b)
	buttons[key] = b

func _box(bg: Color, border: Color, width := 1, radius := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 10
	s.content_margin_right = 10
	return s

func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	# beside (not on top of) the centred route banner "TURN LEFT IN 6 m"
	pause_button.position = Vector2(vp.x * 0.5 + 172.0, 10)
	noise_button.position = pause_button.position + Vector2(66.0, 0.0)
	var w: float = min(420.0, vp.x - 32.0)
	var h: float = min(520.0, vp.y - 32.0)
	panel.size = Vector2(w, h)
	panel.position = (vp - panel.size) * 0.5

func _show_menu(show: bool) -> void:
	backdrop.visible = show
	panel.visible = show
	pause_button.visible = not show
	noise_button.visible = not show

## True while an online room is active: the world must keep running for the other players.
func _online() -> bool:
	var online := get_node_or_null("/root/BQOnline")
	return online != null and bool(online.get("in_room"))

func open_menu() -> void:
	if is_open:
		return
	is_open = true
	_release_held_input()
	_froze_tree = not _online()
	note_label.text = "" if _froze_tree else "ONLINE ROOM — the city keeps moving for your friends."
	note_label.visible = not _froze_tree
	if _froze_tree:
		get_tree().paused = true
	_show_menu(true)
	_layout()
	(buttons["resume"] as Button).grab_focus()
	pause_changed.emit(true)

func resume() -> void:
	if not is_open:
		return
	is_open = false
	var settings := _settings()
	if settings != null and settings.settings_open:
		settings.close_settings()
	_show_menu(false)
	if _froze_tree:
		get_tree().paused = false
	_froze_tree = false
	pause_changed.emit(false)

func restart_mission() -> void:
	resume()
	get_tree().paused = false
	get_tree().reload_current_scene()

func open_settings() -> void:
	var settings := _settings()
	if settings == null:
		return
	settings.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.visible = false
	if not settings.settings_open:
		settings.toggle_settings()

func open_tutorial() -> void:
	var tutorial := get_tree().get_first_node_in_group("bq_tutorial")
	if tutorial != null and tutorial.has_method("start"):
		resume()  # the guide is hands-on: the hero has to move, jump and fight
		tutorial.start(true)

## Called by the settings / tutorial overlays when they close while the game is paused.
func child_overlay_closed() -> void:
	if is_open:
		panel.visible = true
		(buttons["resume"] as Button).grab_focus()

func go_home() -> void:
	is_open = false
	get_tree().paused = false
	get_tree().change_scene_to_file(HOME_SCENE)

func noise_level() -> float:
	var audio := get_node_or_null("/root/BQGameAudio")
	return float(audio.area_sound_volume) if audio != null else 1.0

func cycle_noise() -> void:
	var cur := noise_level()
	var next := 0.0
	for i in NOISE_LEVELS.size():
		if cur > float(NOISE_LEVELS[i]) + 0.01:
			next = float(NOISE_LEVELS[i]); break
	if cur <= 0.01:
		next = 1.0
	var st := _settings()
	if st != null and st.area_sound_slider != null:
		st.area_sound_slider.value = next   # runs the Settings handler: applies + saves
	var audio := get_node_or_null("/root/BQGameAudio")
	if audio != null and audio.has_method("set_area_sound_volume"):
		audio.set_area_sound_volume(next)
	_refresh_noise_label()

func _refresh_noise_label() -> void:
	if noise_button == null:
		return
	var v := noise_level()
	noise_button.text = "NOISE OFF" if v <= 0.01 else "NOISE %d%%" % int(round(v * 100.0))

func _settings() -> BQGameSettings:
	return get_parent().get_node_or_null("Settings") as BQGameSettings if get_parent() != null else null

func _release_held_input() -> void:
	for action in InputMap.get_actions():
		if not String(action).begins_with("ui_") and Input.is_action_pressed(action):
			Input.action_release(action)
	var mobile := get_parent().get_node_or_null("MobileControls") if get_parent() != null else null
	if mobile != null and mobile.has_method("_release_all"):
		mobile._release_all()

func _unhandled_input(event: InputEvent) -> void:
	var back: bool = event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE)
	if not back:
		return
	get_viewport().set_input_as_handled()
	var settings := _settings()
	if settings != null and settings.settings_open:
		settings.close_settings()
		child_overlay_closed()
	elif is_open:
		resume()
	else:
		open_menu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_open:
			resume()
		else:
			open_menu()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if not is_open and is_inside_tree() and not OS.has_feature("editor") and DisplayServer.get_name() != "headless":
			open_menu()
