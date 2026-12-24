extends SceneTree
## Tier PARTS + harder tiers + recap stats + tier guide (owner brief 24 Dec 2026).
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

class FakeMission extends Node:
	var state := "fight"
	var match_seconds := 600.0
	var t := 0.0
	var pts := 0
	var said := []
	func elapsed() -> float: return t
	func _add_points(p: int) -> void: pts += p
	func _say(s: String) -> void: said.append(s)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var cfg := get_root().get_node("BQLiveConfig")
	# ---- harder: every tier at least the hard floor, and each tier tougher than the one below
	var prev_h := 0.0
	var prev_d := 0.0
	var mono := true
	for t in range(50, 34, -1):
		var h := float(cfg.tier50_value("enemy_health", 0) if t == 50 else (cfg.tier49_value("enemy_health", 0) if t == 49 else cfg.tier_value(t, "tier_health", 0)))
		var d := float(cfg.tier50_value("enemy_damage", 0) if t == 50 else (cfg.tier49_value("enemy_damage", 0) if t == 49 else cfg.tier_value(t, "tier_damage", 0)))
		if h < BQTierParts.hard_health(t) - 0.001 or d < BQTierParts.hard_damage(t) - 0.001 or h <= prev_h or d <= prev_d:
			mono = false
			print("   tier %d health %.2f damage %.2f" % [t, h, d])
		prev_h = h
		prev_d = d
	check(mono, "every tier 50->35 is at the hard floor or above, and tougher than the tier below")
	check(float(cfg.tier_value(48, "tier_health", 0)) > float(cfg.tier49_value("enemy_health", 0)), "Tier 48 no longer as soft as Tier 49")
	check(float(cfg.tier_value(35, "tier_health", 0)) >= 11.4, "Tier 35 finale enemies at least x11.4 life")
	# ---- parts: counts vary 2..6 and grow toward the top
	var counts := {}
	for t in range(50, 34, -1):
		counts[BQTierParts.part_count(t)] = true
	check(counts.has(2) and counts.has(3) and counts.has(4) and counts.has(5) and counts.has(6), "tiers have 2, 3, 4, 5 and 6 parts")
	check(BQTierParts.part_count(35) == 6 and BQTierParts.part_count(50) == 2, "finale 6 parts, Tier 50 2 parts")
	# ---- a running match switches parts and toughens live enemies
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var m := FakeMission.new(); root.add_child(m)
	var parts := BQTierParts.new(); root.add_child(parts)
	parts.setup(42, m)
	check(parts.count == 4 and parts.part == 0, "Tier 42 starts at PART 1 of 4")
	var base_h := float(cfg.tier_value(42, "tier_health", 0))
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.set("enemy_type", "city_guard")
	e.set_meta("tier_health", base_h)
	e.set_meta("tier_damage", float(cfg.tier_value(42, "tier_damage", 0)))
	root.add_child(e)
	await process_frame
	var dmg0 := int(e.get("damage"))
	m.t = 151.0
	parts.step()
	check(parts.part == 1 and m.pts == 50, "after a quarter of the match: PART 2, +50 survive points")
	check(float(e.get_meta("tier_health")) > base_h * 1.11 and int(e.get("damage")) > dmg0, "live enemies got more life and damage in PART 2")
	check(float(cfg.tier_value(42, "tier_health", 0)) > base_h * 1.11, "enemies spawned in PART 2 are tougher too")
	m.t = 599.0
	parts.step()
	check(parts.part == 3, "last quarter = PART 4 (FINAL WAR)")
	var said_final := false
	for s in m.said:
		if String(s).contains("PART 4 OF 4"): said_final = true
	check(said_final, "players are told PART 4 OF 4")
	m.state = "done"
	m.t = 0.0
	parts.queue_free()
	await process_frame
	check(not BQTierParts.current.has(42), "part boost cleared after the match")
	check(absf(float(cfg.tier_value(42, "tier_health", 0)) - base_h) < 0.001, "next match starts back at PART 1 strength")
	# ---- recap stats
	var st := get_root().get_node("BQStats")
	var key: String = st.period_keys(Time.get_date_dict_from_system())[0]
	var b0 := int(st.bucket_for(key)["kills"])
	st.record_kill("Sniper Rifle", "ella", 182.4, false)
	st.record_kill("Sniper Rifle", "ella", 40.0, true)
	st.record_kill("Sidearm", "ziking", 8.0)
	var b: Dictionary = st.bucket_for(key)
	check(int(b["kills"]) == b0 + 3 and int(b["sniper_kills"]) >= 2 and int(b["boss_kills"]) >= 1, "kills, sniper kills, boss kills counted")
	check(float(b["longest_kill_m"]) >= 182.4 and String(b["longest_kill_weapon"]) == "Sniper Rifle", "longest kill 182 m with the sniper")
	var gs := get_root().get_node("BQGameState")
	gs.add_credits(5000)
	gs.spend_credits(1200)
	gs.add_coins(300)
	gs.spend_coins(250)
	b = st.bucket_for(key)
	check(int(b["highest_credits"]) >= 5000 and int(b["biggest_purchase"]) >= 1200 and int(b["coins_spent"]) >= 250, "highest money, biggest purchase, coins spent")
	BQLadder.apply(gs, 44, "promoted")
	b = st.bucket_for(key)
	check(int(b["promoted"]) >= 1 and int(b["best_tier"]) > 0 and int(b["best_tier"]) <= 44, "tier promotion counted in the recap")
	var lines: Array = st.recap_lines(key)
	var txt := str(lines)
	check(txt.contains("BEST GUN") and txt.contains("Sniper Rifle") and txt.contains("LONGEST KILL") and txt.contains("BIGGEST PURCHASE"), "recap lists best gun, longest kill, biggest purchase")
	check(st.recap_due({"year": 2026, "month": 12, "day": 14}, {}) == {"kind": "year", "key": "2026"}, "14 December -> YEARLY recap")
	check(st.recap_due({"year": 2026, "month": 12, "day": 15}, {"year:2026": true}) == {"kind": "month", "key": "2026-12"}, "after the yearly one, December's monthly")
	check(st.recap_due({"year": 2027, "month": 3, "day": 14}, {}) == {"kind": "month", "key": "2027-03"}, "14 March -> MONTHLY recap")
	check(st.recap_due({"year": 2027, "month": 3, "day": 13}, {}).is_empty(), "no recap before the 14th")
	check(st.recap_due({"year": 2027, "month": 3, "day": 20}, {"month:2027-03": true}).is_empty(), "each recap shows once")
	var card: Node = st.open_recap("year", key)
	await process_frame
	check(card != null and card.get("rows").size() == lines.size() and String(card.get("title_text")).contains("IN LANDLY CITY"), "recap card shows every stat row")
	card.queue_free()
	# ---- tier guide
	var g := BQTierGuide.new(); root.add_child(g)
	await process_frame
	var n := BQTierGuide.pages().size()
	for i in n:
		g.next()
	await process_frame
	check(n >= 6 and BQTierGuide.seen() and not is_instance_valid(g), "HOW TIERS WORK guide pages through and closes")
	var pm_src := FileAccess.get_file_as_string("res://scripts/bq_pause_menu.gd")
	check(pm_src.contains("HOW TIERS WORK") and pm_src.contains("MY RECAP"), "pause menu has HOW TIERS WORK and MY RECAP")
	print("RESULT: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
