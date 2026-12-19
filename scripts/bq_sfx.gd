extends Node
## BQSfx — the game's real sound library (Dec 2026, Step 2 "sound everywhere").
## Plays recorded / produced sounds for: weapons (pistol, SMG, rifle, shotgun, sniper, heavy), swords and punches,
## every hero power, hits, footsteps, menu buttons, doors, casino tables, hero voice lines, people talking in the
## streets, announcements (airport, stadium, police radio, hospital, rail yard), club / casino / restaurant music
## and crowd murmur at busy places. Works the same in PLAY LIVE and CAREER MODE because both use the same city.
## Sound files: res://assets/audio/sfx/<event>_<n>.ogg, res://assets/audio/voices/bq/<line>.ogg,
## res://assets/audio/places/<bed>.ogg. Missing files are skipped quietly.

const SFX_DIR := "res://assets/audio/sfx/"
const VOICE_DIR := "res://assets/audio/voices/bq/"
const PLACE_DIR := "res://assets/audio/places/"

## Weapon name -> gun sound family.
const WEAPON_SOUND := {
	"Sidearm": "gun_pistol", "Advanced Sidearm": "gun_pistol", "Pulse Pistol": "gun_pistol",
	"Established Firearm Equipment": "gun_smg", "Arc SMG": "gun_smg",
	"Rail Carbine": "gun_rifle", "Plasma Shotgun": "gun_shotgun", "Nano Sniper": "gun_sniper",
	"Advanced Heavy Weapon": "gun_heavy", "EMP Launcher": "gun_heavy",
	"BQ Rifle": "gun_rifle", "BQ Sniper": "gun_sniper",
	"Hand Energy": "energy_blast", "Established Equipment": "laser", "Established Tech Equipment": "laser",
}

## Hero power sounds: [primary, secondary, ultimate].
const HERO_POWER_SOUND := {
	"ziking": ["force_field", "force_field", "explosion"],
	"goodshina": ["electric_zap", "teleport", "thunder"],
	"star": ["energy_blast", "thruster", "sci_explosion"],
	"ella": ["computer", "teleport", "sci_explosion"],
	"ep": ["whoosh", "speed_rush", "thunder"],
}

## Things heard near each place: looping music / murmur beds, and lines that play now and then.
const PLACE_LOOPS := {
	"club": ["club_afrobeats_loop", "crowd_murmur"], "nightlife": ["club_afrobeats_loop", "crowd_murmur"],
	"casino": ["casino_lounge_loop", "crowd_murmur"], "harbour": ["harbour_restaurant_loop"],
	"cafe_row": ["harbour_restaurant_loop", "crowd_murmur"], "market": ["crowd_murmur"],
	"landly_avenue": ["crowd_murmur"], "transit_square": ["crowd_murmur"], "library": ["crowd_murmur"],
	"stadium": ["stadium_crowd"], "beachfront": ["harbour_restaurant_loop"],
}
const PLACE_LINES := {
	"intl_airport": ["pa_airport_1", "pa_airport_2"], "airport": ["pa_airport_2"],
	"stadium": ["pa_stadium_1", "pa_stadium_2"], "police": ["radio_police_1", "radio_police_2"],
	"hospital": ["pa_hospital_1"], "rail_yard": ["pa_rail_1"], "fire_station": ["fire_crew_1"],
	"casino": ["casino_dealer_1", "casino_dealer_2", "@casino_chips", "@casino_cards", "@casino_dice"],
	"nightlife": ["club_host_1", "bartender_1"], "club": ["club_host_1", "bartender_1", "bartender_2"],
	"market": ["shop_1"], "landly_avenue": ["shop_1"], "station_west": ["pa_rail_1"],
}
const NPC_LINES := ["npc_m1", "npc_f1", "npc_m2", "npc_f2", "npc_m3", "npc_f3", "npc_m4", "npc_f4", "npc_m5", "npc_f5", "npc_m6", "npc_f6"]

var _variants: Dictionary = {}   # event -> Array[AudioStream]
var _voices: Dictionary = {}     # line -> AudioStream
var _player: CharacterBody3D
var _step_t := 0.0
var _chatter_t := 6.0
var _place_t := 8.0
var _loops_built := false
var _hooked_buttons := 0
var _last_hero := ""
var _started_msec := 0
var muted := false   # tests can switch everything off

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_started_msec = Time.get_ticks_msec()
	_index()
	get_tree().node_added.connect(_on_node_added)

func _index() -> void:
	for f in _list(SFX_DIR):
		var base := f.get_basename()
		var cut := base.rfind("_")
		var key := base.substr(0, cut) if cut > 0 and base.substr(cut + 1).is_valid_int() else base
		var s := load(SFX_DIR + f) as AudioStream
		if s != null:
			if not _variants.has(key):
				_variants[key] = []
			_variants[key].append(s)
	for f in _list(VOICE_DIR):
		var s := load(VOICE_DIR + f) as AudioStream
		if s != null:
			_voices[f.get_basename()] = s

static func _list(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with(".ogg") or f.ends_with(".wav") or f.ends_with(".mp3"):
			out.append(f)
	return out

func has_sound(event: String) -> bool:
	return _variants.has(event) or _voices.has(event)

func sound_count() -> int:
	var n := _voices.size()
	for k in _variants:
		n += _variants[k].size()
	return n

func _pick(event: String) -> AudioStream:
	if _voices.has(event):
		return _voices[event]
	var list: Array = _variants.get(event, [])
	return null if list.is_empty() else list[randi() % list.size()]

## Play a sound. With a position it is heard in 3D from that spot, otherwise straight in the ears.
func play(event: String, pos: Variant = null, volume_db := 0.0, pitch_jitter := 0.06, max_distance := 60.0) -> Node:
	if muted:
		return null
	var stream := _pick(event)
	if stream == null:
		return null
	var pitch := 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	if pos is Vector3 and is_inside_tree() and get_tree().current_scene != null:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = stream
		p3.volume_db = volume_db
		p3.pitch_scale = pitch
		p3.max_distance = max_distance
		p3.unit_size = 6.0
		p3.attenuation_filter_cutoff_hz = 9000.0
		get_tree().current_scene.add_child(p3)
		p3.global_position = pos
		p3.play()
		p3.finished.connect(p3.queue_free)
		return p3
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p

# ---------- combat ----------
func weapon_fired(weapon_name: String, pos: Vector3) -> void:
	var family: String = WEAPON_SOUND.get(weapon_name, "gun_pistol")
	var vol := 2.0 if family in ["gun_sniper", "gun_heavy", "gun_shotgun"] else 0.0
	play(family, pos, vol, 0.04, 140.0 if family == "gun_sniper" else 90.0)

func sword_swing(pos: Vector3, heavy := false) -> void:
	play("whoosh", pos, 0.0, 0.1)
	play("sword_slice", pos, -3.0 if not heavy else 0.0)

func melee_swing(pos: Vector3, hit: bool) -> void:
	play("whoosh", pos, -2.0, 0.12)
	if hit:
		play("punch_hit", pos, 0.0)

func hit(pos: Vector3, damage_type: String) -> void:
	match damage_type:
		"ballistic": play("hit_body", pos, -2.0)
		"blade": play("sword_slice", pos, -4.0)
		"electric": play("electric_zap", pos, -3.0)
		_: play("punch_hit", pos, -2.0)

func hero_power(hero_id: String, slot: int, pos: Vector3) -> void:
	var set_: Array = HERO_POWER_SOUND.get(hero_id, ["energy_blast", "whoosh", "explosion"])
	play(String(set_[clampi(slot, 0, 2)]), pos, 1.0 if slot == 2 else -1.0)
	if slot == 2:
		hero_line(hero_id, "ultimate")
	elif randf() < 0.35:
		hero_line(hero_id, "power" if slot == 1 else "attack")

## OWNER RULE (19 Dec 2026): no voices or background noise in the game — only the HOME music
## (BQHomeMusic) plays. Hero quips, announcers, people talking and place sound beds are all off.
const BACKGROUND_AUDIO := false

func hero_line(_hero_id: String, _kind: String) -> void:
	pass   # no voice quips (owner rule above)

func hero_selected(hero_id: String) -> void:
	if hero_id == _last_hero:
		return
	_last_hero = hero_id
	if Time.get_ticks_msec() - _started_msec > 1500:
		hero_line(hero_id, "select")

# ---------- buttons ----------
func _on_node_added(n: Node) -> void:
	if n.has_signal("mission_completed") and not n.is_connected("mission_completed", _on_mission_done):
		n.connect("mission_completed", _on_mission_done)
	if n.has_signal("phase_changed") and n.has_signal("defeated"):
		n.connect("phase_changed", _on_boss_phase)
		n.connect("defeated", _on_boss_defeated)
	if n is BaseButton and not n.has_meta("bq_silent"):
		var b := n as BaseButton
		if not b.pressed.is_connected(_on_button):
			b.pressed.connect(_on_button)
			_hooked_buttons += 1

func _on_mission_done(_xp: int) -> void:
	play("ui_confirm", null, -4.0, 0.0)

func _on_boss_phase(phase: int, _name: String) -> void:
	if phase <= 1:
		play("vortex_taunt", null, 0.0, 0.0)
	play("sci_explosion", null, -4.0)

func _on_boss_defeated() -> void:
	play("ui_confirm", null, -2.0, 0.0)

func _on_button() -> void:
	play("ui_click", null, -6.0, 0.05)

# ---------- world: footsteps, people talking, places ----------
func _process(delta: float) -> void:
	if muted:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
		if _player == null:
			return
	_footsteps(delta)
	if not BACKGROUND_AUDIO:
		return
	if not _loops_built and get_tree().current_scene != null:
		_build_place_loops()
	_chatter_t -= delta
	if _chatter_t <= 0.0:
		_chatter_t = randf_range(5.0, 11.0)
		_npc_chatter()
	_place_t -= delta
	if _place_t <= 0.0:
		_place_t = randf_range(14.0, 26.0)
		_place_lines()

func _footsteps(delta: float) -> void:
	if not _player.is_on_floor() or not _player.visible:
		_step_t = 0.0
		return
	var v := _player.velocity
	var speed := Vector2(v.x, v.z).length()
	if speed < 1.2:
		_step_t = 0.0
		return
	_step_t -= delta
	if _step_t <= 0.0:
		_step_t = clampf(2.6 / speed, 0.2, 0.55)
		play(_surface(), _player.global_position, -10.0, 0.08, 25.0)

func _surface() -> String:
	var pos := _player.global_position
	if pos.y < -50.0:   # interiors are built far below the city
		return "step_carpet"
	var near := BQLandlyPlaces.nearest(pos, 45.0)
	if not near.is_empty() and String(near.get("kind", "")) in ["park", "home"]:
		return "step_grass"
	return "step_concrete"

func _npc_chatter() -> void:
	var best: Node3D = null
	var best_d := 26.0
	for c in get_tree().get_nodes_in_group("citizens"):
		var n3 := c as Node3D
		if n3 == null or not n3.is_visible_in_tree():
			continue
		var d := n3.global_position.distance_to(_player.global_position)
		if d < best_d and randf() < 0.6:
			best = n3
			best_d = d
	if best != null:
		play(NPC_LINES[randi() % NPC_LINES.size()], best.global_position + Vector3.UP * 1.6, -4.0, 0.03, 30.0)

func _place_lines() -> void:
	for id in PLACE_LINES:
		var p := BQLandlyPlaces.get_place(id)
		if p.is_empty():
			continue
		var pos: Vector3 = p["pos"]
		if pos.distance_to(_player.global_position) > 110.0:
			continue
		var lines: Array = PLACE_LINES[id]
		var line := String(lines[randi() % lines.size()])
		if line.begins_with("@"):
			play(line.substr(1), pos + Vector3.UP * 1.2, 0.0, 0.05, 40.0)
		else:
			play(line, pos + Vector3.UP * 6.0, 2.0, 0.0, 120.0)

func _build_place_loops() -> void:
	_loops_built = true
	var root := Node3D.new()
	root.name = "BQPlaceSoundBeds"
	get_tree().current_scene.add_child(root)
	for id in PLACE_LOOPS:
		var p := BQLandlyPlaces.get_place(id)
		if p.is_empty():
			continue
		for bed in PLACE_LOOPS[id]:
			var path := PLACE_DIR + String(bed) + ".ogg"
			if not ResourceLoader.exists(path):
				continue
			var stream := load(path) as AudioStream
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = true
			var a := AudioStreamPlayer3D.new()
			a.bus = "Environment"   # background noise: follows the NOISE button / slider
			a.name = "%s_%s" % [id, bed]
			a.stream = stream
			a.volume_db = -6.0 if String(bed) == "crowd_murmur" else -3.0
			a.unit_size = 14.0
			a.max_distance = 70.0 if String(bed) != "stadium_crowd" else 160.0
			a.autoplay = true
			root.add_child(a)
			a.position = (p["pos"] as Vector3) + Vector3.UP * 2.0
