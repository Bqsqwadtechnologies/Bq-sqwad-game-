extends SceneTree
# Ziking end-to-end in the real city: rigged model, every clip, Ash Steel Sword (draw / sheathe / cut / cut / spin),
# FIRE with every weapon, Control, Control Guard, Command Shockwave, melee combo, dash, hurt, defeat, respawn, hero switching.
# Run: godot --headless --path . -s res://tests/ziking_character_test.gd

const CLIPS := ["idle", "sword_idle", "walk", "run", "sprint", "talk", "jump", "attack", "kick", "block", "sword_draw", "sword_sheathe",
	"sword_attack", "sword_heavy", "shoot", "control", "control_guard", "command_wave", "rally", "dodge", "hurt", "defeat", "victory"]
var ENEMY: PackedScene
var failures: Array[String] = []
var player: CharacterBody3D
var pres: Node
var ability: Node

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _wait(sec: float) -> void:
	await create_timer(sec).timeout

func _spawn_enemy(dist: float, side := 0.0) -> Node3D:
	var e := ENEMY.instantiate() as Node3D
	current_scene.add_child(e)
	e.set_physics_process(false)
	e.global_position = player.global_position + player.global_transform.basis.z * dist + player.global_transform.basis.x * side
	await _frames(3)
	return e

func _clip() -> String:
	var ap := pres.animation_player as AnimationPlayer
	return String(ap.current_animation) if ap != null else ""

func _run() -> void:
	ENEMY = load("res://scenes/enemy_prototype.tscn")
	root.get_node("BQGameState").set_active_character("ziking")
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(25)
	var scene := current_scene
	player = scene.get_node("Player") as CharacterBody3D
	var system := player.get_node("CharacterSystem")
	ability = player.get_node("AbilitySystem")
	var combat := player.get_node("CombatSystem")
	pres = player.get_node("CharacterPresentation")
	system.select_character("ziking")
	await _frames(8)
	for n in scene.get_children():
		if n.has_method("take_damage") and n != player:
			n.queue_free()
	await _frames(3)
	player.set_physics_process(false)
	player.global_position = Vector3(0, 1, -10)
	player.rotation = Vector3(0, 0.6, 0)

	# --- model
	_check(String(system.get_active_character().get("id")) == "ziking", "Ziking is the active hero")
	_check(pres.imported_model != null, "Ziking GLB model loaded")
	var ap := pres.animation_player as AnimationPlayer
	_check(ap != null, "model has an AnimationPlayer")
	var missing: Array = []
	for c in CLIPS:
		if not ap.has_animation(c):
			missing.append(c)
	_check(missing.is_empty(), "all %d Ziking clips present %s" % [CLIPS.size(), str(missing) if not missing.is_empty() else ""])
	for c in ["idle", "sword_idle", "walk", "run", "sprint"]:
		_check(ap.get_animation(c).loop_mode == Animation.LOOP_LINEAR, "%s loops" % c)
	var skels: Array = pres.imported_model.find_children("*", "Skeleton3D", true, false)
	_check(skels.size() == 1 and (skels[0] as Skeleton3D).get_bone_count() >= 29, "one skeleton with %d bones" % ((skels[0] as Skeleton3D).get_bone_count() if skels.size() > 0 else 0))
	var sk := skels[0] as Skeleton3D
	for b in ["hips", "spine.001", "chest", "head", "fingers.R", "thumb.L", "toe.R", "weapon.R", "sword_back", "muzzle.R"]:
		_check(sk.find_bone(b) >= 0, "bone %s" % b)
	var aabb := AABB()
	var first := true
	for mi in pres.imported_model.find_children("Ziking_Mesh*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		aabb = a if first else aabb.merge(a)
		first = false
	_check(not first and aabb.size.y > 1.7 and aabb.size.y < 2.05, "Ziking is human-sized (%.2f m)" % aabb.size.y)
	var feet: float = aabb.position.y - player.global_position.y
	_check(absf(feet) < 0.15, "feet at the ground (offset %.2f m)" % feet)

	# --- sword starts sheathed on his back
	_check(pres.has_sword_model(), "Ash Steel Sword is part of the model")
	_check(not pres.is_hand_sword_visible(), "sword starts sheathed (not in his hand)")
	var back: Node3D = pres.imported_model.find_child("Ziking_Sword_Back", true, false) as Node3D
	_check(back != null and back.visible, "sheathed sword visible on his back")
	_check(pres.imported_model.find_child("Ziking_Scabbard", true, false) != null, "scabbard on his back")
	var weapons: Array = ability.get_weapons()
	_check(weapons.has("Ash Steel Sword") and weapons.has("Advanced Sidearm") and weapons.has("Advanced Heavy Weapon"), "weapons: %s" % str(weapons))

	# --- FIRE with the sidearm
	ability.select_weapon(weapons.find("Advanced Sidearm"))
	await _frames(2)
	var e := await _spawn_enemy(15.0)
	var h0: int = e.health
	ability.fire_ready = true
	ability.use_fire()
	await _frames(3)
	_check(is_instance_valid(e) and e.health < h0, "FIRE (Advanced Sidearm) hits enemy 15 m ahead")
	_check(_clip() == "shoot", "FIRE plays the shoot clip (got %s)" % _clip())
	e.queue_free()
	await _wait(0.6)
	ability.select_weapon(weapons.find("Advanced Heavy Weapon"))
	e = await _spawn_enemy(20.0)
	h0 = e.health
	ability.fire_ready = true
	ability.use_fire()
	await _frames(3)
	_check(is_instance_valid(e) and h0 - e.health >= 40, "FIRE (Advanced Heavy Weapon) hits hard (%d)" % (h0 - e.health))
	e.queue_free()
	await _wait(0.6)

	# --- draw the sword
	ability.select_weapon(weapons.find("Ash Steel Sword"))
	await _frames(2)
	_check(_clip() == "sword_draw", "selecting the sword plays sword_draw (got %s)" % _clip())
	await _wait(0.45)
	_check(pres.is_hand_sword_visible() and not back.visible, "sword now in his hand, back sheath empty")
	await _wait(0.6)
	await _frames(3)
	_check(_clip() == "sword_idle", "standing with the sword drawn plays sword_idle (got %s)" % _clip())
	var mobile := scene.get_node_or_null("MobileControls")
	if mobile != null and mobile.buttons_dict.has("fire"):
		mobile._refresh_hero_labels()
		_check(mobile.button_caption("fire") == "SLASH", "FIRE button reads SLASH with the sword out")
		_check(mobile.button_caption("weapon").contains("SWORD"), "WEAPON button shows SWORD")

	# --- sword combo: cut, cut, spin slash (hits all round)
	e = await _spawn_enemy(2.2)
	var behind := await _spawn_enemy(-2.0)
	h0 = e.health
	var hb: int = behind.health
	ability.fire_ready = true
	ability.use_fire()
	await _frames(3)
	_check(is_instance_valid(e) and e.health == h0 - 38, "sword cut 1 hits enemy in front (38)")
	_check(_clip() == "sword_attack", "cut plays sword_attack (got %s)" % _clip())
	_check(is_instance_valid(behind) and behind.health == hb, "cut 1 does not hit enemy behind")
	await _wait(0.4)
	ability.fire_ready = true
	ability.use_fire()
	await _frames(3)
	_check(is_instance_valid(e) and e.health == h0 - 76, "sword cut 2 hits (76 total)")
	await _wait(0.4)
	ability.fire_ready = true
	ability.use_fire()
	await _frames(3)
	_check(is_instance_valid(behind) and behind.health < hb, "3rd press: spin slash hits enemy BEHIND him too")
	_check(not is_instance_valid(e) or e.health <= 0 or e.defeated_state, "spin slash finishes the front enemy")
	_check(_clip() == "sword_heavy", "spin slash plays sword_heavy (got %s)" % _clip())
	if is_instance_valid(e): e.queue_free()
	if is_instance_valid(behind): behind.queue_free()
	await _wait(1.6)
	# combo resets after a pause
	e = await _spawn_enemy(2.2)
	h0 = e.health
	ability.fire_ready = true
	ability.use_fire()
	await _frames(3)
	_check(ability.sword_combo == 1 and is_instance_valid(e) and e.health == h0 - 38, "combo restarts at cut 1 after a pause")
	e.queue_free()
	await _wait(1.6)

	# --- sheathe
	ability.select_weapon(weapons.find("Advanced Sidearm"))
	await _frames(2)
	_check(_clip() == "sword_sheathe", "switching away plays sword_sheathe (got %s)" % _clip())
	await _wait(0.45)
	_check(not pres.is_hand_sword_visible() and back.visible, "sword back in the sheath")
	await _wait(0.6)

	# --- melee: jab-cross, then kick on the 3rd press
	e = await _spawn_enemy(2.5)
	h0 = e.health
	combat.can_attack = true
	combat._attack()
	await _frames(3)
	_check(is_instance_valid(e) and e.health < h0, "close combat hits enemy in front")
	_check(_clip() == "attack", "close combat plays attack (got %s)" % _clip())
	e.queue_free()
	for i in 2:
		await _wait(0.7)
		combat.can_attack = true
		combat._attack()
		await _frames(2)
	_check(_clip() == "kick", "3rd close-combat press is a front kick (got %s)" % _clip())
	await _wait(1.0)

	# --- Control
	e = await _spawn_enemy(4.0)
	ability.primary_ready = true
	ability.use_primary()
	await _frames(3)
	_check(is_instance_valid(e) and e.control_time_remaining > 0.0, "CONTROL locks the enemy in front")
	_check(_clip() == "control", "CONTROL plays control (got %s)" % _clip())
	e.queue_free()
	await _wait(1.3)
	ability.primary_ready = true
	ability.use_primary()
	await _frames(3)
	_check(_clip() == "control", "CONTROL still animates with nobody in range")
	await _wait(1.3)

	# --- Control Guard
	ability.secondary_ready = true
	ability.use_secondary()
	await _frames(3)
	_check(ability.invulnerable, "GUARD makes him invulnerable")
	_check(_clip() == "control_guard", "GUARD animation plays at once (got %s)" % _clip())
	var hp: int = player.health
	player.take_damage(30)
	_check(player.health == hp, "no damage taken while guarded")
	await _wait(3.2)
	_check(not ability.invulnerable, "guard ends after 3 s")

	# --- Command Shockwave
	var ring: Array = []
	for i in 4:
		var ang := TAU * i / 4.0
		ring.append(await _spawn_enemy(cos(ang) * 4.0, sin(ang) * 4.0))
	var far := await _spawn_enemy(14.0)
	var hfar: int = far.health
	ability.ultimate_ready = true
	ability.use_ultimate()
	await _frames(3)
	var all_hit := true
	for r in ring:
		all_hit = all_hit and is_instance_valid(r) and r.health < 100 and r.control_time_remaining > 0.0
	_check(all_hit, "SHOCK (Command Shockwave) damages and stuns every enemy around him")
	_check(is_instance_valid(far) and far.health == hfar, "shockwave does not reach 14 m away")
	_check(_clip() == "command_wave", "SHOCK plays command_wave (got %s)" % _clip())
	for r in ring + [far]:
		if is_instance_valid(r): r.queue_free()
	await _wait(1.6)

	# --- dash, hurt, defeat, respawn
	player.dash_cooldown_timer = 0.0
	player._trigger_dash()
	await _frames(2)
	_check(player.dash_direction.dot(player.global_transform.basis.z) > 0.9, "DASH goes forward")
	_check(_clip() == "dodge", "DASH plays dodge (got %s)" % _clip())
	await _wait(0.7)
	player.take_damage(10)
	await _frames(2)
	_check(_clip() == "hurt", "taking a hit plays hurt (got %s)" % _clip())
	await _wait(0.7)
	player.respawn_delay = 0.5
	if player.get_node_or_null("EPKit") != null:
		player.get_node("EPKit").revive_window = 0.5
	# owner rule (19 Dec): no refill — the hero only gets back up with the extra life, so this check holds one
	var lr := player.get_node_or_null("LifeRules")
	if lr != null:
		lr.extra_lives = 1
	player.take_damage(9999)
	await _frames(2)
	_check(_clip() == "defeat", "defeat plays when health hits 0 (got %s)" % _clip())
	await _wait(0.9)
	_check(player.health == player.max_health and not player.defeated_state, "Ziking respawns with full health")

	# --- switching heroes keeps the sword Ziking-only
	ability.select_weapon(ability.get_weapons().find("Ash Steel Sword"))
	await _wait(0.5)
	system.select_character("ep")
	await _frames(8)
	_check(pres.imported_model != null and not pres.has_sword_model(), "EP loads his own model (no Ziking sword)")
	_check(not ability.get_weapons().has("Ash Steel Sword"), "EP cannot pick the Ash Steel Sword")
	system.select_character("ziking")
	await _frames(8)
	_check(pres.has_sword_model() and not pres.is_hand_sword_visible(), "back to Ziking: sword sheathed again")
	print("RESULT: %d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
