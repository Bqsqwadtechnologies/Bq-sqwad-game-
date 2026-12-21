extends SceneTree
## Slow check (35 s): a seat with no heartbeat for 30 s is freed by the server.
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var L: BQT50SeatLock = load("res://scripts/t50_seat_lock.gd").new()
	root.add_child(L)
	L.player_id = "bqtest_s_%08x" % (randi() & 0x7fffffff)
	L.set_player_name("StaleTest")
	L.player_token = Crypto.new().generate_random_bytes(32).hex_encode()
	var s: Dictionary = await L.claim()
	L.set_process(false)   # stop heartbeats
	await create_timer(36.0).timeout
	var still := false
	for x in await L.list_seats(int(s.get("arena", 1))):
		if String(x.get("player_name", "")) == "StaleTest": still = true
	print(("ok    " if not s.is_empty() and not still else "FAIL  ") + "stale seat freed after 30 s without heartbeat")
	quit(0 if not s.is_empty() and not still else 1)
