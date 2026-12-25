extends SceneTree
## VILLA POOLS: step into a villa pool -> the hero swims (model sunk in), climbs out over the nearest edge.
var failures := 0
func _ok(c: bool, msg: String) -> void:
	print(("ok    " if c else "FAIL  ") + msg)
	if not c: failures += 1
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var level := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	await _frames(40)
	var player := level.get_node("Player") as CharacterBody3D
	var aura := player.get_node_or_null("HeroAura")
	if aura != null and aura.has_method("skip"): aura.skip()
	var swim := player.get_node("Swimming") as BQSwimming
	var n := 0
	for v in BQPhotoDistricts.VILLAS:
		if BQSwimming.water_level_at(BQPhotoDistricts.villa_point(v, Vector3(4.5, 0, -6))) == BQSwimming.POOL_Y: n += 1
	_ok(n == BQPhotoDistricts.VILLAS.size(), "all %d villa pools count as water" % n)
	var v0: Array = BQPhotoDistricts.VILLAS[0]
	_ok(not BQSwimming.is_water(BQPhotoDistricts.villa_point(v0, Vector3(-6, 0, 0))), "the villa garden is dry")
	_ok(not BQSwimming.is_water(Vector3(0, 0, 0)), "the city centre is dry")
	var c: Vector3 = BQPhotoDistricts.villa_point(v0, Vector3(4.5, 0, -6))
	player.global_position = c + Vector3.UP * 0.5
	player.velocity = Vector3.ZERO
	var entered := false
	for i in 120:
		await physics_frame
		if swim.swimming: entered = true; break
	_ok(entered and swim.pool_entries == 1, "in the pool = swimming")
	await _frames(60)
	var vis := player.get_node_or_null("ImportedCharacterModel") as Node3D
	if vis == null: vis = player.get_node_or_null("CharacterVisual") as Node3D
	if vis != null:
		_ok(vis.global_position.y < player.global_position.y - 0.8, "model sunk into the pool (%.2f m)" % (player.global_position.y - vis.global_position.y))
	# swim out over the long edge (local +z)
	var d: Vector3 = Basis(Vector3.UP, deg_to_rad(float(v0[2]))) * Vector3(0, 0, 1)
	player.camera_yaw = atan2(-d.x, -d.z)
	Input.action_press("move_forward")
	var out := false
	for i in 400:
		await physics_frame
		if swim.climb_outs > 0 and not swim.is_swimming(): out = true; break
	Input.action_release("move_forward")
	await _frames(20)
	_ok(out, "swims to the edge and climbs out")
	_ok(not BQSwimming.is_water(player.global_position), "stands on the pool deck (%s)" % str(player.global_position.round()))
	if vis != null:
		_ok(absf(vis.global_position.y - player.global_position.y) < 0.2, "model back up on land")
	print("POOL SWIM: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
