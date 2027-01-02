extends CanvasLayer
class_name BQGameSettings

const SETTINGS_PATH := "user://bq_sqwad_settings.cfg"

var panel: PanelContainer
var backdrop: ColorRect
var music_slider: HSlider
var area_sound_slider: HSlider
var master_slider: HSlider
var home_music_slider: HSlider
var home_music_check: CheckButton
var fullscreen_check: CheckButton
var night_check: CheckButton
var vibration_check: CheckButton
var quality_option: OptionButton
var fps_option: OptionButton
var sensitivity_slider: HSlider
var transfer_edit: LineEdit
var transfer_status: Label
var button_size_slider: HSlider
var button_opacity_slider: HSlider
var fps_counter_check: CheckButton
var share_check: CheckButton
var privacy_status: Label
var privacy_panel: PanelContainer
var erase_confirm: ConfirmationDialog
var fps_label: Label
var invert_y_check: CheckButton
var aim_sens_slider: HSlider
var aim_assist_option: OptionButton
var responsive_check: CheckButton
var difficulty_option: OptionButton
var left_handed_check: CheckButton

const QUALITY_NAMES := ["LOW (older phones, battery saver)", "MEDIUM (phones)", "HIGH (PC / strong phones)"]
const FPS_NAMES := ["30 FPS", "60 FPS", "UNLIMITED"]
const BASE_MOUSE_SENSITIVITY := 0.003
var settings_button: Button
var settings_open := false
var config := ConfigFile.new()

func _ready() -> void:
    layer = 50
    _load_settings()
    _build_ui()
    _build_fps_label()
    set_process_input(true)
    panel.visible = false
    backdrop.visible = false  # only dim the game while the settings panel is open
    _apply_saved_settings()
    get_viewport().size_changed.connect(_on_viewport_resized)
    _on_viewport_resized()

func _load_settings() -> void:
    config.load(SETTINGS_PATH)

func _save_settings() -> void:
    config.set_value("audio", "music_volume", music_slider.value if music_slider else 0.8)
    config.set_value("audio", "area_sound_volume", area_sound_slider.value if area_sound_slider else 0.65)
    config.set_value("audio", "master_volume", master_slider.value if master_slider else 1.0)
    if home_music_slider: config.set_value("audio", "home_music_volume", home_music_slider.value)
    if home_music_check: config.set_value("audio", "home_music_on", home_music_check.button_pressed)
    config.set_value("display", "fullscreen", fullscreen_check.button_pressed if fullscreen_check else true)
    config.set_value("display", "night_mode", night_check.button_pressed if night_check else false)
    config.set_value("controls", "vibration", vibration_check.button_pressed if vibration_check else true)
    config.set_value("display", "quality", quality_option.selected if quality_option else 1)
    config.set_value("display", "fps", fps_option.selected if fps_option else 1)
    config.set_value("controls", "camera_sensitivity", sensitivity_slider.value if sensitivity_slider else 1.0)
    if button_size_slider: config.set_value("controls", "button_size", button_size_slider.value)
    if button_opacity_slider: config.set_value("controls", "button_opacity", button_opacity_slider.value)
    if fps_counter_check: config.set_value("display", "show_fps", fps_counter_check.button_pressed)
    if invert_y_check: config.set_value("controls", "invert_y", invert_y_check.button_pressed)
    if left_handed_check: config.set_value("controls", "left_handed", left_handed_check.button_pressed)
    if aim_sens_slider: config.set_value("controls", "aim_sensitivity", aim_sens_slider.value)
    if responsive_check: config.set_value("controls", "responsive_look", responsive_check.button_pressed)
    if aim_assist_option: config.set_value("controls", "aim_assist", aim_assist_option.selected)
    if difficulty_option: config.set_value("gameplay", "difficulty", difficulty_option.selected)
    config.save(SETTINGS_PATH)

func _build_ui() -> void:
    backdrop = ColorRect.new()
    backdrop.name = "SettingsBackdrop"
    backdrop.color = Color(0.005, 0.012, 0.025, 0.78)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(backdrop)

    settings_button = Button.new()
    settings_button.text = "⚙ SETTINGS"
    settings_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    settings_button.size = Vector2(118, 42)
    settings_button.position = Vector2(-135, 290)
    settings_button.pressed.connect(toggle_settings)
    add_child(settings_button)

    panel = PanelContainer.new()
    panel.set_anchors_preset(Control.PRESET_CENTER)
    panel.size = Vector2(710, 610)
    add_child(panel)

    var margin := MarginContainer.new()
    margin.add_theme_constant_override("margin_left", 24)
    margin.add_theme_constant_override("margin_right", 24)
    margin.add_theme_constant_override("margin_top", 18)
    margin.add_theme_constant_override("margin_bottom", 18)
    panel.add_child(margin)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    margin.add_child(column)

    var title := Label.new()
    title.text = "BQ SQWAD  /  SETTINGS"
    title.add_theme_font_size_override("font_size", 25)
    column.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "LANDLY CITY  •  DISPLAY / AUDIO / ONLINE"
    subtitle.add_theme_font_size_override("font_size", 12)
    column.add_child(subtitle)

    music_slider = _add_slider(column, "MUSIC VOLUME", 0.0, 1.0, float(config.get_value("audio", "music_volume", 0.8)))
    music_slider.value_changed.connect(_on_music_volume_changed)
    area_sound_slider = _add_slider(column, "AREA SOUNDS / AMBIENCE", 0.0, 1.0, float(config.get_value("audio", "area_sound_volume", 0.65)))
    area_sound_slider.value_changed.connect(_on_area_sound_volume_changed)
    master_slider = _add_slider(column, "MASTER VOLUME", 0.0, 1.0, float(config.get_value("audio", "master_volume", 1.0)))
    master_slider.value_changed.connect(_on_master_volume_changed)
    home_music_slider = _add_slider(column, "HOME SONG VOLUME (home page only)", 0.0, 1.0, float(config.get_value("audio", "home_music_volume", 0.8)))
    home_music_slider.value_changed.connect(func(v):
        var m := get_node_or_null("/root/BQHomeMusic")
        if m: m.set_volume(v))
    home_music_check = CheckButton.new()
    home_music_check.text = "HOME SONG ON/OFF"
    home_music_check.button_pressed = bool(config.get_value("audio", "home_music_on", true))
    home_music_check.toggled.connect(func(on):
        var m := get_node_or_null("/root/BQHomeMusic")
        if m: m.set_enabled(on))
    column.add_child(home_music_check)

    fullscreen_check = CheckButton.new()
    fullscreen_check.text = "Fullscreen / Expanded Display"
    fullscreen_check.button_pressed = bool(config.get_value("display", "fullscreen", true))
    fullscreen_check.toggled.connect(_on_fullscreen_toggled)
    column.add_child(fullscreen_check)

    night_check = CheckButton.new()
    night_check.text = "Night Mode (default world view is late afternoon)"
    night_check.button_pressed = bool(config.get_value("display", "night_mode", false))
    night_check.toggled.connect(_on_night_toggled)
    column.add_child(night_check)

    vibration_check = CheckButton.new()
    vibration_check.name = "VibrationCheck"
    vibration_check.text = "Vibration (phone buzzes when your hero is hit)"
    vibration_check.button_pressed = bool(config.get_value("controls", "vibration", true))
    vibration_check.toggled.connect(func(_on: bool): _save_settings())
    column.add_child(vibration_check)

    var controls := Label.new()
    controls.text = "CONTROLS  •  WASD / ARROWS Move   •   SPACE Jump   •   E Interact   •   F Action   •   Q / R Abilities   •   M Map   •   ESC Pause"
    controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    controls.add_theme_font_size_override("font_size", 12)
    column.add_child(controls)

    var gfx_title := Label.new()
    gfx_title.text = "GRAPHICS & CONTROLS"
    gfx_title.add_theme_font_size_override("font_size", 16)
    column.add_child(gfx_title)

    quality_option = _add_option(column, "Graphics quality", QUALITY_NAMES, int(config.get_value("display", "quality", 1)))
    quality_option.item_selected.connect(func(i: int):
        _save_settings()
        apply_quality(i, true))
    fps_option = _add_option(column, "Frame rate", FPS_NAMES, int(config.get_value("display", "fps", 1)))
    fps_option.item_selected.connect(func(i: int):
        apply_fps(i)
        _save_settings())
    sensitivity_slider = _add_slider(column, "Camera sensitivity", 0.3, 2.0, float(config.get_value("controls", "camera_sensitivity", 1.0)))
    sensitivity_slider.value_changed.connect(func(v: float):
        apply_sensitivity(v)
        _save_settings())

    # MOBILE AIM (BQAim): separate aim speed, swipe acceleration, aim assist; enemy skill (BQTactics)
    aim_sens_slider = _add_slider(column, "Aim sensitivity (holding FIRE / scope)", 0.3, 2.0, float(config.get_value("controls", "aim_sensitivity", 0.8)))
    aim_sens_slider.name = "AimSensitivitySlider"
    aim_sens_slider.value_changed.connect(func(_v: float):
        _apply_aim_prefs()
        _save_settings())
    responsive_check = CheckButton.new()
    responsive_check.name = "ResponsiveLookCheck"
    responsive_check.text = "Responsive look (quick swipes turn faster)"
    responsive_check.button_pressed = bool(config.get_value("controls", "responsive_look", true))
    responsive_check.toggled.connect(func(_on: bool):
        _apply_aim_prefs()
        _save_settings())
    column.add_child(responsive_check)
    aim_assist_option = _add_option(column, "Aim assist", BQAim.ASSIST_NAMES, int(config.get_value("controls", "aim_assist", 1)))
    aim_assist_option.name = "AimAssistOption"
    aim_assist_option.item_selected.connect(func(_i: int):
        _apply_aim_prefs()
        _save_settings())
    difficulty_option = _add_option(column, "Enemy difficulty (cover, flanking, accuracy)", ["Easy", "Normal", "Hard"], int(config.get_value("gameplay", "difficulty", 1)))
    difficulty_option.name = "DifficultyOption"
    difficulty_option.item_selected.connect(func(i: int):
        BQTactics.set_difficulty(i)
        _save_settings())
    _apply_aim_prefs()

    invert_y_check = CheckButton.new()
    invert_y_check.name = "InvertYCheck"
    invert_y_check.text = "Invert camera up / down"
    invert_y_check.button_pressed = bool(config.get_value("controls", "invert_y", false))
    invert_y_check.toggled.connect(func(_on: bool):
        _apply_look_prefs()
        _save_settings())
    column.add_child(invert_y_check)
    left_handed_check = CheckButton.new()
    left_handed_check.name = "LeftHandedCheck"
    left_handed_check.text = "Left-handed layout (joystick on the right)"
    left_handed_check.button_pressed = bool(config.get_value("controls", "left_handed", false))
    left_handed_check.toggled.connect(func(_on: bool):
        _apply_button_prefs()
        _save_settings())
    column.add_child(left_handed_check)

    button_size_slider = _add_slider(column, "TOUCH BUTTON SIZE", 0.7, 1.3, float(config.get_value("controls", "button_size", 1.0)))
    button_size_slider.name = "ButtonSizeSlider"
    button_size_slider.value_changed.connect(func(_v):
        _apply_button_prefs()
        _save_settings())
    button_opacity_slider = _add_slider(column, "TOUCH BUTTON OPACITY", 0.35, 1.0, float(config.get_value("controls", "button_opacity", 1.0)))
    button_opacity_slider.name = "ButtonOpacitySlider"
    button_opacity_slider.value_changed.connect(func(_v):
        _apply_button_prefs()
        _save_settings())
    fps_counter_check = CheckButton.new()
    fps_counter_check.name = "FpsCounterCheck"
    fps_counter_check.text = "Show FPS counter"
    fps_counter_check.button_pressed = bool(config.get_value("display", "show_fps", false))
    fps_counter_check.toggled.connect(func(on: bool):
        fps_label.visible = on
        _save_settings())
    column.add_child(fps_counter_check)

    _build_controls_guide_section(column)

    var online_note := Label.new()
    online_note.text = "ONLINE  •  Play with friends from the homepage: PLAY LIVE → Quick Match, or share your 5-letter room code."
    online_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    online_note.add_theme_font_size_override("font_size", 12)
    column.add_child(online_note)

    var move_title := Label.new()
    move_title.text = "MOVE TO A NEW PHONE"
    move_title.add_theme_font_size_override("font_size", 16)
    column.add_child(move_title)
    var move_note := Label.new()
    move_note.text = "Your career and store purchases are backed up to BQ Sqwad Cloud. Copy your transfer code here, then paste it on your new phone to carry everything over. Keep the code private."
    move_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    move_note.add_theme_font_size_override("font_size", 12)
    column.add_child(move_note)
    var move_row := HBoxContainer.new()
    move_row.add_theme_constant_override("separation", 8)
    column.add_child(move_row)
    transfer_edit = LineEdit.new()
    transfer_edit.name = "TransferCodeEdit"
    transfer_edit.placeholder_text = "Paste a transfer code (BQ27-...)"
    transfer_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    transfer_edit.custom_minimum_size = Vector2(0, 38)
    move_row.add_child(transfer_edit)
    var copy_code := Button.new()
    copy_code.name = "CopyTransferCodeButton"
    copy_code.text = "COPY MY CODE"
    copy_code.custom_minimum_size = Vector2(130, 38)
    copy_code.pressed.connect(copy_transfer_code)
    move_row.add_child(copy_code)
    var restore := Button.new()
    restore.name = "RestoreTransferCodeButton"
    restore.text = "RESTORE"
    restore.custom_minimum_size = Vector2(100, 38)
    restore.pressed.connect(func(): restore_from_code(transfer_edit.text))
    move_row.add_child(restore)
    transfer_status = Label.new()
    transfer_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    transfer_status.add_theme_font_size_override("font_size", 12)
    transfer_status.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
    column.add_child(transfer_status)

    _build_privacy_section(column)

    var legal := Label.new()
    legal.text = "© 2026 BQ Sqwad Technologies. BQ Sqwad and Landly City are original game properties of BQ Sqwad Technologies. Made / product of MDSTN, BQ Sqwad Technologies."
    legal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    legal.add_theme_font_size_override("font_size", 11)
    column.add_child(legal)

    var buttons := HBoxContainer.new()
    buttons.alignment = BoxContainer.ALIGNMENT_END
    buttons.add_theme_constant_override("separation", 8)
    column.add_child(buttons)

    var home := Button.new()
    home.text = "🏠 HOMEPAGE"
    home.custom_minimum_size = Vector2(130, 40)
    home.pressed.connect(func():
        close_settings()
        get_tree().change_scene_to_file("res://scenes/home_page.tscn")
    )
    buttons.add_child(home)

    var report := Button.new()
    report.name = "ReportProblemButton"
    report.text = "✉ REPORT A PROBLEM"
    report.custom_minimum_size = Vector2(170, 40)
    report.pressed.connect(func():
        var crash := get_node_or_null("/root/BQCrash")
        if crash != null:
            crash.send_report()
    )
    buttons.add_child(report)

    var reset := Button.new()
    reset.text = "RESET"
    reset.custom_minimum_size = Vector2(100, 40)
    reset.pressed.connect(_reset_settings)
    buttons.add_child(reset)

    var close := Button.new()
    close.text = "CLOSE"
    close.custom_minimum_size = Vector2(110, 40)
    close.pressed.connect(close_settings)
    buttons.add_child(close)

# ------------------------------------------------------------------ PRIVACY & DATA (Google Play)
const PRIVACY_TEXT := """BQ SQWAD 27 - PRIVACY NOTICE (summary)
BQ Sqwad Technologies, contact: isaacoshiomole0@gmail.com

WHAT IS STORED ON YOUR PHONE
Settings, career progress, coins and purchases are saved on this device.

WHAT IS SENT TO BQ SQWAD CLOUD
- A random player id and a secret key made by the game (no email, phone number or real name).
- The hero name you choose, your hero, level, missions done, enemies defeated, damage dealt and BQ Coin, for the global leaderboard (you can turn this off below).
- A backup of your career progress and store items, so you can move to a new phone with your transfer code.

ONLINE PLAY
When you use PLAY LIVE / SQUAD UP, your hero name, hero and position in the match are shared with the other players in that room.

PROBLEM REPORTS
Only when you press REPORT A PROBLEM, your email app opens with a report you can read and choose to send.

PURCHASES
Coin packs are paid through Google Play. We never see your card details.

NOT COLLECTED
No location, contacts, photos, microphone, advertising id or ads tracking.

YOUR CHOICES
- Turn off SHOW ME ON THE GLOBAL LEADERBOARD at any time.
- ERASE MY CLOUD DATA wipes your leaderboard scores and empties your cloud save straight away, and gives this phone a new private id.
- REQUEST FULL DELETION opens an email to BQ Sqwad Technologies asking for every record of your player id to be removed from the server.

CHILDREN
The game asks for no personal information. Please do not put your real name or other private details in your hero name."""

## CONTROLS GUIDE: see every button and what it does, replay the tutorial, and choose whether
## new players get asked about the controls when they first enter Landly City.
func _build_controls_guide_section(column: VBoxContainer) -> void:
    var title := Label.new()
    title.text = "CONTROLS GUIDE"
    title.add_theme_font_size_override("font_size", 16)
    column.add_child(title)
    var note := Label.new()
    note.text = "See every button, what it does and its keyboard key. Optional: you can turn off the tips for new players."
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    note.add_theme_font_size_override("font_size", 12)
    column.add_child(note)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    column.add_child(row)
    var show_btn := Button.new()
    show_btn.name = "ShowControlsGuideButton"
    show_btn.text = "SHOW ALL BUTTONS"
    show_btn.custom_minimum_size = Vector2(170, 40)
    show_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    show_btn.pressed.connect(open_controls_guide)
    row.add_child(show_btn)
    var tut_btn := Button.new()
    tut_btn.name = "ReplayTutorialButton"
    tut_btn.text = "PLAY THE TUTORIAL"
    tut_btn.custom_minimum_size = Vector2(170, 40)
    tut_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    tut_btn.pressed.connect(func():
        close_settings()
        _controls_guide().start_tutorial())
    row.add_child(tut_btn)
    var tips := CheckButton.new()
    tips.name = "ControlTipsCheck"
    tips.text = "Show control tips for new players"
    tips.button_pressed = BQControlsGuide.tips_enabled()
    tips.toggled.connect(func(on: bool): BQControlsGuide.set_tips_enabled(on))
    column.add_child(tips)

func _controls_guide() -> BQControlsGuide:
    var guide := get_tree().get_first_node_in_group("bq_controls_guide") as BQControlsGuide
    if guide == null:
        guide = BQControlsGuide.new()
        guide.name = "ControlsGuide"
        get_tree().root.add_child(guide)
    return guide

func open_controls_guide() -> void:
    var guide := _controls_guide()
    guide.show_guide()

func _build_privacy_section(column: VBoxContainer) -> void:
    var t := Label.new()
    t.text = "PRIVACY & DATA"
    t.add_theme_font_size_override("font_size", 16)
    column.add_child(t)
    var note := Label.new()
    note.text = "No sign-in is needed. Your hero name, scores and a career backup go to BQ Sqwad Cloud under a random player id. No location, contacts, ads or tracking."
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    note.add_theme_font_size_override("font_size", 11)
    column.add_child(note)
    share_check = CheckButton.new()
    share_check.name = "ShareScoresCheck"
    share_check.text = "Show me on the global leaderboard"
    var cloud := get_node_or_null("/root/BQCloud")
    share_check.button_pressed = cloud == null or bool(cloud.get("share_scores"))
    share_check.toggled.connect(func(on: bool):
        var c := get_node_or_null("/root/BQCloud")
        if c != null: c.set_share_scores(on)
        privacy_status.text = "Your records show on the global leaderboard." if on else "Hidden: your records no longer show on the global leaderboard.")
    column.add_child(share_check)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    column.add_child(row)
    var pol := Button.new()
    pol.name = "PrivacyPolicyButton"
    pol.text = "📄 PRIVACY POLICY"
    pol.custom_minimum_size = Vector2(150, 38)
    pol.pressed.connect(open_privacy_policy)
    row.add_child(pol)
    var erase := Button.new()
    erase.name = "EraseCloudDataButton"
    erase.text = "🗑 ERASE MY CLOUD DATA"
    erase.custom_minimum_size = Vector2(190, 38)
    erase.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))
    erase.pressed.connect(func(): erase_confirm.popup_centered(Vector2i(460, 170)))
    row.add_child(erase)
    var full := Button.new()
    full.name = "RequestDeletionButton"
    full.text = "✉ REQUEST FULL DELETION"
    full.custom_minimum_size = Vector2(190, 38)
    full.pressed.connect(request_full_deletion)
    row.add_child(full)
    privacy_status = Label.new()
    privacy_status.name = "PrivacyStatus"
    privacy_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    privacy_status.add_theme_font_size_override("font_size", 12)
    privacy_status.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
    column.add_child(privacy_status)
    erase_confirm = ConfirmationDialog.new()
    erase_confirm.name = "EraseConfirm"
    erase_confirm.title = "Erase cloud data?"
    erase_confirm.dialog_text = "This clears your global leaderboard entry and your cloud career backup, and gives this phone a new private id.\nYour progress on THIS phone is kept. Old transfer codes stop working."
    erase_confirm.dialog_autowrap = true
    erase_confirm.ok_button_text = "ERASE"
    erase_confirm.confirmed.connect(erase_cloud_data)
    add_child(erase_confirm)

func open_privacy_policy() -> void:
    if privacy_panel == null:
        privacy_panel = PanelContainer.new()
        privacy_panel.name = "PrivacyPolicyPanel"
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(0.03, 0.05, 0.09, 0.97)
        sb.border_color = Color(0.3, 0.7, 1.0)
        sb.set_border_width_all(2)
        sb.set_corner_radius_all(14)
        sb.set_content_margin_all(18)
        privacy_panel.add_theme_stylebox_override("panel", sb)
        privacy_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        privacy_panel.offset_left = 60
        privacy_panel.offset_right = -60
        privacy_panel.offset_top = 40
        privacy_panel.offset_bottom = -40
        var v := VBoxContainer.new()
        privacy_panel.add_child(v)
        var sc := ScrollContainer.new()
        sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
        v.add_child(sc)
        var l := Label.new()
        l.text = PRIVACY_TEXT
        l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        l.add_theme_font_size_override("font_size", 14)
        sc.add_child(l)
        var close := Button.new()
        close.text = "CLOSE"
        close.custom_minimum_size = Vector2(120, 42)
        close.size_flags_horizontal = Control.SIZE_SHRINK_END
        close.pressed.connect(func(): privacy_panel.visible = false)
        v.add_child(close)
        add_child(privacy_panel)
    privacy_panel.visible = true

var _erased_id := ""
func erase_cloud_data() -> void:
    var c := get_node_or_null("/root/BQCloud")
    if c == null:
        return
    privacy_status.text = "Erasing..."
    _erased_id = c.erase_cloud_data(func(_ok: bool, msg: String):
        privacy_status.text = msg
        if share_check != null: share_check.set_pressed_no_signal(false))

func request_full_deletion() -> void:
    var c := get_node_or_null("/root/BQCloud")
    var pid := BQStr.of(c.get("player_id")) if c != null else "unknown"
    if not _erased_id.is_empty():
        pid = "%s (earlier id: %s)" % [pid, _erased_id]
    var body := "Please delete all BQ Sqwad Cloud data for my player id: %s\n" % pid
    OS.shell_open("mailto:isaacoshiomole0@gmail.com?subject=%s&body=%s" % ["BQ SQWAD 27 data deletion request".uri_encode(), body.uri_encode()])
    privacy_status.text = "Your email app opened with a deletion request for player id %s." % pid

func _apply_button_prefs() -> void:
    var scene := get_tree().current_scene if get_tree() != null else null
    var mc := scene.get_node_or_null("MobileControls") if scene != null else null
    if mc != null and mc.has_method("apply_button_prefs"):
        mc.apply_button_prefs(button_size_slider.value if button_size_slider else 1.0, button_opacity_slider.value if button_opacity_slider else 1.0, left_handed_check.button_pressed if left_handed_check else false)

func _apply_look_prefs() -> void:
    var scene := get_tree().current_scene if get_tree() != null else null
    var player := scene.get_node_or_null("Player") if scene != null else null
    if player != null and "invert_look_y" in player:
        player.invert_look_y = invert_y_check.button_pressed if invert_y_check else false

func _build_fps_label() -> void:
    fps_label = Label.new()
    fps_label.name = "FpsCounter"
    fps_label.position = Vector2(8, 4)
    fps_label.add_theme_font_size_override("font_size", 13)
    fps_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
    fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
    fps_label.add_theme_constant_override("outline_size", 4)
    fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    fps_label.visible = bool(config.get_value("display", "show_fps", false))
    add_child(fps_label)

## FPS overlay (Settings > Show FPS counter). Two lines, refreshed twice a second, so the owner can read real
## phone numbers: FPS, slowest frame of the last half second, draw calls, quality + renderer, memory, hitches.
var _fps_t := 0.0
var _fps_worst := 0.0
func _process(delta: float) -> void:
    if fps_label == null or not fps_label.visible:
        return
    _fps_worst = maxf(_fps_worst, delta)
    _fps_t += delta
    if _fps_t < 0.5:
        return
    _fps_t = 0.0
    fps_label.text = fps_text(_fps_worst)
    _fps_worst = 0.0
    var fps := Engine.get_frames_per_second()
    fps_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if fps >= 45 else (Color(1.0, 0.85, 0.35) if fps >= 25 else Color(1.0, 0.45, 0.4)))

static func fps_text(worst_s: float) -> String:
    var fps := Engine.get_frames_per_second()
    var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
    var prims := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
    var vram := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
    var ram := OS.get_static_memory_usage()
    var q := "MED"
    var hitches := 0
    var tree := Engine.get_main_loop() as SceneTree
    if tree != null:
        var gfx := tree.root.get_node_or_null("BQGraphics")
        if gfx != null:
            q = ["LOW", "MED", "HIGH"][clampi(int(gfx.quality), 0, 2)]
        var guard := tree.root.get_node_or_null("BQPerfGuard")
        if guard != null and guard.has_method("hitches"):
            hitches = int(guard.hitches())
    var method := str(RenderingServer.get_current_rendering_method())
    var rname: String = str({"gl_compatibility": "GL", "mobile": "Vulkan", "forward_plus": "Forward+"}.get(method, method))
    return "%d FPS  slowest %d ms  %d draws  %dk tris\n%s %s  RAM %d MB  VRAM %d MB  hitches %d" % [
        fps, int(worst_s * 1000.0), draws, prims / 1000, q, rname, ram / 1048576, vram / 1048576, hitches]

func _add_slider(parent: VBoxContainer, title_text: String, min_value: float, max_value: float, initial_value: float) -> HSlider:
    var label := Label.new()
    label.text = title_text
    parent.add_child(label)
    var slider := HSlider.new()
    slider.min_value = min_value
    slider.max_value = max_value
    slider.step = 0.05
    slider.value = clamp(initial_value, min_value, max_value)
    slider.custom_minimum_size = Vector2(0, 28)
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(slider)
    return slider

func _on_viewport_resized() -> void:
    if panel == null:
        return
    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    var compact: bool = viewport_size.x < 760.0 or viewport_size.y < 680.0
    if compact:
        panel.size = Vector2(max(300.0, viewport_size.x - 28.0), max(420.0, viewport_size.y - 90.0))
        panel.position = Vector2(14, 45)
    else:
        panel.size = Vector2(710, 610)
        panel.position = Vector2((viewport_size.x - panel.size.x) * 0.5, (viewport_size.y - panel.size.y) * 0.5)
    if settings_button != null:
        settings_button.position = Vector2(-135, 290)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        # In a mission the pause menu owns ESC / Back (it closes these settings first).
        if get_tree().get_first_node_in_group("bq_pause_menu") == null:
            toggle_settings()
    elif event is InputEventKey and event.pressed and event.keycode == KEY_N:
        if night_check != null:
            night_check.button_pressed = not night_check.button_pressed

func toggle_settings() -> void:
    settings_open = not settings_open
    panel.visible = settings_open
    backdrop.visible = settings_open

func close_settings() -> void:
    settings_open = false
    panel.visible = false
    backdrop.visible = false
    _save_settings()
    var pause_menu := get_tree().get_first_node_in_group("bq_pause_menu")
    if pause_menu != null and pause_menu.has_method("child_overlay_closed"):
        pause_menu.child_overlay_closed()

func _on_music_volume_changed(value: float) -> void:
    var audio := get_node_or_null("/root/BQGameAudio")
    if audio != null and audio.has_method("set_music_volume"):
        audio.set_music_volume(value)
    _save_settings()

func _on_area_sound_volume_changed(value: float) -> void:
    var audio := get_node_or_null("/root/BQGameAudio")
    if audio != null and audio.has_method("set_area_sound_volume"):
        audio.set_area_sound_volume(value)
    _save_settings()

func _on_master_volume_changed(value: float) -> void:
    var master_index := AudioServer.get_bus_index("Master")
    if master_index >= 0:
        AudioServer.set_bus_volume_db(master_index, linear_to_db(max(value, 0.001)))
    _save_settings()

func _on_fullscreen_toggled(enabled: bool) -> void:
    DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)
    _save_settings()

func _on_night_toggled(enabled: bool) -> void:
    var world := get_parent()
    if world != null and world.has_method("set_night_mode"):
        world.set_night_mode(enabled)
    _save_settings()

func _apply_saved_settings() -> void:
    _on_master_volume_changed(float(config.get_value("audio", "master_volume", 1.0)))
    var audio := get_node_or_null("/root/BQGameAudio")
    if audio != null:
        if audio.has_method("set_music_volume"):
            audio.set_music_volume(float(config.get_value("audio", "music_volume", 0.8)))
        if audio.has_method("set_area_sound_volume"):
            audio.set_area_sound_volume(float(config.get_value("audio", "area_sound_volume", 0.65)))
    var night := bool(config.get_value("display", "night_mode", false))
    if night_check != null:
        night_check.button_pressed = night
    _on_fullscreen_toggled(bool(config.get_value("display", "fullscreen", true)))
    _on_night_toggled(night)
    _apply_look_prefs.call_deferred()
    apply_quality(int(config.get_value("display", "quality", 1)))
    # weak Android phones (LOW quality picked on first run) default to a steady 30 FPS: less heat, no throttling
    var gfx_node := get_node_or_null("/root/BQGraphics")
    var fps_default := 0 if (OS.has_feature("mobile") and gfx_node != null and int(gfx_node.quality) == 0) else 1
    apply_fps(int(config.get_value("display", "fps", fps_default)))
    # the hero may be added after this node, so apply the look speed once the scene is ready
    var sens := float(config.get_value("controls", "camera_sensitivity", 1.0))
    get_tree().process_frame.connect(func(): apply_sensitivity(sens), CONNECT_ONE_SHOT)

## Graphics quality: render resolution, anti-aliasing and shadow detail. LOW keeps cheaper phones smooth.
func apply_quality(level: int, from_menu := false) -> void:
    level = clampi(level, 0, 2)
    var vp := get_viewport()
    if vp == null:
        return
    # BQGraphics (scripts/bq_graphics.gd) owns renderer, colour, shadows and screen effects
    var gfx := get_node_or_null("/root/BQGraphics")
    var needs_restart := false
    if gfx != null:
        needs_restart = gfx.set_quality(level)
    if from_menu and needs_restart:
        _show_restart_note(level)
    var vulkan := str(RenderingServer.get_current_rendering_method()) != "gl_compatibility"
    # FSR upscaling keeps the picture sharp when phones render below screen resolution
    vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if (vulkan and level < 2) else Viewport.SCALING_3D_MODE_BILINEAR
    vp.fsr_sharpness = 0.3
    var on_phone := OS.has_feature("mobile")
    vp.scaling_3d_scale = [0.67, 0.8 if on_phone else 0.9, 0.9 if on_phone else 1.0][level]
    vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][level]
    vp.positional_shadow_atlas_size = [1024, 2048, 4096][level]
    RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][level], true)

var _restart_note: Label
func _show_restart_note(level: int) -> void:
    if quality_option == null:
        return
    if _restart_note == null or not is_instance_valid(_restart_note):
        _restart_note = Label.new()
        _restart_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        _restart_note.add_theme_font_size_override("font_size", 13)
        _restart_note.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
        var row := quality_option.get_parent()
        row.get_parent().add_child(_restart_note)
        row.get_parent().move_child(_restart_note, row.get_index() + 1)
    _restart_note.text = "Close and reopen the game to switch to the %s renderer." % ("battery-saver" if level == 0 else "full-quality")

func apply_fps(index: int) -> void:
    Engine.max_fps = [30, 60, 0][clampi(index, 0, 2)]

## Camera look speed (drag on the screen / mouse), applied to the hero in the city.
func _apply_aim_prefs() -> void:
    BQAim.set_prefs(aim_assist_option.selected if aim_assist_option else 1, aim_sens_slider.value if aim_sens_slider else 0.8, responsive_check.button_pressed if responsive_check else true)

func apply_sensitivity(mult: float) -> void:
    var scene := get_tree().current_scene if get_tree() != null else null
    var player := scene.get_node_or_null("Player") if scene != null else null
    if player != null and "mouse_sensitivity" in player:
        player.mouse_sensitivity = BASE_MOUSE_SENSITIVITY * mult

func _add_option(parent: VBoxContainer, title_text: String, names: Array, selected: int) -> OptionButton:
    var row := HBoxContainer.new()
    row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(row)
    var label := Label.new()
    label.text = title_text
    label.custom_minimum_size = Vector2(170, 0)
    row.add_child(label)
    var opt := OptionButton.new()
    opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    opt.custom_minimum_size = Vector2(0, 38)
    for n in names:
        opt.add_item(String(n))
    opt.select(clampi(selected, 0, names.size() - 1))
    row.add_child(opt)
    return opt

func _reset_settings() -> void:
    music_slider.value = 0.8
    area_sound_slider.value = 0.65
    master_slider.value = 1.0
    fullscreen_check.button_pressed = true
    night_check.button_pressed = false
    quality_option.select(1); apply_quality(1)
    fps_option.select(1); apply_fps(1)
    sensitivity_slider.value = 1.0; apply_sensitivity(1.0)
    if button_size_slider: button_size_slider.value = 1.0
    if button_opacity_slider: button_opacity_slider.value = 1.0
    if fps_counter_check: fps_counter_check.button_pressed = false
    if invert_y_check: invert_y_check.button_pressed = false
    if left_handed_check: left_handed_check.button_pressed = false
    if aim_sens_slider: aim_sens_slider.value = 0.8
    if responsive_check: responsive_check.button_pressed = true
    if aim_assist_option: aim_assist_option.select(1)
    if difficulty_option: difficulty_option.select(1); BQTactics.set_difficulty(1)
    _apply_aim_prefs()
    _apply_button_prefs()
    _apply_look_prefs()
    _save_settings()
    _on_music_volume_changed(0.8)
    _on_area_sound_volume_changed(0.65)
    _on_master_volume_changed(1.0)
    _on_fullscreen_toggled(true)
    _on_night_toggled(false)

func copy_transfer_code() -> String:
    var cloud := get_node_or_null("/root/BQCloud")
    var code: String = cloud.transfer_code() if cloud != null else ""
    if code.is_empty():
        transfer_status.text = "Your cloud backup is still being set up. Try again in a moment."
        return ""
    DisplayServer.clipboard_set(code)
    transfer_status.text = "Code copied: %s…  Paste it on your new phone under MOVE TO A NEW PHONE." % code.left(16)
    return code

func restore_from_code(code: String) -> void:
    var cloud := get_node_or_null("/root/BQCloud")
    if cloud == null:
        return
    transfer_status.text = "Restoring…"
    cloud.apply_transfer_code(code, func(ok: bool, msg: String):
        if is_instance_valid(transfer_status):
            transfer_status.text = msg
            transfer_status.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55) if ok else Color(1.0, 0.5, 0.45)))

## Phone vibration, if the player hasn't switched it off in Settings.
static func vibrate(ms: int) -> void:
    if not (OS.has_feature("android") or OS.has_feature("ios")):
        return
    var cfg := ConfigFile.new()
    cfg.load(SETTINGS_PATH)
    if bool(cfg.get_value("controls", "vibration", true)):
        Input.vibrate_handheld(ms)
