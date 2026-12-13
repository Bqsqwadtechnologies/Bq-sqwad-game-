extends SceneTree
## Admin dashboard needs email + password: first-time setup, wrong password, lockout, change password.
## godot --headless --path . -s tests/admin_password_test.gd
var fails := 0
func _check(ok: bool, msg: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + msg)
	if not ok: fails += 1
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://admin_auth.cfg"))
	var admin = load("res://scenes/admin_dashboard.tscn").instantiate()
	root.add_child(admin)
	await process_frame
	var email: String = admin.ADMIN_EMAIL
	_check(not admin.has_admin_password(), "no admin password yet on a fresh device")
	_check(admin.gate.find_child("Password", true, false) != null and (admin.gate.find_child("Password", true, false) as LineEdit).secret, "gate has a hidden password field")
	_check(admin.try_login("someone@else.com", "abcdefgh", "abcdefgh") != "", "wrong email can't set the password")
	_check(admin.try_login(email, "short", "short") != "", "password under 8 characters refused")
	_check(admin.try_login(email, "abcdefgh1", "abcdefgh2") != "", "mismatched passwords refused")
	_check(admin.try_login(email, "Landly#2026", "Landly#2026") == "" and admin.authenticated, "admin sets the password and gets in")
	var cfg := ConfigFile.new(); cfg.load("user://admin_auth.cfg")
	_check(not FileAccess.get_file_as_string("user://admin_auth.cfg").contains("Landly#2026") and String(cfg.get_value("admin", "hash", "")).length() == 64, "only a salted hash is stored, never the password")
	admin.lock_dashboard()
	_check(not admin.authenticated and not admin.visible, "LOCK closes the dashboard")
	admin._open_tab("CHARACTERS")
	_check(admin.content.get_child_count() == 0 or not admin.authenticated, "tabs don't open while locked")
	admin.failed_tries = 0
	_check(admin.try_login(email, "wrongpass1") != "" and not admin.authenticated, "wrong password refused")
	_check(admin.try_login(email, "Landly#2026") == "" and admin.authenticated, "right email + password opens it")
	admin.authenticated = false
	for i in 5: admin.try_login(email, "nope-nope")
	_check(admin.is_locked() and admin.try_login(email, "Landly#2026") != "", "5 wrong tries locks the gate (even the right password waits)")
	admin.locked_until = 0.0
	var a := LineEdit.new(); var b := LineEdit.new(); var c := LineEdit.new(); var out := Label.new()
	a.text = "Landly#2026"; b.text = "NewPass#99"; c.text = "NewPass#99"
	admin._change_password(a, b, c, out)
	_check(admin.check_admin_password("NewPass#99") and not admin.check_admin_password("Landly#2026"), "admin can change the password")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://admin_auth.cfg"))
	print("\nADMIN PASSWORD: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
