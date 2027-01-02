extends Control
class_name BQHomePage

## Official BQ Sqwad Game Homepage & Mission Operations Center
## Game hub: the BQ city background with picture tiles (Play Live, Career Mode, Characters, Training Ground,
## Boss Raid, Leaderboard, Squad Up, Hero Store). Scrolls, and re-flows its tiles to fit any screen.

const MAIN_SCENE_PATH := "res://scenes/main.tscn"
const GAME_SETTINGS := preload("res://scripts/game_settings.gd")

const MISSION_IMAGES := [
	"res://assets/ui/missions/mission_1.jpg",
	"res://assets/ui/missions/mission_2.jpg",
	"res://assets/ui/missions/mission_hq.jpg",
	"res://assets/ui/missions/mission_4.jpg",
	"res://assets/ui/missions/mission_5.jpg",
	"res://assets/ui/missions/mission_6.jpg"
]

## Heroes the player can deploy with right now. Others show as "coming soon".
const PLAYABLE_HEROES := ["ziking", "ep", "star", "ella", "goodshina"]

const MISSIONS = BQMissionCatalog.MISSIONS

# UI Node References
var scroll_container: ScrollContainer
var credits_label: Label
var coins_label: Label
var credits_pill: PanelContainer
var _shown_credits := -1
var _shown_coins := -1
var _shine_tween: Tween
var chars_tile: Button
var _cycle_index := 0
var _cycle_timer: Timer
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
var hero_showcase: BQHeroShowcase
var character_grid: GridContainer
var mission_modal: PanelContainer
var store_modal: PanelContainer
var notice_label: Label
var notice_timer := 0.0

var selected_mission_index := 0
var current_hero_id := "ziking"

const HOME_BACKGROUND := "res://assets/ui/home/home_background.jpg"
var big_grid: GridContainer
var small_grid: GridContainer
var tiles: Array[Control] = []
var big_tiles: Array[Control] = []
var logo_spacer: Control
var live_modal: PanelContainer
var live_name: LineEdit
var live_status: Label
var live_squad_label: Label
var leaderboard_modal: PanelContainer
var leaderboard_label: Label
var join_address: LineEdit
var mission_title_tile: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_bold_theme()
	_sync_state()
	_build_ui()
	_refresh_all()
	_connect_state_signals()
	make_scrolls_draggable()
	_start_hero_cycle()
	# Warm the mission (city models + level) in the background so DEPLOY is fast.
	var pre := get_node_or_null("/root/BQPreloader")
	if pre != null and pre.has_method("warm_mission"):
		pre.call_deferred("warm_mission")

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
		if state.has_signal("coins_changed") and not state.coins_changed.is_connected(_on_coins_changed):
			state.coins_changed.connect(_on_coins_changed)
		if state.has_signal("profile_changed") and not state.profile_changed.is_connected(_on_profile_changed):
			state.profile_changed.connect(_on_profile_changed)

func _build_ui() -> void:
	# 1. The BQ city background with the glass BQ logo
	var bg := TextureRect.new()
	bg.name = "HomeBackground"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = _load_texture(HOME_BACKGROUND)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Christmas cap / New Year party hat on the glass BQ logo in the background picture.
	var seasonal_cap: Control = load("res://scripts/bq_seasonal_cap.gd").new()
	seasonal_cap.set("art_size", Vector2(1280, 720))
	seasonal_cap.set("anchor", Vector2(505, 75))
	seasonal_cap.set("hat_size", 140.0)
	seasonal_cap.set("cover", true)
	bg.add_child(seasonal_cap)
	var shade := TextureRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.08, 0.22, 0.0))
	g.set_color(1, Color(0.02, 0.06, 0.18, 0.55))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.5, 0.2)
	gt.fill_to = Vector2(0.5, 1.0)
	shade.texture = gt
	add_child(shade)

	# 2. Scrollable hub
	scroll_container = ScrollContainer.new()
	scroll_container.name = "MainScroll"
	scroll_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll_container)

	var margin := MarginContainer.new()
	margin.name = "ScrollMargin"
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 28)
	scroll_container.add_child(margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.name = "ContentVBox"
	main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vbox.add_theme_constant_override("separation", 18)
	margin.add_child(main_vbox)

	_build_top_bar(main_vbox)
	# Leaves the glass BQ logo in the background visible above the tiles.
	logo_spacer = Control.new()
	logo_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(logo_spacer)
	_build_hub_tiles(main_vbox)

	# LOADING-SPEED FIX (2 Jan 2027): the MISSION list (~100 ms) and CHARACTER window with its 3D hero
	# showcase (~190 ms) are now built the first time they are opened, not while the home page appears.
	_build_store_modal()
	_build_live_modal()
	_build_leaderboard_modal()
	_build_notice_banner()
	resized.connect(_layout_hub)
	_layout_hub.call_deferred()

# -----------------------------------------------------------------------------
# Hub tiles
# -----------------------------------------------------------------------------
func _build_hub_tiles(parent: VBoxContainer) -> void:
	big_grid = GridContainer.new()
	big_grid.name = "FeatureTiles"
	big_grid.columns = 2
	big_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	big_grid.add_theme_constant_override("h_separation", 18)
	big_grid.add_theme_constant_override("v_separation", 18)
	parent.add_child(big_grid)

	var live := _make_tile("PLAY LIVE", "Free roam  •  Online squads with friends", "res://assets/ui/home/tile_live.jpg", Color(0.15, 0.6, 1.0), _open_live_modal, true, "● LIVE")
	big_grid.add_child(live)
	var career := _make_tile("CAREER MODE", "Offline story missions", MISSION_IMAGES[0], Color(1.0, 0.75, 0.15), _open_mission_modal, true, "OFFLINE")
	big_grid.add_child(career)
	mission_image = career.get_meta("image")
	mission_title_tile = career.get_meta("subtitle")
	deploy_button = Button.new()
	deploy_button.name = "DeployButton"
	deploy_button.text = "▶  DEPLOY"
	deploy_button.focus_mode = Control.FOCUS_NONE
	deploy_button.custom_minimum_size = Vector2(150, 48)
	deploy_button.add_theme_font_size_override("font_size", 18)
	_style_button(deploy_button, Color(1.0, 0.72, 0.1), Color(0.05, 0.08, 0.2), 24)
	deploy_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	deploy_button.offset_left = -176
	deploy_button.offset_top = -72
	deploy_button.offset_right = -22
	deploy_button.offset_bottom = -22
	deploy_button.pressed.connect(_on_deploy_pressed)
	career.add_child(deploy_button)

	small_grid = GridContainer.new()
	small_grid.name = "MoreTiles"
	small_grid.columns = 3
	small_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	small_grid.add_theme_constant_override("h_separation", 18)
	small_grid.add_theme_constant_override("v_separation", 18)
	parent.add_child(small_grid)

	var chars := _make_tile("CHARACTERS", "Choose your hero", _hero_photo_path(BQCharacterSystem.ROSTER[0]), Color(1.0, 0.3, 0.7), _open_character_modal)
	small_grid.add_child(chars)
	chars_tile = chars
	_add_lock_badge(chars)
	# Active hero inset
	var inset := PanelContainer.new()
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inset_style := StyleBoxFlat.new()
	inset_style.bg_color = Color(0.03, 0.1, 0.28, 0.85)
	inset_style.border_color = Color(1.0, 0.8, 0.25)
	inset_style.set_border_width_all(2)
	inset_style.set_corner_radius_all(12)
	inset_style.set_content_margin_all(6)
	inset.add_theme_stylebox_override("panel", inset_style)
	inset.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	inset.offset_left = -150
	inset.offset_top = 12
	inset.offset_right = -12
	inset.offset_bottom = 70
	chars.add_child(inset)
	var ih := HBoxContainer.new()
	ih.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ih.add_theme_constant_override("separation", 8)
	inset.add_child(ih)
	hero_photo = TextureRect.new()
	hero_photo.custom_minimum_size = Vector2(44, 44)
	hero_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ih.add_child(hero_photo)
	var iv := VBoxContainer.new()
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.add_theme_constant_override("separation", 0)
	ih.add_child(iv)
	var act := Label.new()
	act.text = "ACTIVE"
	act.add_theme_font_size_override("font_size", 10)
	act.add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	iv.add_child(act)
	hero_name_label = Label.new()
	hero_name_label.add_theme_font_size_override("font_size", 16)
	hero_name_label.add_theme_color_override("font_color", Color.WHITE)
	iv.add_child(hero_name_label)

	small_grid.add_child(_make_tile("TRAINING GROUND", "Practise powers & weapons", "res://assets/ui/home/tile_training.jpg", Color(0.3, 0.95, 0.5), _on_practice_pressed))
	small_grid.add_child(_make_tile("BOSS RAID", "Take on Overlord Vortex", "res://assets/ui/home/tile_boss.jpg", Color(1.0, 0.25, 0.25), _on_boss_raid_pressed))
	small_grid.add_child(_make_tile("LEADERBOARD", "Your records & rankings", "res://assets/ui/home/tile_leaders.jpg", Color(1.0, 0.8, 0.2), _open_leaderboard_modal))
	small_grid.add_child(_make_tile("SQUAD UP", "Play with friends", "res://assets/ui/home/tile_friends.jpg", Color(0.35, 0.75, 1.0), _open_live_modal))
	small_grid.add_child(_make_tile("HERO STORE", "Gear, suits & credits", "res://assets/ui/home/tile_store.jpg", Color(0.55, 0.45, 1.0), _open_store_modal))
	small_grid.add_child(_make_tile("DAILY REWARDS", "Free gift every day", "res://assets/ui/home/tile_store.jpg", Color(1.0, 0.6, 0.2), _open_rewards_modal, false, "GIFT"))
	small_grid.add_child(_make_tile("ACHIEVEMENTS", "Earn trophies & credits", "res://assets/ui/home/tile_leaders.jpg", Color(0.95, 0.85, 0.3), _open_rewards_modal))
	small_grid.add_child(_make_tile("HOW TO PLAY", "Replay the tutorial", "res://assets/ui/home/tile_training.jpg", Color(0.4, 0.9, 1.0), _on_how_to_play_pressed))

const ROUNDED_SHADER := """
shader_type canvas_item;
uniform vec2 rect_size = vec2(400.0, 220.0);
uniform float radius = 18.0;
void fragment() {
	vec2 p = UV * rect_size;
	vec2 q = abs(p - rect_size * 0.5) - (rect_size * 0.5 - vec2(radius));
	float d = length(max(q, 0.0)) - radius;
	COLOR = texture(TEXTURE, UV);
	COLOR.a *= clamp(0.5 - d, 0.0, 1.0);
}
"""
var _rounded_shader: Shader

func _make_tile(title: String, subtitle: String, image_path: String, accent: Color, action: Callable, big := false, badge := "") -> Button:
	var tile := Button.new()
	tile.name = "Tile_" + title.replace(" ", "_")
	tile.focus_mode = Control.FOCUS_NONE
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.clip_contents = true
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		tile.add_theme_stylebox_override(st, empty)

	if _rounded_shader == null:
		_rounded_shader = Shader.new()
		_rounded_shader.code = ROUNDED_SHADER
	var img := TextureRect.new()
	img.name = "Picture"
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.texture = _load_texture(image_path)
	img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = _rounded_shader
	img.material = mat
	tile.add_child(img)

	# Dark fade at the bottom-left so the title always reads
	var fade := TextureRect.new()
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gr := Gradient.new()
	gr.set_color(0, Color(0.01, 0.05, 0.18, 0.0))
	gr.set_color(1, Color(0.01, 0.04, 0.16, 0.92))
	var gtex := GradientTexture2D.new()
	gtex.gradient = gr
	gtex.fill_from = Vector2(0.5, 0.25)
	gtex.fill_to = Vector2(0.3, 1.0)
	fade.texture = gtex
	fade.material = mat
	tile.add_child(fade)

	var frame := Panel.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fs := StyleBoxFlat.new()
	fs.draw_center = false
	fs.border_color = Color(1.0, 0.78, 0.25, 0.95)
	fs.set_border_width_all(3)
	fs.set_corner_radius_all(18)
	fs.shadow_color = Color(accent.r, accent.g, accent.b, 0.35)
	fs.shadow_size = 6
	frame.add_theme_stylebox_override("panel", fs)
	tile.add_child(frame)

	var text_box := VBoxContainer.new()
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	text_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	text_box.offset_left = 22
	text_box.offset_bottom = -18
	text_box.add_theme_constant_override("separation", 0)
	tile.add_child(text_box)
	var t := Label.new()
	t.name = "Title"
	t.text = title
	t.add_theme_font_size_override("font_size", 40 if big else 26)
	t.add_theme_color_override("font_color", Color.WHITE)
	t.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.3))
	t.add_theme_constant_override("outline_size", 8)
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	text_box.add_child(t)
	var accent_bar := ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(70 if big else 50, 4)
	accent_bar.color = accent
	accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	accent_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	text_box.add_child(accent_bar)
	var sub := Label.new()
	sub.name = "Subtitle"
	sub.text = subtitle
	sub.add_theme_font_size_override("font_size", 16 if big else 13)
	sub.add_theme_color_override("font_color", Color(0.85, 0.92, 1.0))
	sub.add_theme_color_override("font_outline_color", Color(0.02, 0.08, 0.3))
	sub.add_theme_constant_override("outline_size", 4)
	text_box.add_child(sub)

	if not big:
		var arrow := Label.new()
		arrow.text = "›"
		arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		arrow.add_theme_font_size_override("font_size", 30)
		arrow.add_theme_color_override("font_color", Color.WHITE)
		var ast := StyleBoxFlat.new()
		ast.bg_color = Color(0.1, 0.45, 1.0, 0.95)
		ast.border_color = Color(0.85, 0.95, 1.0)
		ast.set_border_width_all(2)
		ast.set_corner_radius_all(22)
		arrow.add_theme_stylebox_override("normal", ast)
		arrow.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		arrow.offset_left = -62
		arrow.offset_top = -62
		arrow.offset_right = -18
		arrow.offset_bottom = -18
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(arrow)

	if not badge.is_empty():
		var b := Label.new()
		b.text = "  %s  " % badge
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color.WHITE)
		var bst := StyleBoxFlat.new()
		bst.bg_color = Color(0.9, 0.1, 0.15) if badge.contains("LIVE") else Color(0.1, 0.35, 0.8)
		bst.set_corner_radius_all(12)
		bst.set_content_margin_all(4)
		b.add_theme_stylebox_override("normal", bst)
		b.set_anchors_preset(Control.PRESET_TOP_LEFT)
		b.position = Vector2(16, 14)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(b)

	tile.set_meta("image", img)
	tile.set_meta("subtitle", sub)
	tile.set_meta("material", mat)
	tile.pressed.connect(func():
		var tw := tile.create_tween()
		tile.pivot_offset = tile.size * 0.5
		tw.tween_property(tile, "scale", Vector2(0.96, 0.96), 0.06)
		tw.tween_property(tile, "scale", Vector2.ONE, 0.1)
		action.call()
	)
	tile.resized.connect(func(): mat.set_shader_parameter("rect_size", tile.size))
	tiles.append(tile)
	if big:
		big_tiles.append(tile)
	return tile

## Fits the tiles to the screen: two big tiles and three small ones per row on wide screens, fewer on narrow ones.
func _layout_hub() -> void:
	if big_grid == null:
		return
	var w := maxf(320.0, size.x - 48.0)
	big_grid.columns = 2 if w >= 820.0 else 1
	small_grid.columns = 3 if w >= 820.0 else (2 if w >= 520.0 else 1)
	var big_w := (w - 18.0 * (big_grid.columns - 1)) / big_grid.columns
	var small_w := (w - 18.0 * (small_grid.columns - 1)) / small_grid.columns
	for t in tiles:
		if t in big_tiles:
			t.custom_minimum_size = Vector2(0, clampf(big_w * 0.46, 200.0, 380.0))
		else:
			t.custom_minimum_size = Vector2(0, clampf(small_w * 0.5, 150.0, 260.0))
	if logo_spacer != null:
		logo_spacer.custom_minimum_size = Vector2(0, clampf(size.y * 0.30, 80.0, 300.0))

func _on_boss_raid_pressed() -> void:
	_on_mission_picked(1)
	_on_deploy_pressed()

# -----------------------------------------------------------------------------
# Play Live / Squad Up and Leaderboard windows
# -----------------------------------------------------------------------------
func _make_modal(modal_name: String, title: String, min_size: Vector2) -> Array:
	var modal := PanelContainer.new()
	modal.name = modal_name
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.visible = false
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.05, 0.12, 0.7)
	modal.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var dialog := PanelContainer.new()
	var ds := StyleBoxFlat.new()
	ds.bg_color = Color(0.03, 0.1, 0.26, 0.97)
	ds.border_color = Color(1.0, 0.78, 0.25)
	ds.set_border_width_all(3)
	ds.set_corner_radius_all(20)
	ds.set_content_margin_all(26)
	dialog.add_theme_stylebox_override("panel", ds)
	dialog.custom_minimum_size = min_size
	center.add_child(dialog)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	dialog.add_child(vbox)
	var head := HBoxContainer.new()
	vbox.add_child(head)
	var tl := Label.new()
	tl.text = title
	tl.add_theme_font_size_override("font_size", 26)
	tl.add_theme_color_override("font_color", Color.WHITE)
	head.add_child(tl)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var close := Button.new()
	close.text = "✕"
	close.custom_minimum_size = Vector2(44, 44)
	_style_button(close, Color(0.1, 0.25, 0.55), Color.WHITE, 22)
	close.pressed.connect(func(): modal.visible = false)
	head.add_child(close)
	add_child(modal)
	return [modal, vbox]

func _modal_button(parent: Control, text: String, color: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", 18)
	b.focus_mode = Control.FOCUS_NONE
	_style_button(b, color, Color.WHITE, 14)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _build_live_modal() -> void:
	var r := _make_modal("LiveModal", "PLAY LIVE  •  YOUR SQUAD", Vector2(640, 0))
	live_modal = r[0]
	var vb: VBoxContainer = r[1]
	var info := Label.new()
	info.text = "PLAY LIVE puts you in a SQUAD of up to 4 heroes automatically: your own squad if it has a free seat, else a squad that isn't full, else a new one. Any member can invite friends with the squad code. Nobody can remove anybody — you only drop out if your network does, and the game puts you back when it returns."
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_color_override("font_color", Color(0.8, 0.88, 1.0))
	vb.add_child(info)
	var online := get_node_or_null("/root/BQOnline")
	var nh := HBoxContainer.new()
	nh.add_theme_constant_override("separation", 10)
	vb.add_child(nh)
	var nl := Label.new()
	nl.text = "YOUR NAME"
	nl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	nh.add_child(nl)
	live_name = LineEdit.new()
	live_name.max_length = 16
	live_name.text = String(online.player_name) if online != null else "Hero"
	live_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	live_name.custom_minimum_size = Vector2(0, 48)
	nh.add_child(live_name)
	live_squad_label = Label.new()
	live_squad_label.name = "SquadLabel"
	live_squad_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	live_squad_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	vb.add_child(live_squad_label)
	_modal_button(vb, "⚡  PLAY LIVE  (JOIN MY SQUAD)", Color(0.1, 0.5, 1.0), _on_quick_match_pressed)
	_modal_button(vb, "★  TIER 50 — PROTECT THE PRESIDENT", Color(0.95, 0.25, 0.2), _on_tier50_pressed)
	var gs49 := get_node_or_null("/root/BQGameState")
	var t49_open := BQTier49.can_enter(gs49)
	_modal_button(vb, "★  TIER 49 — TAKE DOWN THE COMMANDER" if t49_open else "🔒  TIER 49 — TOP 3 IN TIER 50 TO UNLOCK", Color(0.85, 0.6, 0.15) if t49_open else Color(0.35, 0.38, 0.45), _on_tier49_pressed)
	var t48_open := BQTier48.can_enter(gs49)
	_modal_button(vb, "◆  TIER 48 — GOLD RUSH" if t48_open else "🔒  TIER 48 — TOP 4 IN TIER 49 TO UNLOCK", Color(0.95, 0.75, 0.1) if t48_open else Color(0.35, 0.38, 0.45), _on_tier48_pressed)
	var t47_open := BQTier47.can_enter(gs49)
	_modal_button(vb, "♠  TIER 47 — CASINO HOSTAGES" if t47_open else "🔒  TIER 47 — TOP 4 IN TIER 48 TO UNLOCK", Color(0.9, 0.25, 0.7) if t47_open else Color(0.35, 0.38, 0.45), _on_tier47_pressed)
	var t46_open := BQTier46.can_enter(gs49)
	_modal_button(vb, "✈  TIER 46 — AIRPORT LOCKDOWN" if t46_open else "🔒  TIER 46 — TOP 4 IN TIER 47 TO UNLOCK", Color(1.0, 0.45, 0.2) if t46_open else Color(0.35, 0.38, 0.45), _on_tier46_pressed)
	var t45_open := BQTier45.can_enter(gs49)
	_modal_button(vb, "♛  TIER 45 — KING OF LANDLY" if t45_open else "🔒  TIER 45 — TOP 4 IN TIER 46 TO UNLOCK", Color(1.0, 0.8, 0.25) if t45_open else Color(0.35, 0.38, 0.45), _on_tier45_pressed)
	var t44_open := BQTier44.can_enter(gs49)
	_modal_button(vb, "⚡  TIER 44 — SIEGE OF PRECINCT 12" if t44_open else "🔒  TIER 44 — TOP 4 IN TIER 45 TO UNLOCK", Color(0.45, 0.7, 1.0) if t44_open else Color(0.35, 0.38, 0.45), _on_tier44_pressed)
	var t43_open := BQTier43.can_enter(gs49)
	_modal_button(vb, "⌁  TIER 43 — BLACKOUT PROTOCOL" if t43_open else "🔒  TIER 43 — TOP 4 IN TIER 44 TO UNLOCK", Color(0.3, 1.0, 0.7) if t43_open else Color(0.35, 0.38, 0.45), _on_tier43_pressed)
	var t42_open := BQTier42.can_enter(gs49)
	_modal_button(vb, "☄  TIER 42 — WARLORD'S DAWN" if t42_open else "🔒  TIER 42 — TOP 4 IN TIER 43 TO UNLOCK", Color(1.0, 0.3, 0.2) if t42_open else Color(0.35, 0.38, 0.45), _on_tier42_pressed)
	var t41_open := BQTier41.can_enter(gs49)
	_modal_button(vb, "⛟  TIER 41 — IRON CONVOY" if t41_open else "🔒  TIER 41 — TOP 4 IN TIER 42 TO UNLOCK", Color(1.0, 0.6, 0.18) if t41_open else Color(0.35, 0.38, 0.45), _on_tier41_pressed)
	var t40_open := BQTier40.can_enter(gs49)
	_modal_button(vb, "⚓  TIER 40 — HARBOUR OF GHOSTS" if t40_open else "🔒  TIER 40 — TOP 4 IN TIER 41 TO UNLOCK", Color(0.45, 0.8, 1.0) if t40_open else Color(0.35, 0.38, 0.45), _on_tier40_pressed)
	var t39_open := BQTier39.can_enter(gs49)
	_modal_button(vb, "☣  TIER 39 — RED QUARANTINE" if t39_open else "🔒  TIER 39 — TOP 4 IN TIER 40 TO UNLOCK", Color(0.5, 1.0, 0.45) if t39_open else Color(0.35, 0.38, 0.45), _on_tier39_pressed)
	var t38_open := BQTier38.can_enter(gs49)
	_modal_button(vb, "✈  TIER 38 — SKYFALL" if t38_open else "🔒  TIER 38 — TOP 4 IN TIER 39 TO UNLOCK", Color(0.7, 0.8, 1.0) if t38_open else Color(0.35, 0.38, 0.45), _on_tier38_pressed)
	var t37_open := BQTier37.can_enter(gs49)
	_modal_button(vb, "🪞  TIER 37 — MIRROR SQWAD" if t37_open else "🔒  TIER 37 — TOP 4 IN TIER 38 TO UNLOCK", Color(0.85, 0.85, 1.0) if t37_open else Color(0.35, 0.38, 0.45), _on_tier37_pressed)
	var t36_open := BQTier36.can_enter(gs49)
	_modal_button(vb, "⚖  TIER 36 — JUDGMENT NIGHT" if t36_open else "🔒  TIER 36 — TOP 4 IN TIER 37 TO UNLOCK", Color(1.0, 0.35, 0.55) if t36_open else Color(0.35, 0.38, 0.45), _on_tier36_pressed)
	var t35_open := BQTier35.can_enter(gs49)
	_modal_button(vb, "👑  TIER 35 — CROWN OF LANDLY" if t35_open else "🔒  TIER 35 — TOP 4 IN TIER 36 TO UNLOCK", Color(1.0, 0.85, 0.3) if t35_open else Color(0.35, 0.38, 0.45), _on_tier35_pressed)
	_modal_button(vb, "✉  INVITE FRIENDS TO MY SQUAD", Color(0.95, 0.6, 0.1), _on_invite_pressed)
	var jh := HBoxContainer.new()
	jh.add_theme_constant_override("separation", 10)
	vb.add_child(jh)
	join_address = LineEdit.new()
	join_address.placeholder_text = "Friend's squad invite code (5 letters)"
	join_address.max_length = 5
	join_address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_address.custom_minimum_size = Vector2(0, 56)
	jh.add_child(join_address)
	var jb := _modal_button(jh, "JOIN", Color(0.15, 0.7, 0.4), _on_join_pressed)
	jb.custom_minimum_size = Vector2(130, 56)
	_modal_button(vb, "▶  FREE ROAM (SOLO)", Color(0.12, 0.25, 0.5), _on_practice_pressed)
	live_status = Label.new()
	live_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	live_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	live_status.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	vb.add_child(live_status)
	if online != null:
		online.status_changed.connect(_on_online_status)
		online.room_failed.connect(_on_online_failed)
		online.room_joined.connect(_on_online_joined)
		online.squad_changed.connect(func(_c): _refresh_squad_label())
	_refresh_squad_label()

func _refresh_squad_label() -> void:
	if live_squad_label == null:
		return
	var online := get_node_or_null("/root/BQOnline")
	var code := String(online.get_squad_code()) if online != null and online.has_method("get_squad_code") else ""
	live_squad_label.text = "YOUR SQUAD: %s" % code if not code.is_empty() else "NO SQUAD YET — PLAY LIVE TO GET ONE"

func _on_invite_pressed() -> void:
	var online := _online()
	if online != null and online.has_method("invite_friends"):
		var msg := String(online.invite_friends())
		if live_status != null:
			live_status.text = msg
		_show_notice(msg)

func _on_online_status(t: String) -> void:
	if live_status != null:
		live_status.text = t

func _open_live_modal() -> void:
	_play_ui_sound(560.0)
	live_status.text = ""
	_refresh_squad_label()
	live_modal.visible = true

func _online() -> Node:
	var online := get_node_or_null("/root/BQOnline")
	if online != null and live_name != null:
		online.set_player_name(live_name.text)
	return online

func _on_quick_match_pressed() -> void:
	var online := _online()
	if online != null:
		online.auto_join()

## TIER 50 LIVE: the server seats you in an arena team (escort or hunter) and the mission starts in the city.
func _on_tier50_pressed() -> void:
	var online := _online()
	if online != null and online.has_method("join_tier50"):
		_show_notice("TIER 50 — THE SERVER IS PICKING YOUR TEAM...")
		online.join_tier50()

## TIER 49 LIVE (promoted players only): same seating, the Commander's Container Fort at the harbour.
func _on_tier49_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier49"):
		return
	if not BQTier49.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 49 IS LOCKED — FINISH TOP 3 IN TIER 50 TO BE PROMOTED")
		return
	_show_notice("TIER 49 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier49()

## TIER 48 LIVE (promoted from Tier 49): GOLD RUSH in the Financial District.
func _on_tier48_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier48"):
		return
	if not BQTier48.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 48 IS LOCKED — FINISH TOP 4 IN TIER 49 TO BE PROMOTED")
		return
	_show_notice("TIER 48 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier48()

## TIER 47 LIVE (promoted from Tier 48): CASINO HOSTAGES on the Neon Strip.
func _on_tier47_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier47"):
		return
	if not BQTier47.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 47 IS LOCKED — FINISH TOP 4 IN TIER 48 TO BE PROMOTED")
		return
	_show_notice("TIER 47 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier47()

## TIER 46 LIVE (promoted from Tier 47): AIRPORT LOCKDOWN at Landly International Airport.
func _on_tier46_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier46"):
		return
	if not BQTier46.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 46 IS LOCKED — FINISH TOP 4 IN TIER 47 TO BE PROMOTED")
		return
	_show_notice("TIER 46 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier46()

## TIER 45 LIVE (promoted from Tier 46): KING OF LANDLY — five capture zones across the city.
func _on_tier45_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier45"):
		return
	if not BQTier45.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 45 IS LOCKED — FINISH TOP 4 IN TIER 46 TO BE PROMOTED")
		return
	_show_notice("TIER 45 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier45()

## TIER 44 LIVE (promoted from Tier 45): SIEGE OF PRECINCT 12.
func _on_tier44_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier44"):
		return
	if not BQTier44.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 44 IS LOCKED — FINISH TOP 4 IN TIER 45 TO BE PROMOTED")
		return
	_show_notice("TIER 44 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier44()

## TIER 43 LIVE (promoted from Tier 44): BLACKOUT PROTOCOL.
func _on_tier43_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier43"):
		return
	if not BQTier43.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 43 IS LOCKED — FINISH TOP 4 IN TIER 44 TO BE PROMOTED")
		return
	_show_notice("TIER 43 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier43()

## TIER 42 LIVE (promoted from Tier 43): WARLORD'S DAWN.
func _on_tier42_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier42"):
		return
	if not BQTier42.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 42 IS LOCKED — FINISH TOP 4 IN TIER 43 TO BE PROMOTED")
		return
	_show_notice("TIER 42 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier42()

## TIER 41 LIVE (promoted from Tier 42): IRON CONVOY.
func _on_tier41_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier41"):
		return
	if not BQTier41.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 41 IS LOCKED — FINISH TOP 4 IN TIER 42 TO BE PROMOTED")
		return
	_show_notice("TIER 41 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier41()

## TIER 40 LIVE (promoted from Tier 41): HARBOUR OF GHOSTS.
func _on_tier40_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier40"):
		return
	if not BQTier40.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 40 IS LOCKED — FINISH TOP 4 IN TIER 41 TO BE PROMOTED")
		return
	_show_notice("TIER 40 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier40()

## TIER 39 LIVE (promoted from Tier 40): RED QUARANTINE.
func _on_tier39_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier39"):
		return
	if not BQTier39.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 39 IS LOCKED — FINISH TOP 4 IN TIER 40 TO BE PROMOTED")
		return
	_show_notice("TIER 39 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier39()

## TIER 38 LIVE (promoted from Tier 39): SKYFALL.
func _on_tier38_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier38"):
		return
	if not BQTier38.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 38 IS LOCKED — FINISH TOP 4 IN TIER 39 TO BE PROMOTED")
		return
	_show_notice("TIER 38 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier38()

## TIER 37 LIVE (promoted from Tier 38): MIRROR SQWAD.
func _on_tier37_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier37"):
		return
	if not BQTier37.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 37 IS LOCKED — FINISH TOP 4 IN TIER 38 TO BE PROMOTED")
		return
	_show_notice("TIER 37 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier37()

## TIER 36 LIVE (promoted from Tier 37): JUDGMENT NIGHT.
func _on_tier36_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier36"):
		return
	if not BQTier36.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 36 IS LOCKED — FINISH TOP 4 IN TIER 37 TO BE PROMOTED")
		return
	_show_notice("TIER 36 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier36()

## TIER 35 LIVE (promoted from Tier 36): CROWN OF LANDLY.
func _on_tier35_pressed() -> void:
	var online := _online()
	if online == null or not online.has_method("join_tier35"):
		return
	if not BQTier35.can_enter(get_node_or_null("/root/BQGameState")):
		_show_notice("TIER 35 IS LOCKED — FINISH TOP 4 IN TIER 36 TO BE PROMOTED")
		return
	_show_notice("TIER 35 — THE SERVER IS PICKING YOUR TEAM...")
	online.join_tier35()

func _on_host_pressed() -> void:
	var online := _online()
	if online != null:
		online.create_room()

func _on_join_pressed() -> void:
	var code := join_address.text.strip_edges().to_upper()
	if code.length() != 5:
		_show_notice("TYPE YOUR FRIEND'S 5-LETTER SQUAD CODE")
		return
	var online := _online()
	if online != null:
		online.join_room(code)

func _on_online_joined(code: String) -> void:
	if not is_inside_tree() or not live_modal.visible:
		return
	_refresh_squad_label()
	var online := get_node_or_null("/root/BQOnline")
	if online != null and online.has_method("is_tier35") and online.is_tier35():
		_show_notice("TIER 35 • CROWN OF LANDLY • ARENA %s • TEAM %d — BREACH CITY HALL, DETHRONE THE SOVEREIGN" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier36") and online.is_tier36():
		_show_notice("TIER 36 • JUDGMENT NIGHT • ARENA %s • TEAM %d — SURVIVE THE NIGHT, DROP THE HIGH JUDGE" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier37") and online.is_tier37():
		_show_notice("TIER 37 • MIRROR SQWAD • ARENA %s • TEAM %d — BREAK THE 5 MIRRORS, TAKE THEIR SHARDS" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier38") and online.is_tier38():
		_show_notice("TIER 38 • SKYFALL • ARENA %s • TEAM %d — MAN THE AA GUNS, BOARD THE FLAGSHIP" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier39") and online.is_tier39():
		_show_notice("TIER 39 • RED QUARANTINE • ARENA %s • TEAM %d — CARRY ANTIDOTE TO THE 4 CLINICS" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier40") and online.is_tier40():
		_show_notice("TIER 40 • HARBOUR OF GHOSTS • ARENA %s • TEAM %d — TAKE THE 3 LAUNCH KEYS BEFORE MINUTE 12" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier41") and online.is_tier41():
		_show_notice("TIER 41 • IRON CONVOY • ARENA %s • TEAM %d — STOP THE SIX ARMOURED TRUCKS ON THE RING ROAD" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier42") and online.is_tier42():
		_show_notice("TIER 42 • WARLORD'S DAWN • ARENA %s • TEAM %d — STOP THE IRON LEGION" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier43") and online.is_tier43():
		_show_notice("TIER 43 • BLACKOUT PROTOCOL • ARENA %s • TEAM %d — REBOOT THE CITY" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier44") and online.is_tier44():
		_show_notice("TIER 44 • SIEGE OF PRECINCT 12 • ARENA %s • TEAM %d — HOLD THE CELLS" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier45") and online.is_tier45():
		_show_notice("TIER 45 • KING OF LANDLY • ARENA %s • TEAM %d — CAPTURE THE CITY" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier46") and online.is_tier46():
		_show_notice("TIER 46 • AIRPORT LOCKDOWN • ARENA %s • TEAM %d — DEFUSE THE BOMBS" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier47") and online.is_tier47():
		_show_notice("TIER 47 • CASINO HOSTAGES • ARENA %s • TEAM %d — FREE THE HOSTAGES" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier48") and online.is_tier48():
		_show_notice("TIER 48 • GOLD RUSH • ARENA %s • TEAM %d — GRAB THE BANK GOLD" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier49") and online.is_tier49():
		_show_notice("TIER 49 • ARENA %s • TEAM %d — TAKE DOWN THE COMMANDER" % [code, int(online.tier50_seat["team"]) + 1])
	elif online != null and online.has_method("is_tier50") and online.is_tier50():
		var s: Dictionary = online.tier50_seat
		_show_notice("TIER 50 • ARENA %s • TEAM %d — %s" % [code, int(s["team"]) + 1, "PROTECT YOUR PRESIDENT" if String(s["side"]) == "protect" else "HUNTER: FIND THE PRESIDENT"])
	else:
		_show_notice("YOU'RE IN SQUAD %s — TAP INVITE TO BRING FRIENDS" % code)
	_on_practice_pressed()

func _on_online_failed(reason: String) -> void:
	if live_status != null:
		live_status.text = reason
	_show_notice(reason)

const LB_TABS := [["level", "LEVEL"], ["missions_completed", "MISSIONS"], ["enemies_defeated", "ENEMIES"], ["damage_dealt", "DAMAGE"], ["bq_coins", "BQ COIN"]]
var leaderboard_rows: VBoxContainer
var leaderboard_metric := "level"
var leaderboard_tabs: Dictionary = {}

func _build_leaderboard_modal() -> void:
	var r := _make_modal("LeaderboardModal", "GLOBAL LEADERBOARD", Vector2(760, 560))
	leaderboard_modal = r[0]
	var vb: VBoxContainer = r[1]
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vb.add_child(tabs)
	for t in LB_TABS:
		var b := Button.new()
		b.text = t[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_button(b, Color(0.1, 0.25, 0.55), Color.WHITE, 12)
		var on := StyleBoxFlat.new()
		on.bg_color = Color(1.0, 0.72, 0.1)
		on.set_corner_radius_all(12)
		b.add_theme_stylebox_override("pressed", on)
		b.add_theme_color_override("font_pressed_color", Color(0.05, 0.08, 0.2))
		b.pressed.connect(_load_leaderboard.bind(String(t[0])))
		tabs.add_child(b)
		leaderboard_tabs[String(t[0])] = b
	leaderboard_label = Label.new()
	leaderboard_label.add_theme_font_size_override("font_size", 15)
	leaderboard_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	vb.add_child(leaderboard_label)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 380)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	leaderboard_rows = VBoxContainer.new()
	leaderboard_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leaderboard_rows.add_theme_constant_override("separation", 6)
	sc.add_child(leaderboard_rows)
	var cloud := get_node_or_null("/root/BQCloud")
	if cloud != null:
		cloud.leaderboard_loaded.connect(_on_leaderboard_loaded)
		cloud.leaderboard_failed.connect(_on_leaderboard_failed)

func _open_leaderboard_modal() -> void:
	_play_ui_sound(620.0)
	leaderboard_modal.visible = true
	var cloud := get_node_or_null("/root/BQCloud")
	if cloud != null:
		cloud.sync_now()
	_load_leaderboard(leaderboard_metric)

func _load_leaderboard(metric: String) -> void:
	leaderboard_metric = metric
	for k in leaderboard_tabs:
		leaderboard_tabs[k].button_pressed = k == metric
	leaderboard_label.text = "LOADING TOP PLAYERS..."
	var cloud := get_node_or_null("/root/BQCloud")
	if cloud == null:
		_on_leaderboard_failed("LEADERBOARD OFFLINE")
		return
	cloud.fetch_leaderboard(metric, 50)

func _lb_row(rank: String, name_text: String, hero: String, score: String, me: bool) -> PanelContainer:
	var row := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1.0, 0.72, 0.1, 0.30) if me else Color(0.08, 0.2, 0.45, 0.85)
	st.set_corner_radius_all(10)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 8
	st.content_margin_bottom = 8
	row.add_theme_stylebox_override("panel", st)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)
	var parts := [[rank, 60, Color(1.0, 0.82, 0.3)], [name_text, 0, Color.WHITE], [hero, 130, Color(0.7, 0.85, 1.0)], [score, 150, Color.WHITE]]
	for i in parts.size():
		var l := Label.new()
		l.text = String(parts[i][0])
		l.add_theme_font_size_override("font_size", 17)
		l.add_theme_color_override("font_color", parts[i][2])
		if int(parts[i][1]) > 0:
			l.custom_minimum_size = Vector2(int(parts[i][1]), 0)
		else:
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			l.clip_text = true
		if i == 3:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(l)
	return row

func _on_leaderboard_loaded(metric: String, entries: Array, my_rank: Dictionary) -> void:
	if metric != leaderboard_metric or leaderboard_rows == null:
		return
	for c in leaderboard_rows.get_children():
		c.queue_free()
	var cloud := get_node_or_null("/root/BQCloud")
	var my_id := String(cloud.player_id) if cloud != null else ""
	leaderboard_rows.add_child(_lb_row("#", "PLAYER", "HERO", "SCORE", false))
	for e in entries:
		var medal: Array = ["🥇", "🥈", "🥉"]
		var rk := int(e.get("rank", 0))
		var rank_text: String = medal[rk - 1] if rk >= 1 and rk <= 3 else str(rk)
		var hero := String(_get_hero(String(e.get("hero", "ziking"))).get("codename", e.get("hero", "")))
		leaderboard_rows.add_child(_lb_row(rank_text, String(e.get("display_name", "Hero")), hero, _format_number(int(float(e.get("score", 0)))), String(e.get("player_id", "")) == my_id))
	if entries.is_empty():
		leaderboard_label.text = "NO SCORES YET - PLAY A MISSION TO BE FIRST!"
	elif not my_rank.is_empty():
		leaderboard_label.text = "YOUR RANK: #%d OF ALL PLAYERS  •  %s" % [int(my_rank.get("rank", 0)), _format_number(int(float(my_rank.get("score", 0))))]
	else:
		leaderboard_label.text = "TOP PLAYERS WORLDWIDE"

func _on_leaderboard_failed(reason: String) -> void:
	if leaderboard_label != null:
		leaderboard_label.text = reason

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

	# BQ COIN pill (gold) — the second currency
	var coins_panel := _create_white_card(12, 12, 6)
	top_bar.add_child(coins_panel)
	var co_hbox := HBoxContainer.new()
	co_hbox.add_theme_constant_override("separation", 8)
	coins_panel.add_child(co_hbox)
	co_hbox.add_child(BQWalletIcon.make("coin", 34))
	coins_label = Label.new()
	coins_label.name = "CoinsLabel"
	coins_label.text = "0 BQ COIN"
	coins_label.add_theme_font_size_override("font_size", 22)
	coins_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3))
	coins_label.add_theme_color_override("font_outline_color", Color(0.35, 0.18, 0.0))
	coins_label.add_theme_constant_override("outline_size", 5)
	co_hbox.add_child(coins_label)
	_style_pill(coins_panel, Color(0.12, 0.07, 0.0, 0.92), Color(1.0, 0.8, 0.25))

	# BQ CREDITS pill (blue)
	var credits_panel := _create_white_card(12, 12, 6)
	top_bar.add_child(credits_panel)

	var cr_hbox := HBoxContainer.new()
	cr_hbox.add_theme_constant_override("separation", 8)
	credits_panel.add_child(cr_hbox)

	cr_hbox.add_child(BQWalletIcon.make("credit", 34))
	credits_label = Label.new()
	credits_label.name = "CreditsLabel"
	credits_label.text = "0 BQ CREDITS"
	credits_label.add_theme_font_size_override("font_size", 22)
	credits_label.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
	credits_label.add_theme_color_override("font_outline_color", Color(0.0, 0.12, 0.3))
	credits_label.add_theme_constant_override("outline_size", 5)
	credits_label.add_theme_color_override("font_shadow_color", Color(0.2, 0.6, 1.0, 0.55))
	credits_label.add_theme_constant_override("shadow_offset_x", 0)
	credits_label.add_theme_constant_override("shadow_offset_y", 0)
	credits_label.add_theme_constant_override("shadow_outline_size", 10)
	cr_hbox.add_child(credits_label)
	_style_credits_pill(credits_panel)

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

	# Home song speaker button (on/off). Long-press / right-click skips to the next song.
	var music_btn := Button.new()
	music_btn.name = "HomeMusicButton"
	music_btn.custom_minimum_size = Vector2(40, 40)
	music_btn.tooltip_text = "Home song on/off"
	_style_button(music_btn, Color.WHITE, Color(0.25, 0.30, 0.38), 10, true)
	var hm := get_node_or_null("/root/BQHomeMusic")
	music_btn.text = "🔊" if (hm == null or hm.enabled) else "🔇"
	music_btn.pressed.connect(func():
		var m := get_node_or_null("/root/BQHomeMusic")
		if m == null:
			return
		var on: bool = m.toggle()
		music_btn.text = "🔊" if on else "🔇"
		_show_notice(("HOME SONG ON" + ("  •  " + m.current_title() if m.has_song() else "  (upload a song to 'BQ Squad Music')")) if on else "HOME SONG OFF"))
	top_bar.add_child(music_btn)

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

	# HERO SHOWCASE: the picked hero fights on a lit stage; tap a hero's photo to watch their moves
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	vbox.add_child(split)
	hero_showcase = BQHeroShowcase.new()
	hero_showcase.name = "HeroShowcase"
	hero_showcase.custom_minimum_size = Vector2(360, 470)
	split.add_child(hero_showcase)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)

	character_grid = GridContainer.new()
	character_grid.columns = 3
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
		photo.mouse_filter = Control.MOUSE_FILTER_STOP
		photo.tooltip_text = "Watch %s's moves" % String(hero.get("codename", id))
		photo.gui_input.connect(func(ev: InputEvent):
			if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
				show_hero_moves(id))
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
		var watch := Button.new()
		watch.name = "Watch_" + id
		watch.text = "WATCH MOVES"
		watch.custom_minimum_size = Vector2(0, 30)
		_style_button(watch, Color.WHITE, Color(0.12, 0.55, 0.95), 8, true)
		watch.pressed.connect(show_hero_moves.bind(id))
		cv.add_child(watch)
		var state_node := get_node_or_null("/root/BQGameState")
		var is_unlocked: bool = state_node == null or not state_node.has_method("is_hero_unlocked") or state_node.is_hero_unlocked(id)
		if active:
			btn.text = "SELECTED"
			btn.disabled = true
			_style_button(btn, Color(0.10, 0.65, 0.35), Color.WHITE, 8)
			btn.add_theme_color_override("font_disabled_color", Color.WHITE)
			btn.add_theme_stylebox_override("disabled", btn.get_theme_stylebox("normal"))
		elif playable and is_unlocked:
			btn.text = "SELECT"
			_style_button(btn, Color(0.12, 0.55, 0.95), Color.WHITE, 8)
			btn.pressed.connect(_on_hero_picked.bind(id))
		elif playable and not is_unlocked:
			var cost := BQPriceList.credits("hero_" + id, 0)
			var usd := BQPriceList.usd("hero_" + id)
			var price_txt := ("%d CR" % cost) if cost > 0 else ("$%.2f" % usd if usd > 0.0 else "UNLOCK")
			btn.text = "UNLOCK • " + price_txt
			_style_button(btn, Color(0.85, 0.6, 0.1), Color.WHITE, 8)
			btn.pressed.connect(_on_unlock_hero_pressed.bind(id))
		else:
			btn.text = "COMING SOON"
			btn.disabled = true
			_style_button(btn, Color(0.93, 0.94, 0.96), Color(0.55, 0.58, 0.64), 8)
			btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.58, 0.64))
			btn.add_theme_stylebox_override("disabled", btn.get_theme_stylebox("normal"))
		cv.add_child(btn)

func _open_character_modal() -> void:
	_play_ui_sound(600.0)
	if not is_instance_valid(character_modal):
		_build_character_modal()
		_keep_notice_on_top()
	_rebuild_character_grid()
	if is_instance_valid(character_modal):
		character_modal.visible = true
	show_hero_moves(current_hero_id)

## Shows this hero fighting in the HERO SHOWCASE of the character window.
func show_hero_moves(id: String) -> void:
	if is_instance_valid(hero_showcase):
		hero_showcase.show_hero(id)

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
	dh_title.text = "SELECT MISSION (MISSIONS 1 - %d)" % MISSIONS.size()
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
		if BQMissionCatalog.opens_chapter(i):
			var ch := BQMissionCatalog.chapter_of(i)
			var ch_lbl := Label.new()
			ch_lbl.text = String(ch["title"])
			ch_lbl.add_theme_font_size_override("font_size", 13)
			ch_lbl.add_theme_color_override("font_color", Color(0.85, 0.55, 0.05))
			missions_vbox.add_child(ch_lbl)
			var st_lbl := Label.new()
			st_lbl.text = String(ch["story"])
			st_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			st_lbl.add_theme_font_size_override("font_size", 11)
			st_lbl.add_theme_color_override("font_color", Color(0.40, 0.46, 0.55))
			missions_vbox.add_child(st_lbl)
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
		thumb.texture = _load_texture(BQMissionCatalog.image(i))
		item_row.add_child(thumb)

		var ivbox := VBoxContainer.new()
		ivbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivbox.add_theme_constant_override("separation", 4)
		item_row.add_child(ivbox)

		var m_header := HBoxContainer.new()
		ivbox.add_child(m_header)

		var m_lbl := Label.new()
		m_lbl.text = "MISSION %d: %s" % [i + 1, m.get("title", "")]
		var gs := get_node_or_null("/root/BQGameState")
		if gs != null and gs.has_method("is_mission_complete") and gs.is_mission_complete(i):
			m_lbl.text += "   ✓ DONE"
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
## Windows built later (lazy) would cover the notice banner; keep it the top child.
func _keep_notice_on_top() -> void:
	if is_instance_valid(notice_label) and notice_label.get_parent() == self:
		move_child(notice_label, get_child_count() - 1)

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
		credits_label.text = "%s BQ CREDITS" % _format_number(credits)
		_shown_credits = credits
	if is_instance_valid(coins_label) and has_node("/root/BQGameState"):
		coins_label.text = "%s BQ COIN" % _format_number(int(get_node("/root/BQGameState").bq_coins))
		_shown_coins = int(get_node("/root/BQGameState").bq_coins)

	if is_instance_valid(profile_rank_label):
		profile_rank_label.text = "LEVEL %d  •  TACTICAL PROTECTOR" % level

	if is_instance_valid(energy_label):
		energy_label.text = "⚡ %d / %d" % [energy, max_energy]

func _update_mission_display() -> void:
	var m: Dictionary = MISSIONS[clampi(selected_mission_index, 0, MISSIONS.size() - 1)]
	if is_instance_valid(mission_tag_label):
		mission_tag_label.text = "ACTIVE MISSION  •  MISSION %d OF %d" % [selected_mission_index + 1, MISSIONS.size()]
	if is_instance_valid(mission_image):
		mission_image.texture = _load_texture(BQMissionCatalog.image(selected_mission_index))
	if is_instance_valid(mission_title_label):
		mission_title_label.text = String(m.get("title", ""))
	if is_instance_valid(mission_title_tile):
		mission_title_tile.text = "Mission %d  •  %s" % [selected_mission_index + 1, String(m.get("title", ""))]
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

## Loads the city level: stops the home song, shows the spinning loading circle with real progress
## while the mission finishes loading in the background, then switches scenes.
var _loading := false
func _start_game() -> void:
	if _loading:
		return
	_loading = true
	var hm := get_node_or_null("/root/BQHomeMusic")
	if hm != null and hm.has_method("stop_for_game"):
		hm.stop_for_game()
	if is_instance_valid(deploy_button):
		deploy_button.disabled = true
		deploy_button.text = "DEPLOYING..."
	var ring := BQLoadingRing.show_on(get_tree())
	await get_tree().process_frame
	var err := ERR_CANT_OPEN
	var pre := get_node_or_null("/root/BQPreloader")
	var packed: PackedScene = null
	if pre != null and pre.has_method("warm_mission"):
		pre.warm_mission()
		var waited := 0.0
		# wait for the scene AND the city models (see BQPreloader.is_all_ready) so the city is built
		# from memory instead of re-loading on the main thread; the % is the real weighted progress
		while not (pre.is_all_ready() if pre.has_method("is_all_ready") else pre.is_mission_ready()) and waited < 60.0:
			ring.set_progress(pre.mission_progress() * 0.95)
			await get_tree().process_frame
			waited += get_process_delta_time()
		ring.set_progress(0.97)
		await get_tree().process_frame
		await get_tree().process_frame
		packed = pre.get_mission_scene() as PackedScene
	if packed != null:
		err = get_tree().change_scene_to_packed(packed)
	else:
		err = get_tree().change_scene_to_file(MAIN_SCENE_PATH)
	if err != OK:
		push_error("Could not load mission scene: %s (error %d)" % [MAIN_SCENE_PATH, err])
		_loading = false
		if is_instance_valid(ring):
			ring.queue_free()
		if is_instance_valid(deploy_button):
			deploy_button.disabled = false
			deploy_button.text = "▶  DEPLOY"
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
	if not is_instance_valid(mission_modal):
		_build_mission_modal()
		_keep_notice_on_top()
	if is_instance_valid(mission_modal):
		mission_modal.visible = true

func _open_store_modal() -> void:
	_play_ui_sound(600.0)
	if is_instance_valid(store_modal):
		store_modal.visible = true

func _open_settings() -> void:
	_play_ui_sound(500.0)
	# BUG FIX (19 Dec 2026, "settings button is not even tapping"): the settings layer hides its own
	# panel in _ready(), so just adding it showed nothing. Reuse one layer and actually open it.
	var settings_layer := get_node_or_null("HomeSettings")
	if settings_layer == null:
		settings_layer = GAME_SETTINGS.new()
		settings_layer.name = "HomeSettings"
		add_child(settings_layer)
	settings_layer.call_deferred("toggle_settings")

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
		credits_label.text = "%s BQ CREDITS" % _format_number(new_credits)
		if new_credits > _shown_credits and _shown_credits >= 0 and is_visible_in_tree():
			celebrate_coins()
	_shown_credits = new_credits

func _on_coins_changed(v: int) -> void:
	if is_instance_valid(coins_label):
		coins_label.text = "%s BQ COIN" % _format_number(v)
		coins_label.pivot_offset = coins_label.size * 0.5
		var t := coins_label.create_tween()
		t.tween_property(coins_label, "scale", Vector2(1.3, 1.3), 0.12).set_trans(Tween.TRANS_BACK)
		t.tween_property(coins_label, "scale", Vector2.ONE, 0.25)
		if v > _shown_coins and _shown_coins >= 0 and is_visible_in_tree():
			_spray_coins(coins_label, Color(1.0, 0.7, 0.1), 10)
	_shown_coins = v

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

# ------------------------------------------------------------------ scrolling
## Buttons and pictures normally swallow the finger, so dragging on a tile didn't scroll the page.
## Letting them pass the touch on means a drag anywhere scrolls, and a tap still presses the tile.
func make_scrolls_draggable() -> void:
	for sc in find_children("*", "ScrollContainer", true, false):
		(sc as ScrollContainer).scroll_deadzone = 12
		_pass_touch_through(sc)

func _pass_touch_through(n: Node) -> void:
	for c in n.get_children():
		if c is ScrollContainer:
			continue
		if c is Control and (c as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_PASS
		_pass_touch_through(c)

# ------------------------------------------------------------------ coins
func _style_credits_pill(panel: PanelContainer) -> void:
	credits_pill = panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.07, 0.18, 0.92)
	sb.border_color = Color(0.35, 0.75, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 16
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.2, 0.6, 1.0, 0.5)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)
	# soft, clean shine: the glow breathes slowly (not a hard blink)
	_shine_tween = panel.create_tween().set_loops()
	_shine_tween.tween_method(func(v: float):
		sb.shadow_size = int(6 + 10 * v)
		sb.border_color = Color(0.35, 0.75, 1.0).lerp(Color(0.8, 0.95, 1.0), v)
		if is_instance_valid(credits_label):
			credits_label.modulate = Color(1, 1, 1).lerp(Color(1.1, 1.2, 1.3), v), 0.0, 1.0, 1.2).set_trans(Tween.TRANS_SINE)
	_shine_tween.tween_method(func(v: float):
		sb.shadow_size = int(6 + 10 * v)
		sb.border_color = Color(0.35, 0.75, 1.0).lerp(Color(0.8, 0.95, 1.0), v)
		if is_instance_valid(credits_label):
			credits_label.modulate = Color(1, 1, 1).lerp(Color(1.1, 1.2, 1.3), v), 1.0, 0.0, 1.2).set_trans(Tween.TRANS_SINE)

func _style_pill(panel: PanelContainer, bg: Color, border: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 12
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(border, 0.5)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)

## BQ CREDITS were added: the number jumps. The screen-wide splash comes from BQWallet.
func celebrate_coins() -> void:
	if not is_instance_valid(credits_label):
		return
	credits_label.pivot_offset = credits_label.size * 0.5
	var t := credits_label.create_tween()
	t.tween_property(credits_label, "scale", Vector2(1.35, 1.35), 0.12).set_trans(Tween.TRANS_BACK)
	t.tween_property(credits_label, "scale", Vector2.ONE, 0.25)
	_spray_coins(credits_label, Color(1.0, 0.82, 0.2))

## A burst of gold coins flies out of a wallet label and fades, so every gain feels rewarding.
func _spray_coins(from: Control, tint: Color, count := 14) -> void:
	if not is_instance_valid(from) or not is_inside_tree():
		return
	var origin := from.global_position + from.size * 0.5 - global_position
	for i in count:
		var coin := Label.new()
		coin.text = "●"
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.add_theme_font_size_override("font_size", randi_range(18, 30))
		coin.add_theme_color_override("font_color", tint.lerp(Color(1, 1, 0.7), randf() * 0.4))
		coin.add_theme_color_override("font_outline_color", Color(0.45, 0.28, 0.0))
		coin.add_theme_constant_override("outline_size", 4)
		coin.position = origin
		coin.z_index = 50
		add_child(coin)
		var ang := randf_range(-PI * 0.95, -PI * 0.05)
		var dist := randf_range(60.0, 170.0)
		var target := origin + Vector2(cos(ang), sin(ang)) * dist
		var dur := randf_range(0.55, 0.9)
		var tw := coin.create_tween().set_parallel(true)
		tw.tween_property(coin, "position", target, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(coin, "position:y", target.y + 90.0, dur * 0.6).set_delay(dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(coin, "modulate:a", 0.0, dur * 0.6).set_delay(dur)
		tw.chain().tween_callback(coin.queue_free)

# ------------------------------------------------------------------ CHARACTERS tile
## The CHARACTERS tile shows the game's own heroes one after another. Heroes the player hasn't got yet
## show a lock and blink.
func hero_owned(id: String) -> bool:
	if not id in PLAYABLE_HEROES:
		return false
	var s := get_node_or_null("/root/BQGameState")
	var price := BQPriceList.credits("hero_" + id, 0) if BQPriceList.is_enabled("hero_" + id) else 0
	return price <= 0 or (s != null and ("hero_" + id) in s.unlocked_features)

func _add_lock_badge(tile: Button) -> void:
	var lock := Label.new()
	lock.name = "LockBadge"
	lock.text = "🔒 LOCKED"
	lock.add_theme_font_size_override("font_size", 18)
	lock.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	lock.add_theme_color_override("font_outline_color", Color.BLACK)
	lock.add_theme_constant_override("outline_size", 6)
	lock.set_anchors_preset(Control.PRESET_CENTER)
	lock.position = Vector2(-50, -14)
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.visible = false
	tile.add_child(lock)

func _start_hero_cycle() -> void:
	if not is_instance_valid(chars_tile):
		return
	_cycle_timer = Timer.new()
	_cycle_timer.wait_time = 2.4
	_cycle_timer.autostart = true
	_cycle_timer.timeout.connect(next_hero_in_tile)
	add_child(_cycle_timer)
	_show_hero_in_tile(0)

func next_hero_in_tile() -> void:
	_cycle_index = (_cycle_index + 1) % BQCharacterSystem.ROSTER.size()
	_show_hero_in_tile(_cycle_index)

func _show_hero_in_tile(i: int) -> void:
	if not is_instance_valid(chars_tile):
		return
	var hero: Dictionary = BQCharacterSystem.ROSTER[i]
	var id := String(hero.get("id", ""))
	var pic := chars_tile.get_node_or_null("Picture") as TextureRect
	var lock := chars_tile.get_node_or_null("LockBadge") as Label
	if pic == null:
		return
	var owned := hero_owned(id)
	var t := pic.create_tween()
	t.tween_property(pic, "modulate:a", 0.0, 0.25)
	t.tween_callback(func():
		pic.texture = _load_texture(_hero_photo_path(hero))
		pic.set_meta("hero", id))
	t.tween_property(pic, "modulate", Color(1, 1, 1, 1) if owned else Color(0.55, 0.55, 0.6, 1), 0.3)
	if lock != null:
		lock.visible = not owned
		if not owned:
			var b := lock.create_tween().set_loops(3)
			b.tween_property(lock, "modulate:a", 0.25, 0.3)
			b.tween_property(lock, "modulate:a", 1.0, 0.3)

# -----------------------------------------------------------------------------
# Daily rewards & achievements
# -----------------------------------------------------------------------------
var rewards_modal: Control
var rewards_box: VBoxContainer

func _on_how_to_play_pressed() -> void:
	BQTutorial.set_done(false)
	_on_practice_pressed()

func _open_rewards_modal() -> void:
	_play_ui_sound(700.0)
	if rewards_modal == null:
		var parts := _make_modal("RewardsModal", "REWARDS", Vector2(860, 620))
		rewards_modal = parts[0]
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(800, 520)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		parts[1].add_child(scroll)
		rewards_box = VBoxContainer.new()
		rewards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rewards_box.add_theme_constant_override("separation", 10)
		scroll.add_child(rewards_box)
		var rw := get_node_or_null("/root/BQRewards")
		if rw != null:
			rw.rewards_changed.connect(func(): if rewards_modal.visible: _fill_rewards())
	rewards_modal.visible = true
	_fill_rewards()

func _rw_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func _fill_rewards() -> void:
	for c in rewards_box.get_children():
		rewards_box.remove_child(c)
		c.queue_free()
	var rw := get_node_or_null("/root/BQRewards")
	if rw == null:
		return
	rewards_box.add_child(_rw_label("DAILY GIFT  •  come back every day, miss a day and it starts again", 16, Color(1.0, 0.8, 0.3)))
	var days := HBoxContainer.new()
	days.add_theme_constant_override("separation", 8)
	rewards_box.add_child(days)
	var next: int = rw.next_daily_index()
	var can: bool = rw.can_claim_daily()
	for i in rw.DAILY.size():
		var g: Dictionary = rw.DAILY[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var st := StyleBoxFlat.new()
		var done: bool = (not can and i < rw.streak) or (can and i < next)
		st.bg_color = Color(0.1, 0.45, 0.2) if done else (Color(0.95, 0.65, 0.1) if (can and i == next) else Color(0.08, 0.18, 0.4))
		st.set_corner_radius_all(10)
		st.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", st)
		var v := VBoxContainer.new()
		card.add_child(v)
		v.add_child(_rw_label("DAY %d" % (i + 1), 13, Color.WHITE))
		v.add_child(_rw_label(("✓ " if done else "") + rw._gift_text(g).replace("  •  ", "\n"), 11, Color(0.95, 0.97, 1.0)))
		days.add_child(card)
	var claim := Button.new()
	claim.name = "ClaimDaily"
	claim.text = "CLAIM DAY %d GIFT" % (next + 1) if can else "COME BACK TOMORROW"
	claim.disabled = not can
	claim.custom_minimum_size = Vector2(0, 50)
	_style_button(claim, Color(1.0, 0.68, 0.1) if can else Color(0.25, 0.3, 0.4), Color(0.05, 0.08, 0.2), 14)
	claim.pressed.connect(func():
		rw.claim_daily()
		_play_ui_sound(980.0))
	rewards_box.add_child(claim)

	rewards_box.add_child(_rw_label("ACHIEVEMENTS", 16, Color(1.0, 0.8, 0.3)))
	for a in rw.ACHIEVEMENTS:
		var id := String(a["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var claimed: bool = rw.is_claimed(id)
		var reached: bool = rw.is_reached(a)
		info.add_child(_rw_label(("🏆 " if reached else "◇ ") + String(a["title"]), 15, Color.WHITE if reached else Color(0.7, 0.76, 0.86)))
		var val := mini(int(rw.stat_value(String(a["stat"]))), int(a["target"]))
		info.add_child(_rw_label("%s   (%d / %d)   Reward: %d credits" % [a["desc"], val, int(a["target"]), int(a["credits"])], 12, Color(0.75, 0.82, 0.92)))
		var bar := ProgressBar.new()
		bar.max_value = float(a["target"])
		bar.value = float(val)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 6)
		info.add_child(bar)
		row.add_child(info)
		var b := Button.new()
		b.name = "Claim_" + id
		b.custom_minimum_size = Vector2(120, 40)
		if claimed:
			b.text = "CLAIMED"
			b.disabled = true
			_style_button(b, Color(0.1, 0.4, 0.2), Color.WHITE, 10)
		elif reached:
			b.text = "CLAIM"
			_style_button(b, Color(1.0, 0.68, 0.1), Color(0.05, 0.08, 0.2), 10)
			b.pressed.connect(func():
				rw.claim_achievement(id)
				_play_ui_sound(980.0))
		else:
			b.text = "LOCKED"
			b.disabled = true
			_style_button(b, Color(0.2, 0.25, 0.35), Color(0.7, 0.75, 0.85), 10)
		row.add_child(b)
		rewards_box.add_child(row)

func _on_unlock_hero_pressed(id: String) -> void:
	var state_node := get_node_or_null("/root/BQGameState")
	if state_node != null and state_node.has_method("unlock_hero"):
		var res: Dictionary = state_node.unlock_hero(id)
		if bool(res.get("ok", false)):
			_on_hero_picked(id)
		else:
			_show_notice("Could not unlock %s: %s" % [id.capitalize(), String(res.get("reason", ""))])
	_rebuild_character_grid()
