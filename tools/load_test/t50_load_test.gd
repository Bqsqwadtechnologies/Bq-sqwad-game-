extends SceneTree
## TIER 50 LOAD TEST on the REAL live server: N clients (default 64 = one full 60-seat arena + 4 spill-over)
## join the Tier 50 lobby a few at a time, get seated, enter their arena room and send state like phones do.
##   godot --headless --path . -s tools/load_test/t50_load_test.gd -- 64 45
## Checks: everyone seated, no team over 4, arena 1 exactly 60, extras open arena 2, every phone agrees on every
## seat, state from every arena-mate arrives, mission events reach the arena, server errors.
const Client := preload("res://tools/load_test/t50_client.gd")
var clients: Array = []
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 64
	var secs := float(args[1]) if args.size() > 1 else 45.0
	var root := Node3D.new(); get_root().add_child(root); current_scene = root
	var tag := "%04x" % (randi() % 65536)
	var t0 := Time.get_ticks_msec()
	for i in n:
		var c = Client.new()
		root.add_child(c)
		c.player_id = "lt%s_%02d" % [tag, i]
		c.player_name = "LOAD %02d" % i
		c.fake = Node3D.new(); c.fake.name = "Player"; root.add_child(c.fake)
		c.fake.position = Vector3(randf_range(-300, 300), 0, randf_range(-300, 300))
		c.tier50_seated.connect(func(_s): if c.t_seated < 0.0: c.t_seated = (Time.get_ticks_msec() - t0) / 1000.0)
		c.t_join = (Time.get_ticks_msec() - t0) / 1000.0
		c.join_tier50()
		clients.append(c)
		await create_timer(0.2).timeout   # a crowd arriving, 5 per second
	print("all %d joined in %.1f s; running %.0f s" % [n, (Time.get_ticks_msec() - t0) / 1000.0, secs])
	var walk_t := 0.0
	var sent_hit := false
	var t_run := Time.get_ticks_msec()
	var counts_at_mid := {}
	while (Time.get_ticks_msec() - t_run) / 1000.0 < secs:
		await process_frame
		for c in clients:
			c.fake.position += Vector3(sin(walk_t + c.get_index()), 0, cos(walk_t)) * 0.08
		walk_t += 0.016
		var el := (Time.get_ticks_msec() - t_run) / 1000.0
		if not sent_hit and el > secs * 0.5:
			sent_hit = true
			for c in clients:
				counts_at_mid[c.player_id] = c.got_state
			for c in clients:
				if c.is_tier50():
					c.t50_send("pres", {"team": int(c.tier50_seat["team"]), "p": [0, 0, 0], "hp": 100})
	var win := secs * 0.5
	# ---- results
	var seated := 0
	var arenas := {}
	var teams := {}
	for c in clients:
		if c.is_tier50():
			seated += 1
			var a := int(c.tier50_seat["arena"]); var tm := int(c.tier50_seat["team"])
			arenas[a] = int(arenas.get(a, 0)) + 1
			teams["%d/%d" % [a, tm]] = int(teams.get("%d/%d" % [a, tm], 0)) + 1
	print("seated %d / %d, arenas %s" % [seated, n, str(arenas)])
	check(seated == n, "every client got a seat (%d / %d)" % [seated, n])
	var over := 0
	for k in teams: if teams[k] > 4: over += 1
	check(over == 0, "no team has more than 4 players (%d teams over)" % over)
	check(int(arenas.get(1, 0)) == min(n, 60), "arena 1 holds %d (want %d)" % [int(arenas.get(1, 0)), min(n, 60)])
	if n > 60:
		check(int(arenas.get(2, 0)) == n - 60, "the extra %d open arena 2 (%d)" % [n - 60, int(arenas.get(2, 0))])
	var prot := 0; var hunt := 0
	for k in teams:
		if int(k.split("/")[0]) == 1:
			if int(k.split("/")[1]) < 5: prot += teams[k]
			else: hunt += teams[k]
	print("arena 1: %d escorts, %d hunters, %d teams used" % [prot, hunt, teams.size()])
	# agreement: what each phone sees in the lobby for everyone else = their own seat
	var disagree := 0; var compared := 0
	for c in clients:
		for o in clients:
			if o == c or not o.is_tier50(): continue
			var m: Dictionary = c.tier50_members.get(o.player_id, {})
			if m.is_empty(): disagree += 1; continue
			compared += 1
			if int(m.get("arena", 0)) != int(o.tier50_seat["arena"]) or int(m.get("team", -1)) != int(o.tier50_seat["team"]):
				disagree += 1
	check(disagree == 0, "every phone agrees on every seat (%d views, %d wrong / missing)" % [compared, disagree])
	# state delivery
	var rate := 1.0 / T50_rate(clients[0])
	var worst := 1.0; var sum := 0.0; var cnt := 0; var missing_peers := 0
	for c in clients:
		if not c.is_tier50(): continue
		var mates := 0
		for o in clients:
			if o != c and o.is_tier50() and int(o.tier50_seat["arena"]) == int(c.tier50_seat["arena"]):
				mates += 1
				if not c.seen.has(o.player_id): missing_peers += 1
		var got: int = c.got_state - int(counts_at_mid.get(c.player_id, 0))
		var want := mates * rate * win
		var frac := float(got) / maxf(1.0, want)
		worst = minf(worst, frac); sum += frac; cnt += 1
	print("state delivery (2nd half): avg %.0f %%, worst %.0f %% of %.1f msg/s per arena-mate" % [100.0 * sum / maxf(1, cnt), 100.0 * worst, rate])
	check(missing_peers == 0, "every phone hears every arena-mate (%d pairs never heard)" % missing_peers)
	check(cnt > 0 and sum / cnt > 0.8, "at least 80 %% of position updates arrive")
	var t50min := 1 << 30
	for c in clients: t50min = mini(t50min, c.got_t50)
	check(t50min >= 1, "mission events reach every phone (fewest %d)" % t50min)
	var seat_times := []
	for c in clients: if c.t_seated >= 0.0: seat_times.append(c.t_seated - c.t_join)
	seat_times.sort()
	if not seat_times.is_empty():
		print("time to seat: median %.1f s, worst %.1f s" % [seat_times[seat_times.size() / 2], seat_times[-1]])
	var errs := {}
	for c in clients:
		for e in c.errors: errs[e] = int(errs.get(e, 0)) + 1
	for e in errs: print("server: %dx %s" % [errs[e], e])
	check(errs.is_empty(), "no server errors (%d kinds)" % errs.size())
	var switched := 0; var out := 0
	for c in clients:
		if c.closes > 0: switched += 1
		if not c.in_room: out += 1
	print("%d phones switched arena while the lobby filled (first view incomplete); %d out of their room at the end" % [switched, out])
	check(out == 0, "every phone is still in its arena room at the end")
	for c in clients:
		if not c.is_tier50() or not c.errors.is_empty():
			print("  %s seated=%s room=%s in_room=%s lobby_joined=%s listed=%s members=%d errors=%s" % [c.player_id, c.is_tier50(), c.room_code, c.in_room, c.get("_t50_joined"), c.get("_t50_listed"), c.tier50_members.size(), str(c.errors)])
	for c in clients: c.leave_room()
	await create_timer(1.5).timeout
	print("T50 LOAD TEST: %d failure(s)" % failures)
	quit(failures)

func T50_rate(c) -> float:
	return 0.25   # online_session.gd T50_SEND_INTERVAL
