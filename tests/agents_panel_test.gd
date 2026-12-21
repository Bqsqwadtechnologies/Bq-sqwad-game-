extends SceneTree
# Pause menu ★ HIRE AGENTS: lists the agents with live prices, HIRE takes credits and adds games.
var failures: Array[String] = []
func _check(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c: failures.append(m)
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var st := root.get_node("BQGameState")
	st.credits = 1000
	st.hired_agents = {"bomber": 0, "sniper": 0, "convoy": 0, "guards": 0}
	var menu = load("res://scripts/bq_pause_menu.gd").new()
	root.add_child(menu)
	await process_frame
	_check(menu.buttons.has("agents"), "pause menu has HIRE AGENTS")
	menu.open_agents()
	_check(menu.agents_panel.visible, "agents panel opens")
	_check(menu.agent_rows.has("hire_agent_sniper") and menu.agent_rows.size() >= 4, "sniper, bomber, convoy, guards listed (%d)" % menu.agent_rows.size())
	(menu.agent_rows["hire_agent_sniper"]["button"] as Button).pressed.emit()
	_check(int(st.hired_agents["sniper"]) == 2 and st.credits == 600, "HIRE sniper: 2 games, 400 credits (%d)" % st.credits)
	_check(String((menu.agent_rows["hire_agent_sniper"]["info"] as Label).text).contains("2 games left"), "row shows games left")
	st.credits = 10
	var r: Dictionary = menu.hire_agent("hire_agent_sniper")
	_check(not r["ok"] and int(st.hired_agents["sniper"]) == 2, "refused without enough credits")
	menu.close_agents()
	_check(not menu.agents_panel.visible, "BACK closes the agents panel")
	st.hired_agents = {"bomber": 0, "sniper": 0, "convoy": 0, "guards": 0}
	st.save_profile()
	print("AGENTS PANEL: %d failure(s)" % failures.size())
	quit(failures.size())
