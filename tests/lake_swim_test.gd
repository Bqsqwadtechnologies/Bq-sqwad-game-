extends SceneTree
## CENTRAL PARK LAKE SWIMMING: walk off the bank into the lake -> the hero swims (model sinks in, head out),
## treads water when still, and climbs back out onto the bank at the rim. The sea / harbour still work.
var level: Node
var failures := 0

func _ok(c: bool, msg: String) -> void:
	print(("ok    " if c else "FAIL  ") + msg)
	if not c:
		failures += 1

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	_run.call_deferred()

func _model(player: Node) -> Node3D:
	var v := player.get_node_or_null("ImportedCharacterModel") as Node3D
	return v if v != null else player.get_node_or_null("CharacterVisual") as Node3D

func _run() -> void:
	level = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	await _frames(40)
	var player := level.get_node("Player") as CharacterBody3D
	var aura := player.get_node_or_null("HeroAura")
	if aura != null and aura.has_method("skip"):
		aura.skip()
	var swim := player.get_node_or_null("Swimming") as BQSwimming
	_ok(swim != null, "hero has swimming")
	if swim == null:
		_finish(); return
	var mid := BQLandlyBatch3.PARK_C + Vector3(-14, 0, 6)
	_ok(BQSwimming.is_water(mid) and BQSwimming.water_level_at(mid) == BQSwimming.LAKE_Y, "the park lake counts as water")
	_ok(not BQSwimming.is_water(BQLandlyBatch3.PARK_C + Vector3(30, 0, -26)), "the playground next to it is dry")
	_ok(BQSwimming.is_water(Vector3(-200, 0, -330)), "the harbour is still water")

	# west bank of the big oval, walk east into the lake
	var start := Vector3(mid.x - 31.0, 0.6, mid.z)
	player.global_position = start
	player.velocity = Vector3.ZERO
	await _frames(30)
	_ok(not swim.swimming, "on the bank: walking, not swimming")
	player.camera_yaw = -PI * 0.5
	Input.action_press("move_forward")
	var entered := false
	for i in 400:
		await physics_frame
		if swim.swimming:
			entered = true
			break
	_ok(entered and swim.in_lake, "walking off the bank = swimming in the lake (x %.1f)" % player.global_position.x)
	await _frames(60)
	var vis := _model(player)
	_ok(swim.is_swimming() and swim.tilt() > 0.9, "front crawl in the lake (tilt %.2f)" % swim.tilt())
	_ok(absf(player.global_position.y - BQLandlyBatch3.GROUND_Y) < 0.6, "body stays on the lake bed (y %.2f)" % player.global_position.y)
	Input.action_release("move_forward")
	await _frames(90)
	_ok(swim.swimming, "still in the water when stopping")
	_ok(swim.tilt() < 0.4, "upright, treading water")
	if vis != null:
		var head_y := vis.global_position.y + 1.7
		_ok(head_y > BQSwimming.LAKE_Y + 0.1 and head_y < BQSwimming.LAKE_Y + 0.9, "only head and shoulders above the surface (head %.2f)" % head_y)
		_ok(vis.global_position.y < player.global_position.y - 0.8, "model sunk into the water (%.2f m)" % (player.global_position.y - vis.global_position.y))
	_ok(swim.lake_entries == 1 and swim.times_entered == 1, "one splash on entry")

	# swim back west to the bank and climb out
	player.camera_yaw = PI * 0.5
	Input.action_press("move_forward")
	var out := false
	for i in 600:
		await physics_frame
		if swim.climb_outs > 0 and not swim.is_swimming():
			out = true
			break
	Input.action_release("move_forward")
	await _frames(20)
	_ok(out, "swimming into the rim climbs out onto the bank")
	_ok(not BQSwimming.is_lake(player.global_position), "hero ends up on the grass (x %.1f)" % player.global_position.x)
	if vis != null:
		_ok(absf(vis.global_position.y - player.global_position.y) < 0.2 and not vis.has_meta("bq_swim_base"), "model back at normal height")
	_ok(not swim.in_lake, "lake swim state cleared")
	await _frames(30)
	_ok(not swim.swimming, "no re-entry while standing on the bank")
	_finish()

func _finish() -> void:
	print("lake_swim_test: %d failures" % failures)
	quit(1 if failures > 0 else 0)
