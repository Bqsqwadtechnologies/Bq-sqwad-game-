extends SceneTree
## Deadliness ladder (Goodshina 1.5x Ziking, EP 2x Goodshina, Star 4x EP, Ella 2x Star), real bullets that
## spare teammates, and the wallet hidden during a game.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void: _run.call_deferred()
func _avg(h: String) -> float:
	var s := 0.0
	var items: Array = BQArsenalCatalog.for_hero(h)
	for i in items: s += float(BQHeroPower.weapon_damage(i))
	return s / items.size()
func _run() -> void:
	var z := _avg("ziking")
	check(absf(_avg("goodshina") / z - 1.5) < 0.05, "Goodshina's weapons are 1.5x as deadly as Ziking's (%.2f)" % (_avg("goodshina") / z))
	check(absf(_avg("ep") / _avg("goodshina") - 2.0) < 0.05, "EP's are 2x Goodshina's (%.2f)" % (_avg("ep") / _avg("goodshina")))
	check(absf(_avg("star") / _avg("ep") - 4.0) < 0.1, "Star's are 4x EP's (%.2f)" % (_avg("star") / _avg("ep")))
	check(absf(_avg("ella") / _avg("star") - 2.0) < 0.05, "Ella's are 2x Star's (%.2f)" % (_avg("ella") / _avg("star")))
	change_scene_to_file("res://scenes/main.tscn")
	for i in 60: await process_frame
	var w = root.get_node("BQWallet")
	check(not w._bar.visible, "BQ COIN / BQ CREDITS are not shown during a game")
	var player: CharacterBody3D = current_scene.get_node("Player")
	# a gang member, a bodyguard-like teammate and a second gang member in a line
	var e1 = load("res://scenes/enemy_prototype.tscn").instantiate()
	var e2 = load("res://scenes/enemy_prototype.tscn").instantiate()
	current_scene.add_child(e1); current_scene.add_child(e2)
	var mate := Node3D.new(); mate.set_script(load("res://tests/fixtures/team_dummy.gd")); mate.add_to_group("bq_teammates")
	current_scene.add_child(mate)
	var base := player.global_position + Vector3(0, 0, 40)
	e1.global_position = base
	mate.global_position = base + Vector3(0, 0, 4)
	e2.global_position = base + Vector3(0, 0, 8)
	await process_frame
	check(not BQTeams.can_hurt(player, mate), "the hero cannot hurt a teammate")
	check(BQTeams.can_hurt(e1, mate), "a gang member can hurt the hero's teammate")
	check(not BQTeams.can_hurt(e1, e2), "gang members cannot hurt each other")
	var from: Vector3 = e1.global_position + Vector3.UP * 0.5 + Vector3(0, 0, 0.6)   # gun at chest height (enemy origin is mid-body)
	var hit := BQTeams.bullet(e1, from, e2.global_position + Vector3.UP)
	check(hit == mate, "an enemy bullet hits the teammate standing in the line of fire (got %s)" % [hit])
	var hit2 := BQTeams.bullet(player, e2.global_position + Vector3(0, 1.3, -0.6), e1.global_position + Vector3.UP)
	check(hit2 == mate or hit2 == e1, "bullets reach a body in their path")
	var hit3 := BQTeams.bullet(mate, mate.global_position + Vector3(0, 1.3, 0.5), e2.global_position + Vector3.UP)
	check(hit3 == e2, "a teammate's bullet hits the enemy")
	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
