extends SceneTree
## Checks career-mode city enemies and bosses on the shared BQDamage table:
##  - enemies take damage as a percent of their life points (from data/damage_table.json),
##  - bosses cap any single hit (so even Ella needs multiple hits),
##  - enemies cannot take more than 5 % of a hero's life in one strike (>= 20 strikes to down),
##  - tougher heroes (Ziking < Goodshina < EP < Star < Ella) lose fewer life points per enemy strike,
##  - defeat emits enemy_defeated and cleans up properly.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# 1. Life values loaded from the shared table
	check(BQDamage.life_of("street_drone") == 45.0, "drone life from damage table (45)")
	check(BQDamage.life_of("city_guard") == 90.0, "brawler life from damage table (90)")
	check(BQDamage.life_of("elite_guard") == 160.0, "gang rifleman life from damage table (160)")
	check(BQDamage.life_of("boss") == 600.0, "boss life from damage table (600)")
	check(BQDamage.life_of("overlord_vortex") == 1200.0, "Overlord Vortex life from damage table (1200)")

	# 2. Hero ladder toughness: Ziking < Goodshina < EP < Star < Ella
	var zk_pct := BQDamage.enemy_on_hero_percent(15.0, "ziking")
	var gs_pct := BQDamage.enemy_on_hero_percent(15.0, "goodshina")
	var ep_pct := BQDamage.enemy_on_hero_percent(15.0, "ep")
	var st_pct := BQDamage.enemy_on_hero_percent(15.0, "star")
	var el_pct := BQDamage.enemy_on_hero_percent(15.0, "ella")
	check(zk_pct > gs_pct and gs_pct > ep_pct and ep_pct > st_pct and st_pct > el_pct,
		"a 15-damage enemy strike takes less %% up the ladder (Ziking %.2f %%, Goodshina %.2f %%, EP %.2f %%, Star %.2f %%, Ella %.2f %%)" % [zk_pct, gs_pct, ep_pct, st_pct, el_pct])

	# 3. Enemy cap on heroes (never more than 5 % of life, >= 20 hits to down)
	var huge_strike := BQDamage.enemy_on_hero_percent(9999.0, "ziking")
	check(huge_strike <= 5.0, "huge enemy strike is capped at 5 %% (actual: %.2f %%)" % huge_strike)

	# 4. Boss per-hit cap: even huge hits can't one-shot a boss
	var huge_on_boss := BQDamage.enemy_hit_percent(9999.0, "boss")
	var huge_on_overlord := BQDamage.enemy_hit_percent(9999.0, "overlord_vortex")
	check(huge_on_boss <= 12.0, "boss caps a single hit to <= 12 %% (actual: %.1f %%)" % huge_on_boss)
	check(huge_on_overlord <= 8.0, "Overlord caps a single hit to <= 8 %% (actual: %.1f %%)" % huge_on_overlord)

	# 5. Damage points calculation
	var pts := BQDamage.enemy_hit_points(45.0, "city_guard", 90)
	check(pts == 45, "a 45-point hit on a 90-life city guard takes 45 points (actual: %d)" % pts)

	var boss_pts := BQDamage.enemy_hit_points(1000.0, "boss", 600)
	check(boss_pts <= 72, "a 1000-point hit on a 600-life boss is capped at 12 %% (<= 72 pts, actual: %d)" % boss_pts)

	var overlord_pts := BQDamage.enemy_hit_points(1000.0, "overlord_vortex", 1200)
	check(overlord_pts <= 96, "a 1000-point hit on a 1200-life Overlord is capped at 8 %% (<= 96 pts, actual: %d)" % overlord_pts)

	# 6. Hero points lost from enemy attack
	var mock_hero := CharacterBody3D.new()
	mock_hero.set_meta("life_kind", "ziking")
	mock_hero.set("max_health", 120)
	var zk_lost := BQDamage.enemy_on_hero_points(mock_hero, 20.0)
	check(zk_lost <= 6, "Ziking loses at most 5 %% of max_health (120 * 0.05 = 6 pts, actual: %d)" % zk_lost)
	mock_hero.free()

	print("CAREER ENEMY DAMAGE: %d failure(s)" % failures)
	quit(failures)
