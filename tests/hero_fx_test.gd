extends SceneTree
## Every hero's power effects are in that hero's own colour (never white), quick, and clean up.
## Covers the shared BQHeroFX pieces and the shared helpers in BQAbilitySystem all heroes call.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()
func _count(g: String) -> int:
	var n := 0
	for c in get_nodes_in_group(g):
		if is_instance_valid(c) and not c.is_queued_for_deletion(): n += 1
	return n
func _not_white(c: Color) -> bool:
	return c.s >= 0.25 and minf(c.r, minf(c.g, c.b)) < 0.85
func _run() -> void:
	# palette
	var heroes := ["ziking", "ep", "goodshina", "star", "ella"]
	var hues: Array = []
	for h in heroes:
		var main := BQHeroFX.pal(h)
		var hot := BQHeroFX.pal(h, "hot")
		hues.append(main.h)
		_check(_not_white(main) and _not_white(hot), "%s: main and core colours are real colours, not white" % h)
		var dh := absf(main.h - hot.h)
		_check(minf(dh, 1.0 - dh) < 0.06, "%s: bright core keeps the hero's hue" % h)
	var distinct := true
	for i in hues.size():
		for j in range(i + 1, hues.size()):
			var d := absf(float(hues[i]) - float(hues[j]))
			if minf(d, 1.0 - d) < 0.05: distinct = false
	_check(distinct, "each hero has a clearly different colour")
	_check(_not_white(BQHeroFX.hot(Color(0.62, 0.72, 0.85))) or BQHeroFX.hot(Color(0.62, 0.72, 0.85)).s > 0.15, "hot() of any colour never turns white")
	for f in ["res://scripts/star_fx.gd", "res://scripts/ep_fx.gd", "res://scripts/hero_fx.gd"]:
		var src := FileAccess.get_file_as_string(f)
		_check(not src.contains("WHITE") and not src.contains("Color(1, 1, 1).lerp"), "%s has no white effect colours" % f.get_file())
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	var player := current_scene.get_node("Player") as CharacterBody3D
	var ab := player.get_node("AbilitySystem")
	var p := player.global_position
	# shared helpers every hero uses
	ab._spawn_tracer(p + Vector3.UP, p + Vector3(0, 1, 10), BQHeroFX.pal("ep"))
	ab._spawn_lightning(p + Vector3.UP * 12.0, p, BQHeroFX.pal("goodshina"), 8)
	ab._spawn_power_fx(player, BQHeroFX.pal("ziking"), 2.0)
	ab._spawn_fx_at(p + Vector3(2, 1, 0), BQHeroFX.pal("star"), 1.0)
	await _frames(2)
	_check(_count("HeroBeam") == 1, "tracer is one camera-facing beam (got %d)" % _count("HeroBeam"))
	_check(_count("HeroBolt") == 1, "lightning is one bolt node (got %d)" % _count("HeroBolt"))
	_check(_count("StarFlare") >= 2 and _count("StarRing") >= 1 and _count("StarSparks") >= 1, "power cast shows flare, ring and sparks")
	var colour_ok := true
	for n in get_nodes_in_group("StarFlare") + get_nodes_in_group("HeroBolt"):
		var mi := n as MeshInstance3D
		if mi == null and n.get_child_count() > 0: mi = n.get_child(0) as MeshInstance3D
		if mi == null: continue
		var m := mi.material_override as ShaderMaterial
		if m == null: continue
		var core: Color = m.get_shader_parameter("core_color")
		if not _not_white(core): colour_ok = false
	_check(colour_ok, "every flare and bolt core is tinted with the hero colour")
	var lights := 0
	for n in current_scene.get_children():
		if n is OmniLight3D and n.name.begins_with("StarFlash"): lights += 1
	_check(lights <= BQHeroFX.MAX_LIGHTS, "effect lights stay inside the budget (%d)" % lights)
	await _frames(30)   # 0.5 s
	_check(_count("HeroBeam") == 0 and _count("HeroBolt") == 0, "beams and bolts are gone within half a second")
	# Ziking Control Guard shows a shield bubble for its whole duration
	player.get_node("CharacterSystem").select_character("ziking")
	await _frames(5)
	ab._control_guard()
	await _frames(30)
	var sh := player.get_node_or_null("HeroShield")
	_check(sh != null and ab.invulnerable, "Ziking's Control Guard shows a violet shield while he is protected")
	await _frames(170)
	_check(player.get_node_or_null("HeroShield") == null, "shield goes away when the guard ends")
	await _frames(30)
	_check(_count("StarFlare") == 0 and _count("StarSparks") == 0, "all effects clean themselves up")
	print("hero_fx_test: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
