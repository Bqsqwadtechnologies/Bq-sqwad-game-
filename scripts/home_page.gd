extends Control
class_name BQHomePage

## Official BQ Sqwad Game Homepage & Mission Hub
## Connects Landly City Free Roam, Operation: Dark Horizon missions (1-6),
## Overlord Vortex Boss Raid, and Hero Roster (Ziking, Goodshina, Star, Ella, EP).

const MAIN_SCENE_PATH := "res://scenes/main.tscn"
const LOBBY_BG_PATH := "res://assets/ui/lobby_background.jpg"
const CREDITS_SCREEN := preload("res://scripts/bq_credits_screen.gd")
const GAME_SETTINGS := preload("res://scripts/game_settings.gd")

const MISSIONS := [
	{
		"index": 0,
		"title": "Signal in Landly City",
		"sector": "Commercial Boulevard",
		"objective": "Investigate the anomalous telemetry beacon on Commercial Boulevard.",
		"xp": 150,
		"credits": 30
	},
	{
		"index": 1,
		"title": "Secure Tactical Arena",
		"sector": "Tactical Arena (Boss Raid)",
		"objective": "Defeat Overlord Vortex and secure the defensive relay.",
		"xp": 200,
		"credits": 50
	},
	{
		"index": 2,
		"title": "Report to BQ Sqwad HQ",
		"sector": "HQ Bastion Canopy",
		"objective": "Deliver recovered intelligence to the central command canopy.",
		"xp": 350,
		"credits": 75
	},
	{
		"index": 3,
		"title": "Dark Horizon: Power Substation",
		"sector": "Auxiliary Grid Node",
		"objective": "Neutralize Overlord Vortex auxiliary power node and reboot relay.",
		"xp": 300,
		"credits": 60
	},
	{
		"index": 4,
		"title": "Dark Horizon: Cipher Bastion",
		"sector": "Commercial Alley",
		"objective": "Decrypt the scrambled communications terminal in the alley.",
		"xp": 400,
		"credits": 90
	},
	{
		"index": 5,
		"title": "Dark Horizon: Skyward Extraction",
		"sector": "HQ Skydeck",
		"objective": "Assemble squad at the BQ Sqwad HQ Skydeck for tactical extraction.",
		"xp": 500,
		"credits": 120
	}
]

const HEROES := [
	{
		"id": "ziking",
		"codename": "Ziking",
		"real_name": "Isaac Umogane",
		"role": "Squad Leader / Tactical Mind",
		"superpower": "Absolute Command Field & Kinetic Guard",
		"stats": "HP 120  •  SPD 7.0  •  PWR 40",
		"color": Color(0.2, 0.75, 1.0)
	},
	{
		"id": "goodshina",
		"codename": "Goodshina",
		"real_name": "Goodness Umogane",
		"role": "Stealth / Recon Specialist",
		"superpower": "Disappearance, Teleportation & Yellow Electricity",
		"stats": "HP 90  •  SPD 8.5  •  PWR 35",
		"color": Color(1.0, 0.85, 0.2)
	},
	{
		"id": "star",
		"codename": "Star",
		"real_name": "Esther Umogane",
		"role": "Aerial Combat & Striker",
		"superpower": "Flight, Energy Burst & Twin Blades",
		"stats": "HP 100  •  SPD 9.0  •  PWR 38",
		"color": Color(1.0, 0.4, 0.75)
	},
	{
		"id": "ella",
		"codename": "Ella",
		"real_name": "Emmanuella Umogane",
		"role": "Technology & Ring Teleportation",
		"superpower": "Ring Teleportation & Technology Constructs",
		"stats": "HP 95  •  SPD 6.5  •  PWR 32",
		"color": Color(0.3, 0.95, 0.7)
	},
	{
		"id": "ep",
		"codename": "EP",
		"real_name": "Ephraim Umogane",
		"role": "Super Speed & Blade Striker",
		"superpower": "Super Speed & Energy Blade Projection",
		"stats": "HP 105  •  SPD 12.0  •  PWR 34",
		"color": Color(0.35, 0.65, 1.0)
	}
]

# UI Nodes
var credits_label: Label
var energy_label: Label
var profile_name_label: Label
var profile_rank_label: Label
var mission_title_label: Label
var mission_sector_label: Label
var mission_desc_label: Label
var mission_reward_label: Label
var hero_name_label: Label
var hero_role_label: Label
var hero_power_label: Label
var hero_stats_label: Label

var play_button: Button
var mission_modal: PanelContainer
var hero_modal: PanelContainer
var notice_label: Label
var notice_timer := 0.0
var pulse_time := 0.0

var selected_mission_index := 0
var current_hero_id := "ziking"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sync_state()
	_build_ui()
	_refresh_all()
	_connect_state_signals()

func _process(delta: float) -> void:
	pulse_time += delta * 3.5
	if is_instance_valid(play_button):
		var glow := (sin(pulse_time) + 1.0) * 0.5
		play_button.modulate = Color(1.0 + glow * 0.15, 1.0 + glow * 0.3, 1.0 + glow * 0.45)
	if notice_timer > 0.0:
		notice_timer -= delta
		if notice_timer <= 0.0 and is_instance_valid(notice_label):
			notice_label.visible = false

func _sync_state() -> void:
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		if "active_character_id" in state and not String(state.active_character_id).is_empty():
			current_hero_id = String(state.active_character_id)
		if "selected_mission_index" in state:
			selected_mission_index = int(state.selected_mission_index)

func _connect_state_signals() -> void:
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		if state.has_signal("credits_changed") and not state.credits_changed.is_connected(_on_credits_changed):
			state.credits_changed.connect(_on_credits_changed)
		if state.has_signal("profile_changed") and not state.profile_changed.is_connected(_on_profile_changed):
			state.profile_changed.connect(_on_profile_changed)

func _build_ui() -> void:
	# 1. Background Image (Lobby Backdrop)
	var bg := TextureRect.new()
	bg.name = "LobbyBackground"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists(LOBBY_BG_PATH):
		bg.texture = load(LOBBY_BG_PATH)
	add_child(bg)

	# 2. Cyber Vignette Tint for readability
	var overlay := ColorRect.new()
	overlay.name = "CyberOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.015, 0.035, 0.075, 0.72)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	# 3. Main Outer Margin
	var root_margin := MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 24)
	root_margin.add_theme_constant_override("margin_right", 24)
	root_margin.add_theme_constant_override("margin_top", 16)
	root_margin.add_theme_constant_override("margin_bottom", 16)
	add_child(root_margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 14)
	root_margin.add_child(main_vbox)

	# Top Bar
	_build_top_bar(main_vbox)

	# Center Action Dashboard (3 Columns)
	_build_dashboard_grid(main_vbox)

	# Bottom Navigation Dock
	_build_bottom_dock(main_vbox)

	# Modals & Overlays
	_build_mission_modal()
	_build_hero_modal()
	_build_notice_banner()

func _build_top_bar(parent: VBoxContainer) -> void:
	var top_bar := HBoxContainer.new()
	top_bar.custom_minimum_size = Vector2(0, 56)
	top_bar.add_theme_constant_override("separation", 14)
	parent.add_child(top_bar)

	# Left: User Profile Pill
	var profile_panel := PanelContainer.new()
	var profile_style := StyleBoxFlat.new()
	profile_style.bg_color = Color(0.03, 0.07, 0.14, 0.92)
	profile_style.border_color = Color(0.2, 0.65, 0.95, 0.85)
	profile_style.set_border_width_all(2)
	profile_style.set_corner_radius_all(10)
	profile_style.content_margin_left = 12
	profile_style.content_margin_right = 16
	profile_style.content_margin_top = 6
	profile_style.content_margin_bottom = 6
	profile_panel.add_theme_stylebox_override("panel", profile_style)
	top_bar.add_child(profile_panel)

	var profile_hbox := HBoxContainer.new()
	profile_hbox.add_theme_constant_override("separation", 10)
	profile_panel.add_child(profile_hbox)

	var avatar_box := PanelContainer.new()
	avatar_box.custom_minimum_size = Vector2(40, 40)
	var av_style := StyleBoxFlat.new()
	av_style.bg_color = Color(0.1, 0.42, 0.8, 1.0)
	av_style.set_corner_radius_all(8)
	avatar_box.add_theme_stylebox_override("panel", av_style)
	var av_lbl := Label.new()
	av_lbl.text = "BQ"
	av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	avatar_box.add_child(av_lbl)
	profile_hbox.add_child(avatar_box)

	var p_text := VBoxContainer.new()
	p_text.add_theme_constant_override("separation", 1)
	profile_hbox.add_child(p_text)

	profile_name_label = Label.new()
	profile_name_label.text = "ZIKING (LEADER)"
	profile_name_label.add_theme_font_size_override("font_size", 15)
	profile_name_label.add_theme_color_override("font_color", Color(0.9, 0.96, 1.0))
	p_text.add_child(profile_name_label)

	profile_rank_label = Label.new()
	profile_rank_label.text = "LVL 12  •  TACTICAL PROTECTOR"
	profile_rank_label.add_theme_font_size_override("font_size", 11)
	profile_rank_label.add_theme_color_override("font_color", Color(0.45, 0.8, 1.0))
	p_text.add_child(profile_rank_label)

	# Middle Spacer
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	# Right: Energy & BQ Credits Bar
	var econ_row := HBoxContainer.new()
	econ_row.add_theme_constant_override("separation", 12)
	top_bar.add_child(econ_row)

	# Energy Pill
	var energy_panel := PanelContainer.new()
	var en_style := StyleBoxFlat.new()
	en_style.bg_color = Color(0.03, 0.08, 0.12, 0.9)
	en_style.border_color = Color(0.2, 0.85, 0.55, 0.85)
	en_style.set_border_width_all(2)
	en_style.set_corner_radius_all(10)
	en_style.content_margin_left = 12
	en_style.content_margin_right = 8
	en_style.content_margin_top = 4
	en_style.content_margin_bottom = 4
	energy_panel.add_theme_stylebox_override("panel", en_style)
	econ_row.add_child(energy_panel)

	var en_hbox := HBoxContainer.new()
	en_hbox.add_theme_constant_override("separation", 6)
	energy_panel.add_child(en_hbox)

	energy_label = Label.new()
	energy_label.text = "⚡ 120 / 120"
	energy_label.add_theme_font_size_override("font_size", 14)
	energy_label.add_theme_color_override("font_color", Color(0.35, 0.95, 0.6))
	en_hbox.add_child(energy_label)

	var refill_btn := Button.new()
	refill_btn.text = "+"
	refill_btn.custom_minimum_size = Vector2(28, 28)
	refill_btn.pressed.connect(_on_refill_energy_pressed)
	en_hbox.add_child(refill_btn)

	# Blue BQ Credits Counter
	var credits_panel := PanelContainer.new()
	var cr_style := StyleBoxFlat.new()
	cr_style.bg_color = Color(0.02, 0.08, 0.18, 0.95)
	cr_style.border_color = Color(0.15, 0.75, 1.0, 0.95)
	cr_style.set_border_width_all(2)
	cr_style.set_corner_radius_all(10)
	cr_style.content_margin_left = 14
	cr_style.content_margin_right = 8
	cr_style.content_margin_top = 4
	cr_style.content_margin_bottom = 4
	credits_panel.add_theme_stylebox_override("panel", cr_style)
	econ_row.add_child(credits_panel)

	var cr_hbox := HBoxContainer.new()
	cr_hbox.add_theme_constant_override("separation", 8)
	credits_panel.add_child(cr_hbox)

	credits_label = Label.new()
	credits_label.text = "💎 45,800 BQ"
	credits_label.add_theme_font_size_override("font_size", 14)
	credits_label.add_theme_color_override("font_color", Color(0.28, 0.88, 1.0))
	cr_hbox.add_child(credits_label)

	var store_btn := Button.new()
	store_btn.text = "+"
	store_btn.custom_minimum_size = Vector2(28, 28)
	store_btn.pressed.connect(_open_credits_screen)
	cr_hbox.add_child(store_btn)

func _build_dashboard_grid(parent: VBoxContainer) -> void:
	var grid := HBoxContainer.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", 16)
	parent.add_child(grid)

	# Left Column: Missions / Ops Card
	_build_missions_card(grid)

	# Center Column: Play Live Hero Hub
	_build_center_play_card(grid)

	# Right Column: Hero Roster Card
	_build_hero_card(grid)

func _build_missions_card(parent: HBoxContainer) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(290, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.06, 0.12, 0.88)
	style.border_color = Color(0.18, 0.52, 0.82, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var header := Label.new()
	header.text = "OPERATION: DARK HORIZON"
	header.add_theme_font_size_override("font_size", 14)
	header.add_theme_color_override("font_color", Color(1.0, 0.82, 0.28))
	vbox.add_child(header)

	mission_title_label = Label.new()
	mission_title_label.text = "MISSION 01: SIGNAL IN LANDLY CITY"
	mission_title_label.add_theme_font_size_override("font_size", 16)
	mission_title_label.add_theme_color_override("font_color", Color(0.7, 0.9, 1.0))
	mission_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(mission_title_label)

	mission_sector_label = Label.new()
	mission_sector_label.text = "SECTOR: Commercial Boulevard"
	mission_sector_label.add_theme_font_size_override("font_size", 12)
	mission_sector_label.add_theme_color_override("font_color", Color(0.4, 0.72, 0.95))
	vbox.add_child(mission_sector_label)

	mission_desc_label = Label.new()
	mission_desc_label.text = "Investigate the anomalous telemetry beacon on Commercial Boulevard."
	mission_desc_label.add_theme_font_size_override("font_size", 12)
	mission_desc_label.add_theme_color_override("font_color", Color(0.8, 0.86, 0.92))
	mission_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_desc_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(mission_desc_label)

	mission_reward_label = Label.new()
	mission_reward_label.text = "REWARD: +150 XP  •  💎 +30 BQ"
	mission_reward_label.add_theme_font_size_override("font_size", 13)
	mission_reward_label.add_theme_color_override("font_color", Color(0.3, 0.95, 0.65))
	vbox.add_child(mission_reward_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	var launch_btn := Button.new()
	launch_btn.text = "▶ LAUNCH"
	launch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	launch_btn.custom_minimum_size = Vector2(0, 42)
	launch_btn.pressed.connect(_on_launch_mission_pressed)
	btn_row.add_child(launch_btn)

	var dossier_btn := Button.new()
	dossier_btn.text = "DOSSIER (1-6)"
	dossier_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dossier_btn.custom_minimum_size = Vector2(0, 42)
	dossier_btn.pressed.connect(_open_mission_modal)
	btn_row.add_child(dossier_btn)

func _build_center_play_card(parent: HBoxContainer) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(380, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.09, 0.18, 0.92)
	style.border_color = Color(0.25, 0.88, 1.0, 1.0)
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 18
	style.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var tag := Label.new()
	tag.text = "LANDLY CITY  •  REAL-TIME 3D COMBAT"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", Color(0.4, 0.85, 1.0))
	vbox.add_child(tag)

	var title := Label.new()
	title.text = "PLAY LIVE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	vbox.add_child(title)

	var desc := Label.new()
	desc.text = "Deploy your active hero into Landly City. Free roam districts, tactical combat, and Overlord Vortex boss encounters."
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color(0.72, 0.85, 0.95))
	vbox.add_child(desc)

	# Main Glowing Deploy Button
	play_button = Button.new()
	play_button.text = "🚀 DEPLOY TO LANDLY CITY"
	play_button.custom_minimum_size = Vector2(0, 60)
	play_button.add_theme_font_size_override("font_size", 19)
	play_button.pressed.connect(_on_deploy_pressed)
	vbox.add_child(play_button)

	# Boss Arena Shortcut Button
	var boss_btn := Button.new()
	boss_btn.text = "⚡ OVERLORD VORTEX RAID"
	boss_btn.custom_minimum_size = Vector2(0, 40)
	boss_btn.add_theme_font_size_override("font_size", 13)
	boss_btn.pressed.connect(_on_boss_raid_pressed)
	vbox.add_child(boss_btn)

func _build_hero_card(parent: HBoxContainer) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(290, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.06, 0.12, 0.88)
	style.border_color = Color(0.18, 0.52, 0.82, 0.8)
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	card.add_child(vbox)

	var header := Label.new()
	header.text = "ACTIVE SQUAD OPERATIVE"
	header.add_theme_font_size_override("font_size", 14)
	header.add_theme_color_override("font_color", Color(0.3, 0.9, 1.0))
	vbox.add_child(header)

	hero_name_label = Label.new()
	hero_name_label.text = "ZIKING (ISAAC UMOGANE)"
	hero_name_label.add_theme_font_size_override("font_size", 16)
	hero_name_label.add_theme_color_override("font_color", Color(0.9, 0.96, 1.0))
	vbox.add_child(hero_name_label)

	hero_role_label = Label.new()
	hero_role_label.text = "ROLE: Squad Leader / Controller"
	hero_role_label.add_theme_font_size_override("font_size", 12)
	hero_role_label.add_theme_color_override("font_color", Color(0.4, 0.72, 0.95))
	vbox.add_child(hero_role_label)

	hero_power_label = Label.new()
	hero_power_label.text = "POWER: Absolute Command Field & Kinetic Guard"
	hero_power_label.add_theme_font_size_override("font_size", 12)
	hero_power_label.add_theme_color_override("font_color", Color(0.8, 0.86, 0.92))
	hero_power_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_power_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(hero_power_label)

	hero_stats_label = Label.new()
	hero_stats_label.text = "HP 120  •  SPD 7.0  •  PWR 40"
	hero_stats_label.add_theme_font_size_override("font_size", 13)
	hero_stats_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
	vbox.add_child(hero_stats_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	vbox.add_child(btn_row)

	var switch_btn := Button.new()
	switch_btn.text = "🔄 CHANGE HERO"
	switch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	switch_btn.custom_minimum_size = Vector2(0, 42)
	switch_btn.pressed.connect(_open_hero_modal)
	btn_row.add_child(switch_btn)

	var train_btn := Button.new()
	train_btn.text = "🎯 PRACTICE"
	train_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train_btn.custom_minimum_size = Vector2(0, 42)
	train_btn.pressed.connect(_on_practice_pressed)
	btn_row.add_child(train_btn)

func _build_bottom_dock(parent: VBoxContainer) -> void:
	var dock := HBoxContainer.new()
	dock.custom_minimum_size = Vector2(0, 46)
	dock.alignment = BoxContainer.ALIGNMENT_CENTER
	dock.add_theme_constant_override("separation", 10)
	parent.add_child(dock)

	var tabs := [
		{"label": "🗺️ MISSIONS", "cb": _open_mission_modal},
		{"label": "👥 HERO ROSTER", "cb": _open_hero_modal},
		{"label": "💎 BQ CREDITS", "cb": _open_credits_screen},
		{"label": "⚙️ SETTINGS", "cb": _open_settings_screen},
		{"label": "📜 CREATOR LORE", "cb": _show_lore_notice}
	]

	for tab in tabs:
		var btn := Button.new()
		btn.text = tab["label"]
		btn.custom_minimum_size = Vector2(130, 42)
		btn.pressed.connect(tab["cb"])
		dock.add_child(btn)

func _build_mission_modal() -> void:
	mission_modal = PanelContainer.new()
	mission_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.04, 0.09, 0.95)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	mission_modal.add_theme_stylebox_override("panel", style)
	mission_modal.visible = false
	add_child(mission_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	mission_modal.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	var m_title := Label.new()
	m_title.text = "OPERATION: DARK HORIZON  •  TACTICAL MISSION DOSSIER"
	m_title.add_theme_font_size_override("font_size", 20)
	m_title.add_theme_color_override("font_color", Color(0.25, 0.85, 1.0))
	top_row.add_child(m_title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	var close_btn := Button.new()
	close_btn.text = "✕ CLOSE"
	close_btn.custom_minimum_size = Vector2(90, 36)
	close_btn.pressed.connect(func(): mission_modal.visible = false)
	top_row.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(list_box)

	for m in MISSIONS:
		var row := PanelContainer.new()
		var r_style := StyleBoxFlat.new()
		r_style.bg_color = Color(0.04, 0.08, 0.16, 0.9)
		r_style.border_color = Color(0.18, 0.45, 0.75, 0.7)
		r_style.set_border_width_all(1)
		r_style.set_corner_radius_all(8)
		r_style.content_margin_left = 14
		r_style.content_margin_right = 14
		r_style.content_margin_top = 10
		r_style.content_margin_bottom = 10
		row.add_theme_stylebox_override("panel", r_style)
		list_box.add_child(row)

		var row_hbox := HBoxContainer.new()
		row_hbox.add_theme_constant_override("separation", 14)
		row.add_child(row_hbox)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_hbox.add_child(info)

		var t_lbl := Label.new()
		t_lbl.text = "MISSION %02d: %s" % [int(m["index"]) + 1, String(m["title"]).to_upper()]
		t_lbl.add_theme_font_size_override("font_size", 16)
		t_lbl.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
		info.add_child(t_lbl)

		var s_lbl := Label.new()
		s_lbl.text = "Sector: %s  •  Reward: +%d XP  •  💎 +%d BQ" % [String(m["sector"]), int(m["xp"]), int(m["credits"])]
		s_lbl.add_theme_font_size_override("font_size", 12)
		s_lbl.add_theme_color_override("font_color", Color(0.35, 0.88, 0.6))
		info.add_child(s_lbl)

		var d_lbl := Label.new()
		d_lbl.text = String(m["objective"])
		d_lbl.add_theme_font_size_override("font_size", 12)
		d_lbl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.9))
		info.add_child(d_lbl)

		var sel_btn := Button.new()
		sel_btn.text = "SELECT & DEPLOY"
		sel_btn.custom_minimum_size = Vector2(160, 44)
		var idx: int = int(m["index"])
		sel_btn.pressed.connect(func(): _select_and_launch_mission(idx))
		row_hbox.add_child(sel_btn)

func _build_hero_modal() -> void:
	hero_modal = PanelContainer.new()
	hero_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.04, 0.09, 0.95)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	hero_modal.add_theme_stylebox_override("panel", style)
	hero_modal.visible = false
	add_child(hero_modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	hero_modal.add_child(vbox)

	var top_row := HBoxContainer.new()
	vbox.add_child(top_row)

	var h_title := Label.new()
	h_title.text = "BQ SQWAD  •  HERO ROSTER SELECTION"
	h_title.add_theme_font_size_override("font_size", 20)
	h_title.add_theme_color_override("font_color", Color(0.25, 0.85, 1.0))
	top_row.add_child(h_title)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	var close_btn := Button.new()
	close_btn.text = "✕ CLOSE"
	close_btn.custom_minimum_size = Vector2(90, 36)
	close_btn.pressed.connect(func(): hero_modal.visible = false)
	top_row.add_child(close_btn)

	var grid := HBoxContainer.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", 10)
	vbox.add_child(grid)

	for h in HEROES:
		var h_card := PanelContainer.new()
		h_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var c_style := StyleBoxFlat.new()
		c_style.bg_color = Color(0.04, 0.08, 0.16, 0.92)
		c_style.border_color = h["color"]
		c_style.set_border_width_all(2)
		c_style.set_corner_radius_all(10)
		c_style.content_margin_left = 12
		c_style.content_margin_right = 12
		c_style.content_margin_top = 12
		c_style.content_margin_bottom = 12
		h_card.add_theme_stylebox_override("panel", c_style)
		grid.add_child(h_card)

		var c_vbox := VBoxContainer.new()
		c_vbox.add_theme_constant_override("separation", 8)
		h_card.add_child(c_vbox)

		var name_lbl := Label.new()
		name_lbl.text = String(h["codename"]).to_upper()
		name_lbl.add_theme_font_size_override("font_size", 18)
		name_lbl.add_theme_color_override("font_color", h["color"])
		c_vbox.add_child(name_lbl)

		var real_lbl := Label.new()
		real_lbl.text = String(h["real_name"])
		real_lbl.add_theme_font_size_override("font_size", 11)
		real_lbl.add_theme_color_override("font_color", Color(0.6, 0.75, 0.9))
		c_vbox.add_child(real_lbl)

		var role_lbl := Label.new()
		role_lbl.text = String(h["role"])
		role_lbl.add_theme_font_size_override("font_size", 12)
		role_lbl.add_theme_color_override("font_color", Color(0.8, 0.88, 0.95))
		role_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c_vbox.add_child(role_lbl)

		var pwr_lbl := Label.new()
		pwr_lbl.text = String(h["superpower"])
		pwr_lbl.add_theme_font_size_override("font_size", 11)
		pwr_lbl.add_theme_color_override("font_color", Color(0.7, 0.8, 0.9))
		pwr_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pwr_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		c_vbox.add_child(pwr_lbl)

		var stats_lbl := Label.new()
		stats_lbl.text = String(h["stats"])
		stats_lbl.add_theme_font_size_override("font_size", 11)
		stats_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
		c_vbox.add_child(stats_lbl)

		var pick_btn := Button.new()
		pick_btn.text = "SELECT"
		pick_btn.custom_minimum_size = Vector2(0, 38)
		var hid := String(h["id"])
		pick_btn.pressed.connect(func(): _select_hero(hid))
		c_vbox.add_child(pick_btn)

func _build_notice_banner() -> void:
	notice_label = Label.new()
	notice_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	notice_label.position = Vector2(-280, -90)
	notice_label.size = Vector2(560, 48)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice_label.add_theme_font_size_override("font_size", 16)
	notice_label.add_theme_color_override("font_color", Color(0.3, 0.95, 1.0))
	notice_label.visible = false
	add_child(notice_label)

func _refresh_all() -> void:
	_update_profile_display()
	_update_mission_display()
	_update_hero_display()

func _update_profile_display() -> void:
	var credits := 45800
	var level := 12
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		credits = state.credits if state.credits > 0 else 45800
		level = state.progression_level if state.progression_level > 0 else 12
	if is_instance_valid(credits_label):
		credits_label.text = "💎 %s BQ" % _format_number(credits)
	if is_instance_valid(profile_rank_label):
		profile_rank_label.text = "LVL %d  •  TACTICAL PROTECTOR" % level

func _update_mission_display() -> void:
	var m: Dictionary = MISSIONS[clampi(selected_mission_index, 0, MISSIONS.size() - 1)]
	if is_instance_valid(mission_title_label):
		mission_title_label.text = "MISSION %02d: %s" % [int(m["index"]) + 1, String(m["title"]).to_upper()]
	if is_instance_valid(mission_sector_label):
		mission_sector_label.text = "SECTOR: %s" % String(m["sector"])
	if is_instance_valid(mission_desc_label):
		mission_desc_label.text = String(m["objective"])
	if is_instance_valid(mission_reward_label):
		mission_reward_label.text = "REWARD: +%d XP  •  💎 +%d BQ" % [int(m["xp"]), int(m["credits"])]

func _update_hero_display() -> void:
	var hero_data: Dictionary = HEROES[0]
	for h in HEROES:
		if String(h["id"]) == current_hero_id:
			hero_data = h
			break
	if is_instance_valid(hero_name_label):
		hero_name_label.text = "%s (%s)" % [String(hero_data["codename"]).to_upper(), String(hero_data["real_name"]).to_upper()]
	if is_instance_valid(profile_name_label):
		profile_name_label.text = "%s (OPERATIVE)" % String(hero_data["codename"]).to_upper()
	if is_instance_valid(hero_role_label):
		hero_role_label.text = "ROLE: %s" % String(hero_data["role"])
	if is_instance_valid(hero_power_label):
		hero_power_label.text = "POWER: %s" % String(hero_data["superpower"])
	if is_instance_valid(hero_stats_label):
		hero_stats_label.text = String(hero_data["stats"])

func _select_hero(hero_id: String) -> void:
	current_hero_id = hero_id
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		if state.has_method("set_active_character"):
			state.set_active_character(hero_id)
			state.save_profile()
	_update_hero_display()
	_play_ui_sound(780.0)
	hero_modal.visible = false
	_show_notice("OPERATIVE DEPLOYED: %s" % hero_id.to_upper())

func _select_and_launch_mission(index: int) -> void:
	selected_mission_index = index
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		state.set("selected_mission_index", index)
	_update_mission_display()
	mission_modal.visible = false
	_on_deploy_pressed()

func _on_deploy_pressed() -> void:
	_play_ui_sound(880.0)
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		state.set("selected_mission_index", selected_mission_index)
	get_tree().change_scene_to_file(MAIN_SCENE_PATH)

func _on_boss_raid_pressed() -> void:
	_play_ui_sound(960.0)
	selected_mission_index = 1 # Secure Tactical Arena (Overlord Vortex)
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		state.set("selected_mission_index", selected_mission_index)
	get_tree().change_scene_to_file(MAIN_SCENE_PATH)

func _on_launch_mission_pressed() -> void:
	_on_deploy_pressed()

func _on_practice_pressed() -> void:
	_play_ui_sound(640.0)
	get_tree().change_scene_to_file(MAIN_SCENE_PATH)

func _open_mission_modal() -> void:
	_play_ui_sound(520.0)
	mission_modal.visible = true

func _open_hero_modal() -> void:
	_play_ui_sound(520.0)
	hero_modal.visible = true

func _open_credits_screen() -> void:
	_play_ui_sound(600.0)
	var screen := CREDITS_SCREEN.new()
	add_child(screen)

func _open_settings_screen() -> void:
	_play_ui_sound(520.0)
	var settings := GAME_SETTINGS.new()
	add_child(settings)
	settings.toggle_settings()

func _show_lore_notice() -> void:
	_play_ui_sound(600.0)
	_show_notice("BQ SQWAD: LANDLY CITY • CREATED BY ISAAC UMOGANE")

func _on_refill_energy_pressed() -> void:
	_play_ui_sound(1040.0)
	_show_notice("ENERGY RECHARGED: 120 / 120")

func _on_credits_changed(new_credits: int) -> void:
	if is_instance_valid(credits_label):
		credits_label.text = "💎 %s BQ" % _format_number(new_credits)

func _on_profile_changed() -> void:
	_refresh_all()

func _play_ui_sound(freq: float) -> void:
	if has_node("/root/BQGameAudio"):
		var audio := get_node("/root/BQGameAudio")
		if audio.has_method("play_sfx_tone"):
			audio.play_sfx_tone(freq, 0.08, -8.0)

func _show_notice(text: String) -> void:
	if not is_instance_valid(notice_label): return
	notice_label.text = text
	notice_label.visible = true
	notice_timer = 2.5

func _format_number(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
