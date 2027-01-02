extends Control
## BQ SQWAD 27 full-screen splash: the five heroes on the Landly City home background,
## a horizontal loading bar, then the game home page. Starts warming the mission in the background.

const HOME_SCENE := "res://scenes/home_page.tscn"
const BG_TEX := "res://assets/brand/bq_splash_background.jpg"
const FG_TEX := "res://assets/brand/bq_splash_foreground.png"
## Artwork size of the foreground layer and where the loading bar sits in it.
const ART_SIZE := Vector2(2340.0, 1080.0)
const BAR_RECT := Rect2(700.0, 924.0, 940.0, 18.0)
const MIN_TIME := 1.6

var _bg: TextureRect
var _fg: TextureRect
var _bar: Control
var _elapsed := 0.0
var _shown := 0.0
var _home_requested := false
var _leaving := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var base := ColorRect.new()
	base.color = Color(0.05, 0.2, 0.5)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(base)
	_bg = _layer(BG_TEX, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	_fg = _layer(FG_TEX, TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	# Christmas cap / New Year party hat on the "BQ SQWAD 27" title in the splash picture.
	var seasonal_cap: Control = load("res://scripts/bq_seasonal_cap.gd").new()
	seasonal_cap.set("art_size", ART_SIZE)
	seasonal_cap.set("anchor", Vector2(575, 70))
	seasonal_cap.set("hat_size", 150.0)
	seasonal_cap.set("cover", false)
	_fg.add_child(seasonal_cap)
	_bar = Control.new()
	_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_home_requested = ResourceLoader.load_threaded_request(HOME_SCENE) == OK
	var pre := get_node_or_null("/root/BQPreloader")
	if pre != null and pre.has_method("warm_home"):
		pre.warm_home()   # home page pictures first (decoded in the background behind this bar)
	if pre != null and pre.has_method("warm_mission"):
		pre.call_deferred("warm_mission")

func _layer(path: String, mode: int) -> TextureRect:
	var r := TextureRect.new()
	r.texture = load(path) as Texture2D
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = mode
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

func _home_progress() -> float:
	var pre := get_node_or_null("/root/BQPreloader")
	var pics: float = pre.home_progress() if pre != null and pre.has_method("home_progress") and _elapsed < 12.0 else 1.0
	if not _home_requested:
		return pics
	var p: Array = []
	var st := ResourceLoader.load_threaded_get_status(HOME_SCENE, p)
	if st == ResourceLoader.THREAD_LOAD_LOADED or st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return pics
	return minf(pics, float(p[0]) if not p.is_empty() else 0.0)

func _process(delta: float) -> void:
	_elapsed += delta
	var target := minf(_home_progress(), clampf(_elapsed / MIN_TIME, 0.0, 1.0))
	_shown = move_toward(_shown, target, delta * 2.5)
	_bar.queue_redraw()
	if not _leaving and _shown >= 0.999:
		_leaving = true
		_go_home()

func _go_home() -> void:
	var packed: PackedScene = null
	if _home_requested:
		packed = ResourceLoader.load_threaded_get(HOME_SCENE) as PackedScene
	if packed == null:
		packed = load(HOME_SCENE) as PackedScene
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color(1, 1, 1, 0.0), 0.25)
	await tw.finished
	get_tree().change_scene_to_packed(packed)

## Maps the artwork bar rectangle onto the screen, following the foreground's keep-aspect fit.
func _bar_screen_rect() -> Rect2:
	var s := size
	var k := minf(s.x / ART_SIZE.x, s.y / ART_SIZE.y)
	var off := (s - ART_SIZE * k) * 0.5
	return Rect2(off + BAR_RECT.position * k, BAR_RECT.size * k)

func _draw_bar() -> void:
	var r := _bar_screen_rect()
	var rad := r.size.y * 0.5
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.02, 0.07, 0.22, 0.78)
	track.border_color = Color(0.55, 0.85, 1.0, 0.9)
	track.set_border_width_all(maxi(1, int(r.size.y * 0.12)))
	track.set_corner_radius_all(int(rad))
	_bar.draw_style_box(track, r)
	var fill_w := maxf(r.size.y, r.size.x * _shown)
	var inner := Rect2(r.position + Vector2(2, 2), Vector2(fill_w - 4, r.size.y - 4))
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(1.0, 0.8, 0.25)
	fill.set_corner_radius_all(int(rad))
	fill.shadow_color = Color(0.3, 0.75, 1.0, 0.7)
	fill.shadow_size = int(r.size.y * 0.6)
	_bar.draw_style_box(fill, inner)
	var font := get_theme_default_font()
	var fs := int(maxf(10.0, r.size.y * 0.9))
	var txt := "LOADING  %d%%" % int(round(_shown * 100.0))
	_bar.draw_string(font, Vector2(r.end.x + r.size.y * 0.8, r.position.y + r.size.y * 0.85), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.95))
