extends SceneTree
## MOBILE AIM (BQAim): aim sensitivity, responsive swipes, aim assist Off/Light/Strong, no assist through walls.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _initialize() -> void: _run.call_deferred()

const P_SRC := """extends CharacterBody3D
var camera_yaw := 0.0
func _physics_process(_d: float) -> void:
	rotation.y = camera_yaw + PI
"""
func _body(w: Node3D, pos: Vector3, src := "") -> CharacterBody3D:
	var b := CharacterBody3D.new()
	if src != "":
		var gd := GDScript.new()
		gd.source_code = src
		gd.reload()
		b.set_script(gd)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cs.shape = cap
	cs.position.y = 1.0
	b.add_child(cs)
	w.add_child(b)
	b.global_position = pos
	return b

func _run() -> void:
	BQAim.set_prefs(1, 0.8, true)
	var slow := BQAim.drag_mult(Vector2(3, 0), false)
	var fast := BQAim.drag_mult(Vector2(50, 0), false)
	_check(is_equal_approx(slow, 1.0), "slow drag = exact (%.2f)" % slow)
	_check(fast > 1.5, "quick swipe turns further (x%.2f)" % fast)
	_check(is_equal_approx(BQAim.drag_mult(Vector2(3, 0), true), 0.8), "aim sensitivity applies while aiming")
	BQAim.set_prefs(1, 1.6, false)
	_check(is_equal_approx(BQAim.drag_mult(Vector2(50, 0), true), 1.6), "responsive look off = no acceleration")
	BQAim.set_prefs(0, 1.0, true)
	var c0 := BQAim.cone_dot()
	BQAim.set_prefs(1, 1.0, true)
	var c1 := BQAim.cone_dot()
	BQAim.set_prefs(2, 1.0, true)
	var c2 := BQAim.cone_dot()
	_check(c0 > c1 and c1 > c2, "assist cone Off < Light < Strong")

	var w := Node3D.new()
	root.add_child(w)
	current_scene = w
	var hero := _body(w, Vector3.ZERO, P_SRC)
	hero.camera_yaw = 0.0   # faces -Z ... basis.z after rotation PI
	var enemy := _body(w, Vector3(3, 0, -12))
	await physics_frame
	await physics_frame
	var eye := hero.global_position + Vector3.UP * 1.3
	_check(BQAim.has_los(hero, enemy, eye), "clear shot in the open")
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(6, 3, 0.5)
	cs.shape = bx
	wall.add_child(cs)
	w.add_child(wall)
	wall.global_position = Vector3(1.5, 1.5, -6)
	await physics_frame
	await physics_frame
	_check(not BQAim.has_los(hero, enemy, eye), "no aim assist through a wall")
	wall.queue_free()
	await physics_frame
	# pull: the hero faces basis.z; the enemy is ~14 deg off to the side
	for mode in [0, 2]:
		BQAim.set_prefs(mode, 1.0, true)
		hero.camera_yaw = 0.0
		await physics_frame
		var fwd := hero.global_transform.basis.z
		var before := fwd.angle_to((enemy.global_position - hero.global_position).normalized())
		var total := 0.0
		for i in 30:
			total += BQAim.pull(hero, enemy, 1.0 / 60.0)
			await physics_frame
		var after := hero.global_transform.basis.z.angle_to((Vector3(enemy.global_position.x, 0, enemy.global_position.z)).normalized())
		print("mode %d: %.1f deg -> %.1f deg" % [mode, rad_to_deg(before), rad_to_deg(after)])
		if mode == 0:
			_check(is_zero_approx(total), "assist Off never moves the camera")
		else:
			_check(after < before * 0.5, "Strong assist eases the aim onto the target")
	print("RESULT ", "OK" if failures == 0 else "FAILED (%d)" % failures)
	quit(1 if failures else 0)
