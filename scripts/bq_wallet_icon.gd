extends Control
class_name BQWalletIcon
## Drawn currency icons (no image files, crisp at any size):
##   "coin"   — BQ COIN: big gold coin with a raised rim, shine and "BQ" stamped in the middle.
##   "credit" — BQ CREDITS: blue cut gem with facets and a sparkle.

var kind := "coin"
var spin := 0.0          # 0..1, squashes the coin horizontally to fake a 3D spin

static func make(p_kind: String, px: float) -> BQWalletIcon:
	var i := BQWalletIcon.new()
	i.kind = p_kind
	i.custom_minimum_size = Vector2(px, px)
	i.size = Vector2(px, px)
	i.pivot_offset = Vector2(px, px) * 0.5
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	if kind == "coin":
		var sx := absf(cos(spin * PI))
		sx = maxf(sx, 0.12)
		draw_set_transform(c, 0.0, Vector2(sx, 1.0))
		var r := s * 0.48
		draw_circle(Vector2(0, s * 0.03), r, Color(0.45, 0.28, 0.0))            # edge/shadow
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.76, 0.12))                       # rim
		draw_circle(Vector2.ZERO, r * 0.8, Color(0.93, 0.62, 0.05))                # inner field
		draw_arc(Vector2.ZERO, r * 0.8, 0, TAU, 40, Color(1.0, 0.93, 0.55), maxf(1.0, s * 0.04))
		draw_circle(Vector2(-r * 0.35, -r * 0.4), r * 0.22, Color(1.0, 1.0, 0.85, 0.55))  # shine
		var f := ThemeDB.fallback_font
		var fs := int(s * 0.42)
		var tw := f.get_string_size("BQ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(-tw * 0.5 + s * 0.02, fs * 0.36 + s * 0.02), "BQ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.5, 0.3, 0.0))
		draw_string(f, Vector2(-tw * 0.5, fs * 0.36), "BQ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.95, 0.7))
		draw_set_transform(Vector2.ZERO)
	else:
		var w := s * 0.46
		var top := c.y - s * 0.3
		var mid := c.y - s * 0.08
		var bot := c.y + s * 0.44
		var outline := PackedVector2Array([Vector2(c.x - w, mid), Vector2(c.x - w * 0.55, top), Vector2(c.x + w * 0.55, top), Vector2(c.x + w, mid), Vector2(c.x, bot)])
		draw_colored_polygon(outline, Color(0.05, 0.35, 0.85))
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - w * 0.55, top), Vector2(c.x + w * 0.55, top), Vector2(c.x + w * 0.3, mid), Vector2(c.x - w * 0.3, mid)]), Color(0.45, 0.82, 1.0))
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - w, mid), Vector2(c.x - w * 0.3, mid), Vector2(c.x, bot)]), Color(0.12, 0.5, 1.0))
		draw_colored_polygon(PackedVector2Array([Vector2(c.x + w, mid), Vector2(c.x + w * 0.3, mid), Vector2(c.x, bot)]), Color(0.02, 0.25, 0.7))
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - w * 0.3, mid), Vector2(c.x + w * 0.3, mid), Vector2(c.x, bot)]), Color(0.2, 0.62, 1.0))
		draw_polyline(outline + PackedVector2Array([outline[0]]), Color(0.75, 0.93, 1.0), maxf(1.0, s * 0.035), true)
		var sp := Vector2(c.x - w * 0.2, top + s * 0.08)
		draw_line(sp - Vector2(s * 0.08, 0), sp + Vector2(s * 0.08, 0), Color.WHITE, maxf(1.0, s * 0.03))
		draw_line(sp - Vector2(0, s * 0.08), sp + Vector2(0, s * 0.08), Color.WHITE, maxf(1.0, s * 0.03))

func _process(_d: float) -> void:
	queue_redraw()
