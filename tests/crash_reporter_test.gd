extends SceneTree
## Crash & problem reporting: errors are captured, an unexpected close is noticed, and the report email is built.
var fails := 0
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _initialize(): _run.call_deferred()
func _run():
	await process_frame
	var c = root.get_node_or_null("BQCrash")
	_check(c != null, "crash reporter runs from the start")
	if c == null:
		quit(1); return
	var cfg := ConfigFile.new()
	cfg.load(c.SESSION_PATH)
	_check(bool(cfg.get_value("session", "running", false)), "session is marked as running while playing")
	push_error("bq test error 4242")
	await process_frame
	await process_frame
	var found := false
	for e in c.recent_errors:
		if "bq test error 4242" in e: found = true
	_check(found, "errors are captured")
	_check(FileAccess.get_file_as_string(c.ERROR_LOG).contains("bq test error 4242"), "errors are kept in a log file")
	c.crashed_last_time = true
	var report: String = c.build_report("the car flipped")
	_check(report.contains("Game version") and report.contains("Device") and report.contains("closed unexpectedly") and report.contains("the car flipped") and report.contains("4242"), "report has version, device, crash note, what happened and errors")
	var url: String = c.send_report("x")
	_check(url.begins_with("mailto:isaacoshiomole0@gmail.com?subject=") and url.contains("body="), "REPORT opens an email to BQ Sqwad Technologies")
	_check(not c.crashed_last_time, "crash note clears after sending")
	c._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	cfg.load(c.SESSION_PATH)
	_check(not bool(cfg.get_value("session", "running", true)), "leaving the app is not counted as a crash")
	c._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 20: await process_frame
	var btn := current_scene.find_child("ReportProblemButton", true, false)
	_check(btn != null, "Settings has REPORT A PROBLEM")
	print("crash_reporter_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)
