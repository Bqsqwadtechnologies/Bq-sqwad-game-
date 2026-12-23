extends RefCounted
class_name BQPlotClear
## Removes the old proxy geometry of one building from the pre-built city files (landly_expansion*.glb)
## at load time - no Blender re-export needed. Visual: only meshes named Exp_<cx>_<cz>_<material> whose material
## is listed lose the triangles whose centre lies inside the footprint (index buffer rewrite, cheap).
## Collision: the chunk's concave shape loses the faces inside the footprint above min_y (ground stays).
## Returns {"tris": removed visual triangles, "faces": removed collision faces}.
static func clear(city: Node, x0: float, z0: float, x1: float, z1: float, mats: PackedStringArray, min_y := 0.2, keep := Rect2()) -> Dictionary:
	var removed := 0
	var faces_removed := 0
	var inside := func(p: Vector3) -> bool:
		if p.x < x0 or p.x > x1 or p.z < z0 or p.z > z1 or p.y < min_y:
			return false
		return not (keep.has_area() and keep.has_point(Vector2(p.x, p.z)))
	for root_name in ["LandlyExpansionModel", "LandlyExpansionEast"]:
		var r := city.find_child(root_name, true, false)
		if r == null:
			continue
		for n in r.find_children("Exp_*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			var nm := String(mi.name)
			var hit := false
			for m in mats:
				if nm.ends_with("_" + m):
					hit = true
					break
			if not hit or mi.mesh == null:
				continue
			var ab: AABB = mi.global_transform * mi.get_aabb()
			if ab.position.x > x1 or ab.end.x < x0 or ab.position.z > z1 or ab.end.z < z0:
				continue
			var xf := mi.global_transform
			var out := ArrayMesh.new()
			var changed := false
			for s in mi.mesh.get_surface_count():
				var arr: Array = mi.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(verts.size()))
				var keep_idx := PackedInt32Array()
				for t in range(0, idx.size(), 3):
					var cen := xf * ((verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0)
					if inside.call(cen):
						removed += 1
						changed = true
					else:
						keep_idx.append(idx[t]); keep_idx.append(idx[t + 1]); keep_idx.append(idx[t + 2])
				if keep_idx.is_empty():
					continue
				arr[Mesh.ARRAY_INDEX] = keep_idx
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				out.surface_set_material(out.get_surface_count() - 1, mi.mesh.surface_get_material(s))
			if changed:
				if out.get_surface_count() == 0:
					mi.visible = false
				else:
					mi.mesh = out
		for n in r.find_children("*", "CollisionShape3D", true, false):
			var cs := n as CollisionShape3D
			if not (cs.shape is ConcavePolygonShape3D):
				continue
			var xf := cs.global_transform
			var f: PackedVector3Array = (cs.shape as ConcavePolygonShape3D).get_faces()
			var kept := PackedVector3Array()
			var any := false
			for t in range(0, f.size(), 3):
				var cen := xf * ((f[t] + f[t + 1] + f[t + 2]) / 3.0)
				if inside.call(cen):
					faces_removed += 1
					any = true
				else:
					kept.append(f[t]); kept.append(f[t + 1]); kept.append(f[t + 2])
			if any:
				var ns := ConcavePolygonShape3D.new()
				ns.backface_collision = (cs.shape as ConcavePolygonShape3D).backface_collision
				ns.set_faces(kept)
				cs.shape = ns
	return {"tris": removed, "faces": faces_removed}
