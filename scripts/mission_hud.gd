extends CanvasLayer
class_name BQMissionHUD

## Compact, responsive Landly City Mission HUD.
## Displays live distance tracking to the active objective marker,
## clear objective guidance, and an animated victory banner on completion.

@onready var panel: PanelContainer = get_node_or_null("Panel")
@onready var mission_title_label: Label = get_node_or_null("Panel/Margin/VBox/MissionTitle")
@onready var objective_label: Label = get_node_or_null("Panel/Margin/VBox/Objective")
@onready var reward_label: Label = get_node_or_null("Panel/Margin/VBox/Reward")
@onready var status_label: Label = get_node_or_null("Panel/Margin/VBox/Status")

var distance_label: Label
var completion_banner: Control
var banner_title: Label
var banner_subtitle: Label

var current_objective_base := ""
var marker_ref: Node3D
var player_ref: Node3D

func _ready() -> void:
	layer = 20
	_style_panel()
	_build_distance_label()
	_build_completion_banner()

	var mission_system := get_parent().get_node_or_null("MissionSystem")
	if mission_system != null:
		mission_system.mission_changed.connect(_on_mission_changed)
		mission_system.mission_completed.connect(_on_mission_completed)
		if mission_system.has_signal("all_missions_completed"):
			mission_system.all_missions_completed.connect(_on_all_missions_completed)
		_on_mission_changed(mission_system.mission_title, mission_system.objective, mission_system.xp_reward)

func _style_panel() -> void:
	if panel == null:
		return
	# Ensure compact positioning in the top-left with safe margins
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	# Sits under the hero health panel (GameplayHUD, top-left) so they never overlap.
	panel.position = Vector2(22, 122)
	panel.custom_minimum_size = Vector2(330, 0)
	panel.size = Vector2(360, 0)
	panel.call_deferred("reset_size")

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.08, 0.14, 0.88)
	style.border_width_left = 3
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 2
	style.border_color = Color(0.18, 0.72, 0.95, 0.85)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left = 8
	style.content_margin_left = 14
	style.content_margin_top = 10
	style.content_margin_right = 14
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)

	if mission_title_label != null:
		mission_title_label.add_theme_color_override("font_color", Color(0.35, 0.90, 1.0))
		mission_title_label.add_theme_font_size_override("font_size", 14)

	if status_label != null:
		status_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.22))
		status_label.add_theme_font_size_override("font_size", 12)

func _build_distance_label() -> void:
	var vbox := get_node_or_null("Panel/Margin/VBox") as VBoxContainer
	if vbox == null:
		return
	distance_label = Label.new()
	distance_label.name = "DistanceTracker"
	distance_label.text = "⌖ DISTANCE: --"
	distance_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0, 0.9))
	distance_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(distance_label)

func _build_completion_banner() -> void:
	completion_banner = Control.new()
	completion_banner.name = "CompletionBanner"
	completion_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	completion_banner.position = Vector2(-220, -120) # Hidden above screen
	completion_banner.custom_minimum_size = Vector2(440, 90)
	completion_banner.visible = false
	add_child(completion_banner)

	var banner_panel := PanelContainer.new()
	banner_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.12, 0.20, 0.95)
	style.border_width_bottom = 3
	style.border_width_top = 3
	style.border_width_left = 3
	style.border_width_right = 3
	style.border_color = Color(1.0, 0.82, 0.22, 0.95) # Gold celebratory border
	style.corner_radius_top_left = 10
	style.corner_radius_top_right = 10
	style.corner_radius_bottom_right = 10
	style.corner_radius_bottom_left = 10
	banner_panel.add_theme_stylebox_override("panel", style)
	completion_banner.add_child(banner_panel)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	banner_panel.add_child(vbox)

	banner_title = Label.new()
	banner_title.text = "★ SECTOR OBJECTIVE COMPLETED ★"
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_title.add_theme_font_size_override("font_size", 18)
	banner_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.35))
	vbox.add_child(banner_title)

	banner_subtitle = Label.new()
	banner_subtitle.text = "+150 XP EARNED • BQ SQWAD TELEMETRY SYNCD"
	banner_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_subtitle.add_theme_font_size_override("font_size", 13)
	banner_subtitle.add_theme_color_override("font_color", Color(0.75, 0.95, 1.0))
	vbox.add_child(banner_subtitle)

## The mission card fades back after a few seconds so it does not cover the city (report: smaller HUD).
## It lights up again when the mission changes, completes, or the target is in reach. Tap/hover = full.
const FADE_AFTER := 7.0
const FADED_ALPHA := 0.38
var _shown_for := 0.0
func _wake_panel() -> void:
	_shown_for = 0.0

func _process(delta: float) -> void:
	_update_distance_tracker()
	if panel == null:
		return
	_shown_for += delta
	var hover := panel.get_global_rect().has_point(panel.get_global_mouse_position()) and not DisplayServer.is_touchscreen_available()
	var want := 1.0 if (_shown_for < FADE_AFTER or hover) else FADED_ALPHA
	panel.modulate.a = move_toward(panel.modulate.a, want, delta * 1.5)

func _update_distance_tracker() -> void:
	if distance_label == null:
		return

	var scene := get_tree().current_scene
	if scene == null:
		return
	if player_ref == null or not is_instance_valid(player_ref):
		player_ref = scene.get_node_or_null("Player")
	if marker_ref == null or not is_instance_valid(marker_ref):
		marker_ref = scene.get_node_or_null("LandlyObjectiveMarker")

	if player_ref != null and marker_ref != null and marker_ref.visible:
		var dist := player_ref.global_position.distance_to(marker_ref.global_position)
		if dist <= 4.5:
			_wake_panel()
			distance_label.text = "⌖ TARGET IN REACH (INTERACT NOW)"
			distance_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.55))
		else:
			distance_label.text = "⌖ DISTANCE TO TARGET: %d m" % int(dist)
			distance_label.add_theme_color_override("font_color", Color(0.85, 0.95, 1.0, 0.9))
	else:
		distance_label.text = "⌖ ALL SECTOR OBJECTIVES SECURED"

func _on_mission_changed(title: String, objective: String, xp_reward: int) -> void:
	_wake_panel()
	if panel != null:
		panel.call_deferred("reset_size")
	current_objective_base = objective
	if mission_title_label != null:
		mission_title_label.text = "MISSION // " + title.to_upper()
	if objective_label != null:
		objective_label.text = objective
	if reward_label != null:
		reward_label.text = "REWARD: +%d XP" % xp_reward
	if status_label != null:
		status_label.text = "STATUS: ACTIVE"
		status_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.22))

func _on_mission_completed(xp_reward: int) -> void:
	_wake_panel()
	if status_label != null:
		status_label.text = "STATUS: COMPLETED"
		status_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.55))
	_show_completion_banner("OBJECTIVE ACCOMPLISHED!", "+%d XP EARNED • BQ SQWAD REPUTATION +" % xp_reward)

func _on_all_missions_completed() -> void:
	_show_completion_banner("ALL SECTOR MISSIONS COMPLETED!", "LANDLY CITY PATROL CLEARED • EXCELLENT WORK SQUAD")

func _show_completion_banner(headline: String, subline: String) -> void:
	if completion_banner == null:
		return

	banner_title.text = "★ %s ★" % headline
	banner_subtitle.text = subline
	completion_banner.visible = true

	# Center horizontally based on viewport width
	var vp_width := get_viewport().get_visible_rect().size.x
	completion_banner.position = Vector2(vp_width * 0.5 - 220, -110)

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(completion_banner, "position:y", 28.0, 0.45)
	tween.tween_interval(2.6)
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(completion_banner, "position:y", -110.0, 0.35)
	await tween.finished
	completion_banner.visible = false
