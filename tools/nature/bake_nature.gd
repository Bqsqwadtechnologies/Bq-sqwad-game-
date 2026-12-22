extends SceneTree
## Bakes Quaternius "Ultimate Stylized Nature" (CC0) FBX models into light Godot meshes for Landly City.
## No Blender: run  godot --headless --path . -s tools/nature/bake_nature.gd  with the FBX files copied into
## res://_nature_src (not committed). Output: assets/world/landly_city/nature/<Name>.res (+ mat/*.tres).
const SRC := "res://_nature_src/"
const OUT := "res://assets/world/landly_city/nature/"

func _mat(name: String) -> StandardMaterial3D:
	var p := OUT + "mat/" + name + ".tres"
	if ResourceLoader.exists(p):
		return load(p)
	var m := StandardMaterial3D.new()
	m.resource_name = name
	m.albedo_texture = load(OUT + "tex/" + name + ".png")
	m.roughness = 0.9
	if name.contains("Leaves") or name == "Flowers":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	DirAccess.make_dir_recursive_absolute(OUT + "mat")
	ResourceSaver.save(m, p)
	return load(p)

func _initialize() -> void:
	for f in DirAccess.get_files_at(SRC):
		if not f.ends_with(".fbx"):
			continue
		var n: Node = (load(SRC + f) as PackedScene).instantiate()
		var im := ImporterMesh.new()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			# the FBX importer already stores these meshes upright in metres; node transforms would tip them over
			var xf := Transform3D.IDENTITY
			for s in mi.mesh.get_surface_count():
				var st := SurfaceTool.new()
				st.create_from(mi.mesh, s)
				var arr := st.commit_to_arrays()
				var nb := xf.basis.inverse().transposed()
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for i in vs.size(): vs[i] = xf * vs[i]
				arr[Mesh.ARRAY_VERTEX] = vs
				if arr[Mesh.ARRAY_NORMAL] != null:
					var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
					for i in ns.size(): ns[i] = (nb * ns[i]).normalized()
					arr[Mesh.ARRAY_NORMAL] = ns
				arr[Mesh.ARRAY_TANGENT] = null
				var mt := mi.mesh.surface_get_material(s)
				var mname: String = mt.resource_name if mt else "Bush_Leaves"
				im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, _mat(mname), mname)
		# automatic distance LODs (Godot's mesh optimiser): far trees draw a fraction of the triangles
		im.generate_lods(25.0, 60.0, [])
		var out := im.get_mesh()
		var name := f.get_basename()
		out.resource_name = name
		var e := ResourceSaver.save(out, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
		print("BAKED ", name, " tris=", out.get_faces().size() / 3, " aabb=", out.get_aabb().size, " err=", e)
		n.free()
	quit()
