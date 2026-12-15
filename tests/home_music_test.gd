extends SceneTree
## Home song: plays on the home page only, stops the moment a mission starts loading,
## loading circle appears, volume + on/off work and are saved.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var hm = root.get_node_or_null("BQHomeMusic")
	check(hm != null, "BQHomeMusic autoload exists")
	check(FileAccess.file_exists("res://assets/audio/home_music/playlist.json"), "bundled playlist.json exists")
	# fake one downloaded song in the phone cache to exercise playback
	DirAccess.make_dir_recursive_absolute("user://home_music")
	var src := FileAccess.get_file_as_bytes("res://tests/fixtures/tone.ogg")
	var f := FileAccess.open("user://home_music/test_song.ogg", FileAccess.WRITE); f.store_buffer(src); f.close()
	var pl := FileAccess.open("user://home_music/playlist.json", FileAccess.WRITE)
	pl.store_string(JSON.stringify({"version": 1, "tracks": [{"file": "test_song.ogg", "title": "Test Song", "sha": "x"}]})); pl.close()
	hm._build_playlist()
	check(hm.has_song() and hm.current_title() == "Test Song", "cached song is in the playlist")
	hm.set_enabled(true); hm.set_volume(0.8)
	change_scene_to_file("res://scenes/home_page.tscn")
	for i in 150: await process_frame
	check(hm.player.playing, "song plays on the home page")
	var btn: Button = current_scene.find_child("HomeMusicButton", true, false)
	check(btn != null, "home page has a speaker button")
	btn.pressed.emit()
	await create_timer(1.0).timeout
	check(not hm.enabled and not hm.player.playing, "speaker button turns the song off")
	btn.pressed.emit()
	for i in 60: await process_frame
	check(hm.enabled and hm.player.playing, "speaker button turns it back on")
	hm.set_volume(0.3)
	var cfg := ConfigFile.new(); cfg.load("user://bq_sqwad_settings.cfg")
	check(absf(float(cfg.get_value("audio", "home_music_volume", -1)) - 0.3) < 0.01, "volume is saved")
	hm.set_volume(0.8)
	# DEPLOY
	current_scene._start_game()
	for i in 3: await process_frame
	check(root.get_node_or_null("BQLoadingRing") != null, "loading circle appears immediately")
	await create_timer(0.8).timeout
	check(not hm.player.playing or current_scene.scene_file_path == "res://scenes/main.tscn", "song stopped as soon as loading started")
	var t := 0
	while t < 2400 and (current_scene == null or current_scene.scene_file_path != "res://scenes/main.tscn"):
		await process_frame; t += 1
	check(current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn", "mission loaded")
	for i in 200: await process_frame
	check(not hm.player.playing, "song never plays inside the mission")
	check(root.get_node_or_null("BQLoadingRing") == null, "loading circle fades away in the mission")
	DirAccess.remove_absolute("user://home_music/test_song.ogg")
	DirAccess.remove_absolute("user://home_music/playlist.json")
	print("home_music_test: %d failures" % failures)
	quit(1 if failures > 0 else 0)
