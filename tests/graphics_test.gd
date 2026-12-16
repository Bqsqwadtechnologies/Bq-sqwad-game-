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
	var detailed := 0
	for m in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if mat != null and mat.normal_enabled and mat.uv1_triplanar: detailed += 1
	_ok(detailed > 200, "flat surfaces have bump + wear detail (%d meshes)" % detailed)
	var wear := scene.find_child("CityWear", true, false)
	_ok(wear != null and wear.placed_count >= 40, "street wear decals placed (%d)" % (wear.placed_count if wear else 0))
	var ci := get_nodes_in_group("bq_city_interact")
	if not ci.is_empty():
		var city = ci[0]
		var inter = city.interiors
		var player := get_first_node_in_group("player") as Node3D
		player.global_position = inter.door_point("hotel") + Vector3(0, 1, 0)
		await _frames(3)
		city.do_action(String(inter.context_at(player.global_position).get("label", "")))
		await _frames(60)
		_ok(inter.room != null and inter.room.get_node_or_null("BQRoomProbe") is ReflectionProbe, "hotel interior has a reflection probe")
	gfx.set_quality(before)
	print("GRAPHICS: %d failures" % failures)
	quit(1 if failures > 0 else 0)
