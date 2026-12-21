extends SceneTree
# Headless check of the GUARDS shop: Ella arrives without guards when none are hired, a purchase with too
# few credits is refused, a paid contract takes the credits and brings the guards in on foot, upgrading
# to the elite detail adds guards and time, the contract clock ends the detail, and the shop is only
# there for Ella.

var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var state := root.get_node("BQGameState")
	state.credits = 100
	state.bodyguard_count = 0
	state.bodyguard_seconds_left = 0.0
	var world := Node3D.new()
	world.name = "World"
	root.add_child(world)
	current_scene = world
	var city := Node3D.new()
	city.name = "LandlyCity"
	world.add_child(city)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120, 1, 120)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	player.name = "Player"
	world.add_child(player)
	await process_frame
	var cs := player.get_node("CharacterSystem")
	var ent := player.get_node("EllaEntourage")
	cs.select_character("ella")
	await create_timer(7.0).timeout
	_check(player.is_physics_processing(), "Ella lands and has control")
	_check(ent.guards.is_empty(), "no guards arrive when none are hired")
	var shop = ent.get_node_or_null("BodyguardShop")
	_check(shop != null and shop.visible, "GUARDS shop is available for Ella in the city")
	if shop == null:
		_finish(); return
	_check(shop.open_button.visible and shop.open_button.text == "GUARDS", "GUARDS button shown")
	shop.open_button.pressed.emit()
	_check(shop.is_open(), "tapping GUARDS opens the shop")
	_check(shop.buy_buttons.size() == 4, "four contracts listed")

	# Not enough credits
	var ok: bool = shop.buy_tier("close_protection")
	_check(not ok, "purchase refused with 100 credits (needs 260)")
	_check(state.credits == 100, "credits untouched after a refused purchase")
	_check(shop.message_label.text.contains("160"), "shop says how many credits are missing (%s)" % shop.message_label.text)
	_check(ent.guards.is_empty(), "still no guards")

	# Paid purchase via the button
	state.add_credits(1000)
	(shop.buy_buttons["close_protection"] as Button).pressed.emit()
	await process_frame
	_check(state.credits == 840, "close protection costs 260 (credits now %d)" % state.credits)
	_check(state.get_bodyguard_count() == 2, "contract: 2 guards")
	_check(absf(state.bodyguard_seconds_left - 900.0) < 1.0, "contract: 15 minutes")
	_check(ent.guards.size() == 2, "two guards spawn after hiring")
	var far := 0.0
	for g in ent.guards:
		far = maxf(far, g.global_position.distance_to(player.global_position))
	_check(far > 6.0, "new guards start away from her and jog in (%.1f m)" % far)
	await create_timer(3.0).timeout
	for g in ent.guards:
		_check(g.global_position.distance_to(player.global_position) < 4.0, "hired guard reached her")
	_check(shop.open_button.text == "GUARDS 2", "button shows guard count")

	# Upgrade to the elite detail
	shop.buy_tier("elite_detail")
	await process_frame
	_check(state.credits == 240, "elite detail costs 600 (credits now %d)" % state.credits)
	_check(ent.guards.size() == 6, "elite detail ADDS four guards to the two (6)")
	_check(state.bodyguard_seconds_left > 2000.0, "time adds up across contracts (%.0f s)" % state.bodyguard_seconds_left)
	await create_timer(3.0).timeout
	var near := 0
	for g in ent.guards:
		if g.global_position.distance_to(player.global_position) < 4.5:
			near += 1
	_check(near == 6, "all six guards in formation (%d)" % near)

	# Save keeps the contract
	state.save_profile()
	var f := FileAccess.open(state.SAVE_PATH, FileAccess.READ)
	var saved = JSON.parse_string(f.get_as_text()); f.close()
	_check(int(saved.get("bodyguard_count", 0)) == 6, "stacked contract saved to the profile")

	# The clock runs out
	var t0: float = state.bodyguard_seconds_left
	await create_timer(1.0).timeout
	_check(state.bodyguard_seconds_left < t0, "contract time runs while guards are deployed")
	state.consume_bodyguard_time(99999.0)
	await process_frame
	_check(ent.guards.is_empty(), "guards stand down when the contract ends")
	_check(shop.open_button.text == "GUARDS", "button resets after the contract ends")
	shop.close()
	_check(not shop.is_open(), "CLOSE closes the shop")

	# Other heroes don't get the shop
	cs.select_character("star")
	await process_frame
	_check(not shop.visible, "shop hidden for other heroes")
	state.bodyguard_count = 0
	state.bodyguard_seconds_left = 0.0
	state.credits = 0
	state.save_profile()
	_finish()

func _finish() -> void:
	print("BODYGUARD SHOP TEST: %d failures" % failures.size())
	for f in failures:
		print("  - " + f)
	quit(1 if failures.size() > 0 else 0)
