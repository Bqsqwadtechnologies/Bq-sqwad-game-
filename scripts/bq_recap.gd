extends CanvasLayer
class_name BQRecap
## The RECAP card (BQStats): "YOUR 2026 IN LANDLY" (yearly, from 14 December) or "YOUR DECEMBER" (monthly,
## from the 14th). Stat rows slide in one by one; CLOSE (or tapping outside) dismisses it.

const MONTHS := ["JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER",
	"OCTOBER", "NOVEMBER", "DECEMBER"]
const SKY := Color(0.36, 0.72, 1.0)
const GOLD := Color(1.0, 0.8, 0.28)

var rows: Array = []
var title_text := ""

static func title_for(kind: String, key: String) -> String:
	if kind == "year":
		return "YOUR %s IN LANDLY CITY" % key
	var parts := key.split("-")
	var m := int(parts[1]) if parts.size() > 1 else 1
	return "YOUR %s IN LANDLY CITY" % MONTHS[clampi(m - 1, 0, 11)]

func show_recap(kind: String, key: String, lines: Array) -> void:
	layer = 60
	title_text = title_for(kind, key)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.pressed: queue_free())
	add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.16, 0.97)
	sb.border_color = SKY
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(22)
	sb.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(640, 0)
	panel.position = Vector2(-320, -330)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var t := Label.new()
	t.text = title_text
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 32)
	t.add_theme_color_override("font_color", GOLD)
	box.add_child(t)
	var sub := Label.new()
	sub.text = "YEARLY RECAP" if kind == "year" else "MONTHLY RECAP"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", SKY)
	box.add_child(sub)
	var i := 0
	for l in lines:
		var row := HBoxContainer.new()
		var a := Label.new()
		a.text = String(l[0])
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.add_theme_color_override("font_color", Color(0.8, 0.88, 1.0))
		var b := Label.new()
		b.text = String(l[1])
		b.add_theme_font_size_override("font_size", 22)
		b.add_theme_color_override("font_color", Color.WHITE)
		row.add_child(a)
		row.add_child(b)
		row.modulate.a = 0.0
		box.add_child(row)
		rows.append(row)
		var tw := create_tween()
		tw.tween_interval(0.12 * i)
		tw.tween_property(row, "modulate:a", 1.0, 0.25)
		i += 1
	var close := Button.new()
	close.text = "CLOSE"
	close.custom_minimum_size = Vector2(0, 56)
	close.pressed.connect(queue_free)
	box.add_child(close)
