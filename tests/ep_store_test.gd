extends SceneTree
# Headless check of EP STORE and EP's kit: buying blades, powers, guns, drones, life and coins, and that
# each purchase works in play straight away (blades fly and hit, guns use ammo, drones attack, revive works).

var failures: Array[String] = []

class Dummy extends StaticBody3D:
	var hp := 100000
	var hits := 0
	var stunned := 0.0
	func _ready() -> void:
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		cs.shape = cap
		cs.position = Vector3(0, 0.9, 0)
		add_child(cs)
	func take_damage(amount: int) -> void:
		hp -= amount
		hits += 1
	func apply_control(d: float) -> void:
		stunned = d

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _initialize() -> void:
	_run.call_deferred()

func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame

func _run() -> void:
	var gs := root.get_node("BQGameState")
	gs.credits = 0
	gs.ep_blades = 0
	gs.ep_blade_pass_until = 0.0
	gs.ep_owned.assign(["power_speed"])
	gs.ep_ammo = {}
	gs.ep_drones = {}
	gs.ep_health_boosts = 0
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as CharacterBody3D
	player.name = "Player"
	world.add_child(player)
	await process_frame
	await process_frame
	var cs := player.get_node("CharacterSystem")
	_check(cs.select_character("ep"), "EP selected")
	await _wait(5)
	var kit := player.get_node("EPKit")
	var abil := player.get_node("AbilitySystem")
	_check(kit != null and kit.is_active(), "EP kit is active for EP")
	_check(kit.store_button.visible, "EP STORE button shows for EP")
	_check(abil.get_weapons() == ["Fists", "Electric Blades", "BQ Rifle", "BQ Sniper"], "EP starts with Fists and Electric Blades (got %s)" % str(abil.get_weapons()))

	# Store UI
	kit.store_button.pressed.emit()
	await process_frame
	var store = kit.store
	_check(store.is_open(), "EP STORE opens from its button")
	for t in store.TABS:
		store.show_tab(t)
		await process_frame
		_check(store.items_for_tab(t).size() > 0, "tab %s lists items" % t)
	_check(store._ep != null and store._ep_anim != null, "store preview shows EP's 3D model with animation")
	store.show_tab("WEAPONS")
	await process_frame
	_check(store.lock_band.visible, "locked weapon shows LOCKED in the preview")
	_check(store._prop_root.get_node_or_null("PreviewGun") != null, "weapon preview puts the gun in EP's hand")

	# Not enough coins
	var r: Dictionary = store.buy("blades_30")
	_check(not r["ok"] and r["reason"] == "not_enough_credits", "buying with no coins is refused with the shortfall")
	# Coins (test mode)
	r = store.buy("coins_10000")
	_check(r["ok"] and gs.credits == 10000, "TEST MODE coin pack adds 10000 coins")
	r = store.buy("blades_10")
	_check(r["ok"] and gs.ep_blades == 10 and gs.credits == 9980, "10 blades bought for 20 coins")
	store.close()
	await process_frame
	_check(not store.is_open(), "store closes")

	# Throwing blades
	var enemy := Dummy.new()
	world.add_child(enemy)
	enemy.global_position = player.global_position + player.global_transform.basis.z * 8.0
	abil.select_weapon(1)
	_check(abil.current_weapon() == "Electric Blades", "WEAPON selects Electric Blades")
	abil.fire_ready = true
	abil.use_fire()
	await process_frame
	var blades_in_air := world.find_children("*", "Node3D", false, false).filter(func(n): return n is BQEPBladeProjectile)
	_check(blades_in_air.size() == 1, "FIRE throws one spinning blade")
	_check(gs.ep_blades == 9, "throwing uses one blade (9 left)")
	await _wait(40)
	_check(enemy.hits >= 1 and enemy.stunned > 0.0, "blade homes in, hits and shocks the enemy")
	gs.ep_blades = 0
	kit._refresh_hud()
	_check(kit.refill_button.visible, "REFILL button appears when blades run out")
	var hits_before: int = enemy.hits
	enemy.global_position = player.global_position + player.global_transform.basis.z * 1.5
	await _wait(2)
	abil.fire_ready = true
	abil.use_fire()
	await process_frame
	_check(enemy.hits > hits_before, "with no blades EP fights with his fists")
	_check(kit.refill(), "REFILL buys 30 blades")
	_check(gs.ep_blades == 30, "blade count is 30 after refill")
	r = store.buy("bladesub_10m")
	_check(r["ok"] and gs.ep_has_blade_pass(), "BLADE PASS subscription activates")
	abil.fire_ready = true
	abil.use_fire()
	_check(gs.ep_blades == 30, "blades are not used while the pass runs")

	# Powers locked until bought
	abil.primary_ready = true
	abil.use_primary()
	await process_frame
	_check(store.is_open() and store.current_tab == "POWERS", "locked BLADE STORM opens EP STORE at POWERS")
	store.close()
	r = store.buy("power_blade_storm")
	_check(r["ok"] and gs.ep_owns("power_blade_storm"), "BLADE STORM unlocked")
	abil.primary_ready = true
	var thrown := [0]
	var counter := func(n: Node): if n is BQEPBladeProjectile: thrown[0] += 1
	world.child_entered_tree.connect(counter)
	abil.use_primary()
	world.child_entered_tree.disconnect(counter)
	_check(thrown[0] == 8, "BLADE STORM throws 8 blades (got %d)" % thrown[0])
	abil.ultimate_ready = true
	var hp_before: int = enemy.hp
	abil.use_ultimate()
	_check(enemy.hp == hp_before, "SURGE does nothing until bought")
	store.close()
	store.buy("power_surge")
	abil.ultimate_ready = true
	abil.use_ultimate()
	_check(enemy.hp < hp_before, "SURGE hits once bought")

	# Guns
	r = store.buy("gun_twin_arc")
	_check(r["ok"] and abil.get_weapons().has("TWIN ARC SMGs"), "TWIN ARC SMGs bought and added to WEAPON list")
	abil.select_weapon(abil.get_weapons().find("TWIN ARC SMGs"))
	await process_frame
	_check(kit.has_hand_gun() and kit._gun_left != null, "double firearm shows a gun in each hand")
	var ammo0: int = gs.ep_gun_ammo("gun_twin_arc")
	enemy.global_position = player.global_position + player.global_transform.basis.z * 6.0
	hits_before = enemy.hits
	abil.fire_ready = true
	abil.use_fire()
	_check(gs.ep_gun_ammo("gun_twin_arc") < ammo0, "shooting uses ammo")
	_check(enemy.hits > hits_before, "gun hits the enemy")
	for gid in ["gun_volt_pistol", "gun_thunder_scatter", "gun_rail_lance", "gun_storm_minigun", "gun_shock_launcher", "gun_chain_rifle"]:
		gs.add_credits(3000)
		store.buy(gid)
		var gname := String(BQEPCatalog.gun(gid)["name"])
		abil.select_weapon(abil.get_weapons().find(gname))
		hits_before = enemy.hits
		abil.fire_ready = true
		abil.use_fire()
		await _wait(45)
		_check(enemy.hits > hits_before, "%s fires and hits" % gname)
	gs.ep_ammo["gun_rail_lance"] = 0
	abil.select_weapon(abil.get_weapons().find("RAIL LANCE"))
	kit._refresh_hud()
	_check(kit.refill_button.visible and kit.refill_button.text.begins_with("AMMO"), "empty gun offers AMMO refill")

	# Drones
	gs.add_credits(2000)
	r = store.buy("drone_blade")
	_check(r["ok"] and gs.ep_drone_seconds("drone_blade") >= 60.0, "DRONE BLADE rented for 1 minute")
	store._rent_drone("drone_gun", 1)
	_check(gs.ep_drone_seconds("drone_gun") >= 300.0, "DRONE GUN rented for 5 minutes")
	hits_before = enemy.hits
	await _wait(90)
	_check(kit.drones.size() == 2, "both drones fly with EP")
	_check(enemy.hits > hits_before, "drones attack on their own")
	_check(gs.ep_drone_seconds("drone_gun") < 300.0, "drone flight time runs down")

	# Aura, overdrive, speed hold
	store.buy("power_storm_aura")
	await _wait(3)
	_check(kit._aura != null, "STORM AURA surrounds EP")
	var h0: int = player.health
	player.take_damage(10)
	_check(h0 - player.health == 7, "STORM AURA cuts damage by 30%")
	store.buy("power_overdrive")
	abil.speed_mode_timer = 1.0
	_check(abil.speed_multiplier() > 3.0, "SPEED OVERDRIVE raises super speed to 3.2x")
	Input.action_press("ability_secondary")
	abil.speed_mode_timer = 0.2
	await _wait(3)
	_check(abil.is_speed_mode(), "holding SPEED keeps super speed on")
	Input.action_release("ability_secondary")
	await _wait(40)
	_check(not abil.is_speed_mode(), "releasing SPEED ends super speed")

	# Life
	player.take_damage(30)
	var c0: int = gs.credits
	store.buy("life_refill")
	_check(player.health == player.max_health and gs.credits == c0 - 40, "HEALTH REFILL heals to full for 40 coins")
	var mh: int = player.max_health
	gs.add_credits(1000)
	store.buy("life_max_boost")
	_check(player.max_health == mh + 25, "TOUGHNESS +25 raises EP's max health")
	player.take_damage(100000)
	await process_frame
	_check(kit.revive_panel.visible, "defeat shows the REVIVE offer")
	c0 = gs.credits
	kit.revive_button.pressed.emit()
	await process_frame
	_check(not player.defeated_state and player.health == player.max_health and gs.credits == c0 - 60, "REVIVE puts EP back up for 60 coins")
	# Help
	kit.help_button.pressed.emit()
	_check(kit.help_panel.visible and kit.help_label.text.contains("SPEED"), "? HOW TO explains each button")
	# Persistence
	gs.save_profile()
	var saved_blades: int = gs.ep_blades
	gs.ep_blades = 0
	gs.load_profile()
	_check(gs.ep_blades == saved_blades and gs.ep_owns("gun_twin_arc"), "EP's kit is saved and loaded")
	# Other heroes
	cs.select_character("ziking")
	await _wait(3)
	_check(not kit.store_button.visible and kit.drones.is_empty() and kit._aura == null, "EP's kit hides for other heroes")
	print("RESULT: %d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
