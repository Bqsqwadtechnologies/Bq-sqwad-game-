extends Node

signal mission_changed(title: String, objective: String, xp_reward: int)
signal mission_completed(xp_reward: int)
signal all_missions_completed

const REWARD_SCREEN := preload("res://scripts/end_of_mission_screen.gd")

## All missions live in BQMissionCatalog (shared with the homepage).
const MISSIONS = BQMissionCatalog.MISSIONS
const ENEMY_SCENE := preload("res://scenes/enemy_prototype.tscn")

var active_mission := false
var mission_index := 0
var mission_title := ""
var objective := ""
var xp_reward := 0
var objective_reached := false
var accumulated_xp := 0

var objective_marker: LandlyObjectiveMarker
## squad missions: the gang spawned for this mission
var squad: Array[Node] = []
var squad_total := 0
var squad_defeated := 0
## patrol missions: which checkpoint is next, and the clock
var patrol_step := 0
var uplink: BQUplinkSetPiece   # "uplink" missions: the planted mast (null until ACTION at the marker)
var time_left := 0.0
var _clock_accum := 0.0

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
	var gs_t := get_node_or_null("/root/BQGameState")
	tier_number = gs_t.mission_tier(mission_index) if gs_t != null and gs_t.has_method("mission_tier") else 1
	var tier_info := current_tier()
	xp_reward = int(round(int(mission.get("xp", 100)) * float(tier_info.get("xp", 1.0))))
	if tier_number > 1:
		mission_title += "  •  TIER %d %s" % [tier_number, String(tier_info.get("name", "")).to_upper()]
	mission_changed.emit(mission_title, objective, xp_reward)

	_clear_squad()
	_clear_uplink()
	patrol_step = 0
	time_left = float(mission.get("time_limit", 0))
	var marker_pos: Vector3 = mission.get("center", Vector3.ZERO)
	var prompt: String = mission.get("prompt", "INVESTIGATE")
	match mission_type():
		"squad":
			_spawn_squad(mission)
			_refresh_objective()
		"patrol":
			marker_pos = _patrol_point(0)
			prompt = "CHECKPOINT 1"
			_refresh_objective()
	if objective_marker != null:
		objective_marker.visible = true
		objective_marker.set_marker_position(marker_pos, prompt)
	if BQMissionCatalog.opens_chapter(mission_index):
		var ch := BQMissionCatalog.chapter_of(mission_index)
		var gs := get_node_or_null("/root/BQGameState")
		if gs != null:
			gs.notification_requested.emit(String(ch["title"]), String(ch["story"]))

func start_first_mission() -> void:
	accumulated_xp = 0
	start_mission(0)

func update_player_position(player_position: Vector3) -> void:
	if not active_mission or objective_reached:
		return

	var mission: Dictionary = MISSIONS[mission_index]
	if mission_type() == "squad":
		return   # finished by defeating the gang, not by walking up
	if mission_type() == "uplink" and uplink != null:
		_last_hero_pos = player_position
		return   # the set piece runs it from here (see _process)
	var mission_center: Vector3 = mission.get("center", Vector3.ZERO)
	if mission_type() == "patrol":
		mission_center = _patrol_point(patrol_step)
		var d := Vector2(player_position.x, player_position.z).distance_to(Vector2(mission_center.x, mission_center.z))
		if d <= 6.0 and patrol_step < _patrol_count() - 1:
			patrol_step += 1
			_play_checkpoint()
			if objective_marker != null:
				var last := patrol_step == _patrol_count() - 1
				objective_marker.set_marker_position(_patrol_point(patrol_step), String(mission.get("prompt", "FINISH")) if last else "CHECKPOINT %d" % (patrol_step + 1))
			_refresh_objective()
			return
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
	if mission_type() == "uplink" and uplink == null:
		if objective_reached:
			_plant_uplink()
		return
	if not marker_can_complete():
		return
	active_mission = false
	time_left = 0.0
	accumulated_xp += xp_reward
	var state := get_node_or_null("/root/BQGameState")
	if state != null and state.has_method("mark_mission_complete"):
		state.mark_mission_complete(mission_index, MISSIONS.size())
	if state != null and state.has_method("clear_mission_tier"):
		state.clear_mission_tier(mission_index, tier_number)
	var progression := get_parent().get_node_or_null("ProgressionSystem")
	if progression != null and progression.has_method("add_xp"):
		progression.add_xp(xp_reward)
	# the BQ credits the mission card promises (shown on the card but never paid before Jan 2027)
	var credit_reward := int(round(int(MISSIONS[mission_index].get("credits", 0)) * float(current_tier().get("xp", 1.0))))
	if state != null and state.has_method("add_credits") and credit_reward > 0:
		state.add_credits(credit_reward)

	mission_completed.emit(xp_reward)
	# CAREER RESULTS + rewarded ad break (owner 22 Dec: after every mission, win or fail)
	BQTierResults.present(self, {"title": "CAREER — MISSION %d of %d" % [mission_index + 1, MISSIONS.size()],
		"outcome": "MISSION COMPLETE", "good": true, "placement": "career",
		"rows": [["Mission", mission_title], ["Tier", tier_number], ["Career XP", accumulated_xp]], "xp": xp_reward, "credits": credit_reward})
	
	# Brief delay before transitioning to next objective
	await get_tree().create_timer(1.2).timeout
	start_mission(mission_index + 1)

# ------------------------------------------------------------------ mission types
func mission_type() -> String:
	if mission_index < 0 or mission_index >= MISSIONS.size():
		return "reach"
	return String(MISSIONS[mission_index].get("type", "reach"))

## The objective marker / ACTION may only finish a mission once its job is done.
func marker_can_complete() -> bool:
	match mission_type():
		"squad": return squad_total > 0 and squad_defeated >= squad_total
		"patrol": return patrol_step >= _patrol_count() - 1 and objective_reached
		"uplink": return uplink != null and uplink.done
	return true

func _patrol_count() -> int:
	return Array(MISSIONS[mission_index].get("points", [])).size()

func _patrol_point(i: int) -> Vector3:
	var pts: Array = MISSIONS[mission_index].get("points", [])
	return pts[clampi(i, 0, pts.size() - 1)] if not pts.is_empty() else MISSIONS[mission_index].get("center", Vector3.ZERO)

func _spawn_squad(mission: Dictionary) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var center: Vector3 = mission.get("center", Vector3.ZERO)
	var kinds: Array = mission.get("squad", []).duplicate()
	# MISSION TIERS: every player plays each mission at their own tier; higher tiers = more, stronger enemies
	var t := current_tier()
	for x in int(t.get("extra_enemies", 0)):
		kinds.append("elite_guard" if x % 2 == 0 else String(kinds[x % maxi(1, kinds.size())]) if not kinds.is_empty() else "city_guard")
	squad_total = kinds.size()
	squad_defeated = 0
	for i in kinds.size():
		var e := ENEMY_SCENE.instantiate()
		e.set("enemy_type", String(kinds[i]))
		e.set_meta("tier_health", float(t.get("enemy_health", 1.0)))
		e.set_meta("tier_damage", float(t.get("enemy_damage", 1.0)))
		e.name = "MissionGang%d" % i
		var ang := TAU * float(i) / float(maxi(1, kinds.size()))
		e.position = center + Vector3(cos(ang) * 4.5, 0.9, sin(ang) * 4.5)
		if String(kinds[i]) == "boss":
			e.position = center + Vector3(0, 0.9, 0)
			e.set("patrol_radius", 8.0)
		scene.add_child(e)
		squad.append(e)
		if e.has_signal("defeated"):
			e.defeated.connect(_on_gang_member_defeated, CONNECT_ONE_SHOT)

func _on_gang_member_defeated() -> void:
	if not active_mission or mission_type() != "squad":
		return
	squad_defeated = mini(squad_defeated + 1, squad_total)
	_refresh_objective()
	if squad_defeated >= squad_total:
		complete_current_mission()

# ------------------------------------------------------------------ uplink (Chapter 4 set piece)
var _last_hero_pos := Vector3.INF
var _uplink_pct_shown := -1

func _plant_uplink() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var m: Dictionary = MISSIONS[mission_index]
	var t := current_tier()
	uplink = BQUplinkSetPiece.new()
	uplink.name = "BQUplink"
	uplink.tier_health = float(t.get("enemy_health", 1.0))
	uplink.tier_damage = float(t.get("enemy_damage", 1.0))
	uplink.extra_enemies = int(t.get("extra_enemies", 0))
	scene.add_child(uplink)
	var c: Vector3 = m.get("center", Vector3.ZERO)
	uplink.global_position = Vector3(c.x, 0.0, c.z)
	uplink.finished.connect(_on_uplink_finished, CONNECT_ONE_SHOT)
	uplink.wave_started.connect(func(n: int):
		var gs := get_node_or_null("/root/BQGameState")
		if gs != null:
			gs.notification_requested.emit("WAVE %d" % n, "Vortex fighters incoming - hold the uplink!"))
	if objective_marker != null:
		objective_marker.visible = false
	_play_checkpoint()
	_refresh_objective()

func _on_uplink_finished() -> void:
	await get_tree().create_timer(1.5).timeout
	complete_current_mission()
	if is_instance_valid(uplink):
		var u := uplink
		get_tree().create_timer(6.0).timeout.connect(func():
			if is_instance_valid(u):
				u.cleanup()
				u.queue_free())
	uplink = null

func _clear_uplink() -> void:
	if is_instance_valid(uplink):
		uplink.cleanup()
		uplink.queue_free()
	uplink = null
	_last_hero_pos = Vector3.INF
	_uplink_pct_shown = -1

func _clear_squad() -> void:
	for e in squad:
		if is_instance_valid(e) and not bool(e.get("defeated_state")):
			e.queue_free()
	squad.clear()
	squad_total = 0
	squad_defeated = 0

func _refresh_objective() -> void:
	var m: Dictionary = MISSIONS[mission_index]
	match mission_type():
		"squad":
			objective = "%s  (%d / %d defeated)" % [String(m.get("objective", "")), squad_defeated, squad_total]
		"uplink":
			if uplink == null:
				objective = String(m.get("objective", ""))
			elif uplink.emp_fired:
				objective = "EMP PULSE! The jam is broken."
			elif not uplink.holding:
				objective = "UPLINK PAUSED at %d %%  -  get back inside the blue ring!" % int(uplink.progress * 100.0)
			else:
				objective = "UPLOADING %d %%  -  stay in the ring  •  %d attackers" % [int(uplink.progress * 100.0), uplink.alive_enemies()]
		"patrol":
			objective = "%s  Checkpoint %d / %d" % [String(m.get("objective", "")), patrol_step + 1, _patrol_count()]
			if time_left > 0.0:
				objective += "  •  %d s left" % int(ceil(time_left))
	mission_changed.emit(mission_title, objective, xp_reward)

func _play_checkpoint() -> void:
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null and sfx.has_method("play"):
		sfx.call("play", "ui_confirm")

func _process(delta: float) -> void:
	if active_mission and uplink != null and mission_type() == "uplink":
		var hp := _last_hero_pos
		if hp == Vector3.INF:
			var sc := get_tree().current_scene
			var pl := sc.get_node_or_null("Player") as Node3D if sc != null else null
			hp = pl.global_position if pl != null else uplink.global_position
		uplink.tick(delta, hp)
		_last_hero_pos = Vector3.INF
		var shown := int(uplink.progress * 100.0) * 10 + (1 if uplink.holding else 0)
		if shown != _uplink_pct_shown:
			_uplink_pct_shown = shown
			_refresh_objective()
		return
	if not active_mission or mission_type() != "patrol" or float(MISSIONS[mission_index].get("time_limit", 0)) <= 0.0:
		return
	time_left -= delta
	_clock_accum += delta
	if time_left <= 0.0:
		# out of time: back to the first checkpoint with a fresh clock
		var gs := get_node_or_null("/root/BQGameState")
		if gs != null:
			gs.notification_requested.emit("OUT OF TIME", "The relay locked. Back to checkpoint 1, go again!")
		BQTierResults.present(self, {"title": "CAREER — MISSION %d of %d" % [mission_index + 1, MISSIONS.size()],
			"outcome": "OUT OF TIME", "good": false, "placement": "career",
			"rows": [["Mission", mission_title], ["Checkpoints reached", patrol_step], ["Tier", tier_number]]})
		patrol_step = 0
		objective_reached = false
		time_left = float(MISSIONS[mission_index].get("time_limit", 0))
		if objective_marker != null:
			objective_marker.set_marker_position(_patrol_point(0), "CHECKPOINT 1")
		_refresh_objective()
	elif _clock_accum >= 1.0:
		_clock_accum = 0.0
		_refresh_objective()


# ------------------------------------------------------------------ tiers (BQLiveConfig mission_tiers)
var tier_number := 1

func current_tier() -> Dictionary:
	var cfg := get_node_or_null("/root/BQLiveConfig")
	return cfg.tier(tier_number) if cfg != null else {}
