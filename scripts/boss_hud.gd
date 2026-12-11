extends CanvasLayer
class_name BQBossHUD

## Boss Health and Threat Warning HUD for Overlord Vortex.
## Displays multi-phase HP, Bastion Shield status, and readable mobile telegraph banners.

signal boss_hud_closed

@onready var root_container: Control = get_node_or_null("RootContainer")
@onready var boss_name_label: Label = get_node_or_null("RootContainer/Margin/VBox/Header/BossName")
@onready var phase_label: Label = get_node_or_null("RootContainer/Margin/VBox/Header/PhaseLabel")
@onready var health_bar: ProgressBar = get_node_or_null("RootContainer/Margin/VBox/HealthBar")
@onready var shield_bar: ProgressBar = get_node_or_null("RootContainer/Margin/VBox/ShieldBar")
@onready var banner_panel: PanelContainer = get_node_or_null("RootContainer/BannerPanel")
@onready var banner_label: Label = get_node_or_null("RootContainer/BannerPanel/BannerLabel")

var active_boss: Node = null
var banner_timer := 0.0
var audio_player: AudioStreamPlayer

func _ready() -> void:
	layer = 45
	_ensure_nodes()
	_create_audio_player()
	visible = false

func _ensure_nodes() -> void:
	if root_container != null:
		return
		
	# Build UI procedurally if not instantiated from a pre-made scene
	root_container = Control.new()
	root_container.name = "RootContainer"
	root_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_container)
	
	# Top boss status card
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_container.add_child(margin)
	
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 4)
	margin.add_child(vbox)
	
	var header := HBoxContainer.new()
	header.name = "Header"
	vbox.add_child(header)
	
	boss_name_label = Label.new()
	boss_name_label.name = "BossName"
	boss_name_label.text = "OVERLORD VORTEX"
	boss_name_label.add_theme_font_size_override("font_size", 17)
	boss_name_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.25))
	header.add_child(boss_name_label)
	
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	
	phase_label = Label.new()
	phase_label.name = "PhaseLabel"
	phase_label.text = "[ PHASE 1: KINETIC ASSAULT ]"
	phase_label.add_theme_font_size_override("font_size", 13)
	phase_label.add_theme_color_override("font_color", Color(0.9, 0.8, 0.25))
	header.add_child(phase_label)
	
	# Main Boss Health Bar
	health_bar = ProgressBar.new()
	health_bar.name = "HealthBar"
	health_bar.custom_minimum_size = Vector2(0, 16)
	health_bar.max_value = 1200
	health_bar.value = 1200
	health_bar.show_percentage = false
	var hp_style := StyleBoxFlat.new()
	hp_style.bg_color = Color(0.95, 0.2, 0.2)
	hp_style.corner_radius_top_left = 4
	hp_style.corner_radius_top_right = 4
	hp_style.corner_radius_bottom_right = 4
	hp_style.corner_radius_bottom_left = 4
	health_bar.add_theme_stylebox_override("fill", hp_style)
	vbox.add_child(health_bar)
	
	# Bastion Shield Bar (Cyan)
	shield_bar = ProgressBar.new()
	shield_bar.name = "ShieldBar"
	shield_bar.custom_minimum_size = Vector2(0, 10)
	shield_bar.max_value = 250
	shield_bar.value = 0
	shield_bar.show_percentage = false
	var sh_style := StyleBoxFlat.new()
	sh_style.bg_color = Color(0.15, 0.85, 1.0)
	sh_style.corner_radius_top_left = 3
	sh_style.corner_radius_top_right = 3
	sh_style.corner_radius_bottom_right = 3
	sh_style.corner_radius_bottom_left = 3
	shield_bar.add_theme_stylebox_override("fill", sh_style)
	shield_bar.visible = false
	vbox.add_child(shield_bar)
	
	# Dynamic Warning Banner in Upper-Center Screen
	banner_panel = PanelContainer.new()
	banner_panel.name = "BannerPanel"
	banner_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner_panel.position = Vector2(0, 80)
	banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var banner_box := StyleBoxFlat.new()
	banner_box.bg_color = Color(0.06, 0.08, 0.12, 0.92)
	banner_box.border_width_left = 2
	banner_box.border_width_top = 2
	banner_box.border_width_right = 2
	banner_box.border_width_bottom = 2
	banner_box.border_color = Color(1.0, 0.3, 0.2)
	banner_box.corner_radius_top_left = 6
	banner_box.corner_radius_top_right = 6
	banner_box.corner_radius_bottom_right = 6
	banner_box.corner_radius_bottom_left = 6
	banner_panel.add_theme_stylebox_override("panel", banner_box)
	root_container.add_child(banner_panel)
	
	var b_margin := MarginContainer.new()
	b_margin.add_theme_constant_override("margin_left", 20)
	b_margin.add_theme_constant_override("margin_right", 20)
	b_margin.add_theme_constant_override("margin_top", 8)
	b_margin.add_theme_constant_override("margin_bottom", 8)
	banner_panel.add_child(b_margin)
	
	banner_label = Label.new()
	banner_label.name = "BannerLabel"
	banner_label.text = ""
	banner_label.add_theme_font_size_override("font_size", 15)
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_margin.add_child(banner_label)
	banner_panel.visible = false

func _create_audio_player() -> void:
	audio_player = AudioStreamPlayer.new()
	audio_player.name = "BossAudioPlayer"
	audio_player.bus = "Master"
	add_child(audio_player)

func connect_boss(boss_node: Node) -> void:
	active_boss = boss_node
	visible = false  # shown by _process only while the hero is fighting in the arena
	if boss_node.has_signal("health_changed"):
		boss_node.connect("health_changed", Callable(self, "_on_health_changed"))
	if boss_node.has_signal("shield_state_changed"):
		boss_node.connect("shield_state_changed", Callable(self, "_on_shield_state_changed"))
	if boss_node.has_signal("phase_changed"):
		boss_node.connect("phase_changed", Callable(self, "_on_phase_changed"))
	if boss_node.has_signal("telegraph_warning"):
		boss_node.connect("telegraph_warning", Callable(self, "_on_telegraph_warning"))
	if boss_node.has_signal("defeated"):
		boss_node.connect("defeated", Callable(self, "_on_boss_defeated"))
		
	# Initial sync
	if "max_health" in boss_node:
		health_bar.max_value = float(boss_node.max_health)
	if "health" in boss_node:
		health_bar.value = float(boss_node.health)

func _process(delta: float) -> void:
	# The boss bar used to stay on screen everywhere in the city; show it only during the fight
	if is_instance_valid(active_boss) and active_boss.has_method("_player_engaged"):
		var fighting: bool = (active_boss._player_engaged() and not bool(active_boss.get("defeated_state"))) or banner_timer > 0.0
		if visible != fighting:
			visible = fighting
	if banner_timer > 0.0:
		banner_timer -= delta
		if banner_timer <= 0.0 and banner_panel != null:
			banner_panel.visible = false

func _on_health_changed(current: int, max_val: int) -> void:
	if health_bar != null:
		health_bar.max_value = float(max_val)
		var tween := create_tween()
		tween.tween_property(health_bar, "value", float(current), 0.2)

func _on_shield_state_changed(active: bool, current: float, max_val: float) -> void:
	if shield_bar == null:
		return
	shield_bar.visible = active
	shield_bar.max_value = max_val
	shield_bar.value = current

func _on_phase_changed(phase: int, p_name: String) -> void:
	if phase_label != null:
		phase_label.text = "[ PHASE %d: %s ]" % [phase, p_name]
	show_warning("PHASE %d: %s ENGAGED!" % [phase, p_name], Color(1.0, 0.8, 0.2), 2.8)
	_play_synth_cue(440.0, 0.35)

func _on_telegraph_warning(text: String, w_type: String) -> void:
	var col := Color(1.0, 0.3, 0.2)
	match w_type:
		"shockwave":
			col = Color(1.0, 0.4, 0.1)
			_play_synth_cue(220.0, 0.45)
		"plasma":
			col = Color(1.0, 0.15, 0.2)
			_play_synth_cue(587.3, 0.25)
		"shield":
			col = Color(0.2, 0.85, 1.0)
			_play_synth_cue(329.6, 0.3)
		"stagger":
			col = Color(0.2, 1.0, 0.4)
			_play_synth_cue(659.2, 0.5)
		"overheat":
			col = Color(1.0, 0.1, 0.25)
			_play_synth_cue(880.0, 0.6)
	show_warning(text, col, 2.2)

func show_warning(text: String, col: Color, duration: float = 2.0) -> void:
	if banner_panel == null or banner_label == null:
		return
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", col)
	var sb := banner_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = col
	banner_panel.visible = true
	banner_timer = duration

func _on_boss_defeated() -> void:
	show_warning("OVERLORD VORTEX DESTROYED! SECTOR SECURED!", Color(0.3, 1.0, 0.4), 4.0)
	_play_synth_cue(523.25, 0.8)
	await get_tree().create_timer(3.5).timeout
	visible = false
	boss_hud_closed.emit()

func _play_synth_cue(freq: float, duration: float) -> void:
	if audio_player == null:
		return
	var stream := _generate_procedural_tone(freq, duration)
	audio_player.stream = stream
	audio_player.play()

static func _generate_procedural_tone(freq: float, duration: float) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = 22050
	stream.stereo = false
	var sample_count := int(duration * 22050.0)
	var bytes := PackedByteArray()
	bytes.resize(sample_count)
	for i in range(sample_count):
		var t := float(i) / 22050.0
		var env := maxf(0.0, 1.0 - (float(i) / float(sample_count)))
		var sample := sin(TAU * freq * t) * env
		bytes[i] = int(clampf(128.0 + sample * 120.0, 0.0, 255.0))
	stream.data = bytes
	return stream
