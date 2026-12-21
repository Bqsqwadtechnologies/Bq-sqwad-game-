extends Control
class_name BQControlIcon
## Picture icons for the on-screen buttons (drawn with vector shapes, no image files).
## kind: jump, dash, action, attack, power, shield, fire, surge, sprint, weapon, down, face,
##       steer, gas, brake, camera, horn, exit, talk, door, drink, seat, taxi, key, fly, blade, punch

var kind := "action":
	set(v):
		if v != kind:
			kind = v
			queue_redraw()
var color := Color(0.95, 0.98, 1.0)
var accent := Color(0.3, 0.9, 1.0)
var spin := 0.0:          # steering wheel turn (radians)
	set(v):
		spin = v
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Which icon fits a button caption ("DRIVE", "TALK", "SHOOT" ...).
static func kind_for(caption: String, fallback: String) -> String:
	var c := caption.to_upper()
	const MAP := {"GET IN": "cardoor", "RIDE": "cardoor", "DRIVE": "steer", "ENTER": "door", "EXIT": "exit", "LEAVE": "exit", "STOP": "exit", "TALK": "talk",
		"TAXI": "taxi", "RENT": "key", "RETURN": "key", "DRINK": "drink", "SIT": "seat", "STAND": "seat",
		"FLY": "fly", "LAND": "down", "SLASH": "blade", "THROW": "blade", "PUNCH": "punch", "SHOOT": "fire",
		"FIRE": "fire", "BLINK": "dash", "BACK": "face", "FACE": "face", "HACK": "power", "RING": "shield",
		"GUARD": "shield", "VANISH": "dash", "SPEED": "sprint", "BUY": "drink"}
	for k in MAP.keys():
		if c.begins_with(k):
			return MAP[k]
	return fallback

func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	var w := maxf(2.0, s * 0.075)
	match kind:
		"jump":
			_arrow(c + Vector2(0, s * 0.12), c - Vector2(0, s * 0.3), w)
			draw_line(c + Vector2(-s * 0.28, s * 0.32), c + Vector2(s * 0.28, s * 0.32), color, w)
		"down":
			_arrow(c - Vector2(0, s * 0.3), c + Vector2(0, s * 0.2), w)
			draw_line(c + Vector2(-s * 0.28, s * 0.34), c + Vector2(s * 0.28, s * 0.34), color, w)
		"dash":
			for k in 2:
				var x := -s * 0.18 + k * s * 0.22
				draw_polyline([c + Vector2(x - s * 0.1, -s * 0.25), c + Vector2(x + s * 0.12, 0), c + Vector2(x - s * 0.1, s * 0.25)], color, w)
		"sprint":
			draw_circle(c + Vector2(s * 0.12, -s * 0.28), s * 0.08, color)
			draw_polyline([c + Vector2(s * 0.06, -s * 0.16), c + Vector2(-s * 0.04, s * 0.06), c + Vector2(s * 0.12, s * 0.18), c + Vector2(s * 0.06, s * 0.34)], color, w)
			draw_polyline([c + Vector2(-s * 0.04, s * 0.06), c + Vector2(-s * 0.2, s * 0.32)], color, w)
			draw_polyline([c + Vector2(-s * 0.2, -s * 0.06), c + Vector2(s * 0.02, -s * 0.12), c + Vector2(s * 0.22, -s * 0.0)], color, w)
			for k in 3:
				draw_line(c + Vector2(-s * 0.42, -s * 0.12 + k * s * 0.12), c + Vector2(-s * 0.28, -s * 0.12 + k * s * 0.12), accent, w * 0.6)
		"action", "door":
			# hand / door with handle
			draw_rect(Rect2(c - Vector2(s * 0.2, s * 0.32), Vector2(s * 0.4, s * 0.64)), color, false, w)
			draw_circle(c + Vector2(s * 0.1, 0), s * 0.05, accent)
		"cardoor":
			# side view of a car door: slanted window frame, door panel, handle (Free Fire / COD style)
			var outline := PackedVector2Array([c + Vector2(-s * 0.32, s * 0.32), c + Vector2(s * 0.3, s * 0.32),
				c + Vector2(s * 0.32, -s * 0.02), c + Vector2(s * 0.1, -s * 0.34), c + Vector2(-s * 0.32, -s * 0.34), c + Vector2(-s * 0.32, s * 0.32)])
			draw_polyline(outline, color, w, true)
			var glass := PackedVector2Array([c + Vector2(-s * 0.24, -s * 0.06), c + Vector2(s * 0.2, -s * 0.06), c + Vector2(s * 0.05, -s * 0.26), c + Vector2(-s * 0.24, -s * 0.26)])
			draw_colored_polygon(glass, Color(color, 0.45))
			draw_line(c + Vector2(-s * 0.32, -s * 0.02), c + Vector2(s * 0.32, -s * 0.02), color, w * 0.6)
			draw_rect(Rect2(c + Vector2(s * 0.04, s * 0.06), Vector2(s * 0.18, s * 0.06)), accent, true)
		"exit":
			draw_rect(Rect2(c - Vector2(s * 0.3, s * 0.32), Vector2(s * 0.3, s * 0.64)), color, false, w)
			_arrow(c + Vector2(-s * 0.08, 0), c + Vector2(s * 0.36, 0), w)
		"attack", "punch":
			# fist: knuckles + thumb
			draw_rect(Rect2(c - Vector2(s * 0.22, s * 0.16), Vector2(s * 0.44, s * 0.36)), color, true)
			for k in 4:
				draw_circle(c + Vector2(-s * 0.165 + k * s * 0.11, -s * 0.17), s * 0.06, color)
			draw_line(c + Vector2(-s * 0.22, s * 0.05), c + Vector2(s * 0.05, s * 0.05), Color(0, 0, 0, 0.55), w * 0.6)
			for k in 3:
				var a := -PI * 0.5 + (k - 1) * 0.6
				draw_line(c + Vector2(cos(a), sin(a)) * s * 0.33 - Vector2(0, s * 0.05), c + Vector2(cos(a), sin(a)) * s * 0.45 - Vector2(0, s * 0.05), accent, w * 0.6)
		"power":
			var bolt := PackedVector2Array([c + Vector2(s * 0.06, -s * 0.4), c + Vector2(-s * 0.2, s * 0.04), c + Vector2(-s * 0.01, s * 0.04),
				c + Vector2(-s * 0.08, s * 0.4), c + Vector2(s * 0.2, -s * 0.06), c + Vector2(s * 0.01, -s * 0.06)])
			draw_colored_polygon(bolt, color)
		"shield":
			var sh := PackedVector2Array([c + Vector2(0, -s * 0.38), c + Vector2(s * 0.3, -s * 0.26), c + Vector2(s * 0.26, s * 0.12),
				c + Vector2(0, s * 0.38), c + Vector2(-s * 0.26, s * 0.12), c + Vector2(-s * 0.3, -s * 0.26)])
			sh.append(sh[0])
			draw_polyline(sh, color, w)
			draw_line(c + Vector2(0, -s * 0.24), c + Vector2(0, s * 0.24), accent, w * 0.7)
		"fire":
			draw_arc(c, s * 0.28, 0, TAU, 32, color, w)
			draw_circle(c, s * 0.06, accent)
			for v in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(c + v * s * 0.16, c + v * s * 0.42, color, w)
		"blade":
			draw_line(c + Vector2(-s * 0.3, s * 0.3), c + Vector2(s * 0.3, -s * 0.34), color, w * 1.4)
			draw_line(c + Vector2(-s * 0.3, s * 0.06), c + Vector2(-s * 0.06, s * 0.32), accent, w)
		"surge":
			for k in 8:
				var a := TAU * k / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * s * 0.12, c + Vector2(cos(a), sin(a)) * s * (0.42 if k % 2 == 0 else 0.3), color, w)
			draw_circle(c, s * 0.1, accent)
		"weapon":
			draw_arc(c, s * 0.28, -PI * 0.2, PI * 1.2, 24, color, w)
			_arrow_head(c + Vector2(cos(PI * 1.2), sin(PI * 1.2)) * s * 0.28, Vector2(0.6, -1).normalized(), s * 0.16)
		"face":
			draw_arc(c, s * 0.32, 0, TAU, 32, color, w)
			draw_circle(c + Vector2(-s * 0.11, -s * 0.07), s * 0.045, color)
			draw_circle(c + Vector2(s * 0.11, -s * 0.07), s * 0.045, color)
			draw_arc(c + Vector2(0, s * 0.04), s * 0.15, 0.3, PI - 0.3, 12, color, w * 0.7)
		"fly":
			draw_polyline([c + Vector2(-s * 0.4, 0), c + Vector2(-s * 0.1, -s * 0.12), c + Vector2(0, -s * 0.3), c + Vector2(s * 0.1, -s * 0.12), c + Vector2(s * 0.4, 0)], color, w)
			_arrow(c + Vector2(0, s * 0.35), c + Vector2(0, -s * 0.05), w)
		"talk":
			draw_rect(Rect2(c - Vector2(s * 0.34, s * 0.28), Vector2(s * 0.68, s * 0.42)), color, false, w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.18, s * 0.14), c + Vector2(-s * 0.02, s * 0.14), c + Vector2(-s * 0.22, s * 0.34)]), color)
			for k in 3:
				draw_circle(c + Vector2(-s * 0.16 + k * s * 0.16, -s * 0.07), s * 0.04, accent)
		"drink":
			draw_polyline([c + Vector2(-s * 0.2, -s * 0.3), c + Vector2(-s * 0.14, s * 0.32), c + Vector2(s * 0.14, s * 0.32), c + Vector2(s * 0.2, -s * 0.3)], color, w)
			draw_rect(Rect2(c + Vector2(-s * 0.16, -s * 0.05), Vector2(s * 0.32, s * 0.32)), accent, true)
			draw_line(c + Vector2(s * 0.04, -s * 0.42), c + Vector2(-s * 0.02, s * 0.1), color, w * 0.6)
		"seat":
			draw_polyline([c + Vector2(-s * 0.2, -s * 0.34), c + Vector2(-s * 0.2, s * 0.08), c + Vector2(s * 0.24, s * 0.08), c + Vector2(s * 0.24, s * 0.36)], color, w)
			draw_line(c + Vector2(-s * 0.2, s * 0.08), c + Vector2(-s * 0.2, s * 0.36), color, w)
		"taxi", "key":
			draw_arc(c + Vector2(-s * 0.16, 0), s * 0.15, 0, TAU, 20, color, w)
			draw_line(c + Vector2(-s * 0.01, 0), c + Vector2(s * 0.38, 0), color, w)
			draw_line(c + Vector2(s * 0.26, 0), c + Vector2(s * 0.26, s * 0.14), color, w)
			draw_line(c + Vector2(s * 0.36, 0), c + Vector2(s * 0.36, s * 0.12), color, w)
		"steer":
			draw_arc(c, s * 0.38, 0, TAU, 40, color, w * 1.3)
			draw_circle(c, s * 0.1, color)
			for a in [spin + PI * 0.5, spin + PI * 0.5 + TAU / 3.0, spin + PI * 0.5 - TAU / 3.0]:
				draw_line(c, c + Vector2(cos(a), sin(a)) * s * 0.38, color, w * 1.2)
			draw_line(c + Vector2(cos(spin - PI * 0.5), sin(spin - PI * 0.5)) * s * 0.3, c + Vector2(cos(spin - PI * 0.5), sin(spin - PI * 0.5)) * s * 0.44, accent, w * 1.6)
		"gas", "brake":
			var r := Rect2(c - Vector2(s * 0.2, s * 0.36), Vector2(s * 0.4, s * 0.72)) if kind == "gas" else Rect2(c - Vector2(s * 0.32, s * 0.22), Vector2(s * 0.64, s * 0.44))
			draw_rect(r, color, false, w)
			for k in 4:
				var y := r.position.y + r.size.y * (0.2 + k * 0.2)
				draw_line(Vector2(r.position.x + w * 2.0, y), Vector2(r.end.x - w * 2.0, y), accent, w * 0.6)
		"camera":
			draw_rect(Rect2(c - Vector2(s * 0.34, s * 0.2), Vector2(s * 0.5, s * 0.4)), color, false, w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(s * 0.16, -s * 0.06), c + Vector2(s * 0.38, -s * 0.2), c + Vector2(s * 0.38, s * 0.2), c + Vector2(s * 0.16, s * 0.06)]), color)
			draw_circle(c + Vector2(-s * 0.09, 0), s * 0.08, accent)
		"horn":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.32, -s * 0.1), c + Vector2(-s * 0.12, -s * 0.1), c + Vector2(s * 0.12, -s * 0.3),
				c + Vector2(s * 0.12, s * 0.3), c + Vector2(-s * 0.12, s * 0.1), c + Vector2(-s * 0.32, s * 0.1)]), color)
			draw_arc(c + Vector2(s * 0.1, 0), s * 0.2, -0.7, 0.7, 10, accent, w * 0.7)
			draw_arc(c + Vector2(s * 0.1, 0), s * 0.32, -0.7, 0.7, 10, accent, w * 0.7)
		_:
			draw_circle(c, s * 0.2, color)

func _arrow(from: Vector2, to: Vector2, w: float) -> void:
	draw_line(from, to, color, w)
	_arrow_head(to, (to - from).normalized(), minf(size.x, size.y) * 0.2)

func _arrow_head(tip: Vector2, dir: Vector2, l: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	draw_colored_polygon(PackedVector2Array([tip + dir * l * 0.3, tip - dir * l * 0.7 + side * l * 0.55, tip - dir * l * 0.7 - side * l * 0.55]), color)
