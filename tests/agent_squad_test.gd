extends SceneTree
# Hired agents really come and fight: sniper (rooftop/overwatch, sniper rifle), bomber (proximity bombs),
# convoy escorts; contracts count down one game per completed mission; agents leave when it hits 0.
var failures: Array[String] = []
func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond: failures.append(msg)
func _initialize() -> void:
	_run.call_deferred()

class Dummy extends Node3D:
	var health := 400
	var defeated_state := false
	func take_damage(a: int) -> void:
		health -= a
		if health <= 0: defeated_state = true
	func _is_engaged() -> bool: return true

func _run() -> void:
	var state := root.get_node("BQGameState")
	state.credits = 5000
	state.hired_agents = {"bomber": 0, "sniper": 0, "convoy": 0, "guards": 0}
	var world := Node3D.new(); world.name = "World"; root.add_child(world); current_scene = world
	var city := Node3D.new(); city.name = "LandlyCity"; world.add_child(city)
	var fb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new()
	bx.size = Vector3(200, 1, 200); cs.shape = bx; cs.position = Vector3(0, -0.5, 0); fb.add_child(cs); world.add_child(fb)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	player.name = "Player"; world.add_child(player)
	await process_frame
	player.get_node("CharacterSystem").select_character("ziking")
	await create_timer(1.0).timeout
	var squad = player.get_node_or_null("AgentSquad")
	_check(squad != null, "every hero carries an AgentSquad")
	if squad == null:
		_end(state); return
	_check(not is_instance_valid(squad.sniper), "no sniper before hiring")
	_check(state.hire_agent("hire_agent_sniper")["ok"], "sniper agent hired with credits")
	state.hire_agent("hire_agent_bomber")
	state.hire_agent("hire_convoy_5games")
	await create_timer(2.5).timeout
	_check(is_instance_valid(squad.sniper), "SNIPER AGENT comes to overwatch")
	_check(is_instance_valid(squad.sniper) and BQStr.of(squad.sniper.loadout.get("gun")) == "sniper", "sniper carries a sniper rifle")
	_check(is_instance_valid(squad.sniper) and squad.sniper.global_position.distance_to(player.global_position) > 10.0, "sniper keeps range from the hero")
	_check(is_instance_valid(squad.bomber), "BOMBER AGENT walks with the hero")
	_check(squad.convoy.size() == 2, "CONVOY: two armed escorts follow (%d)" % squad.convoy.size())
	var enemy := Dummy.new(); enemy.add_to_group("enemies"); world.add_child(enemy)
	enemy.global_position = player.global_position + Vector3(0, 0, 12)
	await create_timer(6.0).timeout
	_check(enemy.health < 400, "agents shoot the attacking enemy (health %d)" % enemy.health)
	_check(squad.bombs_laid >= 1, "bomber laid a proximity bomb on the enemy's path (%d)" % squad.bombs_laid)
	var e2 := Dummy.new(); e2.add_to_group("enemies"); world.add_child(e2)
	var bomb: Node3D = squad.lay_bomb(player.global_position + Vector3(20, 0, 0))
	await create_timer(0.8).timeout
	e2.global_position = bomb.global_position
	await create_timer(0.3).timeout
	_check(e2.health < 400, "an enemy stepping on the bomb is blasted (health %d)" % e2.health)
	var before := int(state.hired_agents["sniper"])
	state.register_mission_completion(100)
	_check(int(state.hired_agents["sniper"]) == before - 1, "a finished mission uses one game of the contract")
	state.hired_agents = {"bomber": 0, "sniper": 0, "convoy": 0, "guards": 0}
	state.profile_changed.emit()
	await create_timer(1.5).timeout
	_check(not is_instance_valid(squad.sniper) and not is_instance_valid(squad.bomber) and squad.convoy.is_empty(), "agents leave when the contract ends")
	_end(state)

func _end(state: Node) -> void:
	state.hired_agents = {"bomber": 0, "sniper": 0, "convoy": 0, "guards": 0}
	state.save_profile()
	print("AGENT SQUAD: %d failure(s)" % failures.size())
	quit(failures.size())
