extends SceneTree
## SWIMMING: the hero swims in the harbour / sea instead of falling forever, crawls when moving,
## treads water when still, and pulls themself out onto the quay.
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
	_ok(swim != null, "every hero has swimming")
	if swim == null:
		_finish(); return
	_ok(level.get_node_or_null("BQSeaFloor") != null, "the sea and harbour have a floor (nothing falls forever)")
	_ok(BQSwimming.is_water(Vector3(-200, 0, -330)) and BQSwimming.is_water(Vector3(-300, 0, 0)), "harbour and west sea count as water")
	_ok(not BQSwimming.is_water(Vector3(0, 0, 0)) and not BQSwimming.is_water(Vector3(-150, 0, -330)), "streets and the quay are dry land")

	# jump into the harbour from above
	player.global_position = Vector3(-200, 3.0, -330)
	player.velocity = Vector3.ZERO
	await _frames(150)
	_ok(swim.swimming, "hero swims after dropping into the harbour")
	var y := player.global_position.y
	_ok(y > -2.4 and y < -1.0, "hero floats with head above water (feet y %.2f)" % y)
	_ok(swim.times_entered == 1, "one splash on entry (%d)" % swim.times_entered)
	var pres := player.get_node_or_null("CharacterPresentation")
	var ap: AnimationPlayer = pres.animation_player if pres != null else null
	if ap != null and ap.has_animation("tread_water"):
		_ok(ap.current_animation == "tread_water", "treads water when still (%s)" % ap.current_animation)

	# swim west (camera faces -x)
	player.camera_yaw = PI * 0.5
	Input.action_press("move_forward")
	var x0 := player.global_position.x
	await _frames(120)
	_ok(player.global_position.x < x0 - 3.0, "front crawl moves the hero (%.1f m)" % (x0 - player.global_position.x))
	if ap != null and ap.has_animation("swim"):
		_ok(ap.current_animation == "swim", "plays the swim stroke (%s)" % ap.current_animation)
	var visual := player.get_node_or_null("ImportedCharacterModel") as Node3D
	if visual == null:
		visual = player.get_node_or_null("CharacterVisual") as Node3D
	if visual != null:
		_ok(swim.tilt() > 0.9 and visual.transform.basis.get_euler().x > 0.9, "hero lies flat on the water while crawling")
	_ok(swim.spray_puffs >= 2, "spray puffs at the hands while crawling (%d)" % swim.spray_puffs)
	var sprays := 0
	for n in player.find_children("SwimSpray", "CPUParticles3D", true, false): sprays += 1
	_ok(sprays == 1, "one reused spray emitter, no node per stroke (%d)" % sprays)
	Input.action_release("move_forward")
	await _frames(90)
	if visual != null:
		_ok(swim.tilt() < 0.4, "hero comes upright to tread water")

	# swim east into the quay and climb out
	player.global_position = Vector3(-172, -1.3, -330)
	player.velocity = Vector3.ZERO
	await _frames(10)
	player.camera_yaw = -PI * 0.5
	Input.action_press("move_forward")
	var climbed := false
	for i in 300:
		await physics_frame
		if swim.climb_outs > 0 and not swim.is_swimming():
			climbed = true
			break
	Input.action_release("move_forward")
	await _frames(20)
	_ok(climbed, "hero pulls out of the water onto the quay (climb-outs %d)" % swim.climb_outs)
	_ok(player.global_position.y > -0.3 and not BQSwimming.is_water(player.global_position), "hero stands on the quay (%s)" % player.global_position.snapped(Vector3.ONE * 0.1))
	if visual != null:
		_ok(swim.tilt() == 0.0 and absf(visual.transform.basis.get_euler().x) < 0.01, "hero stands upright again on land")
	_finish()

func _finish() -> void:
	print("SWIMMING: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
