extends SceneTree
# Headless check of the homepage flow: bold theme, mission photos, character select
# (EP and Ziking selectable), and DEPLOY MISSION loading the city with the chosen hero.

var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	root.get_node("BQGameState").set_active_character("ziking")  # start from a known hero
	# EP is a paid hero now (7500 credits): this profile owns him, like a player who bought him
	var gs0 = root.get_node("BQGameState")
	if not ("ep" in gs0.unlocked_heroes):
		gs0.unlocked_heroes.append("ep")
	change_scene_to_file("res://scenes/home_page.tscn")
	await _frames(6)
	var home := current_scene
	_check(home != null and home is BQHomePage, "homepage is the first scene")
	if home == null:
		_finish(); return
	_check(home.theme != null and home.theme.default_font is FontVariation and (home.theme.default_font as FontVariation).variation_embolden > 0.5, "homepage text is bold")
	_check(home.get_node_or_null("ProfileHUD") == null, "in-game HUD is not drawn over the homepage")
	_check(home.mission_image != null and home.mission_image.texture != null, "active mission shows a photo")
	for i in 6:
		home._on_mission_picked(i)
		_check(home.mission_image.texture != null and home.mission_image.texture.resource_path == home.MISSION_IMAGES[i], "mission %d shows its own photo" % (i + 1))
	home._on_mission_picked(0)
	_check(home.hero_photo.texture != null, "active hero card shows a photo")

	home._open_character_modal()
	await _frames(2)
	_check(home.character_modal.visible, "character select opens")
	var ep_btn := home.character_grid.find_child("Select_ep", true, false) as Button
	_check(ep_btn != null and not ep_btn.disabled, "EP can be selected")
	var star_btn := home.character_grid.find_child("Select_star", true, false) as Button
	_check(star_btn != null and not star_btn.disabled, "Star can be selected")
	var ella_btn := home.character_grid.find_child("Select_ella", true, false) as Button
	_check(ella_btn != null and not ella_btn.disabled, "Ella can be selected (activated)")
	if ep_btn != null:
		ep_btn.pressed.emit()
	await _frames(2)
	var state := root.get_node("BQGameState")
	_check(String(state.active_character_id) == "ep", "picking EP makes him the active hero")
	_check(home.hero_name_label.text == "EP", "hero card now shows EP")

	home._on_deploy_pressed()
	await _frames(3)
	_check(root.get_node_or_null("BQLoadingRing") != null, "DEPLOY shows the loading circle")
	# the mission finishes loading in the background behind the loading circle
	var waited := 0
	while waited < 3000 and (current_scene == home or current_scene == null):
		await process_frame
		waited += 1
	await _frames(30)
	var main := current_scene
	_check(main != null and main != home and main.get_node_or_null("Player") != null, "DEPLOY MISSION loads the city level")
	if main == null or main.get_node_or_null("Player") == null:
		_finish(); return
	var player := main.get_node("Player")
	var cs := player.get_node("CharacterSystem")
	_check(String(cs.active_character_id) == "ep", "player deploys as EP (got %s, state %s)" % [cs.active_character_id, root.get_node("BQGameState").active_character_id])
	await _frames(30)
	var pres := player.get_node_or_null("CharacterPresentation")
	_check(pres != null and pres.imported_model != null, "EP's 3D model is loaded in the city")
	var ms := main.get_node_or_null("MissionSystem")
	_check(ms != null and ms.active_mission, "mission 1 is running")
	_check(main.get_node_or_null("ProfileHUD") != null, "in-game HUD shows during the mission")
	for i in 240:
		await physics_frame
	_check(is_instance_valid(player) and player.is_inside_tree(), "game keeps running for 4 seconds")
	_finish()

func _finish() -> void:
	print("RESULT: %d failure(s)" % failures.size())
	for f in failures:
		print("  - " + f)
	quit(1 if failures.size() > 0 else 0)
