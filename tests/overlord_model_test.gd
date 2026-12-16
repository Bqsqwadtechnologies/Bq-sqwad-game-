extends SceneTree
## The Overlord villain is a real rigged body (no box/capsule mech) and still fights and dies.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var root3 := Node3D.new(); root.add_child(root3)
	var b := BQOverlordVortex.new()
	root3.add_child(b)
	for i in 10: await process_frame
	check(b.villain != null and b.vanim != null, "the Overlord has a rigged, animated body")
	var visible_prims := 0
	for c in b.chassis.get_children():
		if c is MeshInstance3D and c.visible and (c.mesh is BoxMesh or c.mesh is CapsuleMesh):
			visible_prims += 1
	check(visible_prims == 0, "no block / capsule body parts are visible (%d)" % visible_prims)
	b.take_damage(5000)
	for i in 5: await process_frame
	check(b.defeated_state or b.health < 1200, "the Overlord can still be hurt and defeated")
	print("RESULT failures=%d" % failures)
	quit(1 if failures > 0 else 0)
