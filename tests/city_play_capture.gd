extends SceneTree
## Plays the city level with EP and saves screenshots while he walks, runs, jumps, attacks and uses powers.
## Needs a display (use xvfb-run). Example:
##   xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --script res://tests/city_play_capture.gd -- /tmp/shots
## Prints the player position/animation per step so the run can be checked without looking at images.

var out_dir := "/tmp/shots"
var level: Node
var player: CharacterBody3D
var frame := 0
var step := 0
var step_frame := 0
var log_lines: PackedStringArray = []
var anims_seen := {}
var errors := 0

# [name, frames, actions held, camera yaw degrees or null, one-shot action at start]
var STEPS := [
	["spawn_idle", 50, [], 180.0, ""],
	["walk_to_hq", 70, ["move_forward"], 180.0, ""],
	["run_sprint", 70, ["move_forward", "sprint"], 180.0, ""],
	["turn_left_walk", 50, ["move_left"], 180.0, ""],
	["jump", 30, ["move_forward"], 180.0, "jump"],
	["attack", 30, [], 180.0, "attack"],
	["blade_shot", 35, [], 180.0, "ability_primary"],
	["speed_burst", 35, ["move_forward"], 180.0, "ability_secondary"],
	["dash", 30, ["move_forward"], 180.0, "dash"],
	["look_back_gate", 40, [], 0.0, ""],
	["side_view", 40, ["move_right"], 90.0, ""],
]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var state := root.get_node_or_null("BQGameState")
	if state != null:
		state.active_character_id = "ep"
	level = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(level)
	current_scene = level

func _process(_delta: float) -> bool:
	frame += 1
	if player == null:
		player = level.get_node_or_null("Player") as CharacterBody3D
		if player == null:
			return false
		var cs := player.get_node_or_null("CharacterSystem")
		if cs != null and cs.active_character_id != "ep":
			cs.select_character("ep")
	if frame < 30:
		return false  # let the level settle
	if step >= STEPS.size():
		_release_all()
		var f := FileAccess.open(out_dir + "/log.txt", FileAccess.WRITE)
		f.store_string("\n".join(log_lines))
		print("\n".join(log_lines))
		print("CAPTURE DONE")
		quit(0)
		return true
	var s: Array = STEPS[step]
	if step_frame == 0:
		_release_all()
		for a in s[2]:
			Input.action_press(a)
		if s[3] != null:
			player.camera_yaw = deg_to_rad(float(s[3]))
			var rig := player.get_node_or_null("CameraRig") as Node3D
			if rig != null:
				rig.rotation = Vector3(player.camera_pitch, player.camera_yaw, 0)
		if String(s[4]) != "":
			Input.action_press(s[4])
	elif step_frame == 2 and String(s[4]) != "":
		Input.action_release(s[4])
	step_frame += 1
	var pres0 := player.get_node_or_null("CharacterPresentation")
	if pres0 != null and pres0.animation_player != null and pres0.animation_player.current_animation != "":
		anims_seen[pres0.animation_player.current_animation] = true
	if step_frame in [int(s[1] / 2), int(s[1]) - 1]:
		var img := root.get_viewport().get_texture().get_image()
		var name := "%02d_%s_%d" % [step, s[0], step_frame]
		img.save_jpg(out_dir + "/" + name + ".jpg", 0.85)
		var anim := ""
		var pres := player.get_node_or_null("CharacterPresentation")
		if pres != null and pres.animation_player != null:
			anim = pres.animation_player.current_animation
		log_lines.append("%s pos=%s on_floor=%s vel=%.2f anim=%s" % [name, str(player.global_position.snapped(Vector3(0.01, 0.01, 0.01))), str(player.is_on_floor()), Vector2(player.velocity.x, player.velocity.z).length(), anim])
	if step_frame >= int(s[1]):
		log_lines.append("%s animations played: %s" % [s[0], ", ".join(anims_seen.keys())])
		anims_seen.clear()
		step += 1
		step_frame = 0
	return false

func _release_all() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "sprint", "jump", "attack", "ability_primary", "ability_secondary", "dash"]:
		Input.action_release(a)
