extends CanvasLayer
class_name BQEndOfMissionScreen

## End-of-mission reward and debriefing modal.
## Shows total XP earned, sector completion stats, Replay Option, and BQ Credits access.

const CREDITS_SCREEN := preload("res://scripts/bq_credits_screen.gd")

signal replayed
signal closed

var total_xp := 700
var hero_name := "Ziking"

func _ready() -> void:
	layer = 90
	_build_ui()
	# you won: flowers and confetti fall, coins spray from the reward card
	BQCelebration.flowers_rain(self, 80, 3.4)
	var vp := get_viewport().get_visible_rect().size
	BQCelebration.coin_spray(self, vp * 0.5, 26)

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	# Dimmed background
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.01, 0.04, 0.08, 0.88)
	root.add_child(backdrop)

	# Dialog Card
	var card := PanelContainer.new()
	card.name = "RewardCard"
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(460, 360)
	card.position = Vector2(-230, -180)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.08, 0.14, 0.96)
	style.border_width_bottom = 3
	style.border_width_top = 3
	style.border_width_left = 3
	style.border_width_right = 3
	style.border_color = Color(0.2, 0.78, 1.0, 0.95)
	style.corner_radius_top_left = 12
	style.corner_radius_top_right = 12
	style.corner_radius_bottom_right = 12
	style.corner_radius_bottom_left = 12
	style.content_margin_left = 28
	style.content_margin_top = 22
	style.content_margin_right = 28
	style.content_margin_bottom = 22
	card.add_theme_stylebox_override("panel", style)
	root.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	# Header
	var header := Label.new()
	header.text = "★ SECTOR DEBRIEFING ★"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 22)
	header.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	vbox.add_child(header)

	var sub := Label.new()
	sub.text = "LANDLY CITY STARTER OPERATIONS COMPLETE"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	vbox.add_child(sub)

	var div := ColorRect.new()
	div.custom_minimum_size = Vector2(0, 1)
	div.color = Color(0.18, 0.45, 0.7, 0.5)
	vbox.add_child(div)

	# Stats Grid
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(grid)

	_add_stat(grid, "XP REWARD EARNED:", "+%d XP" % total_xp, Color(0.35, 1.0, 0.55))
	_add_stat(grid, "DISTRICT STATUS:", "100% SECURED", Color(0.35, 0.9, 1.0))
	_add_stat(grid, "OPERATING HERO:", hero_name.to_upper(), Color(1.0, 0.85, 0.35))
	_add_stat(grid, "FACTION REPUTATION:", "BQ SQWAD HONORED", Color(0.85, 0.95, 1.0))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	vbox.add_child(spacer)

	# Action Buttons
	var btn_box := HBoxContainer.new()
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_box.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_box)

	# Replay Button
	var replay_btn := _create_btn("REPLAY MISSIONS", Color(0.18, 0.65, 0.95))
	btn_box.add_child(replay_btn)
	replay_btn.pressed.connect(_on_replay_pressed)

	# BQ Credits Button
	var credits_btn := _create_btn("BQ CREDITS", Color(1.0, 0.82, 0.22))
	btn_box.add_child(credits_btn)
	credits_btn.pressed.connect(_on_credits_pressed)

	# Continue Exploring Button
	var continue_btn := _create_btn("CONTINUE PATROL", Color(0.4, 0.48, 0.58))
	btn_box.add_child(continue_btn)
	continue_btn.pressed.connect(func():
		closed.emit()
		queue_free()
	)

func _add_stat(parent: Control, label: String, val: String, val_color: Color) -> void:
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.7, 0.82, 0.92))
	parent.add_child(l)

	var v := Label.new()
	v.text = val
	v.add_theme_font_size_override("font_size", 14)
	v.add_theme_color_override("font_color", val_color)
	parent.add_child(v)

func _create_btn(text: String, accent: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 42)
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	
	var s := StyleBoxFlat.new()
	s.bg_color = Color(accent.r * 0.25, accent.g * 0.25, accent.b * 0.25, 0.9)
	s.border_width_bottom = 2
	s.border_width_top = 2
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_color = accent
	s.corner_radius_top_left = 6
	s.corner_radius_top_right = 6
	s.corner_radius_bottom_right = 6
	s.corner_radius_bottom_left = 6
	b.add_theme_stylebox_override("normal", s)
	return b

func _on_replay_pressed() -> void:
	replayed.emit()
	var mission_system := get_tree().current_scene.get_node_or_null("MissionSystem")
	if mission_system != null and mission_system.has_method("start_mission"):
		mission_system.start_mission(0)
	queue_free()

func _on_credits_pressed() -> void:
	var cred := CREDITS_SCREEN.new()
	get_tree().current_scene.add_child(cred)
