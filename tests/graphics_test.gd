extends SceneTree
## Graphics upgrade: quality system, renderer settings, surface detail, street wear, interior reflections.
var failures := 0
func _ok(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c: failures += 1
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void:
	_ok(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "forward_plus", "PC renderer is Forward+")
	_ok(str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile")) == "mobile", "phone renderer is Mobile")
	_ok(str(ProjectSettings.get_setting("application/config/project_settings_override")) == "user://bq_render_override.cfg", "LOW can switch renderer via override file")
	var gfx := root.get_node_or_null("BQGraphics")
	_ok(gfx != null, "BQGraphics autoload running")
	if gfx == null:
		quit(1); return
	_ok(gfx.weak_gpu("Mali-G52 MC2") and gfx.weak_gpu("Adreno (TM) 610") and gfx.weak_gpu("PowerVR Rogue GE8320"), "entry-level phone GPUs start on LOW")
	_ok(not gfx.weak_gpu("Adreno (TM) 740") and not gfx.weak_gpu("Mali-G710") and not gfx.weak_gpu("Adreno (TM) 660"), "strong phone GPUs keep their quality")
	var before: int = gfx.quality
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(120)
	var scene := current_scene
	var env := (scene.get_node("Environment") as WorldEnvironment).environment
	_ok(env.adjustment_enabled and env.tonemap_mode == Environment.TONE_MAPPER_ACES, "filmic colour grading on")
	var sun := scene.get_node("Sun") as DirectionalLight3D
	gfx.set_quality(2)
	_ok(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "HIGH: 4-split sun shadows")
	gfx.set_quality(1)
	_ok(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, "MEDIUM: 2-split sun shadows")
	var needs: bool = gfx.set_quality(0)
	_ok(FileAccess.file_exists("user://bq_render_override.cfg"), "LOW writes the battery-saver renderer file")
	gfx.set_quality(1)
	_ok(not FileAccess.file_exists("user://bq_render_override.cfg"), "MEDIUM removes it again")
	await _frames(30)
	gfx.set_quality(before)
	print("GRAPHICS: %d failures" % failures)
	quit(1 if failures > 0 else 0)
