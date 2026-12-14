extends SceneTree
## BQ COIN (gold) + BQ CREDITS (blue): two currencies, big counters, screen-wide splash on gains.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gs = root.get_node("BQGameState")
	var w = root.get_node_or_null("BQWallet")
	check(w != null, "BQWallet autoload exists")
	check(gs.has_signal("coins_changed") and "bq_coins" in gs, "BQ COIN is its own currency")
	change_scene_to_file("res://scenes/home_page.tscn")
	for i in 20: await process_frame
	var home = current_scene
	var cl: Label = home.find_child("CoinsLabel", true, false)
	var crl: Label = home.find_child("CreditsLabel", true, false)
	check(cl != null and "BQ COIN" in cl.text, "home page shows a BQ COIN counter")
	check(crl != null and "BQ CREDITS" in crl.text, "home page shows a BQ CREDITS counter")
	var col: Color = crl.get_theme_color("font_color")
	check(col.b > col.r and col.b > 0.8, "BQ CREDITS text is blue")
	var ccol: Color = cl.get_theme_color("font_color")
	check(ccol.r > ccol.b and ccol.r > 0.9, "BQ COIN text is gold")
	check(cl.get_theme_font_size("font_size") >= 20 and crl.get_theme_font_size("font_size") >= 20, "counters are big (>= 20 px)")
	var c0: int = gs.bq_coins
	var b0: int = w.bursts_played
	gs.add_coins(50)
	await process_frame
	check(gs.bq_coins == c0 + 50, "add_coins adds BQ COIN")
	check(w.bursts_played == b0 + 1, "coin gain splashes")
	var fx: Control = w.get_node("WalletFX")
	check(fx.get_child_count() >= 18, "splash scatters many icons (%d)" % fx.get_child_count())
	var vs: Vector2 = fx.get_viewport_rect().size
	for i in 25: await process_frame
	var minx := 1e9; var maxx := -1e9; var miny := 1e9; var maxy := -1e9
	for c in fx.get_children():
		if c is BQWalletIcon:
			minx = minf(minx, c.position.x); maxx = maxf(maxx, c.position.x)
			miny = minf(miny, c.position.y); maxy = maxf(maxy, c.position.y)
	check(maxx - minx > vs.x * 0.45 and maxy - miny > vs.y * 0.35, "icons spread across the whole screen")
	gs.add_credits(30)
	await process_frame
	check(w.bursts_played == b0 + 2, "credit gain splashes too")
	check(gs.spend_coins(10) and w.bursts_played == b0 + 2, "spending does not splash")
	await create_timer(3.5).timeout
	check(fx.get_child_count() == 0, "splash cleans itself up")
	print("BQ WALLET: %d failure(s)" % failures)
	quit(failures)
