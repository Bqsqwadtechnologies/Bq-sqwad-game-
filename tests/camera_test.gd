extends SceneTree
## Checks the camera rules: side-back view, user rotation, and face zoom that only works while the hero moves.
var failures := 0
func check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", msg)
	else:
		print("ok: ", msg)

func _initialize() -> void:
	var level := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level
	for i in 20:
		await process_frame
	var p = level.get_node("Player")
	var cam := p.get_node("CameraRig/Camera3D") as Camera3D
	check(cam.h_offset > 0.5, "camera sits to the side (over the shoulder)")
	var rig := p.get_node("CameraRig") as SpringArm3D
	check(absf(rig.spring_length - 5.0) < 0.2, "normal camera distance is 5 m")
	p.zoom_face(1.0)
	check(p.face_zoom_target == 0.0, "face zoom refused while standing still")
	var yaw0: float = p.camera_yaw
	p._rotate_camera(Vector2(200, 0))
	check(absf(p.camera_yaw - yaw0) > 0.3, "player can rotate the camera")
	p.velocity = Vector3(6, 0, 0)
	p.zoom_face(1.0)
	check(p.face_zoom_target == 1.0, "face zoom allowed while moving")
	p.velocity = Vector3.ZERO
	for i in 40:
		await process_frame
	check(p.face_zoom_target == 0.0, "face zoom ends once the hero stops")
	print("RESULT: %d failure(s)" % failures)
	quit(failures)
