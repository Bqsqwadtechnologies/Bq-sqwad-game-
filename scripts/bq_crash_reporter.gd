extends Node
## Crash & problem reporting (Phase 3).
## - Keeps the last 60 engine/script errors in memory and in user://bq_errors.log.
## - Notices when the game closed unexpectedly last time (crash or force-stop while playing) and, on
##   the next launch, offers to send a report.
## - REPORT A PROBLEM (Settings) opens an email to BQ Sqwad Technologies with the device details and the
##   recent errors filled in, and copies the same report to the clipboard.
## Nothing is sent without the player pressing SEND.

const SUPPORT_EMAIL := "isaacoshiomole0@gmail.com"
const SESSION_PATH := "user://bq_session.cfg"
const ERROR_LOG := "user://bq_errors.log"
const MAX_LINES := 60

var crashed_last_time := false
var last_crash_scene := ""
var recent_errors: PackedStringArray = []
var _mutex := Mutex.new()
var _logger: Object
var _prompt: CanvasLayer

class BQErrorLogger extends Logger:
	var owner_ref: WeakRef
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		var o = owner_ref.get_ref() if owner_ref != null else null
		if o == null:
			return
		var kind: String = ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"][clampi(error_type, 0, 3)]
		if error_type == 1:
			return   # warnings are noise for players' reports
		var text := rationale if not rationale.is_empty() else code
		o.record("%s: %s (%s:%d %s)" % [kind, text, file.get_file(), line, function])
	func _log_message(_message: String, _error: bool) -> void:
		pass

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var cfg := ConfigFile.new()
	cfg.load(SESSION_PATH)
	crashed_last_time = bool(cfg.get_value("session", "running", false))
	last_crash_scene = String(cfg.get_value("session", "scene", ""))
	_mark_running(true)
	if FileAccess.file_exists(ERROR_LOG):
		var old := FileAccess.get_file_as_string(ERROR_LOG).split("\n", false)
		recent_errors = old.slice(maxi(0, old.size() - MAX_LINES))
	var lg := BQErrorLogger.new()
	lg.owner_ref = weakref(self)
	OS.add_logger(lg)
	_logger = lg
	if crashed_last_time and DisplayServer.get_name() != "headless":
		get_tree().create_timer(4.0).timeout.connect(show_crash_prompt)

func _exit_tree() -> void:
	if _logger != null:
		OS.remove_logger(_logger)
		_logger = null
	_mark_running(false)

## Called from any thread by the logger.
func record(line: String) -> void:
	var stamp := Time.get_datetime_string_from_system(true)
	_mutex.lock()
	recent_errors.append("%s %s" % [stamp, line])
	if recent_errors.size() > MAX_LINES:
		recent_errors = recent_errors.slice(recent_errors.size() - MAX_LINES)
	_mutex.unlock()
	call_deferred("_flush")

func _flush() -> void:
	_mutex.lock()
	var text := "\n".join(recent_errors)
	_mutex.unlock()
	var f := FileAccess.open(ERROR_LOG, FileAccess.WRITE)
	if f != null:
		f.store_string(text + "\n")
		f.close()

func _mark_running(running: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SESSION_PATH)
	cfg.set_value("session", "running", running)
	var scene := get_tree().current_scene if is_inside_tree() else null
	if scene != null:
		cfg.set_value("session", "scene", scene.scene_file_path.get_file())
	cfg.save(SESSION_PATH)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			_mark_running(false)   # the phone closing a backgrounded game is not a crash
		NOTIFICATION_APPLICATION_RESUMED:
			_mark_running(true)

func game_version() -> String:
	return String(ProjectSettings.get_setting("application/config/version", "1.0.0"))

## The text of a problem report: device, game version, what happened and the recent errors.
func build_report(note := "") -> String:
	var lines := PackedStringArray()
	lines.append("BQ SQWAD 27 — problem report")
	lines.append("Game version: %s" % game_version())
	lines.append("Device: %s  |  %s %s" % [OS.get_model_name(), OS.get_name(), OS.get_version()])
	lines.append("Screen: %s  |  Renderer: %s" % [str(DisplayServer.screen_get_size()), RenderingServer.get_video_adapter_name()])
	lines.append("Memory used: %d MB" % int(OS.get_static_memory_usage() / 1048576))
	var scene := get_tree().current_scene
	lines.append("Screen in game: %s" % (scene.scene_file_path.get_file() if scene != null else "?"))
	if crashed_last_time:
		lines.append("The game closed unexpectedly last time (on %s)." % (last_crash_scene if last_crash_scene != "" else "unknown screen"))
	if not note.is_empty():
		lines.append("")
		lines.append("What happened: " + note)
	lines.append("")
	lines.append("Recent errors (%d):" % recent_errors.size())
	_mutex.lock()
	var errs := recent_errors.slice(maxi(0, recent_errors.size() - 25))
	_mutex.unlock()
	for e in errs:
		lines.append(e)
	return "\n".join(lines)

## Opens the player's email app with the report filled in (and copies it to the clipboard).
func send_report(note := "") -> String:
	var report := build_report(note)
	DisplayServer.clipboard_set(report)
	var url := "mailto:%s?subject=%s&body=%s" % [SUPPORT_EMAIL, "BQ SQWAD 27 problem report".uri_encode(), report.left(1800).uri_encode()]
	if DisplayServer.get_name() != "headless":
		OS.shell_open(url)
	crashed_last_time = false
	return url

func show_crash_prompt() -> void:
	if _prompt != null or not crashed_last_time:
		return
	_prompt = CanvasLayer.new()
	_prompt.layer = 90
	_prompt.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_prompt)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.05, 0.11, 0.96)
	sb.border_color = Color(1.0, 0.8, 0.28)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18; sb.content_margin_right = 18; sb.content_margin_top = 14; sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(420, 0)
	panel.position = Vector2(-210, -90)
	_prompt.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var t := Label.new()
	t.text = "SORRY ABOUT THAT"
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", Color(1.0, 0.8, 0.28))
	col.add_child(t)
	var b := Label.new()
	b.text = "BQ SQWAD 27 closed unexpectedly last time. Send us a short report so we can fix it?"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(b)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var no := Button.new()
	no.text = "NOT NOW"
	no.custom_minimum_size = Vector2(110, 42)
	no.pressed.connect(_close_prompt)
	row.add_child(no)
	var yes := Button.new()
	yes.text = "SEND REPORT"
	yes.custom_minimum_size = Vector2(140, 42)
	yes.pressed.connect(func():
		send_report()
		_close_prompt())
	row.add_child(yes)

func _close_prompt() -> void:
	crashed_last_time = false
	if _prompt != null:
		_prompt.queue_free()
		_prompt = null
