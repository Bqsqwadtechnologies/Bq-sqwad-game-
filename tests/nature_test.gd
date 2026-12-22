extends SceneTree
## Real 3D plants (scripts/landly_nature.gd): models load, the city uses them instead of box palms /
## ball trees, big trees carry distance LODs, and the plant triangle budget stays phone-sized.
## godot --headless --path . -s tests/nature_test.gd
var f := 0
var fails := 0
func ok(c: bool, m: String) -> void:
	print(("ok    " if c else "FAIL  ") + m)
	if not c: fails += 1
func _initialize() -> void:
	for n in BQNature.PALMS + BQNature.TREES + BQNature.BUSHES:
		ok(BQNature.mesh(n) != null, "model %s loads" % n)
	var big: ArrayMesh = BQNature.mesh("NormalTree_5")
	var sd: Dictionary = RenderingServer.mesh_get_surface(big.get_rid(), big.get_surface_count() - 1)
	ok((sd.get("lods", []) as Array).size() >= 3, "big park tree has distance LODs")
	var l: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(l)
	current_scene = l
func _process(_d: float) -> bool:
	f += 1
	if f < 120:
		return false
	var palms := get_nodes_in_group("bq_palms")
	var trees := get_nodes_in_group("bq_trees")
	ok(palms.size() >= 40, "%d real palms in the city" % palms.size())
	ok(trees.size() >= 40, "%d real park trees in the city" % trees.size())
	var tris := 0
	var faded := true
	for n: MeshInstance3D in palms + trees:
		tris += n.mesh.get_faces().size() / 3
		faded = faded and n.visibility_range_end > 0.0
	ok(faded, "every plant fades out with distance")
	ok(tris < 260000, "full-detail plant triangles %d (LODs cut the far ones)" % tris)
	print("NATURE: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
	return true
