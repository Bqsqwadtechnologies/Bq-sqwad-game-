extends SceneTree
## Store purchases are backed up in the cloud save, and a transfer code moves a career to a new phone (live).
var fails := 0
const SAVE := "user://bq_sqwad_profile.json"
const ONLINE := "user://online.cfg"
func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok: fails += 1
func _wait(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while not cond.call() and t < secs:
		await create_timer(0.2).timeout
		t += 0.2
	return cond.call()
func _initialize() -> void:
	var backup := FileAccess.get_file_as_string(SAVE) if FileAccess.file_exists(SAVE) else ""
	var online_backup := FileAccess.get_file_as_string(ONLINE) if FileAccess.file_exists(ONLINE) else ""
	await _run()
	for pair in [[SAVE, backup], [ONLINE, online_backup]]:
		if pair[1] != "":
			var f := FileAccess.open(pair[0], FileAccess.WRITE)
			f.store_string(pair[1])
			f.close()
		elif FileAccess.file_exists(pair[0]):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(pair[0]))
	print("cloud_transfer_test: %d failures" % fails)
	quit(1 if fails > 0 else 0)

func _run() -> void:
	await process_frame
	await process_frame
	var cloud := root.get_node("BQCloud")
	var gs := root.get_node("BQGameState")
	# offline: purchases <-> tags
	gs.zk_owned.assign(["sword_frost_edge"]); gs.st_owned.assign(["star_aura_pink_glow"]); gs.gs_levels = {"gs_up_volt": 3}
	var tags: Array = cloud.inventory_tags(gs)
	_check(tags.has("inv|zk|sword_frost_edge") and tags.has("lvl|gs|gs_up_volt|3"), "purchases become cloud tags")
	gs.zk_owned.assign([]); gs.gs_levels = {"gs_up_volt": 1}
	_check(cloud.merge_inventory_tags(gs, tags) and gs.zk_owned.has("sword_frost_edge") and int(gs.gs_levels["gs_up_volt"]) == 3, "tags bring purchases back")
	_check(not cloud.merge_inventory_tags(gs, tags), "merging twice adds nothing")
	_check(cloud.parse_transfer_code("bad").is_empty() and not cloud.parse_transfer_code("BQ27-tabcdef12-" + "a".repeat(48)).is_empty(), "transfer codes are checked")
	# live: phone A backs up, phone B restores with the code
	cloud.player_id = "t" + Crypto.new().generate_random_bytes(5).hex_encode()
	cloud.token = Crypto.new().generate_random_bytes(24).hex_encode()
	cloud.player_name = "BQ Test"
	cloud.registered = false
	gs.completed_missions.assign([0, 1, 2]); gs.unlocked_features.assign([])
	gs.ar_owned.assign(["ar_goodshina_07"]); gs.gs_levels = {"gs_up_storm": 4}
	cloud._register()
	_check(await _wait(func(): return cloud.registered, 15.0), "phone A registered")
	cloud._last_sent = ""
	cloud.sync_now()
	await _wait(func(): return cloud._queue.is_empty() and not cloud._busy, 15.0)
	var code: String = cloud.transfer_code()
	_check(code.begins_with("BQ27-"), "phone A has a transfer code")
	# become "phone B": a brand new profile and cloud identity
	gs.completed_missions.assign([]); gs.ar_owned.assign([]); gs.gs_levels = {}; gs.zk_owned.assign([]); gs.st_owned.assign([])
	cloud.player_id = "t" + Crypto.new().generate_random_bytes(5).hex_encode()
	cloud.token = Crypto.new().generate_random_bytes(24).hex_encode()
	var res := [null]
	cloud.apply_transfer_code("BQ27-tnope00000-" + "b".repeat(48), func(ok, msg): res[0] = [ok, msg])
	await _wait(func(): return res[0] != null, 15.0)
	_check(res[0] != null and not res[0][0], "a wrong code is refused")
	res[0] = null
	cloud.apply_transfer_code(code, func(ok, msg): res[0] = [ok, msg])
	await _wait(func(): return res[0] != null, 15.0)
	_check(res[0] != null and res[0][0], "the right code restores the career")
	_check(gs.completed_missions.has(2), "missions came back")
	_check(gs.ar_owned.has("ar_goodshina_07") and int(gs.gs_levels.get("gs_up_storm", 0)) == 4, "store purchases came back")
	_check(cloud.transfer_code() == code, "phone B now uses the same cloud career")
	_check(not gs.unlocked_features.any(func(u): return String(u).begins_with("inv|") or String(u).begins_with("lvl|")), "purchase tags don't leak into unlocks")
