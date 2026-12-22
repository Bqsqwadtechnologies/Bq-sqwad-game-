extends CanvasLayer
class_name BQGoodshinaStore
## GOODSHINA STORE: five power upgrades for Goodshina, five levels each, plus a door to her
## hero weapons (the 100-weapon arsenal store). Prices come from data/price_list.json.

signal closed
signal open_weapons

const ACCENT := Color(1.0, 0.8, 0.08)
const PANEL_BG := Color(0.035, 0.03, 0.01, 0.97)
const PORTRAIT := "res://assets/characters/goodshina/goodshina_main_reference_cutout.png"

var panel: PanelContainer
var coins_label: Label
var rows := {}   # upgrade id -> {pips: Array, now: Label, next: Label, price: Label, button: Button}
var weapons_button: Button
var close_button: Button

func _ready() -> void:
	layer = 75
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	panel.visible = false
	var s := _state()
	if s != null:
		if s.has_signal("gs_inventory_changed"):
			s.gs_inventory_changed.connect(refresh)
		if s.has_signal("credits_changed"):
			s.credits_changed.connect(func(_c): refresh())

func _state() -> Node:
	return get_node_or_null("/root/BQGameState")

func is_open() -> bool:
	return panel.visible

func open() -> void:
	panel.visible = true
	refresh()

func close() -> void:
	if not panel.visible:
		return
	panel.visible = false
	closed.emit()

func _style(bg: Color, border: Color, radius := 10, width := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12; sb.content_margin_right = 12
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	return sb

func _button(text: String, min_size := Vector2(0, 44)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = min_size
	b.add_theme_stylebox_override("normal", _style(Color(0.09, 0.08, 0.02, 0.95), ACCENT))
	b.add_theme_stylebox_override("hover", _style(Color(0.16, 0.13, 0.03, 0.95), ACCENT))
	b.add_theme_stylebox_override("pressed", _style(Color(0.4, 0.32, 0.03, 0.95), ACCENT))
	b.add_theme_stylebox_override("disabled", _style(Color(0.05, 0.05, 0.05, 0.9), Color(0.3, 0.3, 0.3)))
	b.add_theme_color_override("font_color", ACCENT.lightened(0.35))
	b.add_theme_font_size_override("font_size", 16)
	return b

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _build() -> void:
	panel = PanelContainer.new()
	panel.name = "GoodshinaStorePanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", _style(PANEL_BG, ACCENT, 0, 0))
	panel.add_to_group("bq_modal")
	add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22 if side in ["left", "right"] else 14)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	# header: portrait, name, coins, close
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	var tex := load(PORTRAIT) as Texture2D if ResourceLoader.exists(PORTRAIT) else null
	if tex != null:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(72, 72)
		head.add_child(pic)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	names.add_child(_label("GOODSHINA STORE", 28, ACCENT))
	names.add_child(_label("Goodness Umogane  •  Stealth / Recon  •  power upgrades", 13, Color(0.85, 0.82, 0.7)))
	coins_label = _label("", 18, Color.WHITE)
	head.add_child(coins_label)
	close_button = _button("CLOSE", Vector2(110, 44))
	close_button.pressed.connect(close)
	head.add_child(close_button)

	# upgrades list
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for u in BQGoodshinaCatalog.UPGRADES:
		list.add_child(_upgrade_row(u))

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(foot)
	weapons_button = _button("⚔  GOODSHINA'S HERO WEAPONS", Vector2(320, 46))
	weapons_button.pressed.connect(func():
		close()
		open_weapons.emit())
	foot.add_child(weapons_button)
	var agents := _button("★  HIRE AGENTS", Vector2(220, 46))
	agents.name = "Tab_AGENTS"
	agents.pressed.connect(func(): BQAgentsStore.instance(get_tree()).open_from(self))
	foot.add_child(agents)

func _upgrade_row(u: Dictionary) -> Control:
	var id := String(u["id"])
	var card := PanelContainer.new()
	card.name = id
	card.add_theme_stylebox_override("panel", _style(Color(0.07, 0.06, 0.02, 0.95), Color(0.45, 0.36, 0.06), 12, 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	info.add_child(top)
	top.add_child(_label(String(u["name"]), 19, ACCENT))
	top.add_child(_label("[%s]" % u["button"], 12, Color(0.7, 0.7, 0.6)))
	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	pips.alignment = BoxContainer.ALIGNMENT_END
	pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(pips)
	var pip_list: Array = []
	for i in BQGoodshinaCatalog.MAX_LEVEL:
		var p := ColorRect.new()
		p.custom_minimum_size = Vector2(22, 10)
		pips.add_child(p)
		pip_list.append(p)
	var blurb := _label(String(u["blurb"]), 13, Color(0.85, 0.85, 0.82))
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(blurb)
	var now := _label("", 13, Color(0.75, 0.9, 1.0))
	info.add_child(now)
	var next := _label("", 13, Color(0.5, 1.0, 0.6))
	info.add_child(next)
	var buy_col := VBoxContainer.new()
	buy_col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(buy_col)
	var price := _label("", 14, Color.WHITE)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy_col.add_child(price)
	var b := _button("UPGRADE", Vector2(130, 44))
	b.pressed.connect(func(): buy(id))
	buy_col.add_child(b)
	rows[id] = {"pips": pip_list, "now": now, "next": next, "price": price, "button": b}
	return card

func buy(id: String) -> Dictionary:
	var s := _state()
	if s == null or not s.has_method("gs_upgrade"):
		return {"ok": false, "reason": "no_state"}
	var r: Dictionary = s.gs_upgrade(id)
	refresh()
	return r

func refresh() -> void:
	var s := _state()
	if coins_label != null:
		coins_label.text = "%d BQ CREDITS" % (int(s.credits) if s != null else 0)
	for id in rows:
		var lvl: int = int(s.gs_level(id)) if s != null and s.has_method("gs_level") else 0
		var r: Dictionary = rows[id]
		for i in r["pips"].size():
			(r["pips"][i] as ColorRect).color = ACCENT if i < lvl else Color(0.22, 0.2, 0.12)
		(r["now"] as Label).text = "NOW  (LV %d):  %s" % [lvl, BQGoodshinaCatalog.effect_text(id, lvl)]
		var b := r["button"] as Button
		if lvl >= BQGoodshinaCatalog.MAX_LEVEL:
			(r["next"] as Label).text = "MAXED OUT"
			(r["price"] as Label).text = ""
			b.text = "MAX"
			b.disabled = true
		else:
			(r["next"] as Label).text = "NEXT (LV %d):  %s" % [lvl + 1, BQGoodshinaCatalog.effect_text(id, lvl + 1)]
			(r["price"] as Label).text = BQGoodshinaCatalog.price_text(id, lvl + 1)
			b.text = "UPGRADE"
			b.disabled = not BQGoodshinaCatalog.level_enabled(id, lvl + 1)

func _unhandled_input(event: InputEvent) -> void:
	if panel.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
