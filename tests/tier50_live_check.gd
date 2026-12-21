extends SceneTree
## LIVE check against the real BQ Sqwad Live Server: run 2+ copies at once. Each joins Tier 50, gets a seat
## from the shared lobby list, enters its arena room and sees the other heroes (with their team).
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var world := Node3D.new(); world.name = "World"; root.add_child(world); current_scene = world
	var p := Node3D.new(); p.name = "Player"; world.add_child(p)
	var on = root.get_node("BQOnline")
	var tag := OS.get_environment("T50_TAG")
	if tag != "":
		on.player_id = "ptest_" + tag
	on.join_tier50()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 16000:
		p.position.x += 0.01
		await process_frame
	var seen := []
	for id in on.remote_heroes():
		seen.append("%s(team %d)" % [id, int(on.remote_heroes()[id].team)])
	print("T50LIVE me=%s seat=%s in_room=%s room=%s lobby=%d seen=%s" % [on.player_id, JSON.stringify(on.tier50_seat), on.in_room, on.room_code, on.tier50_members.size(), str(seen)])
	on.leave_room()
	await create_timer(1.0).timeout
	quit(0 if on.room_code == "" else 1)
