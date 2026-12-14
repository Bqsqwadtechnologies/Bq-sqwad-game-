extends Control
class_name BQZikingIcon
## Little drawn picture for a ZIKING STORE item: a sword in its own colours, a gun, a cape or coat,
## a pair of glasses, or a power symbol. No image files needed.

var item: Dictionary = {}

func _init(it: Dictionary = {}) -> void:
	item = it
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_item(it: Dictionary) -> void:
	item = it
	queue_redraw()

func _draw() -> void:
	if item.is_empty():
		return
	var id := String(item.get("id", ""))
	var r := Rect2(Vector2.ZERO, size)
	var c := r.get_center()
	var s := minf(size.x, size.y)
	if id.begins_with("sword_") or id.begins_with("star_sword_"):
		_sword(c, s)
	elif id.begins_with("star_aura_"):
		_aura(c, s)
	elif id.begins_with("star_laser_"):
		_laser(c, s)
	elif id.begins_with("gun_"):
		_gun(c, s, item.get("color", Color.WHITE))
	elif id.begins_with("cloth_"):
		_cloth(c, s)
	elif id.begins_with("glasses_"):
		_glasses(c, s)
	else:
		_power(c, s)

func _sword(c: Vector2, s: float) -> void:
	var metal: Color = item["metal"]
	var edge: Color = item["edge"]
	var glow: Color = item["glow"]
	var dir := Vector2(1, -1).normalized()
	var side := Vector2(dir.y, -dir.x)
	var tip := c + dir * s * 0.42
	var guard := c - dir * s * 0.12
	var w := s * 0.07
	draw_colored_polygon(PackedVector2Array([guard + side * w, tip, guard - side * w]), metal)
	draw_line(guard, tip, edge, maxf(1.0, s * 0.02))
	draw_line(guard + dir * s * 0.04, guard + dir * s * 0.36, glow, maxf(1.5, s * 0.03))
	draw_line(guard + side * s * 0.15, guard - side * s * 0.15, metal.darkened(0.3), maxf(2.0, s * 0.05))
	draw_line(guard, guard - dir * s * 0.22, Color(0.12, 0.12, 0.14), maxf(2.0, s * 0.06))
	draw_circle(guard - dir * s * 0.25, s * 0.04, glow)

func _gun(c: Vector2, s: float, col: Color) -> void:
	var body := Color(0.25, 0.27, 0.3)
	draw_rect(Rect2(c + Vector2(-s * 0.32, -s * 0.12), Vector2(s * 0.62, s * 0.14)), body)
	draw_rect(Rect2(c + Vector2(s * 0.3, -s * 0.1), Vector2(s * 0.1, s * 0.06)), body.lightened(0.2))
	draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.2, s * 0.02), c + Vector2(-s * 0.05, s * 0.02), c + Vector2(-s * 0.1, s * 0.3), c + Vector2(-s * 0.26, s * 0.3)]), body.darkened(0.3))
	draw_line(c + Vector2(-s * 0.3, -s * 0.06), c + Vector2(s * 0.3, -s * 0.06), col, maxf(1.5, s * 0.025))

func _cloth(c: Vector2, s: float) -> void:
	var col: Color = item.get("color", Color.GRAY)
	var trim: Color = item.get("trim", Color.WHITE)
	match String(item.get("kind", "")):
		"cape":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.18, -s * 0.32), c + Vector2(s * 0.18, -s * 0.32), c + Vector2(s * 0.32, s * 0.36), c + Vector2(-s * 0.32, s * 0.36)]), col)
			draw_line(c + Vector2(-s * 0.32, s * 0.36), c + Vector2(s * 0.32, s * 0.36), trim, maxf(2.0, s * 0.04))
			draw_circle(c + Vector2(-s * 0.15, -s * 0.3), s * 0.04, trim)
			draw_circle(c + Vector2(s * 0.15, -s * 0.3), s * 0.04, trim)
		"coat":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.22, -s * 0.34), c + Vector2(-s * 0.03, -s * 0.34), c + Vector2(-s * 0.05, s * 0.38), c + Vector2(-s * 0.3, s * 0.38)]), col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.03, -s * 0.34), c + Vector2(s * 0.22, -s * 0.34), c + Vector2(s * 0.3, s * 0.38), c + Vector2(s * 0.05, s * 0.38)]), col)
			draw_line(c + Vector2(-s * 0.04, -s * 0.34), c + Vector2(-s * 0.05, s * 0.38), trim, 2.0)
			draw_line(c + Vector2(s * 0.04, -s * 0.34), c + Vector2(s * 0.05, s * 0.38), trim, 2.0)
		"sash":
			draw_rect(Rect2(c + Vector2(-s * 0.25, -s * 0.34), Vector2(s * 0.5, s * 0.68)), Color(0.2, 0.22, 0.26))
			draw_line(c + Vector2(-s * 0.22, -s * 0.32), c + Vector2(s * 0.22, s * 0.32), col, maxf(4.0, s * 0.1))
			draw_circle(c + Vector2(s * 0.08, s * 0.12), s * 0.05, trim)
		_:
			draw_rect(Rect2(c + Vector2(-s * 0.2, -s * 0.3), Vector2(s * 0.4, s * 0.6)), Color(0.25, 0.27, 0.32), false, 2.0)

func _glasses(c: Vector2, s: float) -> void:
	var lens: Color = item.get("lens", Color.BLACK)
	var frame: Color = item.get("frame", Color.WHITE)
	match String(item.get("kind", "")):
		"visor":
			draw_rect(Rect2(c + Vector2(-s * 0.36, -s * 0.07), Vector2(s * 0.72, s * 0.14)), lens)
			draw_rect(Rect2(c + Vector2(-s * 0.36, -s * 0.07), Vector2(s * 0.72, s * 0.14)), frame, false, 2.0)
		"round":
			for sd in [-1.0, 1.0]:
				draw_circle(c + Vector2(s * 0.17 * sd, 0), s * 0.13, lens)
				draw_arc(c + Vector2(s * 0.17 * sd, 0), s * 0.13, 0, TAU, 24, frame, 2.0)
			draw_line(c + Vector2(-s * 0.04, -s * 0.02), c + Vector2(s * 0.04, -s * 0.02), frame, 2.0)
		"none":
			draw_arc(c, s * 0.2, 0, TAU, 24, Color(0.4, 0.42, 0.48), 2.0)
			draw_line(c + Vector2(-s * 0.14, s * 0.14), c + Vector2(s * 0.14, -s * 0.14), Color(0.4, 0.42, 0.48), 2.0)
		_:
			for sd in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.04 * sd, -s * 0.09), c + Vector2(s * 0.32 * sd, -s * 0.09), c + Vector2(s * 0.28 * sd, s * 0.08), c + Vector2(s * 0.08 * sd, s * 0.1)]), lens)
			draw_line(c + Vector2(-s * 0.34, -s * 0.1), c + Vector2(s * 0.34, -s * 0.1), frame, 2.0)

func _power(c: Vector2, s: float) -> void:
	var col := Color(0.3, 0.65, 1.0)
	match String(item.get("kind", "")):
		"mind_lock": col = Color(0.6, 0.4, 1.0)
		"gravity": col = Color(0.5, 0.25, 0.9)
		"leap": col = Color(1.0, 0.82, 0.3)
		"freeze": col = Color(0.6, 0.9, 1.0)
		"aura": col = Color(1.0, 0.7, 0.25)
	draw_circle(c, s * 0.3, Color(col.r, col.g, col.b, 0.25))
	draw_arc(c, s * 0.3, 0, TAU, 32, col, 2.5)
	draw_arc(c, s * 0.18, 0, TAU, 32, col.lightened(0.3), 2.0)
	for i in 6:
		var a := TAU * i / 6.0
		draw_line(c + Vector2.from_angle(a) * s * 0.33, c + Vector2.from_angle(a) * s * 0.42, col, 2.0)
	draw_circle(c, s * 0.06, col.lightened(0.5))

## STAR STORE aura: glowing rings with little stars around them.
func _aura(c: Vector2, s: float) -> void:
	var main: Color = item.get("main", Color(1, 0.3, 0.7))
	var acc: Color = item.get("accent", Color.WHITE)
	for i in 3:
		var r := s * (0.16 + i * 0.1)
		draw_arc(c, r, 0, TAU, 40, Color(main.r, main.g, main.b, 0.9 - i * 0.25), 3.0 - i * 0.6)
	draw_circle(c, s * 0.12, Color(main.r, main.g, main.b, 0.35))
	for i in 5:
		var a := TAU * i / 5.0 - PI / 2.0
		_star(c + Vector2.from_angle(a) * s * 0.4, s * 0.05, acc)

func _star(at: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := TAU * i / 10.0 - PI / 2.0
		pts.append(at + Vector2.from_angle(a) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)

## STAR STORE laser: a beam from a hand to a target burst.
func _laser(c: Vector2, s: float) -> void:
	var col: Color = item.get("color", Color(1, 0.25, 0.7))
	var core: Color = item.get("core", Color.WHITE)
	var a := c + Vector2(-s * 0.38, s * 0.22)
	var b := c + Vector2(s * 0.36, -s * 0.2)
	var n := int(item.get("split", 1))
	for i in n:
		var end := b + Vector2(0, (i - (n - 1) / 2.0) * s * 0.16)
		draw_line(a, end, Color(col.r, col.g, col.b, 0.45), 9.0)
		draw_line(a, end, col, 4.0)
		draw_line(a, end, core, 1.5)
		draw_circle(end, s * 0.07, Color(col.r, col.g, col.b, 0.6))
	draw_circle(a, s * 0.06, core)
