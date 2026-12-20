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
	var tinted := 0
	for ck in k._tints:
		for piece in k._tints[ck]:
			for c: Color in k._tints[ck][piece]:
				if c != Color.WHITE: tinted += 1
	ok(tinted > 500, "beach-house pastel washes applied (%d pieces)" % tinted)
	var mat_ok := true
	for pn in k.meshes:
		var sm := (k.meshes[pn] as Mesh).surface_get_material(0) as BaseMaterial3D
		if sm == null or String(pn) in ["Prop_WaterTank", "Prop_Solar", "Prop_Vent", "Prop_SignBoard"]: continue
		var want := String(pn).begins_with("Trim_") or String(pn) == "DoorFrame_Trim"
		if sm.vertex_color_use_as_albedo != want: mat_ok = false
	ok(mat_ok, "only plaster Trim pieces take the colour wash")
	# 9b-3 rooftop props and shop signs
	ok(k.roof_prop_count > 150, "rooftop tanks, solar panels and vents placed (%d)" % k.roof_prop_count)
	ok(k.shop_sign_count > 40, "lit shop signs over shop fronts (%d)" % k.shop_sign_count)
	var labels := k.find_children("*", "Label3D", true, false)
	ok(labels.size() == k.shop_sign_count, "one sign label each (%d)" % labels.size())
	var far_ok2 := labels.all(func(l): return (l as Label3D).visibility_range_end > 0.0 and (l as Label3D).visibility_range_end <= 80.0)
	ok(far_ok2, "sign labels only drawn close by")
	draws = 0
	for c in k.get_children(): draws += c.get_child_count()
	ok(draws - labels.size() < 760, "%d mesh draw nodes with roof props" % (draws - labels.size()))
	# 9b-3 real road / pavement materials over the Blender city
	var city := (load("res://assets/world/landly_city/models/landly_city.glb") as PackedScene).instantiate()
	root.add_child(city)
	var swapped := LandlyGroundMaterials.apply(city)
	ok(swapped >= 2, "road / pavement surfaces switched to Poly Haven materials (%d)" % swapped)
	var road := LandlyGroundMaterials.material_for("asphalt_albedo")
	ok(road.albedo_texture != null and road.normal_texture != null and road.roughness_texture != null, "road material has colour, normal and roughness maps")
	print("MEGAKIT: %d failure(s)" % fails)
	quit(fails)
