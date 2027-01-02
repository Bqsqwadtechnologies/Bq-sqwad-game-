extends SceneTree
## Phone pass (Jan 2027): page-compresses every baked UAL clip in assets/animations/retarget/*.res
## (smaller download + less phone memory). "walk" stays editable: BQCatwalk builds the catwalk from it.
## Re-run after tools/anim_retarget/bake_ual.gd.  godot --headless --script res://tools/ai/compress_retarget.gd
func _init() -> void:
	var dir := "res://assets/animations/retarget/"
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".res"):
			continue
		var lib := load(dir + f) as AnimationLibrary
		var n := 0
		for a in lib.get_animation_list():
			var anim := lib.get_animation(a)
			if a == "walk" or anim.get_track_count() == 0 or anim.track_is_compressed(0):
				continue
			anim.compress()
			n += 1
		var err := ResourceSaver.save(lib, dir + f, ResourceSaver.FLAG_COMPRESS)
		print("RETARGET ", f, " compressed ", n, " err ", err)
	quit()
