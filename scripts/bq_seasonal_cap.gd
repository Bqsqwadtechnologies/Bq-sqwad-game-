extends Control
## Draws a Christmas cap (15 Dec to New Year) or a New Year party hat (Jan–Feb) on the BQ SQWAD 27 name or logo
## that is painted into a background picture. Never catches taps and draws nothing from 1 March.
## art_size: size of the picture in pixels. anchor: where the hat's brim sits in that picture.
## hat_size: hat width in picture pixels. cover: true for STRETCH_KEEP_ASPECT_COVERED, false for KEEP_ASPECT_CENTERED.

@export var art_size := Vector2(1280, 720)
@export var anchor := Vector2(500, 70)
@export var hat_size := 120.0
@export var cover := true

var _phase := -1
var _accum := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	_update_phase()


func _process(delta: float) -> void:
	_accum += delta
	if _accum > 30.0:
		_accum = 0.0
		_update_phase()


func _update_phase() -> void:
	var d := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system() + int(Time.get_time_zone_from_system().get("bias", 0)) * 60))
	var m := int(d["month"])
	var p := 0
	if m == 12 and int(d["day"]) >= 15:
		p = 1
	elif m == 1 or m == 2:
		p = 2
	if p != _phase:
		_phase = p
		queue_redraw()


func _draw() -> void:
	if _phase <= 0 or size.x <= 0.0 or size.y <= 0.0:
		return
	var s := maxf(size.x / art_size.x, size.y / art_size.y) if cover else minf(size.x / art_size.x, size.y / art_size.y)
	var origin := (size - art_size * s) * 0.5
	var base := origin + anchor * s
	var w := hat_size * s
	draw_set_transform(base, -0.3, Vector2.ONE)
	if _phase == 1:
		var red := Color("#D7263D")
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.2, -w * 0.6), Vector2(w * 0.6, -w * 0.85), Vector2(w * 0.95, -w * 0.55), Vector2(w * 0.8, 0)]), red)
		draw_circle(Vector2(w * 1.0, -w * 0.45), w * 0.11, Color.WHITE)
		draw_rect(Rect2(-w * 0.06, -w * 0.12, w * 0.92, w * 0.2), Color.WHITE)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.1, 0), Vector2(w * 0.4, -w * 0.9), Vector2(w * 0.7, 0)]), Color("#F5B700"))
		draw_line(Vector2(w * 0.22, -w * 0.35), Vector2(w * 0.58, -w * 0.35), Color("#7B2CBF"), maxf(2.0, w * 0.06))
		draw_line(Vector2(w * 0.16, -w * 0.15), Vector2(w * 0.64, -w * 0.15), Color("#00A6FB"), maxf(2.0, w * 0.06))
		draw_circle(Vector2(w * 0.4, -w * 0.92), w * 0.08, Color("#FF4D6D"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
