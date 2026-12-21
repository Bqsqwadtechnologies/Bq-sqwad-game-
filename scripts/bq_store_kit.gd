extends RefCounted
class_name BQStoreKit
## ONE STORE LAYOUT for every hero store (EP, Ziking, Star, Ella, hero weapons; Goodshina rows use the same
## colours): the same 150 x 150 item tile everywhere —
##   top-left  badge (number / grade letter)      top-right  tag (OWNED, EQUIPPED, NEW…)
##   middle    picture (texture or drawn icon)
##   bottom    NAME (2 lines max)  +  "Status" line (price / owned / time left)
## Selected tile = thick accent border; hover = accent border; locked = dimmed picture.
## Grids: `grid(columns)` gives the same spacing in every store. Call sites keep their own node names
## ("Card_<id>", "Item_<id>") so the store code and tests that look items up still work.
const TILE := Vector2(150, 150)
const BG := Color(0.06, 0.07, 0.1, 0.96)
const BG_HOVER := Color(0.09, 0.1, 0.14, 0.96)
const TEXT_DIM := Color(0.72, 0.76, 0.86)
const GOLD := Color(1.0, 0.82, 0.3)

static func style(bg: Color, border: Color, radius := 10, width := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

static func grid(columns := 3) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	return g

static func _lbl(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## One item tile. `picture` = Texture2D or a Control (drawn icon) or null. opts: badge, tag, selected,
## locked, status_color, node_name.
static func tile(id: String, title: String, status: String, accent: Color, picture = null, opts := {}) -> Button:
	var b := Button.new()
	b.name = String(opts.get("node_name", "Card_" + id))
	b.set_meta("item_id", id)
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.custom_minimum_size = TILE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	var sel := bool(opts.get("selected", false))
	b.button_pressed = sel
	b.add_theme_stylebox_override("normal", style(BG, accent.darkened(0.55), 10, 2))
	b.add_theme_stylebox_override("hover", style(BG_HOVER, accent, 10, 2))
	b.add_theme_stylebox_override("pressed", style(BG_HOVER, accent, 10, 4))
	b.add_theme_stylebox_override("hover_pressed", style(BG_HOVER, accent.lightened(0.15), 10, 4))
	var locked := bool(opts.get("locked", false))
	var pic: Control = null
	if picture is Texture2D:
		var tr := TextureRect.new()
		tr.texture = picture
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic = tr
	elif picture is Control:
		pic = picture
	if pic != null:
		pic.name = "Picture"
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pic.offset_left = 8; pic.offset_right = -8; pic.offset_top = 22; pic.offset_bottom = -44
		if locked:
			pic.modulate = Color(0.55, 0.55, 0.6)
		b.add_child(pic)
	var badge := String(opts.get("badge", ""))
	if badge != "":
		var bl := _lbl(badge, 12, accent.lightened(0.2))
		bl.name = "Badge"
		bl.position = Vector2(8, 3)
		b.add_child(bl)
	var tag := String(opts.get("tag", ""))
	if tag != "":
		var tl := _lbl(tag, 11, GOLD)
		tl.name = "Tag"
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		tl.offset_left = 40; tl.offset_right = -8; tl.offset_top = 3; tl.offset_bottom = 20
		b.add_child(tl)
	var nl := _lbl(title.to_upper(), 12, Color.WHITE)
	nl.name = "Title"
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.max_lines_visible = 2
	nl.clip_text = true
	nl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	nl.offset_left = 4; nl.offset_right = -4; nl.offset_top = -46; nl.offset_bottom = -18
	b.add_child(nl)
	var st := _lbl(status, 11, opts.get("status_color", TEXT_DIM))
	st.name = "Status"
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.clip_text = true
	st.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	st.offset_left = 4; st.offset_right = -4; st.offset_top = -19; st.offset_bottom = -3
	b.add_child(st)
	b.tooltip_text = "%s\n%s" % [title, status]
	return b

## Marks one tile of a grid as selected (thick border), the rest not.
static func select_in(container: Node, id: String) -> void:
	for c in container.get_children():
		if c is Button and c.has_meta("item_id"):
			(c as Button).set_pressed_no_signal(String(c.get_meta("item_id")) == id)
