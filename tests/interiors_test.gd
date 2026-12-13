extends SceneTree
## Step 5: every big interior has a street door, builds with furniture and people, and ENTER/LEAVE work.
var failures := 0
func _ok(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c: failures += 1
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var scene := current_scene
	var ci := get_nodes_in_group("bq_city_interact")
	_ok(not ci.is_empty(), "city interaction is running")
	if ci.is_empty():
		quit(1); return
	var city = ci[0]
	var player := get_first_node_in_group("player") as CharacterBody3D
	await _frames(20)
	var inter: BQInteriors = city.interiors
	_ok(inter != null, "interiors system exists")
	_ok(inter.door_nodes.size() == 10, "10 street doors placed (%d)" % inter.door_nodes.size())
	for r in BQInteriors.ROOMS:
		var id := String(r["id"])
		var d := inter.door_point(id)
		player.global_position = d + Vector3(0, 1.0, 0)
		player.velocity = Vector3.ZERO
		await _frames(3)
		var ctx := inter.context_at(player.global_position)
		_ok(String(ctx.get("label", "")).begins_with("ENTER"), "%s: door offers %s" % [id, ctx.get("label", "nothing")])
		city.do_action(String(ctx.get("label", "")))
		await _frames(60)
		_ok(inter.current_id == id and inter.room_at(player.global_position) == id, "%s: hero is inside" % id)
		_ok(inter.people.size() >= 10, "%s: %d people inside" % [id, inter.people.size()])
		var meshes := inter.room.find_children("*", "MeshInstance3D", true, false).size()
		_ok(meshes >= 60, "%s: furnished (%d pieces)" % [id, meshes])
		var models := 0
		for n in inter.people:
			if is_instance_valid(n) and n.get("anim") != null: models += 1
		_ok(models >= inter.people.size() - 1, "%s: people are animated rigged models (%d)" % [id, models])
		var y0 := player.global_position.y
		await _frames(20)
		_ok(absf(player.global_position.y - y0) < 1.0, "%s: hero stands on the floor" % id)
		player.global_position = inter.exit_point(id) + Vector3(0, 1.0, 0)
		await _frames(3)
		var lctx := inter.context_at(player.global_position)
		_ok(String(lctx.get("label", "")).begins_with("LEAVE"), "%s: exit offers %s" % [id, lctx.get("label", "nothing")])
		city.do_action(String(lctx.get("label", "")))
		await _frames(60)
		_ok(inter.current_id == "" and inter.room == null and absf(player.global_position.y) < 30.0, "%s: back on the street" % id)
	print("INTERIORS: %d failures" % failures)
	quit(1 if failures > 0 else 0)
