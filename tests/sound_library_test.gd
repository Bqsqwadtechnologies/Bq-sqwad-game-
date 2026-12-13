extends SceneTree
# Step 2 "sound everywhere": the BQSfx library loads, every weapon, sword, hero power, hero voice, street
# conversation, announcement and place music/murmur bed exists, buttons click, firing a weapon and using
# an ultimate actually create sound players in the city, and the place beds are built in the city.

var failures: Array[String] = []

func _check(cond: bool, msg: String) -> void:
	print(("PASS  " if cond else "FAIL  ") + msg)
	if not cond:
		failures.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	_run.call_deferred()

func _count_3d(node: Node) -> int:
	var n := 1 if node is AudioStreamPlayer3D and (node as AudioStreamPlayer3D).playing else 0
	for c in node.get_children():
		n += _count_3d(c)
	return n

func _run() -> void:
	var sfx := root.get_node_or_null("BQSfx")
	_check(sfx != null, "BQSfx sound library is loaded")
	if sfx == null:
		quit(1)
		return
	_check(sfx.sound_count() >= 260, "library has %d sounds (want 260+)" % sfx.sound_count())
	for fam in ["gun_pistol", "gun_smg", "gun_rifle", "gun_shotgun", "gun_sniper", "gun_heavy", "energy_blast", "laser", "whoosh", "sword_slice", "punch_hit", "hit_body", "explosion", "thunder", "teleport", "speed_rush", "thruster", "force_field", "electric_zap", "step_concrete", "step_grass", "step_carpet", "ui_click", "door_open", "casino_chips", "casino_cards", "casino_dice", "announcer_you_win"]:
		_check(sfx.has_sound(fam), "sound: " + fam)
	for hero in ["ziking", "ella", "ep", "star", "goodshina"]:
		for kind in ["attack", "power", "ultimate", "select"]:
			_check(sfx.has_sound("hero_%s_%s" % [hero, kind]), "voice: %s %s" % [hero, kind])
	for line in sfx.NPC_LINES:
		_check(sfx.has_sound(line), "street talk: " + line)
	for id in sfx.PLACE_LINES:
		for line in sfx.PLACE_LINES[id]:
			var l := String(line).trim_prefix("@")
			_check(sfx.has_sound(l), "%s: %s" % [id, l])
	for id in sfx.PLACE_LOOPS:
		for bed in sfx.PLACE_LOOPS[id]:
			_check(ResourceLoader.exists("res://assets/audio/places/%s.ogg" % bed), "%s bed: %s" % [id, bed])
	for w in sfx.WEAPON_SOUND:
		_check(sfx.has_sound(sfx.WEAPON_SOUND[w]), "weapon %s has a sound" % w)

	change_scene_to_file("res://scenes/main.tscn")
	await _frames(30)
	var scene := current_scene
	var player := scene.get_node("Player") as CharacterBody3D
	var ability := player.get_node("AbilitySystem")
	var beds := scene.get_node_or_null("BQPlaceSoundBeds")
	_check(beds != null and beds.get_child_count() >= 12, "place music / murmur beds built in the city (%d)" % (beds.get_child_count() if beds else 0))
	_check(sfx._hooked_buttons > 0, "buttons click (%d hooked)" % sfx._hooked_buttons)
	var before := _count_3d(scene)
	ability.fire_ready = true
	ability.use_fire()
	await _frames(2)
	_check(_count_3d(scene) > before, "firing a weapon plays a sound in the city")
	before = _count_3d(scene)
	ability.ultimate_ready = true
	ability.use_ultimate()
	await _frames(2)
	_check(_count_3d(scene) > before, "an ultimate plays its power sound")

	print("\n%d failure(s)" % failures.size())
	quit(1 if failures.size() > 0 else 0)
