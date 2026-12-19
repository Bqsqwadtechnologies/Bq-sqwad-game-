extends SceneTree
## Women in Landly City catwalk; men keep their normal walk.
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var root3d := Node3D.new()
	root.add_child(root3d)
	for n in ["citizen_02", "citizen_04", "citizen_06", "citizen_08", "citizen_01", "citizen_03"]:
		var p := CharacterBody3D.new()
		p.set_script(load("res://scripts/landly_human_npc.gd"))
		p.set_meta("npc_model", load("res://assets/world/landly_city/models/people/%s.glb" % n))
		p.set_meta("npc_path", [Vector3.ZERO, Vector3(0, 0, 20)])
		p.set_meta("npc_mode", "walk")
		root3d.add_child(p)
		await process_frame
		var female: bool = n in LandlyHumanNPC.FEMALE_MODELS
		if female:
			check(p.catwalks and p.current_anim == "catwalk", "%s (woman) catwalks (%s)" % [n, p.current_anim])
		else:
			check(not p.catwalks and p.current_anim == "walk", "%s (man) walks normally" % n)
	print("RESULT failures=%d" % failures)
	quit(failures)
