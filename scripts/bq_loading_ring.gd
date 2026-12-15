extends CanvasLayer
class_name BQLoadingRing
## Full-screen "loading circle" shown between the home page and a mission.
## Lives on the root (not in a scene) so it stays visible through the scene change,
## then fades away once the mission has drawn a few frames.

var progress := 0.0
var label_text := "LOADING LANDLY CITY"
var _ring: Control
var _pct: Label
var _title: Label
var _tip: Label
var _angle := 0.0
var _done_frames := -1
var _bg: ColorRect
const TIPS := [
	"Tip: hold SPRINT and tap JUMP near a wall to vault over it.",
	"Tip: walk up to a car and press the action button to drive.",
	"Tip: gold BQ COINS drop from every enemy you defeat.",
	"Tip: the map (M) shows every place in Landly City with distances.",
	"Tip: dodge at the last moment to trigger slow motion.",
	"Tip: doors with a glowing frame can be entered.",
]

static func show_on(tree: SceneTree, text := "LOADING LANDLY CITY") -> BQLoadingRing:
	var existing := tree.root.get_node_or_null("BQLoadingRing")
	if existing:
		return existing
	var r := BQLoadingRing.new()
	r.name = "BQLoadingRing"
	r.label_text = text
	tree.root.add_child(r)
	return r

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bg = ColorRect.new()
	_bg.color = Color(0.02, 0.07, 0.16, 0.96)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)
	_ring = Control.new()
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	_bg.add_child(_ring)
	_pct = _make_label(30, Color.WHITE)
	_title = _make_label(18, Color(0.55, 0.85, 1.0))
	_title.text = label_text
	_tip = _make_label(14, Color(0.8, 0.86, 0.95))
	_tip.text = TIPS[randi() % TIPS.size()]
	_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _make_label(size: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", 4)
	_bg.add_child(l)
	return l

func set_progress(p: float) -> void:
	progress = clampf(maxf(progress, p), 0.0, 1.0)

func _process(delta: float) -> void:
	_angle = fmod(_angle + delta * 5.0, TAU)
	var vs := get_viewport().get_visible_rect().size
	var c := vs * 0.5
	var r := minf(vs.x, vs.y) * 0.12
	_pct.text = "%d%%" % int(round(progress * 100.0))
	_pct.position = c - Vector2(100, 22); _pct.size = Vector2(200, 44)
	_title.position = Vector2(0, c.y + r + 22); _title.size = Vector2(vs.x, 30)
	_tip.position = Vector2(vs.x * 0.15, c.y + r + 58); _tip.size = Vector2(vs.x * 0.7, 40)
	_ring.queue_redraw()
	# Once the mission is the current scene, wait a few drawn frames, then fade out.
	var cs := get_tree().current_scene
	if cs != null and cs.scene_file_path == "res://scenes/main.tscn":
		progress = 1.0
		if _done_frames < 0:
			_done_frames = 0
		_done_frames += 1
		if _done_frames == 8:
			var t := create_tween()
			t.tween_property(_bg, "modulate:a", 0.0, 0.45)
			t.tween_callback(queue_free)

func _draw_ring() -> void:
	var vs := get_viewport().get_visible_rect().size
	var c := vs * 0.5
	var r := minf(vs.x, vs.y) * 0.12
	var w := maxf(6.0, r * 0.11)
	_ring.draw_arc(c, r, 0.0, TAU, 96, Color(1, 1, 1, 0.10), w, true)
	# progress arc (blue) + spinning highlight (gold) so it always visibly moves
	if progress > 0.0:
		_ring.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * progress, 96, Color(0.25, 0.65, 1.0), w, true)
	_ring.draw_arc(c, r + w * 1.6, _angle, _angle + 1.1, 32, Color(1.0, 0.8, 0.3, 0.95), w * 0.5, true)
	_ring.draw_arc(c, r + w * 1.6, _angle + PI, _angle + PI + 0.5, 24, Color(1.0, 0.8, 0.3, 0.5), w * 0.5, true)
