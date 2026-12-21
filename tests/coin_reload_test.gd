extends SceneTree
var failures := 0
func check(ok: bool, what: String) -> void:
	print(('ok    ' if ok else 'FAIL  ') + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var gs = get_root().get_node_or_null('BQGameState')
	gs.bq_coins = 100

	var sc := Node.new()
	sc.name = 'MainScene'
	get_root().add_child(sc)
	current_scene = sc

	var player := preload('res://scripts/player.gd').new()
	player.name = 'Player'
	sc.add_child(player)
	player.health = 40
	player.max_health = 100

	var menu := preload('res://scripts/bq_pause_menu.gd').new()
	sc.add_child(menu)

	# 1. Reload life costs coins based on percentage lost (60% missing -> 30 coins)
	menu.reload_life()
	check(player.health == 100, 'player health fully restored to 100')
	check(gs.bq_coins == 70, '30 BQ coins deducted for life reload (coins left: %d)' % gs.bq_coins)

	# 2. Eat food restores 35% health and costs 10 coins
	player.health = 50
	menu.eat_food()
	check(player.health == 85, 'eating food restored 35 pct health (health: %d)' % player.health)
	check(gs.bq_coins == 60, '10 BQ coins deducted for food (coins left: %d)' % gs.bq_coins)

	# 3. Reload weapon costs 5 coins
	menu.reload_weapon()
	check(gs.bq_coins == 55, '5 BQ coins deducted for weapon reload (coins left: %d)' % gs.bq_coins)

	menu.free()
	player.free()
	sc.free()
	print('COIN RELOAD: %d failure(s)' % failures)
	quit(failures)
