extends SceneTree
## Writes every MegaKit piece placed by LandlyMegakitCity to a JSON file so Blender can render the city
## without a GPU (see render_kit_city.py).  godot --headless --path . -s res://tools/city_builder/preview/dump_kit_instances.gd -- /tmp/kit_instances.json
func _initialize() -> void:
	var out := "/tmp/kit_instances.json"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var k := LandlyMegakitCity.new()
	root.add_child(k)
	k.build()
	var items := []
	for chunk in k.get_children():
		for n in chunk.get_children():
			if n is MultiMeshInstance3D:
				var mm: MultiMesh = n.multimesh
				for i in mm.instance_count:
					var t: Transform3D = mm.get_instance_transform(i)
					items.append([String(n.name), [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z,
						t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]])
	var roofs := []
	for ck in k._roofs:
		for r in k._roofs[ck]:
			roofs.append([r[0].x, r[0].y, r[0].z, r[1].x, r[1].y, r[1].z])
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"instances": items, "roofs": roofs}))
	f.close()
	print("dumped ", items.size(), " pieces -> ", out)
	quit(0)
