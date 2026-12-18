extends Control
class_name BQRoundSkin
## Modern round look for every on-screen game button: soft shadow, dark glass disc, coloured ring,
## a light sheen on top, a filled glow while pressed and (pop-out buttons) a pulsing ring that says
## "you can do this here". Drawn with shapes, no image files. Sits behind the button's icon/caption.

var accent := Color(0.3, 0.8, 1.0)
var pulse := false:
	set(v):
		pulse = v
		set_process(v)
		queue_redraw()
## pressed look for skins on plain Controls (drive pedals): set while a finger holds it
var held := false:
	set(v):
		held = v
		queue_redraw()
var _t := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

func _process(delta: float) -> void:
	_t = fmod(_t + delta, 1.4)
	queue_redraw()

func _pressed() -> bool:
	var b := get_parent() as BaseButton
	return held or (b != null and b.button_pressed)

func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	if r <= 2.0:
		return
	var c := size * 0.5
	var down := _pressed()
	# drop shadow + outer glow
	draw_circle(c + Vector2(0, r * 0.07), r, Color(0, 0, 0, 0.38), true, -1.0, true)
	draw_arc(c, r * 0.99, 0.0, TAU, 72, Color(accent, 0.55 if down else 0.22), maxf(2.0, r * 0.1), true)
	# glass disc
	var fill := Color(accent.darkened(0.55), 0.95) if down else Color(0.035, 0.06, 0.11, 0.84)
	draw_circle(c, r * 0.93, fill, true, -1.0, true)
	draw_circle(c + Vector2(0, r * 0.28), r * 0.62, Color(0, 0, 0, 0.12), true, -1.0, true)
	draw_circle(c - Vector2(0, r * 0.3), r * 0.55, Color(1, 1, 1, 0.045), true, -1.0, true)
	# coloured ring + top sheen
	draw_arc(c, r * 0.9, 0.0, TAU, 72, accent.lightened(0.25) if down else accent, maxf(2.0, r * 0.065), true)
	draw_arc(c, r * 0.78, PI * 1.18, PI * 1.82, 28, Color(1, 1, 1, 0.24), maxf(1.0, r * 0.035), true)
	if pulse:
		var k := _t / 1.4
		draw_arc(c, r * (0.95 + 0.38 * k), 0.0, TAU, 72, Color(accent, 0.7 * (1.0 - k)), maxf(2.0, r * 0.06 * (1.0 - k) + 1.0), true)
