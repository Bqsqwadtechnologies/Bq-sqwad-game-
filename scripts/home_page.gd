extends Control
class_name BQHomePage

## Official BQ Sqwad Game Homepage & Mission Operations Center
## Clean White & Sky-Blue Design System, Fully Scrollable, Dynamic Credits & Missions

const MAIN_SCENE_PATH := "res://scenes/main.tscn"
const GAME_SETTINGS := preload("res://scripts/game_settings.gd")

const MISSION_IMAGES := [
	"res://assets/ui/missions/mission_1.jpg",
	"res://assets/ui/missions/mission_2.jpg",
	"res://assets/ui/missions/mission_3.jpg",
	"res://assets/ui/missions/mission_4.jpg",
	"res://assets/ui/missions/mission_5.jpg",
	"res://assets/ui/missions/mission_6.jpg"
]

## Heroes the player can deploy with right now. Others show as "coming soon".
const PLAYABLE_HEROES := ["ziking", "ep", "star"]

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
		"sector": "Tactical Arena (Boss Encounter)",
		"objective": "Engage Overlord Vortex and secure the defensive relay.",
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
		"objective": "Neutralize auxiliary power node and reboot the power relay.",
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

# UI Node References
var scroll_container: ScrollContainer
var credits_label: Label
var energy_label: Label
var profile_name_label: Label
var profile_rank_label: Label

var mission_tag_label: Label
var mission_title_label: Label
var mission_sector_label: Label
var mission_desc_label: Label
var mission_reward_label: Label

var deploy_button: Button
var mission_image: TextureRect
var hero_photo: TextureRect
var hero_name_label: Label
var hero_role_label: Label
var hero_power_label: Label
var hero_stats_label: Label
var character_modal: PanelContainer
var character_grid: GridContainer
var mission_modal: PanelContainer
var store_modal: PanelContainer
var notice_label: Label
var notice_timer := 0.0

var selected_mission_index := 0
var current_hero_id := "ziking"

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_bold_theme()
	_sync_state()
	_build_ui()
	_refresh_all()
	_connect_state_signals()

func _process(delta: float) -> void:
	if notice_timer > 0.0:
		notice_timer -= delta
		if notice_timer <= 0.0 and is_instance_valid(notice_label):
			notice_label.visible = false

## Makes every label and button on the homepage bold.
func _apply_bold_theme() -> void:
	var bold := FontVariation.new()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.85
	var t := Theme.new()
	t.default_font = bold
	theme = t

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
	# 1. Clean, Crisp White Background
	var bg := ColorRect.new()
	bg.name = "WhiteBackground"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.96, 0.97, 0.99, 1.0) # Modern light neutral
	add_child(bg)

	# 2. Subtle Soft Sky-Blue Top Accent Gradient Band
	var top_accent := ColorRect.new()
	top_accent.name = "TopSkyAccent"
	top_accent.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_accent.offset_bottom = 120.0
	top_accent.color = Color(0.91, 0.95, 1.0, 0.85)
	top_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_accent)

	# 3. Main Full-Screen ScrollContainer (Covering all spaces and scrollable)
	scroll_container = ScrollContainer.new()
	scroll_container.name = "MainScroll"
	scroll_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll_container)

	# 4. Margin Container for generous breathing room
	var margin := MarginContainer.new()
	margin.name = "ScrollMargin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 24)
	scroll_container.add_child(margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.name = "ContentVBox"
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 16)
	margin.add_child(main_vbox)

	# Top Navigation & Status Bar
	_build_top_bar(main_vbox)

	# Brand & Operations Banner
	_build_banner_card(main_vbox)

	# Active Mission Operations Section (Scrollable & Dynamic)
	_build_mission_section(main_vbox)

	# Hero & Character Roster Section (1 active character, More Characters teaser)
	_build_character_section(main_vbox)

	# Additional Actions & Settings Dock
	_build_actions_dock(main_vbox)

	# Modals & Overlays
	_build_mission_modal()
	_build_store_modal()
	_build_character_modal()
	_build_notice_banner()

# -----------------------------------------------------------------------------
# Top Bar: Profile, Real BQ Credits, Energy, Settings
# -----------------------------------------------------------------------------
func _build_top_bar(parent: VBoxContainer) -> void:
	var top_bar := HBoxContainer.new()
	top_bar.custom_minimum_size = Vector2(0, 56)
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_theme_constant_override("separation", 12)
	parent.add_child(top_bar)

	# Profile Card (Pure White Pill)
	var profile_panel := _create_white_card(10, 10, 6)
	profile_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(profile_panel)

	var prof_hbox := HBoxContainer.new()
	prof_hbox.add_theme_constant_override("separation", 10)
	profile_panel.add_child(prof_hbox)

	var av_box := PanelContainer.new()
	av_box.custom_minimum_size = Vector2(38, 38)
	var av_style := StyleBoxFlat.new()
	av_style.bg_color = Color(0.12, 0.55, 0.95, 1.0)
	av_style.set_corner_radius_all(10)
	av_box.add_theme_stylebox_override("panel", av_style)
	prof_hbox.add_child(av_box)

	var av_lbl := Label.new()
	av_lbl.text = "BQ"
	av_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	av_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av_lbl.add_theme_font_size_override("font_size", 13)
	av_lbl.add_theme_color_override("font_color", Color.WHITE)
	av_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	av_box.add_child(av_lbl)

	var prof_vbox := VBoxContainer.new()
	prof_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	prof_hbox.add_child(prof_vbox)

	profile_name_label = Label.new()
	profile_name_label.text = "COMMANDER"
	profile_name_label.add_theme_font_size_override("font_size", 13)
	profile_name_label.add_theme_color_override("font_color", Color(0.08, 0.12, 0.18))
	prof_vbox.add_child(profile_name_label)

	profile_rank_label = Label.new()
	profile_rank_label.text = "LEVEL 1  •  TACTICAL SQUAD"
	profile_rank_label.add_theme_font_size_override("font_size", 10)
	profile_rank_label.add_theme_color_override("font_color", Color(0.40, 0.46, 0.55))
	prof_vbox.add_child(profile_rank_label)

	# Credits Pill (Pure White Card with Dynamic Credits)
	var credits_panel := _create_white_card(12, 12, 6)
	top_bar.add_child(credits_panel)

	var cr_hbox := HBoxContainer.new()
	cr_hbox.add_theme_constant_override("separation", 8)
	credits_panel.add_child(cr_hbox)

	credits_label = Label.new()
	credits_label.text = "💎 0 BQ"
	credits_label.add_theme_font_size_override("font_size", 13)
	credits_label.add_theme_color_override("font_color", Color(0.06, 0.48, 0.88))
	cr_hbox.add_child(credits_label)

	var store_btn := Button.new()
	store_btn.text = "+"
	store_btn.custom_minimum_size = Vector2(26, 26)
	_style_button(store_btn, Color(0.12, 0.55, 0.95), Color.WHITE, 6)
	store_btn.pressed.connect(_open_store_modal)
	cr_hbox.add_child(store_btn)

	# Energy Pill
	var energy_panel := _create_white_card(12, 12, 6)
	top_bar.add_child(energy_panel)

	var en_hbox := HBoxContainer.new()
	en_hbox.add_theme_constant_override("separation", 8)
	energy_panel.add_child(en_hbox)

	energy_label = Label.new()
	energy_label.text = "⚡ 120/120"
	energy_label.add_theme_font_size_override("font_size", 13)
	energy_label.add_theme_color_override("font_color", Color(0.15, 0.65, 0.40))
	en_hbox.add_child(energy_label)

	var refill_btn := Button.new()
	refill_btn.text = "⚡"
	refill_btn.custom_minimum_size = Vector2(26, 26)
	_style_button(refill_btn, Color(0.92, 0.96, 0.93), Color(0.15, 0.65, 0.40), 6)
	refill_btn.pressed.connect(_on_refill_energy_pressed)
	en_hbox.add_child(refill_btn)

	# Settings Button
	var settings_btn := Button.new()
	settings_btn.text = "⚙"
	settings_btn.custom_minimum_size = Vector2(40, 40)
	_style_button(settings_btn, Color.WHITE, Color(0.25, 0.30, 0.38), 10, true)
	settings_btn.pressed.connect(_open_settings)
	top_bar.add_child(settings_btn)

# -----------------------------------------------------------------------------
# Banner Card: BQ Sqwad Operations Center
# -----------------------------------------------------------------------------
func _build_banner_card(parent: VBoxContainer) -> void:
	var banner := _create_white_card(20, 20, 16)
	banner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(banner)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	banner.add_child(vbox)

	var tag := Label.new()
	tag.text = "BQ SQWAD  •  COMMAND & OPERATIONS CENTER"
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", Color(0.12, 0.55, 0.95))
	vbox.add_child(tag)

	var title := Label.new()
	title.text = "LANDLY CITY DEFENSE OPERATIONS"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.08, 0.12, 0.18))
	vbox.add_child(title)

	var desc := Label.new()
	desc.text = "Deploy into missions, secure city sectors, and earn BQ Credits from completing tactical objectives. Your squad stands ready."
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_color_override("font_color", Color(0.38, 0.44, 0.52))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(desc)

# -----------------------------------------------------------------------------
# Active Mission Section: Dynamic progression & clean controls
# -----------------------------------------------------------------------------
func _build_mission_section(parent: VBoxContainer) -> void:
	var card := _create_white_card(22, 22, 18)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	# Header row
	var header_hbox := HBoxContainer.new()
	header_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_child(header_hbox)

	mission_tag_label = Label.new()
	mission_tag_label.text = "ACTIVE MISSION  •  MISSION 1 OF 6"
	mission_tag_label.add_theme_font_size_override("font_size", 11)
	mission_tag_label.add_theme_color_override("font_color", Color(0.12, 0.55, 0.95))
	header_hbox.add_child(mission_tag_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_hbox.add_child(spacer)

	var status_pill := Label.new()
	status_pill.text = "● READY FOR DEPLOYMENT"
	status_pill.add_theme_font_size_override("font_size", 11)
	status_pill.add_theme_color_override("font_color", Color(0.10, 0.65, 0.35))
	header_hbox.add_child(status_pill)

	# Mission photo
	mission_image = TextureRect.new()
	mission_image.name = "MissionImage"
	mission_image.custom_minimum_size = Vector2(0, 230)
	mission_image.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mission_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mission_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mission_image.clip_contents = true
	vbox.add_child(mission_image)

	# Mission Title & Sector
	mission_title_label = Label.new()
	mission_title_label.text = "Signal in Landly City"
	mission_title_label.add_theme_font_size_override("font_size", 18)
	mission_title_label.add_theme_color_override("font_color", Color(0.08, 0.12, 0.18))
	vbox.add_child(mission_title_label)

	mission_sector_label = Label.new()
	mission_sector_label.text = "SECTOR: Commercial Boulevard"
	mission_sector_label.add_theme_font_size_override("font_size", 12)
	mission_sector_label.add_theme_color_override("font_color", Color(0.45, 0.50, 0.58))
	vbox.add_child(mission_sector_label)

	# Objective Description
	mission_desc_label = Label.new()
	mission_desc_label.text = "Investigate the anomalous telemetry beacon on Commercial Boulevard."
	mission_desc_label.add_theme_font_size_override("font_size", 13)
	mission_desc_label.add_theme_color_override("font_color", Color(0.25, 0.30, 0.38))
	mission_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(mission_desc_label)

	# Rewards Bar
	var rew_panel := PanelContainer.new()
	var rew_style := StyleBoxFlat.new()
	rew_style.bg_color = Color(0.95, 0.97, 1.0, 1.0)
	rew_style.border_color = Color(0.85, 0.90, 0.98, 1.0)
	rew_style.set_border_width_all(1)
	rew_style.set_corner_radius_all(8)
	rew_style.content_margin_left = 14
	rew_style.content_margin_right = 14
	rew_style.content_margin_top = 8
	rew_style.content_margin_bottom = 8
	rew_panel.add_theme_stylebox_override("panel", rew_style)
	vbox.add_child(rew_panel)

	mission_reward_label = Label.new()
	mission_reward_label.text = "MISSION REWARDS: +150 XP  •  +30 BQ CREDITS"
	mission_reward_label.add_theme_font_size_override("font_size", 12)
	mission_reward_label.add_theme_color_override("font_color", Color(0.08, 0.45, 0.85))
	rew_panel.add_child(mission_reward_label)

	# Action Buttons Row
	var btn_hbox := HBoxContainer.new()
	btn_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_hbox)

	deploy_button = Button.new()
	deploy_button.text = "DEPLOY MISSION"
	deploy_button.custom_minimum_size = Vector2(0, 48)
	deploy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(deploy_button, Color(0.12, 0.55, 0.95), Color.WHITE, 10)
	deploy_button.pressed.connect(_on_deploy_pressed)
	btn_hbox.add_child(deploy_button)

	var select_mission_btn := Button.new()
	select_mission_btn.text = "SELECT MISSION (1 - 6)"
	select_mission_btn.custom_minimum_size = Vector2(180, 48)
	_style_button(select_mission_btn, Color.WHITE, Color(0.12, 0.55, 0.95), 10, true)
	select_mission_btn.pressed.connect(_open_mission_modal)
	btn_hbox.add_child(select_mission_btn)

# -----------------------------------------------------------------------------
# Character Section: 1 active character, "More Characters" teaser
# -----------------------------------------------------------------------------
func _build_character_section(parent: VBoxContainer) -> void:
	var section_label := Label.new()
	section_label.text = "SQUAD ROSTER & CHARACTER"
	section_label.add_theme_font_size_override("font_size", 14)
	section_label.add_theme_color_override("font_color", Color(0.20, 0.25, 0.32))
	parent.add_child(section_label)

	var cards_hbox := HBoxContainer.new()
	cards_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_hbox.add_theme_constant_override("separation", 14)
	parent.add_child(cards_hbox)

	# Card 1: Active hero with photo
	var hero_card := _create_white_card(18, 18, 14)
	hero_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_hbox.add_child(hero_card)

	var h_row := HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 14)
	hero_card.add_child(h_row)

	hero_photo = TextureRect.new()
	hero_photo.custom_minimum_size = Vector2(96, 150)
	hero_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero_photo.clip_contents = true
	h_row.add_child(hero_photo)

	var h_vbox := VBoxContainer.new()
	h_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_vbox.add_theme_constant_override("separation", 8)
	h_row.add_child(h_vbox)

	var h_tag := Label.new()
	h_tag.text = "ACTIVE CHARACTER  •  READY TO DEPLOY"
	h_tag.add_theme_font_size_override("font_size", 10)
	h_tag.add_theme_color_override("font_color", Color(0.10, 0.65, 0.35))
	h_vbox.add_child(h_tag)

	hero_name_label = Label.new()
	hero_name_label.add_theme_font_size_override("font_size", 20)
	hero_name_label.add_theme_color_override("font_color", Color(0.08, 0.12, 0.18))
	h_vbox.add_child(hero_name_label)

	hero_role_label = Label.new()
	hero_role_label.add_theme_font_size_override("font_size", 12)
	hero_role_label.add_theme_color_override("font_color", Color(0.40, 0.46, 0.55))
	h_vbox.add_child(hero_role_label)

	hero_power_label = Label.new()
	hero_power_label.add_theme_font_size_override("font_size", 12)
	hero_power_label.add_theme_color_override("font_color", Color(0.12, 0.55, 0.95))
	hero_power_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h_vbox.add_child(hero_power_label)

	hero_stats_label = Label.new()
	hero_stats_label.add_theme_font_size_override("font_size", 11)
	hero_stats_label.add_theme_color_override("font_color", Color(0.28, 0.34, 0.42))
	h_vbox.add_child(hero_stats_label)

	# Card 2: Character select (unlocked)
	var more_card := _create_white_card(18, 18, 14)
	more_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_hbox.add_child(more_card)

	var m_vbox := VBoxContainer.new()
	m_vbox.add_theme_constant_override("separation", 8)
	more_card.add_child(m_vbox)

	var m_tag := Label.new()
	m_tag.text = "CHARACTER SELECT  •  UNLOCKED"
	m_tag.add_theme_font_size_override("font_size", 10)
	m_tag.add_theme_color_override("font_color", Color(0.10, 0.65, 0.35))
	m_vbox.add_child(m_tag)

	var m_title := Label.new()
	m_title.text = "Choose Your Hero"
	m_title.add_theme_font_size_override("font_size", 20)
	m_title.add_theme_color_override("font_color", Color(0.08, 0.12, 0.18))
	m_vbox.add_child(m_title)

	var m_desc := Label.new()
	m_desc.text = "Switch between the BQ Sqwad heroes who are ready for missions. More heroes join as they are finished."
	m_desc.add_theme_font_size_override("font_size", 12)
	m_desc.add_theme_color_override("font_color", Color(0.40, 0.46, 0.55))
	m_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m_vbox.add_child(m_desc)

	var m_btn := Button.new()
	m_btn.name = "CharacterSelectButton"
	m_btn.text = "SELECT CHARACTER"
	m_btn.custom_minimum_size = Vector2(0, 44)
	_style_button(m_btn, Color(0.12, 0.55, 0.95), Color.WHITE, 8)
	m_btn.pressed.connect(_open_character_modal)
	m_vbox.add_child(m_btn)

# -----------------------------------------------------------------------------
# Character Select Modal
# -----------------------------------------------------------------------------
func _build_character_modal() -> void:
	character_modal = PanelContainer.new()
	character_modal.name = "CharacterModal"
	character_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	character_modal.visible = false

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.08, 0.12, 0.60)
	character_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	character_modal.add_child(center)

	var dialog := _create_white_card(24, 24, 20)
	dialog.custom_minimum_size = Vector2(1000, 560)
	center.add_child(dialog)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	dialog.add_child(vbox)

	var dh_box := HBoxContainer.new()
	vbox.add_child(dh_box)

	var dh_title := Label.new()
	dh_title.text = "SELECT CHARACTER"
	dh_title.add_theme_font_size_override("font_size", 18)
	dh_title.add_theme_color_override("font_color", Color(0.08, 0.12, 0.18))
	dh_box.add_child(dh_title)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh_box.add_child(sp)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(32, 32)
	_style_button(close_btn, Color(0.95, 0.96, 0.98), Color(0.35, 0.40, 0.48), 6)
	close_btn.pressed.connect(func(): character_modal.visible = false)
	dh_box.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	character_grid = GridContainer.new()
	character_grid.columns = 5
	character_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	character_grid.add_theme_constant_override("h_separation", 12)
	character_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(character_grid)

	add_child(character_modal)
	_rebuild_character_grid()

func _rebuild_character_grid() -> void:
	if not is_instance_valid(character_grid):
		return
	for child in character_grid.get_children():
		child.queue_free()
	for hero in BQCharacterSystem.ROSTER:
		var id := String(hero.get("id", ""))
		var playable := id in PLAYABLE_HEROES
		var active := id == current_hero_id

		var card := _create_white_card(10, 10, 12)
		card.custom_minimum_size = Vector2(178, 0)
		character_grid.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		card.add_child(cv)

		var photo := TextureRect.new()
		photo.custom_minimum_size = Vector2(0, 230)
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo.clip_contents = true
		photo.texture = _load_texture(_hero_photo_path(hero))
		if not playable:
			photo.modulate = Color(1, 1, 1, 0.45)
		cv.add_child(photo)

		var nm := Label.new()
		nm.text = String(hero.get("codename", id))
		nm.add_theme_font_size_override("font_size", 16)
		nm.add_theme_color_override("font_color", Color(0.08, 0.12, 0.18))
		cv.add_child(nm)

		var rl := Label.new()
		rl.text = String(hero.get("role", ""))
		rl.add_theme_font_size_override("font_size", 11)
		rl.add_theme_color_override("font_color", Color(0.40, 0.46, 0.55))
		cv.add_child(rl)

		var btn := Button.new()
		btn.name = "Select_" + id
		btn.custom_minimum_size = Vector2(0, 36)
		if active:
			btn.text = "SELECTED"
			btn.disabled = true
			_style_button(btn, Color(0.10, 0.65, 0.35), Color.WHITE, 8)
			btn.add_theme_color_override("font_disabled_color", Color.WHITE)
			btn.add_theme_stylebox_override("disabled", btn.get_theme_stylebox("normal"))
		elif playable:
			btn.text = "SELECT"
			_style_button(btn, Color(0.12, 0.55, 0.95), Color.WHITE, 8)
			btn.pressed.connect(_on_hero_picked.bind(id))
		else:
			btn.text = "COMING SOON"
			btn.disabled = true
			_style_button(btn, Color(0.93, 0.94, 0.96), Color(0.55, 0.58, 0.64), 8)
			btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.64))
			btn.add_theme_stylebox_override("disabled", btn.get_theme_stylebox("normal"))
		cv.add_child(btn)

func _open_character_modal() -> void:
	_play_ui_sound(600.0)
	_rebuild_character_grid()
	if is_instance_valid(character_modal):
		character_modal.visible = true

func _on_hero_picked(id: String) -> void:
	_play_ui_sound(760.0)
	current_hero_id = id
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		if state.has_method("set_active_character"):
			state.set_active_character(id)
		if state.has_method("save_profile"):
			state.save_profile()
	_update_hero_card()
	_rebuild_character_grid()
	if is_instance_valid(character_modal):
		character_modal.visible = false
	_show_notice("%s SELECTED" % _get_hero(id).get("codename", id).to_upper())

func _get_hero(id: String) -> Dictionary:
	for hero in BQCharacterSystem.ROSTER:
		if String(hero.get("id", "")) == id:
			return hero
	return BQCharacterSystem.ROSTER[0]

func _hero_photo_path(hero: Dictionary) -> String:
	return String(hero.get("portrait", hero.get("reference_image", "")))

func _update_hero_card() -> void:
	var hero := _get_hero(current_hero_id)
	if is_instance_valid(hero_photo):
		hero_photo.texture = _load_texture(_hero_photo_path(hero))
	if is_instance_valid(hero_name_label):
		hero_name_label.text = String(hero.get("codename", ""))
	if is_instance_valid(hero_role_label):
		hero_role_label.text = String(hero.get("role", ""))
	if is_instance_valid(hero_power_label):
		hero_power_label.text = ", ".join(PackedStringArray(hero.get("abilities", [])))
	if is_instance_valid(hero_stats_label):
		hero_stats_label.text = "HP %d   SPD %.1f   PWR %d" % [int(hero.get("health", 100)), float(hero.get("speed", 7.0)), int(hero.get("power", 30))]

func _load_texture(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

# -----------------------------------------------------------------------------
# Bottom Actions Dock
# -----------------------------------------------------------------------------
func _build_actions_dock(parent: VBoxContainer) -> void:
	var dock := _create_white_card(16, 16, 12)
	dock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(dock)

	var hbox := HBoxContainer.new()
	hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 12)
	dock.add_child(hbox)

	var roam_btn := Button.new()
	roam_btn.text = "🏙 FREE ROAM LANDLY CITY"
	roam_btn.custom_minimum_size = Vector2(0, 42)
	roam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(roam_btn, Color.WHITE, Color(0.08, 0.12, 0.18), 8, true)
	roam_btn.pressed.connect(_on_practice_pressed)
	hbox.add_child(roam_btn)

	var settings_btn := Button.new()
	settings_btn.text = "⚙ GAME SETTINGS"
	settings_btn.custom_minimum_size = Vector2(0, 42)
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(settings_btn, Color.WHITE, Color(0.08, 0.12, 0.18), 8, true)
	settings_btn.pressed.connect(_open_settings)
	hbox.add_child(settings_btn)

# -----------------------------------------------------------------------------
# Mission Selector Modal (Clean White Modal)
# -----------------------------------------------------------------------------
func _build_mission_modal() -> void:
	mission_modal = PanelContainer.new()
	mission_modal.name = "MissionModal"
	mission_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mission_modal.visible = false

	# Dimmer background overlay
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.08, 0.12, 0.60)
	mission_modal.add_child(dim)

	# Center White Card
	var center_wrap := CenterContainer.new()
	center_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mission_modal.add_child(center_wrap)

	var dialog := _create_white_card(24, 24, 20)
	dialog.custom_minimum_size = Vector2(760, 560)
	center_wrap.add_child(dialog)

	var dialog_vbox := VBoxContainer.new()
	dialog_vbox.add_theme_constant_override("separation", 14)
	dialog.add_child(dialog_vbox)

	# Dialog Header
	var dh_box := HBoxContainer.new()
	dialog_vbox.add_child(dh_box)

	var dh_title := Label.new()
	dh_title.text = "SELECT MISSION (MISSIONS 1 - 6)"
	dh_title.add_theme_font_size_override("font_size", 16)
	dh_title.add_theme_color_override("font_color", Color(0.08, 0.12, 0.18))
	dh_box.add_child(dh_title)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh_box.add_child(sp)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(32, 32)
	_style_button(close_btn, Color(0.95, 0.96, 0.98), Color(0.35, 0.40, 0.48), 6)
	close_btn.pressed.connect(func(): mission_modal.visible = false)
	dh_box.add_child(close_btn)

	var modal_scroll := ScrollContainer.new()
	modal_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dialog_vbox.add_child(modal_scroll)

	var missions_vbox := VBoxContainer.new()
	missions_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	missions_vbox.add_theme_constant_override("separation", 10)
	modal_scroll.add_child(missions_vbox)

	for i in range(MISSIONS.size()):
		var m: Dictionary = MISSIONS[i]
		var item_card := _create_white_card(14, 14, 10)
		item_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		missions_vbox.add_child(item_card)

		var item_row := HBoxContainer.new()
		item_row.add_theme_constant_override("separation", 12)
		item_card.add_child(item_row)

		var thumb := TextureRect.new()
		thumb.custom_minimum_size = Vector2(150, 84)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb.clip_contents = true
		thumb.texture = _load_texture(MISSION_IMAGES[i] if i < MISSION_IMAGES.size() else "")
		item_row.add_child(thumb)

		var ivbox := VBoxContainer.new()
		ivbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivbox.add_theme_constant_override("separation", 4)
		item_row.add_child(ivbox)

		var m_header := HBoxContainer.new()
		ivbox.add_child(m_header)

		var m_lbl := Label.new()
		m_lbl.text = "MISSION %d: %s" % [i + 1, m.get("title", "")]
		m_lbl.add_theme_font_size_override("font_size", 14)
		m_lbl.add_theme_color_override("font_color", Color(0.08, 0.12, 0.18))
		m_header.add_child(m_lbl)

		var m_sp := Control.new()
		m_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_header.add_child(m_sp)

		var select_btn := Button.new()
		select_btn.text = "SELECT"
		select_btn.custom_minimum_size = Vector2(90, 30)
		_style_button(select_btn, Color(0.12, 0.55, 0.95), Color.WHITE, 6)
		select_btn.pressed.connect(_on_mission_picked.bind(i))
		m_header.add_child(select_btn)

		var sec_lbl := Label.new()
		sec_lbl.text = "Sector: %s  •  Reward: +%d XP, +%d BQ" % [m.get("sector", ""), m.get("xp", 100), m.get("credits", 25)]
		sec_lbl.add_theme_font_size_override("font_size", 11)
		sec_lbl.add_theme_color_override("font_color", Color(0.40, 0.46, 0.55))
		ivbox.add_child(sec_lbl)

		var obj_lbl := Label.new()
		obj_lbl.text = String(m.get("objective", ""))
		obj_lbl.add_theme_font_size_override("font_size", 12)
		obj_lbl.add_theme_color_override("font_color", Color(0.28, 0.34, 0.42))
		obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ivbox.add_child(obj_lbl)

	add_child(mission_modal)

# -----------------------------------------------------------------------------
# Store Modal (Clean White Modal)
# -----------------------------------------------------------------------------
func _build_store_modal() -> void:
	store_modal = PanelContainer.new()
	store_modal.name = "StoreModal"
	store_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	store_modal.visible = false

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.08, 0.12, 0.60)
	store_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	store_modal.add_child(center)

	var dialog := _create_white_card(24, 24, 20)
	dialog.custom_minimum_size = Vector2(500, 320)
	center.add_child(dialog)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	dialog.add_child(vbox)

	var dh_box := HBoxContainer.new()
	vbox.add_child(dh_box)

	var dh_title := Label.new()
	dh_title.text = "BQ CREDITS & STORE"
	dh_title.add_theme_font_size_override("font_size", 16)
	dh_title.add_theme_color_override("font_color", Color(0.08, 0.12, 0.18))
	dh_box.add_child(dh_title)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dh_box.add_child(sp)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(32, 32)
	_style_button(close_btn, Color(0.95, 0.96, 0.98), Color(0.35, 0.40, 0.48), 6)
	close_btn.pressed.connect(func(): store_modal.visible = false)
	dh_box.add_child(close_btn)

	var info := Label.new()
	info.text = "You earn BQ Credits by completing missions and defeating enemies in Landly City.\n\nCharacter select is unlocked: Ziking and EP are ready to deploy. More heroes join as they are finished."
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", Color(0.28, 0.34, 0.42))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(info)

	var ok_btn := Button.new()
	ok_btn.text = "SELECT CHARACTER"
	ok_btn.custom_minimum_size = Vector2(0, 42)
	_style_button(ok_btn, Color(0.12, 0.55, 0.95), Color.WHITE, 8)
	ok_btn.pressed.connect(func():
		store_modal.visible = false
		_open_character_modal())
	vbox.add_child(ok_btn)

	add_child(store_modal)

# -----------------------------------------------------------------------------
# Notice Banner
# -----------------------------------------------------------------------------
func _build_notice_banner() -> void:
	notice_label = Label.new()
	notice_label.name = "NoticeBanner"
	notice_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	notice_label.position = Vector2(-200, 30)
	notice_label.size = Vector2(400, 44)
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice_label.add_theme_font_size_override("font_size", 13)
	notice_label.add_theme_color_override("font_color", Color.WHITE)

	var nb_style := StyleBoxFlat.new()
	nb_style.bg_color = Color(0.10, 0.15, 0.22, 0.92)
	nb_style.set_corner_radius_all(10)
	notice_label.add_theme_stylebox_override("normal", nb_style)
	notice_label.visible = false
	add_child(notice_label)

# -----------------------------------------------------------------------------
# Data Refreshing & State Sync
# -----------------------------------------------------------------------------
func _refresh_all() -> void:
	_update_credits_and_profile()
	_update_mission_display()
	_update_hero_card()

func _update_credits_and_profile() -> void:
	var credits := 0
	var level := 1
	var energy := 120
	var max_energy := 120

	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		credits = int(state.credits)
		level = int(state.progression_level) if int(state.progression_level) > 0 else 1
		energy = int(state.energy) if "energy" in state else 120
		max_energy = int(state.max_energy) if "max_energy" in state else 120

	if is_instance_valid(credits_label):
		credits_label.text = "💎 %s BQ" % _format_number(credits)

	if is_instance_valid(profile_rank_label):
		profile_rank_label.text = "LEVEL %d  •  TACTICAL PROTECTOR" % level

	if is_instance_valid(energy_label):
		energy_label.text = "⚡ %d / %d" % [energy, max_energy]

func _update_mission_display() -> void:
	var m: Dictionary = MISSIONS[clampi(selected_mission_index, 0, MISSIONS.size() - 1)]
	if is_instance_valid(mission_tag_label):
		mission_tag_label.text = "ACTIVE MISSION  •  MISSION %d OF 6" % (selected_mission_index + 1)
	if is_instance_valid(mission_image):
		var idx := clampi(selected_mission_index, 0, MISSION_IMAGES.size() - 1)
		mission_image.texture = _load_texture(MISSION_IMAGES[idx])
	if is_instance_valid(mission_title_label):
		mission_title_label.text = String(m.get("title", ""))
	if is_instance_valid(mission_sector_label):
		mission_sector_label.text = "SECTOR: %s" % String(m.get("sector", ""))
	if is_instance_valid(mission_desc_label):
		mission_desc_label.text = String(m.get("objective", ""))
	if is_instance_valid(mission_reward_label):
		mission_reward_label.text = "MISSION REWARDS: +%d XP  •  +%d BQ CREDITS" % [m.get("xp", 100), m.get("credits", 25)]

# -----------------------------------------------------------------------------
# Actions & Event Handlers
# -----------------------------------------------------------------------------
func _on_deploy_pressed() -> void:
	_play_ui_sound(880.0)
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		state.set("selected_mission_index", selected_mission_index)
		if state.has_method("set_active_character"):
			state.set_active_character(current_hero_id)
		if state.has_method("save_profile"):
			state.save_profile()
	_start_game()

## Loads the city level. Shows a loading card first so the button visibly responds on phones.
func _start_game() -> void:
	if is_instance_valid(deploy_button):
		deploy_button.disabled = true
		deploy_button.text = "DEPLOYING..."
	_show_notice("LOADING LANDLY CITY...")
	await get_tree().process_frame
	await get_tree().process_frame
	var err := get_tree().change_scene_to_file(MAIN_SCENE_PATH)
	if err != OK:
		push_error("Could not load mission scene: %s (error %d)" % [MAIN_SCENE_PATH, err])
		if is_instance_valid(deploy_button):
			deploy_button.disabled = false
			deploy_button.text = "DEPLOY MISSION"
		_show_notice("MISSION FAILED TO LOAD")

func _on_practice_pressed() -> void:
	_play_ui_sound(640.0)
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		if state.has_method("set_active_character"):
			state.set_active_character(current_hero_id)
	_start_game()

func _on_mission_picked(index: int) -> void:
	_play_ui_sound(720.0)
	selected_mission_index = index
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		state.set("selected_mission_index", index)
	_update_mission_display()
	if is_instance_valid(mission_modal):
		mission_modal.visible = false
	_show_notice("MISSION %d SELECTED" % (index + 1))

func _open_mission_modal() -> void:
	_play_ui_sound(520.0)
	if is_instance_valid(mission_modal):
		mission_modal.visible = true

func _open_store_modal() -> void:
	_play_ui_sound(600.0)
	if is_instance_valid(store_modal):
		store_modal.visible = true

func _open_settings() -> void:
	_play_ui_sound(500.0)
	var scene := get_tree().current_scene
	if scene != null:
		var settings_layer := GAME_SETTINGS.new()
		scene.add_child(settings_layer)

func _on_refill_energy_pressed() -> void:
	_play_ui_sound(1040.0)
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		if "energy" in state:
			state.energy = 120
	_refresh_all()
	_show_notice("ENERGY REFILLED: 120 / 120")

func _on_credits_changed(new_credits: int) -> void:
	if is_instance_valid(credits_label):
		credits_label.text = "💎 %s BQ" % _format_number(new_credits)

func _on_profile_changed() -> void:
	_refresh_all()

func _show_notice(text: String) -> void:
	if is_instance_valid(notice_label):
		notice_label.text = text
		notice_label.visible = true
		notice_timer = 2.4

func _play_ui_sound(freq: float) -> void:
	var player := AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.08
	player.stream = gen
	player.volume_db = -12.0
	add_child(player)
	player.play()
	var pb := player.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb != null:
		var frames := int(22050.0 * 0.05)
		for i in range(frames):
			var sample := sin(float(i) / 22050.0 * freq * TAU) * 0.35 * (1.0 - float(i) / float(frames))
			pb.push_frame(Vector2(sample, sample))
	get_tree().create_timer(0.2).timeout.connect(player.queue_free)

# -----------------------------------------------------------------------------
# Helper Styling Functions
# -----------------------------------------------------------------------------
func _create_white_card(pad_h: int = 16, pad_v: int = 16, radius: int = 12) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 1.0, 1.0, 1.0) # Crisp Pure White
	style.border_color = Color(0.86, 0.89, 0.94, 1.0) # Light subtle gray-blue border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad_h
	style.content_margin_right = pad_h
	style.content_margin_top = pad_v
	style.content_margin_bottom = pad_v
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _style_button(btn: Button, bg_col: Color, text_col: Color, radius: int = 8, outline := false) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_col
	style.set_corner_radius_all(radius)
	if outline:
		style.border_color = Color(0.82, 0.86, 0.92, 1.0)
		style.set_border_width_all(1)
	btn.add_theme_stylebox_override("normal", style)
	var style_hover := style.duplicate() as StyleBoxFlat
	style_hover.bg_color = bg_col.lerp(Color.BLACK, 0.06) if not outline else Color(0.95, 0.97, 1.0)
	btn.add_theme_stylebox_override("hover", style_hover)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)

func _format_number(num: int) -> String:
	var s := str(num)
	var result := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		result = s[i] + result
		count += 1
		if count % 3 == 0 and i > 0:
			result = "," + result
	return result
