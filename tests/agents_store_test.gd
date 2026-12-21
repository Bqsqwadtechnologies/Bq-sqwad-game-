extends SceneTree
# ★ AGENTS store page, shared by every hero store: tab in each store, 3D preview, HIRE, BACK returns to the store.
var failures: Array[String] = []
func _check(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c: failures.append(m)
func _initialize() -> void:
	_run.call_deferred()
func _find(n: Node, nm: String) -> Node:
	return n.find_child(nm, true, false)
func _run() -> void:
	var st := root.get_node("BQGameState")
	var keep_credits: int = st.credits
	var keep_agents: Dictionary = st.hired_agents.duplicate()
	st.credits = 1000
	st.hired_agents = {"bomber": 0, "sniper": 0, "convoy": 0, "guards": 0}
	var stores := {}
	for pair in [["star", "res://scripts/star_store.gd"], ["ziking", "res://scripts/ziking_store.gd"], ["ep", "res://scripts/ep_store.gd"],
			["ella", "res://scripts/ella_store.gd"], ["goodshina", "res://scripts/goodshina_store.gd"]]:
		var s = load(pair[1]).new()
		root.add_child(s)
		stores[pair[0]] = s
	await process_frame
	for k in stores:
		_check(_find(stores[k], "Tab_AGENTS") != null, "%s store has the ★ AGENTS tab" % k)
	var star = stores["star"]
	star.open()
	await process_frame
	(_find(star, "Tab_AGENTS") as Button).pressed.emit()
	await process_frame
	var ag := BQAgentsStore.instance(self)
	_check(ag.is_open(), "AGENTS tab opens the agents page")
	_check(not star.is_open(), "the hero store steps aside")
	_check(ag.rows.size() >= 4, "sniper, bomber, convoy and guards listed (%d)" % ag.rows.size())
	ag.select("hire_agent_sniper")
	await process_frame
	_check(is_instance_valid(ag.preview_model), "sniper shows a 3D preview")
	var y0: float = ag.preview_model.rotation.y if is_instance_valid(ag.preview_model) else 0.0
	for i in 10: await process_frame
	_check(is_instance_valid(ag.preview_model) and absf(ag.preview_model.rotation.y - y0) > 0.001, "preview turns")
	ag.hire_button.pressed.emit()
	_check(int(st.hired_agents["sniper"]) == 2 and st.credits == 600, "HIRE sniper: 2 games, 400 credits (%d)" % st.credits)
	_check(ag.detail_left.text.contains("2 games left"), "page shows games left (%s)" % ag.detail_left.text)
	ag.select("hire_convoy_5games")
	await process_frame
	_check(is_instance_valid(ag.preview_model), "convoy shows its car")
	st.credits = 10
	var r: Dictionary = ag.hire("hire_agent_sniper")
	_check(not r.get("ok", false) and int(st.hired_agents["sniper"]) == 2, "refused without enough credits")
	(_find(ag, "BackButton") as Button).pressed.emit()
	await process_frame
	_check(not ag.is_open() and star.is_open(), "BACK returns to Star's store")
	star.close()
	var ella = stores["ella"]
	ella.open("security")
	await process_frame
	(_find(ella, "Tab_AGENTS") as Button).pressed.emit()
	await process_frame
	_check(ag.is_open() and not ella.panel.visible, "Ella's store opens the same agents page")
	ag.close()
	await process_frame
	_check(ella.panel.visible, "BACK returns to Ella's store on her tab")
	st.credits = keep_credits
	st.hired_agents = keep_agents
	st.save_profile()
	print("AGENTS STORE: %d failure(s)" % failures.size())
	quit(failures.size())
