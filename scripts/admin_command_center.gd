extends CanvasLayer
class_name AdminCommandCenter

const ADMIN_EMAIL := "isaacoshiomole0@gmail.com"
const Store = preload("res://scripts/admin_character_store.gd")

var store: AdminCharacterStore
var gate: Control
var dashboard: Control
var content: VBoxContainer
var status: Label
var selected_character_id := ""
var asset_dialog: FileDialog
var json_dialog: FileDialog

func _ready() -> void:
    layer = 100
    store = Store.new()
    store.load_catalog()
    _build_dashboard()
    _build_gate()
    # Never block normal gameplay with the development admin console.
    dashboard.visible = false
    gate.visible = false
    visible = false

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
        if not visible:
            # Every opening asks for the password again.
            authenticated = false
            visible = true
            _rebuild_gate()
            gate.visible = true
            dashboard.visible = false
        else:
            authenticated = false
            visible = false
            gate.visible = false
            dashboard.visible = false
        get_viewport().set_input_as_handled()

func _build_dashboard() -> void:
    dashboard = Control.new()
    dashboard.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(dashboard)
    var backdrop := ColorRect.new()
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    backdrop.color = Color(0.006, 0.012, 0.028, 0.97)
    dashboard.add_child(backdrop)
    var card := PanelContainer.new()
    card.set_anchors_preset(Control.PRESET_CENTER)
    card.position = Vector2(55, 30)
    card.size = Vector2(1170, 660)
    dashboard.add_child(card)
    var shell := VBoxContainer.new()
    shell.add_theme_constant_override("separation", 0)
    card.add_child(shell)
    var header := HBoxContainer.new()
    header.custom_minimum_size.y = 76
    header.add_theme_constant_override("separation", 14)
    shell.add_child(header)
    var brand := VBoxContainer.new()
    header.add_child(brand)
    var title := Label.new()
    title.text = "BQ SQWAD  /  ADMIN COMMAND"
    title.add_theme_font_size_override("font_size", 22)
    brand.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "LANDLY CITY • DEVELOPMENT CONTROL CENTER"
    subtitle.add_theme_font_size_override("font_size", 11)
    brand.add_child(subtitle)
    var spacer := Control.new()
    spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    header.add_child(spacer)
    var identity := Label.new()
    identity.text = ADMIN_EMAIL
    header.add_child(identity)
    var close := Button.new()
    close.text = "CLOSE  [F8]"
    close.pressed.connect(lock_dashboard)
    header.add_child(close)
    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    shell.add_child(body)
    var nav := VBoxContainer.new()
    nav.custom_minimum_size.x = 190
    nav.add_theme_constant_override("separation", 5)
    body.add_child(nav)
    for tab in ["OVERVIEW", "CHARACTERS", "MISSIONS", "WORLD", "ASSETS", "PROGRESSION", "SETTINGS"]:
        var b := Button.new()
        b.text = tab
        b.custom_minimum_size.y = 42
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.pressed.connect(_open_tab.bind(tab))
        nav.add_child(b)
    content = VBoxContainer.new()
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    content.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.add_theme_constant_override("separation", 10)
    body.add_child(content)
    status = Label.new()
    status.text = "ADMIN SESSION • LOCAL DEVELOPMENT MODE"
    status.custom_minimum_size.y = 26
    shell.add_child(status)
    asset_dialog = FileDialog.new()
    asset_dialog.access = FileDialog.ACCESS_FILESYSTEM
    asset_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
    asset_dialog.title = "Import Character Asset"
    asset_dialog.file_selected.connect(_asset_selected)
    add_child(asset_dialog)
    json_dialog = FileDialog.new()
    json_dialog.access = FileDialog.ACCESS_FILESYSTEM
    json_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
    json_dialog.filters = PackedStringArray(["*.json ; Character JSON"])
    json_dialog.title = "Import Character Profile"
    json_dialog.file_selected.connect(_json_selected)
    add_child(json_dialog)

func _build_gate() -> void:
    gate = Control.new()
    gate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(gate)
    var bg := ColorRect.new()
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    bg.color = Color(0.004, 0.008, 0.018, 0.99)
    gate.add_child(bg)
    var box := VBoxContainer.new()
    box.set_anchors_preset(Control.PRESET_CENTER)
    box.position = Vector2(360, 170)
    box.size = Vector2(560, 420)
    box.add_theme_constant_override("separation", 12)
    gate.add_child(box)
    box.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE, 0)
    var title := Label.new()
    title.text = "BQ SQWAD ADMIN ACCESS"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 28)
    box.add_child(title)
    var first_time := not has_admin_password()
    var info := Label.new()
    info.name = "Info"
    info.text = ("First sign-in on this device: enter the admin email and choose an admin password (8+ characters)." if first_time
        else "Enter the admin email and password.")
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(info)
    var email := LineEdit.new()
    email.name = "Email"
    email.placeholder_text = "Administrator email"
    email.custom_minimum_size.y = 46
    box.add_child(email)
    var password := LineEdit.new()
    password.name = "Password"
    password.placeholder_text = "New admin password" if first_time else "Admin password"
    password.secret = true
    password.custom_minimum_size.y = 46
    box.add_child(password)
    var confirm := LineEdit.new()
    confirm.name = "Confirm"
    confirm.placeholder_text = "Repeat the new password"
    confirm.secret = true
    confirm.custom_minimum_size.y = 46
    confirm.visible = first_time
    box.add_child(confirm)
    var login := Button.new()
    login.name = "Login"
    login.text = "SET PASSWORD & ENTER" if first_time else "AUTHENTICATE"
    login.custom_minimum_size.y = 48
    login.pressed.connect(func(): _authenticate(email, password, confirm))
    password.text_submitted.connect(func(_t): _authenticate(email, password, confirm))
    confirm.text_submitted.connect(func(_t): _authenticate(email, password, confirm))
    box.add_child(login)
    gate_status = Label.new()
    gate_status.name = "GateStatus"
    gate_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    gate_status.add_theme_color_override("font_color", Color(1.0, 0.45, 0.4))
    box.add_child(gate_status)
    var note := Label.new()
    note.text = "The password is kept only as a salted hash on this device. 5 wrong tries lock the gate for 60 seconds."
    note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(note)
    email.grab_focus()

# ---------------------------------------------------------------- admin password
const AUTH_FILE := "user://admin_auth.cfg"
const MAX_TRIES := 5
const LOCK_SECONDS := 60.0
var gate_status: Label
var authenticated := false
var failed_tries := 0
var locked_until := 0.0

func has_admin_password() -> bool:
    var cfg := ConfigFile.new()
    return cfg.load(AUTH_FILE) == OK and String(cfg.get_value("admin", "hash", "")) != ""

func _hash_password(password: String, salt: String) -> String:
    var h := (salt + ":" + password).sha256_text()
    for i in 2000:
        h = (h + salt).sha256_text()
    return h

func set_admin_password(password: String) -> bool:
    if password.length() < 8:
        return false
    var salt := Crypto.new().generate_random_bytes(16).hex_encode()
    var cfg := ConfigFile.new()
    cfg.set_value("admin", "salt", salt)
    cfg.set_value("admin", "hash", _hash_password(password, salt))
    return cfg.save(AUTH_FILE) == OK

func check_admin_password(password: String) -> bool:
    var cfg := ConfigFile.new()
    if cfg.load(AUTH_FILE) != OK:
        return false
    var stored := String(cfg.get_value("admin", "hash", ""))
    return stored != "" and _hash_password(password, String(cfg.get_value("admin", "salt", ""))) == stored

func is_locked() -> bool:
    return Time.get_ticks_msec() / 1000.0 < locked_until

## "" when access is granted, otherwise the reason it was refused.
func try_login(email_text: String, password_text: String, confirm_text := "") -> String:
    if is_locked():
        return "LOCKED • TRY AGAIN IN %d s" % int(ceil(locked_until - Time.get_ticks_msec() / 1000.0))
    var ok_email := email_text.strip_edges().to_lower() == ADMIN_EMAIL
    if not has_admin_password():
        if not ok_email:
            return _fail("ACCESS DENIED • ADMIN ACCOUNT REQUIRED")
        if password_text.length() < 8:
            return "PASSWORD MUST BE AT LEAST 8 CHARACTERS"
        if password_text != confirm_text:
            return "THE TWO PASSWORDS DO NOT MATCH"
        set_admin_password(password_text)
    elif not ok_email or not check_admin_password(password_text):
        return _fail("ACCESS DENIED • WRONG EMAIL OR PASSWORD")
    failed_tries = 0
    authenticated = true
    return ""

func _fail(reason: String) -> String:
    failed_tries += 1
    if failed_tries >= MAX_TRIES:
        failed_tries = 0
        locked_until = Time.get_ticks_msec() / 1000.0 + LOCK_SECONDS
        return "TOO MANY TRIES • LOCKED FOR %d s" % int(LOCK_SECONDS)
    return "%s (%d/%d)" % [reason, failed_tries, MAX_TRIES]

func _authenticate(email: LineEdit, password: LineEdit, confirm: LineEdit) -> void:
    var err := try_login(email.text, password.text, confirm.text)
    password.text = ""
    confirm.text = ""
    if err != "":
        gate_status.text = err
        password.grab_focus()
        return
    gate_status.text = ""
    _rebuild_gate()
    gate.visible = false
    dashboard.visible = true
    visible = true
    _open_tab("OVERVIEW")
    status.text = "ADMIN SESSION ACTIVE • " + ADMIN_EMAIL

## Rebuild the gate so it shows the sign-in form (not first-time setup) next time.
func _rebuild_gate() -> void:
    var was := gate.visible
    gate.queue_free()
    _build_gate()
    gate.visible = was

## Close the dashboard and require the password again.
func lock_dashboard() -> void:
    authenticated = false
    dashboard.visible = false
    gate.visible = false
    visible = false

func _change_password(old_pw: LineEdit, new_pw: LineEdit, rep_pw: LineEdit, out: Label) -> void:
    if not check_admin_password(old_pw.text):
        out.text = "Current password is wrong."
    elif new_pw.text.length() < 8:
        out.text = "New password must be at least 8 characters."
    elif new_pw.text != rep_pw.text:
        out.text = "The new passwords do not match."
    else:
        set_admin_password(new_pw.text)
        out.text = "Admin password changed."
    old_pw.text = ""
    new_pw.text = ""
    rep_pw.text = ""

func _open_tab(tab: String) -> void:
    if gate.visible or not authenticated:
        return
    for child in content.get_children():
        child.queue_free()
    var title := Label.new()
    title.text = tab
    title.add_theme_font_size_override("font_size", 25)
    content.add_child(title)
    var desc := Label.new()
    desc.text = _description(tab)
    desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    content.add_child(desc)
    match tab:
        "OVERVIEW": _overview()
        "CHARACTERS": _characters()
        "MISSIONS": _missions()
        "WORLD": _world()
        "ASSETS": _assets()
        "PROGRESSION": _progression()
        "SETTINGS": _settings()

func _description(tab: String) -> String:
    match tab:
        "OVERVIEW": return "Live project health and connected gameplay systems."
        "CHARACTERS": return "Professional character registry: create, edit, import profiles and attach production assets."
        "MISSIONS": return "Runtime mission framework status."
        "WORLD": return "Landly City runtime structure and expansion status."
        "ASSETS": return "Repository asset inventory and administrator imports."
        "PROGRESSION": return "XP, unlocks and cloud-persistence readiness."
        "SETTINGS": return "Administrator and production-integration controls."
    return ""

func _overview() -> void:
    var grid := GridContainer.new()
    grid.columns = 3
    content.add_child(grid)
    _stat(grid, "CHARACTERS", str(store.characters.size()))
    _stat(grid, "MISSIONS", "CONNECTED")
    _stat(grid, "COMBAT", "CONNECTED")
    _stat(grid, "LANDLY CITY", "ACTIVE")
    _stat(grid, "ENEMY", "CONNECTED")
    _stat(grid, "ADMIN", "AUTHORIZED")
    var note := Label.new()
    note.text = "The dashboard does not invent cloud state. Character edits are persisted locally until Firebase Auth/Firestore/Storage is connected."
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    content.add_child(note)

func _characters() -> void:
    var toolbar := HBoxContainer.new()
    content.add_child(toolbar)
    _button(toolbar, "NEW CHARACTER", _new_character)
    _button(toolbar, "IMPORT JSON", func(): json_dialog.popup_centered_ratio(0.7))
    _button(toolbar, "IMPORT ASSET", func(): asset_dialog.popup_centered_ratio(0.7))
    _button(toolbar, "REFRESH", func(): store.load_catalog(); _open_tab("CHARACTERS"))
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    content.add_child(scroll)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(list)
    for character in store.characters:
        var row := PanelContainer.new()
        row.custom_minimum_size.y = 100
        list.add_child(row)
        var h := HBoxContainer.new()
        h.add_theme_constant_override("separation", 10)
        row.add_child(h)
        var info := VBoxContainer.new()
        info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        h.add_child(info)
        var name := Label.new()
        name.text = "%s  •  %s" % [character.get("codename", "Unnamed"), character.get("role", "")]
        name.add_theme_font_size_override("font_size", 18)
        info.add_child(name)
        var meta := Label.new()
        meta.text = "%s | %s | %s | Unlock %s" % [character.get("real_name", ""), character.get("faction", ""), character.get("status", ""), str(character.get("unlock_level", 1))]
        info.add_child(meta)
        var abilities := Label.new()
        abilities.text = "Abilities: " + ", ".join(PackedStringArray(character.get("abilities", [])))
        info.add_child(abilities)
        _button(h, "SELECT", func(): selected_character_id = String(character.get("id", "")); status.text = "SELECTED CHARACTER • " + selected_character_id)
        _button(h, "EDIT", func(): _edit_character(character))
        _button(h, "DELETE", func(): _delete_character(String(character.get("id", ""))))

func _new_character() -> void:
    _edit_character({})

func _edit_character(character: Dictionary) -> void:
    var dialog := AcceptDialog.new()
    dialog.title = "BQ SQWAD CHARACTER STUDIO"
    dialog.ok_button_text = "SAVE CHARACTER"
    dialog.min_size = Vector2(760, 620)
    add_child(dialog)
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(720, 520)
    dialog.add_child(scroll)
    var form := GridContainer.new()
    form.columns = 2
    scroll.add_child(form)
    var fields: Dictionary = {}
    for spec in [["id", "ID"], ["codename", "Codename"], ["real_name", "Real name"], ["role", "Role"], ["faction", "Faction"], ["rarity", "Rarity"], ["status", "Status"], ["unlock_level", "Unlock level"], ["health", "Health"], ["speed", "Speed"], ["power", "Power"], ["portrait", "Portrait path"], ["model", "Model path"]]:
        var label := Label.new()
        label.text = spec[1]
        form.add_child(label)
        var field := LineEdit.new()
        field.text = str(character.get(spec[0], ""))
        field.custom_minimum_size.x = 430
        form.add_child(field)
        fields[spec[0]] = field
    var a_label := Label.new()
    a_label.text = "Abilities"
    form.add_child(a_label)
    var a := LineEdit.new()
    a.text = ", ".join(PackedStringArray(character.get("abilities", [])))
    form.add_child(a)
    fields["abilities"] = a
    var l_label := Label.new()
    l_label.text = "Lore"
    form.add_child(l_label)
    var lore := TextEdit.new()
    lore.text = str(character.get("lore", ""))
    lore.custom_minimum_size = Vector2(430, 110)
    form.add_child(lore)
    fields["lore"] = lore
    dialog.confirmed.connect(func():
        var saved := character.duplicate(true)
        for key in ["id", "codename", "real_name", "role", "faction", "rarity", "status", "portrait", "model"]:
            saved[key] = fields[key].text.strip_edges()
        saved["unlock_level"] = fields["unlock_level"].text.to_int()
        saved["health"] = fields["health"].text.to_int()
        saved["speed"] = fields["speed"].text.to_float()
        saved["power"] = fields["power"].text.to_int()
        saved["abilities"] = _csv(a.text)
        saved["lore"] = lore.text.strip_edges()
        if store.upsert_character(saved):
            selected_character_id = String(saved.get("id", ""))
            status.text = "CHARACTER SAVED • " + String(saved.get("codename", saved.get("id", "")))
            _open_tab("CHARACTERS")
        else:
            status.text = "CHARACTER SAVE FAILED • ID REQUIRED"
    )
    dialog.popup_centered()

func _delete_character(id: String) -> void:
    var confirm := ConfirmationDialog.new()
    confirm.title = "Delete Character"
    confirm.dialog_text = "Remove %s from the catalog?" % id
    add_child(confirm)
    confirm.confirmed.connect(func(): store.remove_character(id); _open_tab("CHARACTERS"))
    confirm.popup_centered()

func _json_selected(path: String) -> void:
    var character := store.import_character_json(path)
    if character.is_empty():
        status.text = "CHARACTER IMPORT FAILED"
        return
    store.upsert_character(character)
    selected_character_id = String(character.get("id", ""))
    status.text = "CHARACTER IMPORTED • " + String(character.get("codename", selected_character_id))
    _open_tab("CHARACTERS")

func _asset_selected(path: String) -> void:
    if selected_character_id.is_empty():
        status.text = "SELECT A CHARACTER FIRST"
        return
    var target := store.copy_asset(path, "characters", selected_character_id)
    status.text = "ASSET IMPORTED • " + target if not target.is_empty() else "ASSET IMPORT FAILED"

func _missions() -> void:
    var ms := get_tree().current_scene.get_node_or_null("MissionSystem")
    if ms == null:
        _stat(content, "MISSION SYSTEM", "MISSING")
        return
    _stat(content, "ACTIVE", str(ms.active_mission))
    _stat(content, "MISSION", ms.mission_title)
    _stat(content, "OBJECTIVE", ms.objective)
    _stat(content, "XP REWARD", str(ms.xp_reward))
    _stat(content, "OBJECTIVE REACHED", str(ms.objective_reached))

func _world() -> void:
    var scene := get_tree().current_scene
    _stat(content, "SCENE", scene.name if scene else "NONE")
    _stat(content, "PLAYER", "CONNECTED" if scene and scene.get_node_or_null("Player") else "MISSING")
    _stat(content, "BQ SQWAD HQ", "CONNECTED")
    _stat(content, "LANDMARKS", "ACTIVE")
    _stat(content, "MISSION SCOUT", "CONNECTED" if scene and scene.get_node_or_null("MissionScout") else "MISSING")

func _assets() -> void:
    var counts := {"characters": 0, "world": 0, "audio": 0, "ui": 0}
    for key in counts.keys():
        _scan("res://assets/" + key, counts, key)
        _stat(content, String(key).to_upper(), str(counts[key]))
    var note := Label.new()
    note.text = "Runtime character assets are stored under user://bq_sqwad_assets until the production asset pipeline is connected."
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    content.add_child(note)

func _progression() -> void:
    _stat(content, "XP", "LOCAL PROTOTYPE")
    _stat(content, "UNLOCKS", "READY FOR PERSISTENCE")
    _stat(content, "CLOUD SAVE", "NOT CONNECTED")

func _settings() -> void:
    _stat(content, "AUTH", "EMAIL + PASSWORD (salted hash on this device)")
    _stat(content, "FIREBASE", "READY FOR INTEGRATION")
    _stat(content, "ADMIN EMAIL", ADMIN_EMAIL)
    var note := Label.new()
    note.text = "Production admin authorization must move to Firebase Auth and server-side claims before release."
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    content.add_child(note)
    var pw_title := Label.new()
    pw_title.text = "CHANGE ADMIN PASSWORD"
    pw_title.add_theme_font_size_override("font_size", 18)
    content.add_child(pw_title)
    var row := HBoxContainer.new()
    content.add_child(row)
    var fields: Array[LineEdit] = []
    for ph in ["Current password", "New password", "Repeat new password"]:
        var le := LineEdit.new()
        le.placeholder_text = ph
        le.secret = true
        le.custom_minimum_size = Vector2(210, 38)
        row.add_child(le)
        fields.append(le)
    var out := Label.new()
    _button(row, "CHANGE", _change_password.bind(fields[0], fields[1], fields[2], out))
    _button(row, "LOCK", lock_dashboard)
    content.add_child(out)

func _button(parent: Container, text: String, callback: Callable) -> void:
    var button := Button.new()
    button.text = text
    button.pressed.connect(callback)
    parent.add_child(button)

func _stat(parent: Container, label_text: String, value_text: String) -> void:
    var box := VBoxContainer.new()
    box.custom_minimum_size = Vector2(190, 58)
    parent.add_child(box)
    var label := Label.new()
    label.text = label_text
    label.add_theme_font_size_override("font_size", 11)
    box.add_child(label)
    var value := Label.new()
    value.text = value_text
    value.add_theme_font_size_override("font_size", 17)
    box.add_child(value)

func _csv(value: String) -> Array[String]:
    var result: Array[String] = []
    for item in value.split(","):
        var clean := item.strip_edges()
        if not clean.is_empty():
            result.append(clean)
    return result

func _scan(path: String, counts: Dictionary, key: String) -> void:
    var dir := DirAccess.open(path)
    if dir == null:
        return
    dir.list_dir_begin()
    while true:
        var entry := dir.get_next()
        if entry.is_empty():
            break
        if entry == "." or entry == "..":
            continue
        if dir.current_is_dir():
            _scan(path + "/" + entry, counts, key)
        else:
            counts[key] += 1
    dir.list_dir_end()
