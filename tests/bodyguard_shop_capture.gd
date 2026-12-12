extends SceneTree
## Screenshots of the GUARDS shop in Landly City and Ella's hired detail.
## xvfb-run godot --path . --rendering-driver opengl3 --script res://tests/bodyguard_shop_capture.gd -- /tmp/shop_shots
var out_dir := "/tmp/shop_shots"
var level: Node
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	level = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	_run.call_deferred()
func _shot(n: String) -> void:
	await process_frame
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, n])
func _run() -> void:
	await create_timer(1.5).timeout
	var state := root.get_node("BQGameState")
	state.credits = 1200
	state.bodyguard_count = 0
	state.bodyguard_seconds_left = 0.0
	var player := level.find_child("Player", true, false)
	player.get_node("CharacterSystem").select_character("ella")
	await create_timer(7.5).timeout
	var shop = player.get_node("EllaEntourage/BodyguardShop")
	await _shot("01_hud_guards_button")
	shop.open()
	await _shot("02_shop_open")
	shop.buy_tier("elite_detail")
	await _shot("03_after_purchase")
	shop.close()
	await create_timer(4.0).timeout
	await _shot("04_elite_detail")
	state.credits = 0; state.bodyguard_count = 0; state.bodyguard_seconds_left = 0.0; state.save_profile()
	print("SHOP CAPTURE DONE")
	quit(0)
