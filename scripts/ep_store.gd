extends CanvasLayer
class_name BQEPStore
## EP STORE — everything EP can buy: electric blades (packs and passes), his powers, firearms, drones,
## life and coins. Each item has a live 3D preview of EP using it; locked items say so until bought.
## Anything bought is active straight away (BQGameState emits ep_inventory_changed and EP's kit reacts).

signal purchase_finished(item_id: String, ok: bool)
signal store_closed

const ACCENT := Color(0.25, 0.65, 1.0)
const GOLD := Color(1.0, 0.84, 0.3)
const PANEL_BG := Color(0.02, 0.04, 0.09, 0.97)
const TABS := ["BLADES", "POWERS", "WEAPONS", "DRONES", "LIFE", "CREDITS"]
const EP_MODEL := "res://assets/characters/ep/ep.glb"

var panel: Control
var coins_label: Label
var tab_buttons := {}
var grid: GridContainer
var preview_vp: SubViewport
var preview_root: Node3D
var preview_cam: Camera3D
var preview_name: Label
var preview_desc: Label
var preview_status: Label
var lock_band: Label
var buy_button: Button
var coin_button: Button
var extra_box: HBoxContainer
var message_label: Label
var current_tab := "BLADES"
var selected: Dictionary = {}
var _ep: Node3D
var _ep_anim: AnimationPlayer
var _prop_root: Node3D
var _fx_timer := 0.0
var _orbit := 0.0
var _clip := "idle"
var _clip_pause := -1.0

func _ready() -> void:
    layer = 70
    _build()
    var s := _state()
    if s != null:
        s.credits_changed.connect(func(_c): refresh())
        s.ep_inventory_changed.connect(refresh)
    var pay := get_node_or_null("/root/BQPayments")
    if pay != null:
        pay.prices_updated.connect(refresh)
        pay.purchase_finished.connect(func(_id: String, ok: bool, msg: String):
            if message_label != null and is_instance_valid(message_label):
                message_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6) if ok else Color(1.0, 0.6, 0.45))
                message_label.text = msg
            refresh())
    close()

func _state() -> Node:
    return get_node_or_null("/root/BQGameState")

# ------------------------------------------------------------------ layout
func _style(bg: Color, border: Color, radius := 10, width := 2) -> StyleBoxFlat:
    var sb := StyleBoxFlat.new()
    sb.bg_color = bg
    sb.border_color = border
    sb.set_border_width_all(width)
    sb.set_corner_radius_all(radius)
    sb.content_margin_left = 10; sb.content_margin_right = 10
    sb.content_margin_top = 6; sb.content_margin_bottom = 6
    return sb

func _button(text: String, accent: Color, min_size := Vector2(0, 44)) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = min_size
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_stylebox_override("normal", _style(Color(accent.r * 0.18, accent.g * 0.18, accent.b * 0.22, 0.95), accent, 8))
    b.add_theme_stylebox_override("hover", _style(Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.32, 0.95), accent, 8))
    b.add_theme_stylebox_override("pressed", _style(Color(accent.r * 0.42, accent.g * 0.42, accent.b * 0.46, 0.95), accent, 8))
    b.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
    b.add_theme_font_size_override("font_size", 15)
    return b

func _label(text: String, size: int, color: Color) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    return l

func _build() -> void:
    panel = Control.new()
    panel.name = "EPStorePanel"
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.mouse_filter = Control.MOUSE_FILTER_STOP
    panel.add_to_group("bq_modal")
    add_child(panel)
    var dim := ColorRect.new()
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dim.color = Color(0, 0.01, 0.03, 0.78)
    panel.add_child(dim)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 24 if side in ["left", "right"] else 16)
    panel.add_child(margin)
    var box := PanelContainer.new()
    box.add_theme_stylebox_override("panel", _style(PANEL_BG, ACCENT, 16, 2))
    margin.add_child(box)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 8)
    box.add_child(col)

    var head := HBoxContainer.new()
    col.add_child(head)
    var title := _label("EP  //  STORE", 26, ACCENT)
    head.add_child(title)
    var sub := _label("   Speed  •  Electric Blades  •  Arsenal", 14, Color(0.6, 0.72, 0.85))
    sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    head.add_child(sub)
    coins_label = _label("", 20, GOLD)
    head.add_child(coins_label)
    var close_btn := _button("CLOSE", Color(0.9, 0.4, 0.4), Vector2(110, 40))
    close_btn.name = "CloseButton"
    close_btn.pressed.connect(close)
    head.add_child(close_btn)

    var tabs := HBoxContainer.new()
    tabs.add_theme_constant_override("separation", 6)
    col.add_child(tabs)
    for t in TABS:
        var tb := _button(t, GOLD if t == "CREDITS" else ACCENT, Vector2(118, 40))
        tb.name = "Tab_" + t
        tb.toggle_mode = true
        tb.pressed.connect(show_tab.bind(t))
        tabs.add_child(tb)
        tab_buttons[t] = tb
    BQHeroArsenalStore.add_weapons_tab(tabs, self)
    BQAgentsStore.add_agents_tab(tabs, self)

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 12)
    col.add_child(body)
    var scroll := ScrollContainer.new()
    scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    body.add_child(scroll)
    grid = BQStoreKit.grid(3)
    scroll.add_child(grid)

    var right := PanelContainer.new()
    right.custom_minimum_size = Vector2(430, 0)
    right.add_theme_stylebox_override("panel", _style(Color(0.03, 0.07, 0.13, 0.95), Color(0.15, 0.35, 0.6), 12, 1))
    body.add_child(right)
    var rcol := VBoxContainer.new()
    rcol.add_theme_constant_override("separation", 6)
    right.add_child(rcol)
    var vpc := SubViewportContainer.new()
    vpc.stretch = true
    vpc.custom_minimum_size = Vector2(410, 250)
    vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
    rcol.add_child(vpc)
    preview_vp = SubViewport.new()
    preview_vp.own_world_3d = true
    preview_vp.transparent_bg = false
    preview_vp.msaa_3d = Viewport.MSAA_2X
    preview_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
    vpc.add_child(preview_vp)
    lock_band = _label("LOCKED  —  BUY TO UNLOCK", 16, Color(1.0, 0.8, 0.4))
    lock_band.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    lock_band.add_theme_stylebox_override("normal", _style(Color(0, 0, 0, 0.7), Color(1.0, 0.7, 0.3), 6, 1))
    lock_band.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    lock_band.position = Vector2(-140, -40)
    lock_band.size = Vector2(280, 32)
    vpc.add_child(lock_band)
    _build_preview_world()
    preview_name = _label("", 20, Color(0.95, 0.98, 1.0))
    rcol.add_child(preview_name)
    preview_desc = _label("", 14, Color(0.72, 0.8, 0.88))
    preview_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
    preview_desc.custom_minimum_size = Vector2(400, 0)
    rcol.add_child(preview_desc)
    preview_status = _label("", 14, ACCENT)
    preview_status.autowrap_mode = TextServer.AUTOWRAP_WORD
    preview_status.custom_minimum_size = Vector2(400, 0)
    rcol.add_child(preview_status)
    var spacer := Control.new()
    spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    rcol.add_child(spacer)
    extra_box = HBoxContainer.new()
    extra_box.add_theme_constant_override("separation", 6)
    rcol.add_child(extra_box)
    buy_button = _button("BUY", Color(0.3, 1.0, 0.5), Vector2(0, 52))
    buy_button.name = "BuyButton"
    buy_button.add_theme_font_size_override("font_size", 19)
    buy_button.pressed.connect(_on_buy_pressed)
    rcol.add_child(buy_button)
    # gold ◎ BQ COINS button — only EP's 2 starter guns can be paid in coins (owner rule 22 Dec)
    coin_button = _button("", Color(1.0, 0.78, 0.2), Vector2(0, 46))
    coin_button.name = "BuyCoinsButton"
    coin_button.visible = false
    coin_button.pressed.connect(_on_buy_coins_pressed)
    rcol.add_child(coin_button)
    message_label = _label("", 14, Color(0.4, 1.0, 0.6))
    message_label.autowrap_mode = TextServer.AUTOWRAP_WORD
    message_label.custom_minimum_size = Vector2(400, 0)
    rcol.add_child(message_label)

func _build_preview_world() -> void:
    preview_root = Node3D.new()
    preview_vp.add_child(preview_root)
    var env := WorldEnvironment.new()
    var e := Environment.new()
    e.background_mode = Environment.BG_COLOR
    e.background_color = Color(0.03, 0.06, 0.12)
    e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color = Color(0.45, 0.55, 0.7)
    e.ambient_light_energy = 0.7
    e.glow_enabled = true
    e.glow_intensity = 0.9
    env.environment = e
    preview_root.add_child(env)
    var key := DirectionalLight3D.new()
    key.rotation_degrees = Vector3(-35, 35, 0)
    key.light_energy = 1.3
    preview_root.add_child(key)
    var rim := OmniLight3D.new()
    rim.position = Vector3(-1.5, 2.2, -1.8)
    rim.light_color = ACCENT
    rim.light_energy = 2.5
    rim.omni_range = 6.0
    preview_root.add_child(rim)
    var floor_mesh := MeshInstance3D.new()
    var disc := CylinderMesh.new()
    disc.top_radius = 1.4
    disc.bottom_radius = 1.5
    disc.height = 0.06
    floor_mesh.mesh = disc
    floor_mesh.position = Vector3(0, -0.03, 0)
    floor_mesh.material_override = BQEPGearModels.mat(Color(0.06, 0.09, 0.15), 0.4, 0.5)
    preview_root.add_child(floor_mesh)
    var ring := MeshInstance3D.new()
    var tm := TorusMesh.new()
    tm.inner_radius = 1.38
    tm.outer_radius = 1.45
    ring.mesh = tm
    ring.material_override = BQEPGearModels.glow(ACCENT, 3.0)
    preview_root.add_child(ring)
    preview_cam = Camera3D.new()
    preview_cam.fov = 40
    preview_root.add_child(preview_cam)
    var packed := load(EP_MODEL) as PackedScene
    if packed != null:
        _ep = packed.instantiate() as Node3D
        preview_root.add_child(_ep)
        var aps := _ep.find_children("*", "AnimationPlayer", true, false)
        if not aps.is_empty():
            _ep_anim = aps[0]
            _ep_anim.animation_finished.connect(func(_n): _restart_clip())
    _prop_root = Node3D.new()
    preview_root.add_child(_prop_root)

# ------------------------------------------------------------------ open / close / tabs
func is_open() -> bool:
    return panel != null and panel.visible

func open(tab := "", item_id := "") -> void:
    panel.visible = true
    visible = true
    message_label.text = ""
    show_tab(tab if tab != "" else current_tab)
    if item_id != "":
        select_item(item_id)

func close() -> void:
    if panel != null:
        var was := panel.visible
        panel.visible = false
        visible = false
        if was:
            store_closed.emit()

func toggle() -> void:
    if is_open(): close()
    else: open()

func show_tab(tab: String) -> void:
    if not TABS.has(tab):
        return
    current_tab = tab
    for t in tab_buttons:
        (tab_buttons[t] as Button).button_pressed = t == tab
    for c in grid.get_children():
        c.queue_free()
    var items := items_for_tab(tab)
    for item in items:
        grid.add_child(_card(item))
    if not items.is_empty():
        select_item(String(items[0]["id"]))

## Every item in a tab as a flat dictionary {id, type, name, blurb, cost, ...}.
func items_for_tab(tab: String) -> Array:
    var out: Array = []
    match tab:
        "BLADES":
            for p in BQEPCatalog.BLADE_PACKS:
                out.append({"id": p["id"], "type": "blades", "name": "%s ELECTRIC BLADES" % BQEPCatalog.format_count(int(p["count"])), "cost": p["cost"], "count": p["count"],
                    "blurb": "Pack of %s spinning electric blades. Tap FIRE with BLADES selected to fling one; each blade homes in and shocks." % BQEPCatalog.format_count(int(p["count"]))})
            for sub in BQEPCatalog.BLADE_SUBSCRIPTIONS:
                out.append({"id": sub["id"], "type": "blade_pass", "name": sub["name"], "cost": sub["cost"], "minutes": sub["minutes"],
                    "blurb": "Subscription: unlimited blades for %s. Your blade count is not used while the pass runs." % _minutes_text(int(sub["minutes"]))})
        "POWERS":
            for p in BQEPCatalog.POWERS:
                var d: Dictionary = p.duplicate()
                d["type"] = "power"
                out.append(d)
        "WEAPONS":
            for g in BQEPCatalog.GUNS:
                var d: Dictionary = g.duplicate()
                d["type"] = "gun"
                out.append(d)
        "DRONES":
            for dr in BQEPCatalog.DRONES:
                var d: Dictionary = dr.duplicate()
                d["type"] = "drone"
                d["cost"] = int(dr["plans"][0]["cost"])
                out.append(d)
        "LIFE":
            for l in BQEPCatalog.LIFE:
                var d: Dictionary = l.duplicate()
                d["type"] = "life"
                out.append(d)
        "CREDITS":
            for c in BQEPCatalog.COIN_PACKS:
                var pay := get_node_or_null("/root/BQPayments")
                var live: bool = pay != null and pay.play_available()
                var price: String = pay.price_text(String(c["id"])) if pay != null else String(c["price"])
                out.append({"id": c["id"], "type": "coins", "name": "%d CREDITS" % c["coins"], "cost": 0, "coins": c["coins"], "price": price,
                    "blurb": ("Coin pack — %s through Google Play." % price) if live else ("Coin pack (%s when payments open). TEST MODE: added free while the game is being tested." % price)})
    return BQPriceList.for_sale(out)

func _minutes_text(m: int) -> String:
    if m >= 1440: return "%d hours" % (m / 60)
    if m >= 60: return "%d hour%s" % [m / 60, "" if m == 60 else "s"]
    return "%d minutes" % m

func _find_item(item_id: String) -> Dictionary:
    for t in TABS:
        for it in items_for_tab(t):
            if String(it["id"]) == item_id:
                return it
    return {}

func _card(item: Dictionary) -> Control:
    # ONE STORE LAYOUT (scripts/bq_store_kit.gd): same tile as every hero store
    var id := String(item["id"])
    var owned := _status_short(item).begins_with("OWNED")
    var b := BQStoreKit.tile(id, String(item["name"]), _status_short(item), ACCENT, BQZikingIcon.new(item),
        {"badge": String(item["type"]).to_upper(), "tag": "OWNED" if owned else "", "locked": _is_locked(item),
        "selected": not selected.is_empty() and String(selected.get("id", "")) == id})
    b.pressed.connect(select_item.bind(id))
    return b

func _status_short(item: Dictionary) -> String:
    var s := _state()
    var id := String(item["id"])
    match String(item["type"]):
        "power", "gun":
            if s != null and s.ep_owns(id):
                return "OWNED" + ("  •  %d rounds" % s.ep_gun_ammo(id) if item["type"] == "gun" else "")
            return "LOCKED  •  %d credits" % int(item["cost"])
        "drone":
            var left: float = s.ep_drone_seconds(id) if s != null else 0.0
            return ("FLYING  •  %d:%02d left" % [int(left) / 60, int(left) % 60]) if left > 0.0 else "from %d credits" % int(item["cost"])
        "coins":
            return "FREE (test mode)  •  %s later" % item["price"]
        "life":
            if id == "life_max_boost" and s != null:
                return "%d credits  •  %d/%d bought" % [int(item["cost"]), s.ep_health_boosts, BQEPCatalog.MAX_HEALTH_BOOST_LIMIT]
            return "%d credits" % int(item["cost"])
    return "%d credits" % int(item["cost"])

func select_item(item_id: String) -> void:
    selected = _find_item(item_id)
    if selected.is_empty():
        return
    BQStoreKit.select_in(grid, item_id)
    _update_detail()
    _setup_preview(selected)

func _is_locked(item: Dictionary) -> bool:
    var s := _state()
    if s == null:
        return true
    match String(item["type"]):
        "power", "gun": return not s.ep_owns(String(item["id"]))
        "drone": return s.ep_drone_seconds(String(item["id"])) <= 0.0
        "blades": return not s.ep_can_throw_blade()
        "blade_pass": return not s.ep_has_blade_pass()
    return false

func _update_detail() -> void:
    var s := _state()
    var item := selected
    if item.is_empty() or s == null:
        return
    preview_name.text = String(item["name"])
    preview_desc.text = String(item.get("blurb", ""))
    var id := String(item["id"])
    var type := String(item["type"])
    lock_band.visible = _is_locked(item) and type in ["power", "gun", "drone"]
    for c in extra_box.get_children():
        c.queue_free()
    buy_button.disabled = false
    if coin_button != null:
        coin_button.visible = false
    match type:
        "blades":
            preview_status.text = "In stock: %s blades%s" % [BQEPCatalog.format_count(s.ep_blades), ("  •  BLADE PASS active (%d min left)" % (s.ep_blade_pass_seconds_left() / 60)) if s.ep_has_blade_pass() else ""]
            buy_button.text = "BUY %s BLADES  •  %d CREDITS" % [BQEPCatalog.format_count(int(item["count"])), int(item["cost"])]
        "blade_pass":
            preview_status.text = ("ACTIVE — %d min left. Buying again adds time." % (s.ep_blade_pass_seconds_left() / 60)) if s.ep_has_blade_pass() else "Not active."
            buy_button.text = "SUBSCRIBE  •  %d CREDITS" % int(item["cost"])
        "power":
            if s.ep_owns(id):
                preview_status.text = "OWNED — use it with the %s button." % item["button"]
                buy_button.text = "OWNED"
                buy_button.disabled = true
            else:
                preview_status.text = "Locked. Button once unlocked: %s" % item["button"]
                buy_button.text = "UNLOCK  •  %d CREDITS" % int(item["cost"])
        "gun":
            var stats := "Damage %d  •  %.0f shots/s  •  Range %d m" % [int(item["damage"]) * (7 if item["kind"] == "spread" else 1), 1.0 / float(item["rate"]), int(item["range"])]
            if s.ep_owns(id):
                preview_status.text = "OWNED  •  %d rounds\n%s\nSelect it with WEAPON, shoot with FIRE." % [s.ep_gun_ammo(id), stats]
                buy_button.text = "BUY %d ROUNDS  •  %d CREDITS" % [int(item["ammo_pack"]), int(item["ammo_cost"])]
            else:
                preview_status.text = "Locked  •  comes with %d rounds\n%s" % [int(item["ammo"]), stats]
                buy_button.text = "BUY GUN  •  %d CREDITS" % int(item["cost"])
                var cc := BQPriceList.coins(id)
                if cc > 0 and coin_button != null:
                    coin_button.visible = true
                    coin_button.text = "BUY GUN  •  ◎ %d BQ COINS" % cc
                    coin_button.disabled = int(s.bq_coins) < cc
        "drone":
            var left: float = s.ep_drone_seconds(id)
            preview_status.text = ("FLYING — %d:%02d of flight time left. Renting again adds time." % [int(left) / 60, int(left) % 60]) if left > 0.0 else "Rent for a length of play time. It follows EP and attacks on its own."
            var plans: Array = item["plans"]
            buy_button.text = "RENT %d MIN  •  %d CREDITS" % [int(plans[0]["minutes"]), int(plans[0]["cost"])]
            for i in range(1, plans.size()):
                var pb := _button("%d MIN • %d" % [int(plans[i]["minutes"]), int(plans[i]["cost"])], ACCENT, Vector2(130, 42))
                pb.name = "Plan_%d" % i
                pb.pressed.connect(_rent_drone.bind(id, i))
                extra_box.add_child(pb)
        "life":
            match id:
                "life_refill":
                    preview_status.text = "Heals EP to full now."
                    buy_button.text = "HEAL NOW  •  %d CREDITS" % int(item["cost"])
                "life_revive":
                    preview_status.text = "Offered automatically on the defeat screen."
                    buy_button.text = "USED WHEN DEFEATED"
                    buy_button.disabled = true
                "life_max_boost":
                    preview_status.text = "Bought %d of %d." % [s.ep_health_boosts, BQEPCatalog.MAX_HEALTH_BOOST_LIMIT]
                    buy_button.text = "MAXED" if s.ep_health_boosts >= BQEPCatalog.MAX_HEALTH_BOOST_LIMIT else "BUY  •  %d CREDITS" % int(item["cost"])
                    buy_button.disabled = s.ep_health_boosts >= BQEPCatalog.MAX_HEALTH_BOOST_LIMIT
        "coins":
            preview_status.text = "TEST MODE: real payments are not connected yet, so credits are added free."
            buy_button.text = "ADD %d CREDITS (TEST)" % int(item["coins"])

func refresh() -> void:
    var s := _state()
    if s == null or coins_label == null:
        return
    coins_label.text = "BQ CREDITS  %d   " % int(s.credits)
    if not is_open():
        return
    for c in grid.get_children():
        if c is Button:
            var it := _find_item(String(c.name).trim_prefix("Card_"))
            if not it.is_empty():
                (c as Button).text = "%s\n%s" % [it["name"], _status_short(it)]
    if not selected.is_empty():
        _update_detail()

# ------------------------------------------------------------------ buying
func _on_buy_pressed() -> void:
    if selected.is_empty():
        return
    buy(String(selected["id"]))

func _on_buy_coins_pressed() -> void:
    if not selected.is_empty():
        buy_with_coins(String(selected["id"]))

## Starter guns only: pays with BQ Coins (everything else in EP's store is BQ Credits).
func buy_with_coins(item_id: String) -> Dictionary:
    var s := _state()
    if s == null:
        return {"ok": false, "reason": "no_state"}
    var r: Dictionary = s.ep_buy_gun(item_id, "coins")
    _report(item_id, r)
    if r.get("ok", false):
        _update_detail()
    return r

func _rent_drone(id: String, plan: int) -> void:
    _report(id, _state().ep_rent_drone(id, plan))

## Buys any item by id; returns the result dictionary from BQGameState.
func buy(item_id: String) -> Dictionary:
    var s := _state()
    var item := _find_item(item_id)
    if s == null or item.is_empty():
        return {"ok": false, "reason": "unknown_item"}
    var r: Dictionary = {"ok": false, "reason": "unknown_item"}
    match String(item["type"]):
        "blades": r = s.ep_buy_blade_pack(item_id)
        "blade_pass": r = s.ep_buy_blade_pass(item_id)
        "power": r = s.ep_buy_power(item_id)
        "gun": r = s.ep_buy_ammo(item_id) if s.ep_owns(item_id) else s.ep_buy_gun(item_id)
        "drone": r = s.ep_rent_drone(item_id, 0)
        "coins": r = s.ep_claim_coin_pack(item_id)
        "life":
            match item_id:
                "life_refill":
                    var player := get_tree().current_scene.get_node_or_null("Player") if get_tree().current_scene else null
                    if player != null and int(player.get("health")) >= int(player.get("max_health")):
                        r = {"ok": false, "reason": "full_health"}
                    else:
                        r = s.ep_pay_life(item_id)
                        if r["ok"] and player != null and player.has_method("heal"):
                            player.heal(int(player.max_health))
                "life_max_boost":
                    r = s.ep_buy_health_boost()
                    if r["ok"]:
                        var player2 := get_tree().current_scene.get_node_or_null("Player") if get_tree().current_scene else null
                        if player2 != null and player2.has_method("apply_ep_health_boosts"):
                            player2.apply_ep_health_boosts()
    _report(item_id, r)
    return r

func _report(item_id: String, r: Dictionary) -> void:
    var ok := bool(r.get("ok", false))
    if ok:
        message_label.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
        message_label.text = "Done — active now."
        var audio := get_node_or_null("/root/BQGameAudio")
        if audio != null and audio.has_method("play_ui"):
            audio.play_ui("buy")
    else:
        message_label.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
        match String(r.get("reason", "")):
            "not_enough_credits":
                message_label.text = "You need %d more BQ Credits. Get credits in the CREDITS tab, or earn them by beating enemies." % int(r.get("missing", 0))
                var cb := _button("GET CREDITS", GOLD, Vector2(140, 42))
                cb.name = "GetCoinsButton"
                cb.pressed.connect(show_tab.bind("CREDITS"))
                for c in extra_box.get_children():
                    c.queue_free()
                extra_box.add_child(cb)
            "payment_started":
                message_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
                message_label.text = "Opening Google Play… your credits arrive as soon as the payment is confirmed."
            "play_error": message_label.text = String(r.get("message", "Google Play couldn't complete the purchase."))
            "payments_not_ready": message_label.text = "Payments open soon. Coin packs can't be bought yet."
            "already_owned": message_label.text = "EP already owns this."
            "full_health": message_label.text = "EP is already at full health."
            "limit_reached": message_label.text = "Maximum reached."
            _: message_label.text = "Could not complete that purchase."
    refresh()
    if ok and not selected.is_empty():
        _setup_preview(selected)
    purchase_finished.emit(item_id, ok)

# ------------------------------------------------------------------ 3D preview
func _setup_preview(item: Dictionary) -> void:
    if _prop_root == null:
        return
    for c in _prop_root.get_children():
        c.queue_free()
    _fx_timer = 0.0
    _clip_pause = -1.0
    var type := String(item["type"])
    var id := String(item["id"])
    _clip = "idle"
    var speed := 1.0
    match type:
        "blades", "blade_pass": _clip = "blade_shot"
        "power":
            match String(item.get("preview", "")):
                "speed": _clip = "speed_run"
                "overdrive": _clip = "speed_run"; speed = 1.5
                "blade_storm": _clip = "blade_shot"
                "surge": _clip = "electric_surge"
                "rapid_strike": _clip = "attack"; speed = 2.2
                "aura": _clip = "idle"; _prop_root.add_child(_make_aura())
        "gun":
            _clip = "blade_shot"
            _clip_pause = 0.42
            var g := BQEPGearModels.build_gun(String(item["kind"]), item["color"])
            g.name = "PreviewGun"
            _prop_root.add_child(g)
            if String(item["kind"]) == "double":
                var g2 := BQEPGearModels.build_gun("double", item["color"])
                g2.name = "PreviewGunLeft"
                _prop_root.add_child(g2)
        "drone":
            var d := BQEPGearModels.build_drone(id)
            d.name = "PreviewDrone"
            _prop_root.add_child(d)
        "life": _clip = "victory"
        "coins": _clip = "victory"
    if _ep_anim != null:
        _ep_anim.speed_scale = speed
        _restart_clip()

func _restart_clip() -> void:
    if _ep_anim == null or not _ep_anim.has_animation(_clip):
        return
    _ep_anim.play(_clip, 0.1)
    if _clip_pause >= 0.0:
        _ep_anim.seek(_ep_anim.get_animation(_clip).length * _clip_pause, true)
        _ep_anim.pause()

func _make_aura() -> Node3D:
    var a := Node3D.new()
    a.name = "Aura"
    var shell := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.75
    sm.height = 2.1
    shell.mesh = sm
    shell.position = Vector3(0, 0.95, 0)
    shell.material_override = BQEPGearModels.glow(Color(0.2, 0.55, 1.0), 2.0, 0.18)
    a.add_child(shell)
    return a

func _hand_pos(bone: String) -> Vector3:
    if _ep == null:
        return Vector3(0.3, 1.0, 0.3)
    for sk in _ep.find_children("*", "Skeleton3D", true, false):
        var i: int = sk.find_bone(bone)
        if i >= 0:
            return sk.global_transform * sk.get_bone_global_pose(i).origin
    return Vector3(0.3, 1.0, 0.3)

func _process(delta: float) -> void:
    if not is_open() or preview_cam == null:
        return
    _orbit += delta * 0.35
    var cam_target := Vector3(0.15, 1.0, 0)
    var dist := 2.5
    preview_cam.position = Vector3(sin(_orbit * 0.6) * dist * 0.5 + 0.7, 1.3, cos(_orbit * 0.6) * dist * 0.35 + dist * 0.75)
    preview_cam.look_at(cam_target, Vector3.UP)
    if Engine.get_process_frames() % 30 == 0:
        refresh()
    if selected.is_empty():
        return
    _fx_timer -= delta
    var type := String(selected["type"])
    var forward := Vector3(0, 0, 1)
    var hand := _hand_pos("hand.R")
    var gun := _prop_root.get_node_or_null("PreviewGun") as Node3D
    if gun != null:
        gun.global_transform = Transform3D(Basis.IDENTITY, hand)
        var gl := _prop_root.get_node_or_null("PreviewGunLeft") as Node3D
        if gl != null:
            gl.global_transform = Transform3D(Basis.IDENTITY, _hand_pos("hand.L"))
        var barrels := gun.get_node_or_null("Barrels")
        if barrels != null:
            barrels.rotation.z += delta * 30.0
    var drone := _prop_root.get_node_or_null("PreviewDrone") as Node3D
    if drone != null:
        var t := Time.get_ticks_msec() / 1000.0
        drone.position = Vector3(cos(t) * 0.9, 1.9 + sin(t * 2.0) * 0.08, sin(t) * 0.5 + 0.2)
        for c in drone.get_children():
            if String(c.name).begins_with("Rotor"):
                c.rotation.y += delta * 40.0
    var aura := _prop_root.get_node_or_null("Aura") as Node3D
    if aura != null:
        aura.scale = Vector3.ONE * (1.0 + sin(Time.get_ticks_msec() / 150.0) * 0.04)
    if _fx_timer > 0.0:
        return
    match type:
        "blades", "blade_pass":
            _fx_timer = 0.45 if type == "blades" else 0.18
            _preview_blade(hand, forward.rotated(Vector3.UP, randf_range(-0.15, 0.15)))
        "gun":
            var rate := clampf(float(selected["rate"]), 0.08, 0.9)
            _fx_timer = rate
            var muzzle := gun.get_node_or_null("Muzzle") as Node3D if gun != null else null
            var from := muzzle.global_position if muzzle != null else hand
            match String(selected["kind"]):
                "spread":
                    for i in 7:
                        _preview_tracer(from, forward.rotated(Vector3.UP, (i - 3) * 0.08), selected["color"], 4.0)
                "double":
                    _preview_tracer(from, forward, selected["color"], 5.0)
                    var gl2 := _prop_root.get_node_or_null("PreviewGunLeft") as Node3D
                    if gl2 != null:
                        _preview_tracer(gl2.get_node("Muzzle").global_position, forward, selected["color"], 5.0)
                "rail":
                    _preview_tracer(from, forward, selected["color"], 8.0, 0.08)
                _:
                    _preview_tracer(from, forward, selected["color"], 6.0)
        "drone":
            _fx_timer = 0.6
            if drone != null:
                if String(selected["id"]) == "drone_blade":
                    _preview_blade(drone.global_position, Vector3(0.3, -0.2, 1).normalized())
                else:
                    _preview_tracer(drone.global_position, Vector3(0.2, -0.3, 1).normalized(), Color(1.0, 0.6, 0.2), 5.0)
        "power":
            match String(selected.get("preview", "")):
                "speed", "overdrive":
                    _fx_timer = 0.05
                    _preview_streak(String(selected["preview"]) == "overdrive")
                "blade_storm":
                    _fx_timer = 1.3
                    for i in 8:
                        _preview_blade(hand, forward.rotated(Vector3.UP, (i - 3.5) * 0.18))
                "surge":
                    _fx_timer = 1.2
                    _preview_dome()
                "rapid_strike":
                    _fx_timer = 0.12
                    _preview_spark(hand + Vector3(0, 0, 0.3))
                "aura":
                    _fx_timer = 0.2
                    _preview_spark(Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 1.9), randf_range(-0.6, 0.6)))
        "life":
            _fx_timer = 0.6
            _preview_ring(Color(0.3, 1.0, 0.5))
        "coins":
            _fx_timer = 0.3
            _preview_spark(Vector3(randf_range(-0.8, 0.8), 2.3, randf_range(-0.4, 0.6)), GOLD)

func _preview_blade(from: Vector3, dir: Vector3) -> void:
    var b := BQEPGearModels.build_blade(1.2)
    _prop_root.add_child(b)
    b.global_position = from
    var tw := b.create_tween()
    tw.set_parallel(true)
    tw.tween_property(b, "global_position", from + dir * 5.0, 0.5)
    tw.tween_property(b.get_node("Spinner"), "rotation:y", 18.0, 0.5)
    tw.chain().tween_callback(b.queue_free)

func _preview_tracer(from: Vector3, dir: Vector3, color: Color, length: float, width := 0.03) -> void:
    var m := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = Vector3(width, width, length)
    m.mesh = bm
    m.material_override = BQEPGearModels.glow(color, 5.0)
    _prop_root.add_child(m)
    m.global_position = from + dir * length * 0.5
    m.look_at(from + dir * length, Vector3.UP)
    var tw := m.create_tween()
    tw.tween_property(m, "transparency", 1.0, 0.12)
    tw.tween_callback(m.queue_free)

func _preview_streak(strong: bool) -> void:
    var m := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = Vector3(0.025, 0.025, randf_range(0.8, 1.6))
    m.mesh = bm
    m.material_override = BQEPGearModels.glow(Color(0.3, 0.7, 1.0) if not strong else Color(0.75, 0.9, 1.0), 5.0)
    _prop_root.add_child(m)
    var start := Vector3(randf_range(-0.45, 0.45), randf_range(0.1, 1.7), 0.3)
    m.position = start
    var tw := m.create_tween()
    tw.set_parallel(true)
    tw.tween_property(m, "position", start + Vector3(0, 0, -2.6), 0.3)
    tw.tween_property(m, "transparency", 1.0, 0.3)
    tw.chain().tween_callback(m.queue_free)

func _preview_dome() -> void:
    var m := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.4
    sm.height = 0.8
    m.mesh = sm
    m.material_override = BQEPGearModels.glow(Color(0.3, 0.7, 1.0), 3.0, 0.4)
    m.position = Vector3(0, 0.9, 0)
    _prop_root.add_child(m)
    var tw := m.create_tween()
    tw.set_parallel(true)
    tw.tween_property(m, "scale", Vector3.ONE * 4.0, 0.5)
    tw.tween_property(m, "transparency", 1.0, 0.55)
    tw.chain().tween_callback(m.queue_free)

func _preview_ring(color: Color) -> void:
    var m := MeshInstance3D.new()
    var tm := TorusMesh.new()
    tm.inner_radius = 0.5
    tm.outer_radius = 0.56
    m.mesh = tm
    m.material_override = BQEPGearModels.glow(color, 4.0)
    m.position = Vector3(0, 0.05, 0)
    _prop_root.add_child(m)
    var tw := m.create_tween()
    tw.set_parallel(true)
    tw.tween_property(m, "position:y", 1.9, 0.8)
    tw.tween_property(m, "transparency", 1.0, 0.8)
    tw.chain().tween_callback(m.queue_free)

func _preview_spark(at: Vector3, color := Color(0.6, 0.85, 1.0)) -> void:
    var m := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.06
    sm.height = 0.12
    m.mesh = sm
    m.material_override = BQEPGearModels.glow(color, 6.0)
    _prop_root.add_child(m)
    m.position = at
    var tw := m.create_tween()
    tw.set_parallel(true)
    tw.tween_property(m, "scale", Vector3.ONE * 3.0, 0.2)
    tw.tween_property(m, "transparency", 1.0, 0.22)
    tw.chain().tween_callback(m.queue_free)
