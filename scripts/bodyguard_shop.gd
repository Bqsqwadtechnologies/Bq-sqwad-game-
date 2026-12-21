extends CanvasLayer
class_name BQBodyguardShop
## GUARDS shop: hire Ella's security detail with credits.
## A GUARDS button sits under the minimap's MAP button while Ella is in Landly City. It opens a panel
## with the three contracts from BQGameState.BODYGUARD_TIERS, the player's credits and the time left
## on the current contract. Buying calls BQGameState.hire_bodyguards(); the entourage reacts to the
## bodyguards_changed signal and brings the guards in.

signal purchase_finished(tier_id: String, ok: bool)

const ACCENT := Color(0.24, 1.0, 0.45)     # Ella's suit green
const PANEL_BG := Color(0.02, 0.05, 0.08, 0.94)

var open_button: Button
var panel: Control
var credits_label: Label
var status_label: Label
var message_label: Label
var buy_buttons := {}

func _ready() -> void:
    layer = 60   # above the gameplay HUD
    _build()
    var state := _state()
    if state != null:
        state.credits_changed.connect(func(_c): refresh())
        if state.has_signal("bodyguards_changed"):
            state.bodyguards_changed.connect(func(_n, _s): refresh())
    refresh()

func _state() -> Node:
    return get_node_or_null("/root/BQGameState")

func _style(bg: Color, border: Color, radius := 10, width := 2) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = bg
    sb.border_color = border
    sb.set_border_width_all(width)
    sb.set_corner_radius_all(radius)
    sb.content_margin_left = 12; sb.content_margin_right = 12
    sb.content_margin_top = 8; sb.content_margin_bottom = 8
    return sb

func _build() -> void:
    open_button = Button.new()
    open_button.name = "GuardsButton"
    open_button.text = "GUARDS"
    open_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    open_button.position = Vector2(-105, 290)
    open_button.size = Vector2(88, 40)
    open_button.add_theme_stylebox_override("normal", _style(Color(0.03, 0.09, 0.07, 0.9), ACCENT, 8))
    open_button.add_theme_stylebox_override("hover", _style(Color(0.05, 0.16, 0.1, 0.95), ACCENT, 8))
    open_button.add_theme_stylebox_override("pressed", _style(Color(0.08, 0.25, 0.14, 0.95), ACCENT, 8))
    open_button.add_theme_color_override("font_color", ACCENT)
    open_button.pressed.connect(toggle)
    add_child(open_button)

    panel = Control.new()
    panel.name = "ShopPanel"
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.mouse_filter = Control.MOUSE_FILTER_STOP   # touches on the panel never reach the joystick/camera
    panel.visible = false
    add_child(panel)
    var dim := ColorRect.new()
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dim.color = Color(0, 0, 0, 0.55)
    dim.mouse_filter = Control.MOUSE_FILTER_STOP
    dim.gui_input.connect(func(e):
        if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
            close())
    panel.add_child(dim)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_child(center)
    var box := PanelContainer.new()
    box.custom_minimum_size = Vector2(760, 0)
    box.add_theme_stylebox_override("panel", _style(PANEL_BG, ACCENT, 14, 2))
    center.add_child(box)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 10)
    box.add_child(col)

    var head := HBoxContainer.new()
    col.add_child(head)
    var title := Label.new()
    title.text = "ELLA  //  SECURITY DETAIL"
    title.add_theme_font_size_override("font_size", 24)
    title.add_theme_color_override("font_color", ACCENT)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    head.add_child(title)
    credits_label = Label.new()
    credits_label.add_theme_font_size_override("font_size", 18)
    credits_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
    head.add_child(credits_label)

    status_label = Label.new()
    status_label.add_theme_font_size_override("font_size", 14)
    status_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.9))
    col.add_child(status_label)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    col.add_child(row)
    var state := _state()
    var tiers: Array = state.BODYGUARD_TIERS if state != null else []
    for tier in tiers:
        row.add_child(_tier_card(tier))

    message_label = Label.new()
    message_label.add_theme_font_size_override("font_size", 14)
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    col.add_child(message_label)

    var close_btn := Button.new()
    close_btn.name = "CloseButton"
    close_btn.text = "CLOSE"
    close_btn.custom_minimum_size = Vector2(160, 44)
    close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    close_btn.pressed.connect(close)
    col.add_child(close_btn)

func _tier_card(tier: Dictionary) -> Control:
    var card := PanelContainer.new()
    card.custom_minimum_size = Vector2(236, 210)
    card.add_theme_stylebox_override("panel", _style(Color(0.04, 0.1, 0.12, 0.95), Color(0.2, 0.45, 0.4), 10, 1))
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 6)
    card.add_child(v)
    var name_l := Label.new()
    name_l.text = String(tier["name"])
    name_l.add_theme_font_size_override("font_size", 17)
    name_l.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
    v.add_child(name_l)
    var icons := Label.new()
    icons.text = "■ ".repeat(int(tier["guards"])).strip_edges() + "   %d GUARD%s" % [tier["guards"], "" if int(tier["guards"]) == 1 else "S"]
    icons.add_theme_color_override("font_color", ACCENT)
    v.add_child(icons)
    var blurb := Label.new()
    blurb.text = "%s\n%d min contract" % [tier["blurb"], tier["minutes"]]
    blurb.autowrap_mode = TextServer.AUTOWRAP_WORD
    blurb.custom_minimum_size = Vector2(210, 0)
    blurb.add_theme_font_size_override("font_size", 13)
    blurb.add_theme_color_override("font_color", Color(0.7, 0.78, 0.82))
    v.add_child(blurb)
    var spacer := Control.new()
    spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    v.add_child(spacer)
    var buy := Button.new()
    buy.name = "Buy_%s" % tier["id"]
    buy.text = "HIRE  •  %d CR" % tier["cost"]
    buy.custom_minimum_size = Vector2(0, 46)
    buy.add_theme_stylebox_override("normal", _style(Color(0.06, 0.3, 0.14), ACCENT, 8))
    buy.add_theme_stylebox_override("hover", _style(Color(0.1, 0.4, 0.18), ACCENT, 8))
    buy.add_theme_stylebox_override("pressed", _style(Color(0.14, 0.5, 0.22), ACCENT, 8))
    buy.add_theme_stylebox_override("disabled", _style(Color(0.1, 0.1, 0.12), Color(0.3, 0.3, 0.32), 8))
    buy.pressed.connect(buy_tier.bind(String(tier["id"])))
    v.add_child(buy)
    buy_buttons[String(tier["id"])] = buy
    return card

func is_open() -> bool:
    return panel != null and panel.visible

func open() -> void:
    message_label.text = ""
    refresh()
    panel.visible = true

func close() -> void:
    if panel != null:
        panel.visible = false

func toggle() -> void:
    if is_open(): close()
    else: open()

func buy_tier(tier_id: String) -> bool:
    var state := _state()
    if state == null or not state.has_method("hire_bodyguards"):
        return false
    var result: Dictionary = state.hire_bodyguards(tier_id)
    var ok := bool(result.get("ok", false))
    if ok:
        message_label.add_theme_color_override("font_color", ACCENT)
        message_label.text = "Contract signed — your guards are on their way."
    else:
        message_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
        message_label.text = "Not enough credits — you need %d more. Defeat enemies and finish missions to earn credits." % int(result.get("missing", 0)) if result.get("reason") == "not_enough_credits" else "Could not hire that contract."
    refresh()
    purchase_finished.emit(tier_id, ok)
    return ok

func refresh() -> void:
    var state := _state()
    if state == null or credits_label == null:
        return
    credits_label.text = "CREDITS  %d" % int(state.credits)
    var n := int(state.get_bodyguard_count())
    if n > 0:
        var secs := int(state.bodyguard_seconds_left)
        var on_screen := mini(n, 8)
        var extra := "" if n <= on_screen else "  (%d walk with Ella, %d reserves step in when one falls)" % [on_screen, n - on_screen]
        status_label.text = "SECURITY:  %d guard%s  •  %d:%02d contract time left%s. Hiring again ADDS guards and time — no limit." % [n, "" if n == 1 else "s", secs / 60, secs % 60, extra]
        open_button.text = "GUARDS %d" % n
    else:
        status_label.text = "No security hired. Pick a contract — guards follow Ella, hold position and return fire."
        open_button.text = "GUARDS"
    for id in buy_buttons:
        var tier: Dictionary = state.get_bodyguard_tier(id)
        # stays tappable when short so the player is told how many credits are missing
        (buy_buttons[id] as Button).modulate = Color(1, 1, 1) if int(state.credits) >= int(tier.get("cost", 0)) else Color(0.6, 0.6, 0.6)

func _process(_delta: float) -> void:
    if is_open() and Engine.get_process_frames() % 30 == 0:
        refresh()
