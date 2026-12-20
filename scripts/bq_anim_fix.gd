extends Node
## OWNER FIX (20 Dec 2026): "Ziking folds his arms and all the NPCs too".
## Every hero, citizen, bodyguard and gang member clasped their hands in front of the body because their
## Mixamo clips were made for a different rest pose. This service swaps the broken everyday clips (idle, walk,
## run, sprint, talk, pistol idle/aim/shoot, punches, sit, drive, swim...) for Quaternius' Universal Animation
## Library (CC0) baked onto each body by tools/anim_retarget/bake_ual.gd -> assets/animations/retarget/<model>.res.
## It works on every AnimationPlayer that enters the game, so no character script has to know about it.
## Power moves (speed_run, shockwave, sword combos...) keep the hero's own clip.

const DIR := "res://assets/animations/retarget/"
var _cache := {}   # model name -> AnimationLibrary or null

func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(n: Node) -> void:
	if n is AnimationPlayer:
		fix(n)   # right away, before a script builds catwalks / loops from these clips

static func model_name(ap: AnimationPlayer) -> String:
	var o: Node = ap.owner
	while o != null:
		var f := String(o.scene_file_path)
		if f.ends_with(".glb"):
			return f.get_file().get_basename()
		o = o.owner
	return ""

func fix(ap: AnimationPlayer) -> bool:
	if not is_instance_valid(ap):
		return false
	var name := model_name(ap)
	if name == "":
		return false
	if not _cache.has(name):
		var p := DIR + name + ".res"
		_cache[name] = load(p) if ResourceLoader.exists(p) else null
	var lib := _cache[name] as AnimationLibrary
	if lib == null or ap.get_animation_library_list().is_empty():
		return false
	var dl := ap.get_animation_library(ap.get_animation_library_list()[0])
	if dl.get_meta("bq_ual", false):
		return true
	var playing := String(ap.current_animation)
	var pos := ap.current_animation_position if playing != "" else 0.0
	for a in lib.get_animation_list():
		if dl.has_animation(a) or a in ["idle", "walk", "run", "talk"]:
			dl.add_animation(a, lib.get_animation(a))
	dl.set_meta("bq_ual", true)
	if playing != "" and ap.has_animation(playing):
		ap.play(playing)
		ap.seek(minf(pos, ap.current_animation_length), true)
	return true
