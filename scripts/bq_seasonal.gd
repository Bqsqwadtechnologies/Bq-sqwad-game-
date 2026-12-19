extends CanvasLayer
## Seasonal layer for BQ SQWAD 27, using the player's own device clock and time zone.
##  - From 15 December: falling snow and gold stars, plus a short Christmas letter.
##  - The last 20 seconds before the New Year: a 20-to-1 countdown, then a Happy New Year splash.
##  - January and February: New Year confetti and letter. Everything is gone from 1 March.
##  - Any time: a small "new update is out" bar when data/latest_version.json on GitHub names a newer version.
## Nothing here catches taps except the two small buttons on the update bar.

const APP_NAME := "BQ SQWAD 27"
const PACKAGE := "com.bqsqwad.game"
const LATEST_VERSION_URL := "https://raw.githubusercontent.com/Bqsqwadtechnologies/Bq-sqwad-game-/main/data/latest_version.json"
const COUNTDOWN_SECONDS := 20
const SPLASH_SECONDS := 12.0
const LETTER_SECONDS := 16.0
const SAVE_PATH := "user://bq_seasonal.cfg"

enum Phase { NONE, CHRISTMAS, NEW_YEAR }

var phase: int = Phase.NONE
var _root: Control
var _particles: Control
var _flakes: Array[Dictionary] = []
var _countdown_label: Label
var _countdown_caption: Label
var _splash: Control
var _splash_year: Label
var _splash_text: Label
var _letter: PanelContainer
var _letter_title: Label
var _letter_body: Label
var _update_bar: PanelContainer
var _update_label: Label
var _letter_timer := 0.0
var _splash_timer := 0.0
var _splash_done_for := 0
var _clock_accum := 1.0
var _config := ConfigFile.new()


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_config.load(SAVE_PATH)
	_build()
	_refresh_phase()
	if not OS.has_feature("editor") or OS.has_feature("standalone"):
		call_deferred("_check_for_update")


# ---------------------------------------------------------------- clock

## Seconds since 1970 in the player's local time zone.
static func local_unix_time() -> float:
	var bias_minutes := int(Time.get_time_zone_from_system().get("bias", 0))
	return Time.get_unix_time_from_system() + bias_minutes * 60.0


static func local_date() -> Dictionary:
	return Time.get_datetime_dict_from_unix_time(int(local_unix_time()))


static func phase_for(month: int, day: int) -> int:
	if month == 12 and day >= 15:
		return Phase.CHRISTMAS
	if month == 1 or month == 2:
		return Phase.NEW_YEAR
	return Phase.NONE


static func seconds_until_new_year() -> float:
	var now := local_date()
	var target := Time.get_unix_time_from_datetime_dict({
		"year": int(now["year"]) + 1, "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0,
	})
	return float(target) - local_unix_time()


static func christmas_letter() -> String:
	return "On behalf of the %s team, Bq Sqwad Technologies and Bq Sqwad, we wish you a Merry Christmas and a prosperous New Year." % APP_NAME


static func new_year_letter(year: int) -> String:
	return "On behalf of the %s team, Bq Sqwad Technologies and Bq Sqwad as a whole, we wish you a prosperous New Year %d." % [APP_NAME, year]


# ---------------------------------------------------------------- UI

func _ignore(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", maxi(4, size / 10))
	_ignore(l)
	return l


func _build() -> void:
	_root = _ignore(Control.new())
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_particles = _ignore(Control.new())
	_particles.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_particles.draw.connect(_draw_particles)
	_root.add_child(_particles)

	# Countdown
	_countdown_caption = _label(26, Color(1, 1, 1))
	_countdown_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_countdown_caption.anchor_top = 0.22
	_countdown_caption.anchor_bottom = 0.22
	_countdown_caption.offset_left = -400
	_countdown_caption.offset_right = 400
	_countdown_caption.visible = false
	_root.add_child(_countdown_caption)
	_countdown_label = _label(220, Color(1.0, 0.78, 0.1))
	_countdown_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_countdown_label.visible = false
	_root.add_child(_countdown_label)

	# New Year splash
	_splash = _ignore(ColorRect.new())
	(_splash as ColorRect).color = Color(0.16, 0.04, 0.3, 0.82)
	_splash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_splash.visible = false
	_root.add_child(_splash)
	var box := VBoxContainer.new()
	_ignore(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_splash.add_child(box)
	box.add_child(_label(72, Color(1, 1, 1)))
	(box.get_child(0) as Label).text = "HAPPY NEW YEAR"
	_splash_year = _label(180, Color(1.0, 0.78, 0.1))
	box.add_child(_splash_year)
	_splash_text = _label(26, Color(1, 1, 1))
	_splash_text.custom_minimum_size = Vector2(900, 0)
	_splash_text.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_splash_text)

	# Letter card (bottom-left, tap-through, fades on its own)
	_letter = PanelContainer.new()
	_ignore(_letter)
	_letter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_letter.offset_left = 24
	_letter.offset_right = 444
	_letter.offset_top = -210
	_letter.offset_bottom = -24
	_letter.visible = false
	_root.add_child(_letter)
	var lv := VBoxContainer.new()
	_ignore(lv)
	_letter.add_child(lv)
	_letter_title = _label(24, Color(1, 0.9, 0.5))
	_letter_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lv.add_child(_letter_title)
	_letter_body = _label(18, Color(1, 1, 1))
	_letter_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lv.add_child(_letter_body)

	# Update bar (top-centre)
	_update_bar = PanelContainer.new()
	_update_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	_update_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_update_bar.offset_left = -330
	_update_bar.offset_right = 330
	_update_bar.offset_top = 10
	_update_bar.offset_bottom = 66
	_update_bar.add_theme_stylebox_override("panel", _card_style(Color(0.07, 0.09, 0.16, 0.94), Color(0.2, 0.6, 1.0)))
	_update_bar.visible = false
	_root.add_child(_update_bar)
	var row := HBoxContainer.new()
	_ignore(row)
	row.add_theme_constant_override("separation", 12)
	_update_bar.add_child(row)
	_update_label = _label(18, Color(1, 1, 1))
	_update_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_update_label)
	var go := Button.new()
	go.text = "Update now"
	go.pressed.connect(_open_store)
	row.add_child(go)
	var later := Button.new()
	later.text = "Later"
	later.pressed.connect(func() -> void: _update_bar.visible = false)
	row.add_child(later)


func _card_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(16)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	_clock_accum += delta
	if _clock_accum >= 0.25:
		_clock_accum = 0.0
		_tick_clock()
	if _letter.visible:
		_letter_timer -= delta
		if _letter_timer < 1.0:
			_letter.modulate.a = clampf(_letter_timer, 0.0, 1.0)
		if _letter_timer <= 0.0:
			_letter.visible = false
	if _splash.visible:
		_splash_timer -= delta
		_splash.modulate.a = clampf(_splash_timer / 1.5, 0.0, 1.0)
		if _splash_timer <= 0.0:
			_splash.visible = false
	if not _flakes.is_empty():
		_step_particles(delta)
		_particles.queue_redraw()


func _tick_clock() -> void:
	_refresh_phase()
	var now := local_date()
	var left := seconds_until_new_year()
	var secs := int(ceil(left))
	var counting: bool = int(now["month"]) == 12 and int(now["day"]) == 31 and secs >= 1 and secs <= COUNTDOWN_SECONDS
	_countdown_label.visible = counting
	_countdown_caption.visible = counting
	if counting:
		_countdown_label.text = str(secs)
		_countdown_caption.text = "COUNTING DOWN TO %d" % (int(now["year"]) + 1)
		_letter.visible = false
	var year := int(now["year"])
	var is_midnight: bool = int(now["month"]) == 1 and int(now["day"]) == 1 and int(now["hour"]) == 0 and int(now["minute"]) == 0 and int(now["second"]) < 10
	if is_midnight and _splash_done_for != year:
		_splash_done_for = year
		_splash_year.text = str(year)
		_splash_text.text = new_year_letter(year)
		_splash_timer = SPLASH_SECONDS
		_splash.modulate.a = 1.0
		_splash.visible = true
		_remember_letter("newyear", year)


func _refresh_phase() -> void:
	var now := local_date()
	var p := phase_for(int(now["month"]), int(now["day"]))
	if p == phase:
		return
	phase = p
	_reset_particles()
	var year: int = int(now["year"]) + (1 if p == Phase.CHRISTMAS else 0)
	if p == Phase.CHRISTMAS and not _letter_seen("christmas", year):
		_show_letter("MERRY CHRISTMAS", christmas_letter(), Color(0.05, 0.36, 0.22, 0.92), Color(0.85, 0.15, 0.2))
		_remember_letter("christmas", year)
	elif p == Phase.NEW_YEAR and not _letter_seen("newyear", year):
		_show_letter("HAPPY NEW YEAR %d" % year, new_year_letter(year), Color(0.2, 0.05, 0.36, 0.92), Color(1.0, 0.75, 0.1))
		_remember_letter("newyear", year)


func _show_letter(title: String, body: String, bg: Color, border: Color) -> void:
	_letter_title.text = title
	_letter_body.text = body
	_letter.add_theme_stylebox_override("panel", _card_style(bg, border))
	_letter.modulate.a = 1.0
	_letter_timer = LETTER_SECONDS
	_letter.visible = true


func _letter_seen(kind: String, year: int) -> bool:
	return int(_config.get_value("letters", kind, 0)) == year


func _remember_letter(kind: String, year: int) -> void:
	_config.set_value("letters", kind, year)
	_config.save(SAVE_PATH)


# ---------------------------------------------------------------- particles

func _reset_particles() -> void:
	_flakes.clear()
	if phase == Phase.NONE:
		_particles.queue_redraw()
		return
	var count := 46 if phase == Phase.CHRISTMAS else 34
	for i in count:
		_flakes.append(_new_flake(true))


func _new_flake(anywhere: bool) -> Dictionary:
	var vp := _root.get_viewport_rect().size
	var kind := "snow"
	if phase == Phase.CHRISTMAS:
		kind = "star" if randf() < 0.18 else "snow"
	else:
		kind = ["confetti", "confetti", "star", "snow"][randi() % 4]
	var colors := [Color("#F5B700"), Color("#FF4D6D"), Color("#00A6FB"), Color("#7B2CBF"), Color("#38B000")]
	return {
		"pos": Vector2(randf() * vp.x, (randf() * vp.y) if anywhere else -12.0),
		"vel": Vector2(randf_range(-12.0, 12.0), randf_range(28.0, 70.0)),
		"r": randf_range(2.0, 4.5) if kind == "snow" else randf_range(4.0, 7.0),
		"rot": randf() * TAU,
		"spin": randf_range(-1.5, 1.5),
		"kind": kind,
		"color": Color(1, 1, 1, 0.8) if kind == "snow" else (Color(1.0, 0.82, 0.3, 0.75) if kind == "star" else colors[randi() % colors.size()]),
	}


func _step_particles(delta: float) -> void:
	var vp := _root.get_viewport_rect().size
	for i in _flakes.size():
		var f: Dictionary = _flakes[i]
		var pos: Vector2 = f["pos"]
		pos += (f["vel"] as Vector2) * delta
		pos.x += sin(pos.y * 0.02 + float(i)) * 0.4
		f["pos"] = pos
		f["rot"] = float(f["rot"]) + float(f["spin"]) * delta
		if pos.y > vp.y + 14.0 or pos.x < -20.0 or pos.x > vp.x + 20.0:
			_flakes[i] = _new_flake(false)


func _draw_particles() -> void:
	for f in _flakes:
		var pos: Vector2 = f["pos"]
		var r: float = f["r"]
		var c: Color = f["color"]
		match String(f["kind"]):
			"snow":
				_particles.draw_circle(pos, r, c)
			"confetti":
				_particles.draw_set_transform(pos, float(f["rot"]), Vector2.ONE)
				_particles.draw_rect(Rect2(-r * 0.5, -r * 0.25, r, r * 0.5), c)
				_particles.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			_:
				var pts := PackedVector2Array()
				for k in 10:
					var a := float(f["rot"]) + k * PI / 5.0
					var rr := r if k % 2 == 0 else r * 0.45
					pts.append(pos + Vector2(cos(a), sin(a)) * rr)
				_particles.draw_colored_polygon(pts, c)


# ---------------------------------------------------------------- updates

func _check_for_update() -> void:
	var http := HTTPRequest.new()
	http.timeout = 15.0
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			return
		var data: Variant = JSON.parse_string(body.get_string_from_utf8())
		if typeof(data) != TYPE_DICTIONARY:
			return
		var latest := String((data as Dictionary).get("version_name", ""))
		var installed := String(ProjectSettings.get_setting("application/config/version", "0"))
		if latest != "" and is_newer(latest, installed):
			_update_label.text = "A new update of %s is out (v%s)." % [APP_NAME, latest]
			_update_bar.visible = true
	)
	if http.request(LATEST_VERSION_URL) != OK:
		http.queue_free()


## True when version a (e.g. "1.2.0") is higher than version b.
static func is_newer(a: String, b: String) -> bool:
	var pa := a.strip_edges().split(".")
	var pb := b.strip_edges().split(".")
	for i in maxi(pa.size(), pb.size()):
		var x := int(pa[i]) if i < pa.size() else 0
		var y := int(pb[i]) if i < pb.size() else 0
		if x != y:
			return x > y
	return false


func _open_store() -> void:
	_update_bar.visible = false
	if OS.get_name() == "Android":
		if OS.shell_open("market://details?id=" + PACKAGE) == OK:
			return
	OS.shell_open("https://play.google.com/store/apps/details?id=" + PACKAGE)
