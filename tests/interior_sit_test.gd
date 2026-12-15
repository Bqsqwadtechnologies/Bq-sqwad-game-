extends SceneTree
## SIT AND WAIT INSIDE BUILDINGS: free chairs in the interiors (hotel lounge, casino, restaurant,
## hospital / airport waiting seats) offer SIT; the hero sits, then STAND UP puts them back on the floor.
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
	var interact := player.get_node("CityInteract")
	var interiors: BQInteriors = interact.interiors
	_ok(interiors != null, "interiors exist")
	if interiors == null:
		_finish(); return
	for id in ["hotel", "casino", "restaurant", "hospital", "airport"]:
		interact.enter_interior(id)
		await _frames(90)
		var free := 0
		for st in interiors.seats:
			if not bool(st["taken"]):
				free += 1
		_ok(free > 0, "%s has free chairs to sit on (%d of %d)" % [id, free, interiors.seats.size()])
		if id == "hotel":
			var chair: Dictionary = {}
			for st in interiors.seats:
				if not bool(st["taken"]):
					chair = st
					break
			var cp: Vector3 = chair["pos"]
			var yaw: float = chair["yaw"]
			player.global_position = Vector3(cp.x, cp.y - 0.47, cp.z) + Vector3(sin(yaw), 0, cos(yaw)) * 0.8 + Vector3(0, 0.1, 0)
			player.velocity = Vector3.ZERO
			await _frames(15)
			var label := String(interact.action_label())
			_ok(label == "SIT", "ACTION says SIT next to a lounge chair (%s)" % label)
			if label == "SIT":
				interact.do_action("SIT")
				await _frames(20)
				_ok(not interact.seated.is_empty() and bool(chair["taken"]), "hero sits down")
				_ok(String(interact.action_label()) == "STAND UP", "ACTION says STAND UP while seated")
				_ok(player.global_position.distance_to(Vector3(cp.x, player.global_position.y, cp.z)) < 0.3, "hero is on the chair")
				interact.do_action("STAND UP")
				await _frames(60)
				_ok(interact.seated.is_empty() and not bool(chair["taken"]), "hero stands up and the chair is free again")
				var floor_y := cp.y - 0.47
				_ok(absf(player.global_position.y - floor_y) < 0.6 and player.is_on_floor(), "hero stands on the floor (y %.2f, floor %.2f)" % [player.global_position.y, floor_y])
		interact.leave_interior()
		await _frames(60)
	_finish()

func _finish() -> void:
	print("INTERIOR SIT: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
