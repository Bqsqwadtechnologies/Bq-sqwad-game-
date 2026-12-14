extends Node

signal mission_changed(title: String, objective: String, xp_reward: int)
signal mission_completed(xp_reward: int)
signal all_missions_completed

const REWARD_SCREEN := preload("res://scripts/end_of_mission_screen.gd")

const MISSIONS := [
	{
		"title": "Signal in Landly City",
		"objective": "Investigate the anomalous telemetry beacon on Commercial Boulevard.",
		"xp": 150,
		"center": Vector3(26.0, 0.1, -26.0),
		"prompt": "INVESTIGATE TELEMETRY"
	},
	{
		"title": "Secure Tactical Arena",
		"objective": "Defeat Overlord Vortex or secure the relay in the Tactical Arena.",
		"xp": 200,
		"center": Vector3(-36.0, 0.1, -36.0),
		"prompt": "SECURE RELAY"
	},
	{
		"title": "Report to BQ Sqwad HQ",
		"objective": "Return to the BQ Sqwad HQ entrance canopy to deliver intelligence.",
		"xp": 350,
		"center": Vector3(0.0, 0.1, 38.0),
		"prompt": "UPLOAD INTEL"
	},
	{
		"title": "Dark Horizon: Power Substation",
		"objective": "Overlord Vortex left an auxiliary grid node active. Neutralize and reboot the relay.",
		"xp": 300,
		"center": Vector3(45.0, 0.1, -45.0),
		"prompt": "REBOOT GRID"
	},
	{
		"title": "Dark Horizon: Cipher Bastion",
		"objective": "Decrypt the scrambled communications terminal in Commercial Alley.",
		"xp": 400,
		"center": Vector3(-20.0, 0.1, 20.0),
		"prompt": "DECRYPT DATA"
	},
	{
		"title": "Dark Horizon: Skyward Extraction",
		"objective": "Assemble the squad at the BQ Sqwad HQ Skydeck for tactical debrief.",
		"xp": 500,
		"center": Vector3(0.0, 0.1, 44.0),
		"prompt": "SECURE SKYDECK"
	}
]

var active_mission := false
var mission_index := 0
var mission_title := ""
var objective := ""
var xp_reward := 0
var objective_reached := false
var accumulated_xp := 0

var objective_marker: LandlyObjectiveMarker

func _ready() -> void:
	call_deferred("_setup_marker_and_start")

func _setup_marker_and_start() -> void:
	var main_scene := get_tree().current_scene
	if main_scene != null:
		objective_marker = main_scene.get_node_or_null("LandlyObjectiveMarker") as LandlyObjectiveMarker
		var boss := main_scene.find_child("OverlordVortex", true, false)
		if boss != null and boss.has_signal("defeated"):
			boss.connect("defeated", Callable(self, "_on_boss_defeated"))
	var start_idx := 0
	if has_node("/root/BQGameState"):
		var state := get_node("/root/BQGameState")
		if "selected_mission_index" in state:
			start_idx = int(state.selected_mission_index)
	start_mission(start_idx)

func _on_boss_defeated() -> void:
	if active_mission and mission_index == 1:
		complete_current_mission()

func start_mission(index: int) -> void:
	if index >= MISSIONS.size():
		active_mission = false
		mission_title = "Landly City Cleared"
		objective = "All sector objectives secured. City status: SECURED."
		xp_reward = 0
		mission_changed.emit(mission_title, objective, xp_reward)
		all_missions_completed.emit()
		if objective_marker != null:
			objective_marker.visible = false
		
		# Automatically spawn reward debriefing screen
		await get_tree().create_timer(3.0).timeout
		var reward_screen := REWARD_SCREEN.new()
		reward_screen.total_xp = accumulated_xp if accumulated_xp > 0 else 700
		var main_scene := get_tree().current_scene
		if main_scene != null:
			var char_sys := main_scene.get_node_or_null("Player/CharacterSystem")
			if char_sys != null and char_sys.has_method("get_active_character"):
				reward_screen.hero_name = String(char_sys.get_active_character().get("codename", "Ziking"))
			main_scene.add_child(reward_screen)
		return

	mission_index = clampi(index, 0, MISSIONS.size() - 1)
	var mission: Dictionary = MISSIONS[mission_index]
	active_mission = true
	objective_reached = false
	mission_title = String(mission.get("title", "Mission"))
	objective = String(mission.get("objective", "Complete the objective."))
	xp_reward = int(mission.get("xp", 100))
	mission_changed.emit(mission_title, objective, xp_reward)

	var marker_pos: Vector3 = mission.get("center", Vector3.ZERO)
	var prompt: String = mission.get("prompt", "INVESTIGATE")
	if objective_marker != null:
		objective_marker.visible = true
		objective_marker.set_marker_position(marker_pos, prompt)

func start_first_mission() -> void:
	accumulated_xp = 0
	start_mission(0)

func update_player_position(player_position: Vector3) -> void:
	if not active_mission or objective_reached:
		return

	var mission: Dictionary = MISSIONS[mission_index]
	var mission_center: Vector3 = mission.get("center", Vector3.ZERO)
	var distance := Vector2(player_position.x, player_position.z).distance_to(Vector2(mission_center.x, mission_center.z))

	if distance <= 6.0:
		objective_reached = true
		var is_mobile := OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
		var hint := "Tap ACTION" if is_mobile else "Press E"
		objective = "Target in reach! %s to %s." % [hint, mission.get("prompt", "investigate")]
		mission_changed.emit(mission_title, objective, xp_reward)

func complete_current_mission() -> void:
	if not active_mission:
		return
	active_mission = false
	accumulated_xp += xp_reward
	var state := get_node_or_null("/root/BQGameState")
	if state != null and state.has_method("mark_mission_complete"):
		state.mark_mission_complete(mission_index, MISSIONS.size())
	var progression := get_parent().get_node_or_null("ProgressionSystem")
	if progression != null and progression.has_method("add_xp"):
		progression.add_xp(xp_reward)

	mission_completed.emit(xp_reward)
	
	# Brief delay before transitioning to next objective
	await get_tree().create_timer(1.2).timeout
	start_mission(mission_index + 1)
