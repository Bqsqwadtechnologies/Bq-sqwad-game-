extends SceneTree
## QUICK CHAT: 8 short calls, shown for teammates only, spam-guarded, CHAT button only inside a room.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var on: Node = root.get_node("BQOnline")
	var ui: BQQuickChat = on.quick_chat_ui
	check(ui != null and ui.button != null, "quick chat UI is built with the online HUD")
	check(not ui.button.visible, "CHAT button hidden outside a room")
	check(not on.send_quick_chat(0), "cannot send outside a room")
	on.in_room = true
	await process_frame
	check(ui.button.visible, "CHAT button shows in a room")
	ui.button.pressed.emit()
	check(ui.panel.visible and ui.panel.get_child_count() == 8, "CHAT opens 8 calls")
	check(ui.pick(0), "pick FOLLOW ME! sends")
	check(not ui.panel.visible, "panel closes after a pick")
	check(ui.feed.get_child_count() == 1 and String(ui.feed.get_child(0).text) == "YOU: FOLLOW ME!", "my call shows in my feed")
	check(not ui.pick(1), "second call within 1.5 s is blocked (spam guard)")
	on._on_quick_chat({"id": "p_friend", "n": "KOFI", "i": 1, "tm": -1})
	check(String(ui.feed.get_child(ui.feed.get_child_count() - 1).text) == "KOFI: NEED HELP!", "friend's call shows with their name")
	var n := ui.feed.get_child_count()
	on._on_quick_chat({"id": "p_friend", "n": "KOFI", "i": 2, "tm": -1})
	check(ui.feed.get_child_count() == n, "friend spamming within 1.2 s is ignored")
	on._on_quick_chat({"id": "p_bad", "n": "X", "i": 99})
	check(ui.feed.get_child_count() == n, "unknown phrase index ignored (no custom text from the network)")
	on.tier50_seat = {"arena": 1, "team": 3, "slot": 0, "side": "hunt", "gate": 0, "code": "T50-1"}
	on._on_quick_chat({"id": "p_rival", "n": "RIVAL", "i": 2, "tm": 5})
	check(ui.feed.get_child_count() == n, "Tier 50: other team's call hidden")
	on._on_quick_chat({"id": "p_mate", "n": "MATE", "i": 2, "tm": 3})
	check(String(ui.feed.get_child(ui.feed.get_child_count() - 1).text) == "MATE: ENEMY HERE!", "Tier 50: teammate's call shown")
	for i in 6:
		on._on_quick_chat({"id": "p_m%d" % i, "n": "M%d" % i, "i": 5, "tm": 3})
	check(ui.feed.get_child_count() <= 4, "feed keeps at most 4 lines")
	on.tier50_seat = {}
	on.in_room = false
	print("QUICK CHAT: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
