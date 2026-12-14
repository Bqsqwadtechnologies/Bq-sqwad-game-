extends RefCounted
class_name BQCelebration
## Jubilation effects for the UI: a spray of gold coins when coins are added, falling flowers and
## confetti when you win. Pure 2D controls (cheap on phones), they clean themselves up.

const FLOWER_COLORS := [Color(1.0, 0.35, 0.55), Color(1.0, 0.85, 0.2), Color(0.45, 0.85, 1.0), Color(0.6, 1.0, 0.5), Color(1.0, 0.6, 0.2), Color(0.85, 0.5, 1.0)]

static func _coin_tex() -> Texture2D:
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 24:
			var d := Vector2(x - 11.5, y - 11.5).length()
			if d <= 11.5:
				var shade := 1.0 - d / 16.0
				var c := Color(1.0, 0.78, 0.15).lerp(Color(1.0, 0.95, 0.6), shade * 0.8)
				if d > 9.5:
					c = Color(0.85, 0.55, 0.05)
				img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

static var _coin: Texture2D

## Gold coins burst up from `origin` (screen position) and rain down on `layer`.
static func coin_spray(layer: Node, origin: Vector2, count := 18) -> void:
	if layer == null or not layer.is_inside_tree():
		return
	if _coin == null:
		_coin = _coin_tex()
	for i in count:
		var c := TextureRect.new()
		c.texture = _coin
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.size = Vector2(22, 22)
		c.pivot_offset = Vector2(11, 11)
		c.position = origin - Vector2(11, 11)
		c.z_index = 100
		layer.add_child(c)
		var ang := randf_range(-PI * 0.95, -PI * 0.05)
		var dist := randf_range(70.0, 190.0)
		var peak := origin + Vector2(cos(ang), sin(ang)) * dist
		var land := peak + Vector2(randf_range(-30, 30), randf_range(140, 260))
		var t := c.create_tween()
		t.set_parallel(true)
		t.tween_property(c, "position", peak - Vector2(11, 11), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "rotation", randf_range(-6.0, 6.0), 1.1)
		t.chain().tween_property(c, "position", land - Vector2(11, 11), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(c, "modulate:a", 0.0, 0.7)
		t.chain().tween_callback(c.queue_free)

## Flowers and confetti fall over the whole screen of `layer` for a few seconds.
static func flowers_rain(layer: Node, count := 70, seconds := 3.2) -> void:
	if layer == null or not layer.is_inside_tree():
		return
	var vp := layer.get_viewport().get_visible_rect().size
	for i in count:
		var flower := i % 3 == 0
		var p: Control = Label.new() if flower else ColorRect.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.z_index = 100
		var col: Color = FLOWER_COLORS[i % FLOWER_COLORS.size()]
		if flower:
			(p as Label).text = ["✿", "❀", "✾", "🌸"][i % 4]
			p.add_theme_font_size_override("font_size", randi_range(22, 36))
			p.add_theme_color_override("font_color", col)
		else:
			(p as ColorRect).color = col
			p.size = Vector2(randf_range(6, 11), randf_range(10, 16))
		p.pivot_offset = p.size * 0.5
		p.position = Vector2(randf() * vp.x, randf_range(-160.0, -20.0))
		layer.add_child(p)
		var fall := randf_range(seconds * 0.6, seconds)
		var t := p.create_tween()
		t.set_parallel(true)
		t.tween_interval(randf() * 0.8)
		t.chain().tween_property(p, "position", Vector2(p.position.x + randf_range(-90, 90), vp.y + 40), fall).set_trans(Tween.TRANS_SINE)
		t.parallel().tween_property(p, "rotation", randf_range(-8.0, 8.0), fall)
		t.chain().tween_callback(p.queue_free)
