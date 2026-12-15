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

const QUALITY_NAMES := ["LOW (battery saver)", "MEDIUM", "HIGH"]
const FPS_NAMES := ["30 FPS", "60 FPS", "UNLIMITED"]
const BASE_MOUSE_SENSITIVITY := 0.003
var settings_button: Button
var settings_open := false
var config := ConfigFile.new()

func _ready() -> void:
    layer = 50
    _load_settings()
    _build_ui()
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
        apply_quality(i)
        _save_settings())
    fps_option = _add_option(column, "Frame rate", FPS_NAMES, int(config.get_value("display", "fps", 1)))
    fps_option.item_selected.connect(func(i: int):
        apply_fps(i)
        _save_settings())
    sensitivity_slider = _add_slider(column, "Camera sensitivity", 0.3, 2.0, float(config.get_value("controls", "camera_sensitivity", 1.0)))
    sensitivity_slider.value_changed.connect(func(v: float):
        apply_sensitivity(v)
        _save_settings())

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

    var info := Label.new()
    info.text = "PRIVACY  •  Local settings are stored on this device. Online rooms use a 5-letter room code and the hero name you choose. No account or sign-in is required."
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    info.add_theme_font_size_override("font_size", 11)
    column.add_child(info)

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
    apply_quality(int(config.get_value("display", "quality", 1)))
    apply_fps(int(config.get_value("display", "fps", 1)))
    # the hero may be added after this node, so apply the look speed once the scene is ready
    var sens := float(config.get_value("controls", "camera_sensitivity", 1.0))
    get_tree().process_frame.connect(func(): apply_sensitivity(sens), CONNECT_ONE_SHOT)

## Graphics quality: render resolution, anti-aliasing and shadow detail. LOW keeps cheaper phones smooth.
func apply_quality(level: int) -> void:
    level = clampi(level, 0, 2)
    var vp := get_viewport()
    if vp == null:
        return
    vp.scaling_3d_scale = [0.67, 0.85, 1.0][level]
    vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X][level]
    vp.positional_shadow_atlas_size = [1024, 2048, 4096][level]
    RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][level], true)

func apply_fps(index: int) -> void:
    Engine.max_fps = [30, 60, 0][clampi(index, 0, 2)]

## Camera look speed (drag on the screen / mouse), applied to the hero in the city.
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
