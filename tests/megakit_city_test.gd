extends SceneTree
## Checks the Landly City buildings rebuilt from the Quaternius Downtown City MegaKit (CC0).
## godot --headless --path . -s res://tests/megakit_city_test.gd
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("ok    " if c else "FAIL  ") + m)
	if not c: fails += 1
func _initialize() -> void:
	var k := LandlyMegakitCity.new()
	root.add_child(k)
	var t := Time.get_ticks_msec()
	ok(k.build(), "kit city builds")
	var ms := Time.get_ticks_msec() - t
	ok(k.core_plot_count == 40, "all 40 core apartment/tower plots loaded (%d)" % k.core_plot_count)
	var outer := k.plots.size() - k.core_plot_count
	ok(outer >= 50, "outer-district blocks, towers and Landly Avenue boutiques loaded (%d)" % outer)
	var boutiques := k.plots.filter(func(p): return String(p.get("kind", "")) == "boutique").size()
	ok(boutiques >= 10, "Landly Avenue boutiques on the kit (%d)" % boutiques)
	ok(k.meshes.size() >= 30, "kit pieces loaded (%d)" % k.meshes.size())
	ok(k.instance_count > 5000, "facade pieces placed (%d)" % k.instance_count)
	ok(ms < 3000, "build time %d ms" % ms)
	var chunks := k.get_child_count()
	ok(chunks > 0 and chunks < 60, "pieces batched into %d chunks" % chunks)
	var draws := 0
	var far_ok := true
	for c in k.get_children():
		draws += c.get_child_count()
		if c.get_node_or_null("FarLOD") == null or c.get_node_or_null("Roofs") == null: far_ok = false
	ok(far_ok, "every chunk has roofs and a far LOD")
	ok(draws < 700, "%d draw nodes for the whole city" % draws)
	print("MEGAKIT: %d failure(s)" % fails)
	quit(fails)
