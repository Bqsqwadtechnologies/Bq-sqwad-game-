extends Node3D
class_name BQClubVerde
## CLUB VERDE — Landly City's night club. The entrance (green neon arch with a bouncer) stands on the
## avenue sidewalk near the spawn; going through it takes the hero to the club inside (built away from
## the street): green-lit dance floor that changes with the beat, moving spot lights, lasers, a mirror
## ball, a DJ at the decks, people dancing, a bar with a bartender, bar stools and VIP sofas, and its own
## music made in the game (no audio files needed).

const INSIDE := Vector3(0, -120, 0)          # club floor centre
const ENTRANCE := Vector3(12.4, 0, -47.0)    # door on the avenue's east sidewalk (faces the road)
const ROOM := Vector3(30, 7, 22)
const BPM := 124.0
const PEOPLE_DIR := "res://assets/world/landly_city/models/people/"
const HUMAN_NPC := preload("res://scripts/landly_human_npc.gd")

var tiles: Array = []         # StandardMaterial3D of each dance-floor tile
var movers: Array = []        # moving spot lights
var lasers: Array = []
var ball: Node3D
var dancers: Array = []
var bartender: Node3D
var dj: Node3D
var bouncer: Node3D
var seats: Array = []         # {pos: Vector3, yaw: float, taken: bool}
var music: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _t := 0.0
var _beat := -1
var _sample := 0
var _rng := RandomNumberGenerator.new()
const RATE := 22050.0

func build() -> void:
	name = "ClubVerde"
	_rng.seed = 4242
	_build_entrance()
	_build_room()
	_build_floor()
	_build_lights()
	_build_bar()
	_build_lounge()
	_build_people()
	_build_music()
	var gfx := get_node_or_null("/root/BQGraphics")
	var room_node := get_node_or_null("Room") as Node3D
	if gfx != null and room_node != null:
		gfx.tune_interior_auto.call_deferred(room_node)

# ------------------------------------------------------------------ helpers
func _mat(c: Color, emit := 0.0, metal := 0.0, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, solid := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	if solid:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		sb.position = pos
		parent.add_child(sb)
	return mi

func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	mi.mesh = c
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _label(parent: Node3D, text: String, pos: Vector3, size: int, col: Color, yaw := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 14
	l.modulate = col
	l.outline_modulate = Color(0, 0.15, 0.05)
	l.position = pos
	l.rotation.y = yaw
	l.shaded = false
	parent.add_child(l)
	return l

func _person(parent: Node3D, model: String, pos: Vector3, mode: String, face: Vector3, seed: int) -> Node3D:
	var packed := load(PEOPLE_DIR + model + ".glb") as PackedScene
	if packed == null:
		return null
	var p := CharacterBody3D.new()
	p.name = "Club_" + model + "_%d" % seed
	p.set_script(HUMAN_NPC)
	p.set_meta("npc_model", packed)
	p.set_meta("npc_path", [pos])
	p.set_meta("npc_mode", mode)
	p.set_meta("npc_seed", 900 + seed)
	p.set_meta("npc_face", face)
	p.set_meta("speaker_kind", "club")
	parent.add_child(p)
	p.global_position = pos
	return p

# ------------------------------------------------------------------ entrance on the street
func _build_entrance() -> void:
	var e := Node3D.new()
	e.name = "Entrance"
	add_child(e)
	e.position = ENTRANCE
	e.rotation.y = PI * 0.5           # faces the avenue (-X)
	var dark := _mat(Color(0.05, 0.07, 0.06), 0.0, 0.4, 0.3)
	var neon := _mat(Color(0.1, 1.0, 0.45), 4.0)
	var pink := _mat(Color(1.0, 0.2, 0.7), 3.0)
	_box(e, Vector3(0.6, 4.2, 0.6), Vector3(-2.0, 2.1, 0), dark, true)
	_box(e, Vector3(0.6, 4.2, 0.6), Vector3(2.0, 2.1, 0), dark, true)
	_box(e, Vector3(4.6, 0.8, 0.7), Vector3(0, 4.4, 0), dark)
	for x in [-1.72, 1.72]:
		_box(e, Vector3(0.06, 4.0, 0.06), Vector3(x, 2.0, -0.33), neon)
	_box(e, Vector3(4.0, 0.06, 0.06), Vector3(0, 4.0, -0.36), neon)
	# the door itself: glowing green glass
	var door := _box(e, Vector3(3.3, 3.9, 0.08), Vector3(0, 1.95, 0.05), _mat(Color(0.05, 0.6, 0.3, 0.55), 1.6))
	(door.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_label(e, "CLUB VERDE", Vector3(0, 4.45, -0.4), 120, Color(0.35, 1.0, 0.6), PI)
	_label(e, "OPEN  •  MUSIC  •  BAR", Vector3(0, 3.55, -0.4), 44, Color(1.0, 0.5, 0.85), PI)
	# red carpet + rope posts
	_box(e, Vector3(2.2, 0.03, 2.6), Vector3(0, 0.02, -1.4), _mat(Color(0.45, 0.02, 0.06), 0.15))
	for x in [-1.4, 1.4]:
		for z in [-0.8, -2.4]:
			_cyl(e, 0.06, 1.0, Vector3(x, 0.5, z), _mat(Color(0.85, 0.7, 0.25), 0.0, 1.0, 0.2))
		_box(e, Vector3(0.05, 0.05, 1.6), Vector3(x, 0.85, -1.6), pink)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.2, 1.0, 0.5)
	glow.light_energy = 3.0
	glow.omni_range = 9.0
	glow.position = Vector3(0, 3.0, -1.5)
	e.add_child(glow)
	bouncer = _person(self, "bodyguard_02" if ResourceLoader.exists(PEOPLE_DIR + "bodyguard_02.glb") else "police_02",
		ENTRANCE + Vector3(-1.2, 0.08, 2.6), "guard", ENTRANCE + Vector3(-6, 0, 2.6), 1)

func entrance_point() -> Vector3:
	return ENTRANCE + Vector3(-1.6, 0, 0)

func street_exit_point() -> Vector3:
	return ENTRANCE + Vector3(-3.2, 0.2, 0)

# ------------------------------------------------------------------ the room
func _build_room() -> void:
	var r := Node3D.new()
	r.name = "Room"
	add_child(r)
	r.position = INSIDE
	var wall := _mat(Color(0.06, 0.06, 0.08), 0.0, 0.2, 0.5)
	var floor_m := _mat(Color(0.08, 0.08, 0.09), 0.0, 0.5, 0.25)
	_box(r, Vector3(ROOM.x, 0.4, ROOM.z), Vector3(0, -0.2, 0), floor_m, true)
	_box(r, Vector3(ROOM.x, 0.4, ROOM.z), Vector3(0, ROOM.y + 0.2, 0), wall, true)
	_box(r, Vector3(0.4, ROOM.y, ROOM.z), Vector3(-ROOM.x * 0.5, ROOM.y * 0.5, 0), wall, true)
	_box(r, Vector3(0.4, ROOM.y, ROOM.z), Vector3(ROOM.x * 0.5, ROOM.y * 0.5, 0), wall, true)
	_box(r, Vector3(ROOM.x, ROOM.y, 0.4), Vector3(0, ROOM.y * 0.5, -ROOM.z * 0.5), wall, true)
	_box(r, Vector3(ROOM.x, ROOM.y, 0.4), Vector3(0, ROOM.y * 0.5, ROOM.z * 0.5), wall, true)
	# neon strips along the walls and ceiling edge
	var cols := [Color(0.1, 1.0, 0.45), Color(0.1, 0.9, 1.0), Color(1.0, 0.2, 0.75)]
	for i in 3:
		var y := 1.0 + i * 2.2
		var m := _mat(cols[i], 3.5)
		_box(r, Vector3(ROOM.x - 0.6, 0.06, 0.06), Vector3(0, y, -ROOM.z * 0.5 + 0.25), m)
		_box(r, Vector3(0.06, 0.06, ROOM.z - 0.6), Vector3(-ROOM.x * 0.5 + 0.25, y, 0), m)
		_box(r, Vector3(0.06, 0.06, ROOM.z - 0.6), Vector3(ROOM.x * 0.5 - 0.25, y, 0), m)
	# exit door (south wall), glowing EXIT sign
	_box(r, Vector3(2.6, 3.2, 0.1), Vector3(0, 1.6, ROOM.z * 0.5 - 0.25), _mat(Color(0.05, 0.5, 0.25), 1.2))
	_label(r, "EXIT", Vector3(0, 3.6, ROOM.z * 0.5 - 0.3), 70, Color(0.4, 1.0, 0.55), PI)
	_label(r, "CLUB VERDE", Vector3(0, 5.6, -ROOM.z * 0.5 + 0.3), 160, Color(0.3, 1.0, 0.55))
	var amb := OmniLight3D.new()
	amb.light_color = Color(0.25, 0.9, 0.5)
	amb.light_energy = 1.2
	amb.omni_range = 26.0
	amb.position = Vector3(0, 5.5, 0)
	r.add_child(amb)

func inside_spawn() -> Vector3:
	return INSIDE + Vector3(0, 1.0, ROOM.z * 0.5 - 2.4)

func exit_point() -> Vector3:
	return INSIDE + Vector3(0, 0, ROOM.z * 0.5 - 1.2)

func is_inside(p: Vector3) -> bool:
	return absf(p.y - INSIDE.y) < 12.0 and absf(p.x - INSIDE.x) < ROOM.x * 0.5 + 1.0 and absf(p.z - INSIDE.z) < ROOM.z * 0.5 + 1.0

# ------------------------------------------------------------------ dance floor
func _build_floor() -> void:
	var f := Node3D.new()
	f.name = "DanceFloor"
	add_child(f)
	f.position = INSIDE + Vector3(0, 0.02, -1.0)
	var n := Vector2i(8, 6)
	var tile := 1.15
	for x in n.x:
		for z in n.y:
			var m := _mat(Color(0.05, 0.9, 0.35), 1.5, 0.3, 0.15)
			_box(f, Vector3(tile - 0.06, 0.05, tile - 0.06), Vector3((x - n.x * 0.5 + 0.5) * tile, 0, (z - n.y * 0.5 + 0.5) * tile), m)
			tiles.append({"mat": m, "x": x, "z": z})
	# DJ booth on a stage at the north wall
	var stage := _mat(Color(0.08, 0.08, 0.1), 0.0, 0.6, 0.3)
	_box(self, Vector3(9, 0.6, 3.6), INSIDE + Vector3(0, 0.3, -ROOM.z * 0.5 + 2.2), stage, true)
	_box(self, Vector3(3.6, 1.1, 1.0), INSIDE + Vector3(0, 1.15, -ROOM.z * 0.5 + 2.8), _mat(Color(0.03, 0.03, 0.04), 0.0, 0.8, 0.2))
	_box(self, Vector3(3.62, 0.08, 1.02), INSIDE + Vector3(0, 1.72, -ROOM.z * 0.5 + 2.8), _mat(Color(0.1, 1.0, 0.45), 4.0))
	for x in [-1.1, 1.1]:
		var deck := _cyl(self, 0.32, 0.05, INSIDE + Vector3(x, 1.75, -ROOM.z * 0.5 + 2.8), _mat(Color(0.15, 0.15, 0.17), 0.0, 0.9, 0.2))
		deck.set_meta("spin", true)
		lasers.append(deck)
	# speakers
	for x in [-4.6, 4.6]:
		_box(self, Vector3(1.2, 2.6, 1.0), INSIDE + Vector3(x, 1.9, -ROOM.z * 0.5 + 1.6), _mat(Color(0.03, 0.03, 0.03)), true)
		_cyl(self, 0.38, 0.05, INSIDE + Vector3(x, 2.4, -ROOM.z * 0.5 + 2.12), _mat(Color(0.2, 0.2, 0.22), 0.0, 0.8, 0.3)).rotation.x = PI * 0.5

func dance_spot(i: int) -> Vector3:
	return INSIDE + Vector3(-3.2 + (i % 4) * 2.1 + _rng.randf_range(-0.4, 0.4), 0.08, -3.0 + int(i / 4) * 1.9 + _rng.randf_range(-0.3, 0.3))

# ------------------------------------------------------------------ lights
func _build_lights() -> void:
	var cols := [Color(0.1, 1.0, 0.4), Color(0.2, 1.0, 0.9), Color(1.0, 0.25, 0.8), Color(0.3, 1.0, 0.3), Color(0.6, 0.4, 1.0), Color(1.0, 1.0, 1.0)]
	for i in 6:
		var s := SpotLight3D.new()
		s.light_color = cols[i]
		s.light_energy = 6.0
		s.spot_range = 14.0
		s.spot_angle = 16.0
		s.position = INSIDE + Vector3(-7.5 + i * 3.0, ROOM.y - 0.4, -2.0 + (i % 2) * 2.0)
		add_child(s)
		movers.append(s)
		_box(self, Vector3(0.35, 0.35, 0.35), s.position + Vector3(0, 0.15, 0), _mat(Color(0.1, 0.1, 0.1), 0.0, 0.8, 0.3))
	for i in 10:
		var beam := _box(self, Vector3(0.025, 0.025, 16.0), Vector3.ZERO, _mat([Color(0.1, 1.0, 0.4), Color(0.2, 1.0, 1.0)][i % 2], 6.0))
		var pivot := Node3D.new()
		pivot.position = INSIDE + Vector3(0, 2.6, -ROOM.z * 0.5 + 2.0)
		add_child(pivot)
		beam.reparent(pivot, false)
		beam.position = Vector3(0, 0, 8.0)
		pivot.set_meta("phase", float(i) * 0.63)
		lasers.append(pivot)
	ball = Node3D.new()
	ball.position = INSIDE + Vector3(0, ROOM.y - 1.3, -1.0)
	add_child(ball)
	var sphere := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55
	sm.height = 1.1
	sm.radial_segments = 16
	sm.rings = 10
	sphere.mesh = sm
	sphere.material_override = _mat(Color(0.85, 0.9, 0.9), 0.4, 1.0, 0.05)
	ball.add_child(sphere)
	var bl := OmniLight3D.new()
	bl.light_color = Color(0.7, 1.0, 0.8)
	bl.light_energy = 1.5
	bl.omni_range = 7.0
	ball.add_child(bl)

# ------------------------------------------------------------------ bar
func _build_bar() -> void:
	var b := Node3D.new()
	b.name = "Bar"
	add_child(b)
	b.position = INSIDE + Vector3(ROOM.x * 0.5 - 3.2, 0, 1.0)
	var wood := _mat(Color(0.22, 0.12, 0.06), 0.0, 0.1, 0.4)
	var top := _mat(Color(0.9, 0.95, 0.92), 0.0, 0.3, 0.08)
	_box(b, Vector3(1.0, 1.1, 9.0), Vector3(0, 0.55, 0), wood, true)
	_box(b, Vector3(1.2, 0.08, 9.2), Vector3(0, 1.14, 0), top)
	_box(b, Vector3(0.04, 0.05, 9.0), Vector3(-0.52, 0.5, 0), _mat(Color(0.1, 1.0, 0.45), 4.0))
	# back shelves with glowing bottles
	_box(b, Vector3(0.5, 3.0, 9.0), Vector3(2.4, 1.9, 0), _mat(Color(0.05, 0.05, 0.06)))
	for shelf in 3:
		_box(b, Vector3(0.55, 0.05, 8.8), Vector3(2.2, 1.2 + shelf * 0.9, 0), _mat(Color(0.2, 1.0, 0.5), 2.0))
		for k in 18:
			var c: Color = [Color(0.1, 0.9, 0.3), Color(0.95, 0.6, 0.1), Color(0.2, 0.6, 1.0), Color(0.9, 0.2, 0.5)][(k + shelf) % 4]
			_cyl(b, 0.06, 0.34 + (k % 3) * 0.06, Vector3(2.2, 1.42 + shelf * 0.9, -4.2 + k * 0.5), _mat(Color(c.r, c.g, c.b, 0.85), 1.2, 0.0, 0.1))
	_label(b, "BAR", Vector3(2.1, 4.0, 0), 110, Color(1.0, 0.6, 0.9), -PI * 0.5)
	_label(b, "VERDE FIZZ 5  •  VOLT COLA 4  •  MANGO MOCKTAIL 6  •  WATER 1", Vector3(2.1, 3.55, 0), 30, Color(0.7, 1.0, 0.8), -PI * 0.5)
	# stools along the front
	for i in 5:
		var z := -3.2 + i * 1.6
		var pos := b.position + Vector3(-1.25, 0, z)
		_cyl(self, 0.05, 0.75, pos + Vector3(0, 0.38, 0), _mat(Color(0.75, 0.75, 0.8), 0.0, 1.0, 0.2))
		_cyl(self, 0.24, 0.08, pos + Vector3(0, 0.78, 0), _mat(Color(0.05, 0.4, 0.2), 0.3, 0.2, 0.5))
		_cyl(self, 0.2, 0.03, pos + Vector3(0, 0.02, 0), _mat(Color(0.6, 0.6, 0.65), 0.0, 1.0, 0.2))
		seats.append({"pos": pos + Vector3(0, 0.78, 0), "yaw": PI * 0.5, "taken": false, "bar": true})
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.75, 0.55)
	light.light_energy = 2.0
	light.omni_range = 7.0
	light.position = b.position + Vector3(0.5, 3.0, 0)
	add_child(light)

func bar_point() -> Vector3:
	return INSIDE + Vector3(ROOM.x * 0.5 - 4.6, 0, 1.0)

func _build_lounge() -> void:
	# VIP sofas on the west side, low tables with glowing tops
	var leather := _mat(Color(0.05, 0.25, 0.14), 0.0, 0.1, 0.35)
	for i in 3:
		var base := INSIDE + Vector3(-ROOM.x * 0.5 + 1.6, 0, -5.0 + i * 4.5)
		_box(self, Vector3(1.0, 0.45, 2.8), base + Vector3(0, 0.23, 0), leather, true)
		_box(self, Vector3(0.3, 0.9, 2.8), base + Vector3(-0.55, 0.65, 0), leather)
		_box(self, Vector3(0.9, 0.08, 0.9), base + Vector3(1.4, 0.45, 0), _mat(Color(0.2, 1.0, 0.5), 2.0))
		_cyl(self, 0.08, 0.42, base + Vector3(1.4, 0.21, 0), _mat(Color(0.7, 0.7, 0.75), 0.0, 1.0, 0.2))
		for dz in [-0.7, 0.7]:
			seats.append({"pos": base + Vector3(0.05, 0.46, dz), "yaw": PI * 0.5, "taken": false, "bar": false})

# ------------------------------------------------------------------ people
func _build_people() -> void:
	var models := ["citizen_01", "citizen_02", "citizen_03", "citizen_04", "citizen_05", "citizen_06", "citizen_07", "citizen_08", "business_01", "citizen_02", "citizen_05", "citizen_07"]
	var moves := ["clap", "wave", "clap", "talk", "clap", "wave", "point", "clap", "talk", "wave", "clap", "salute"]
	for i in models.size():
		var spot := dance_spot(i)
		var d := _person(self, models[i], spot, moves[i], INSIDE + Vector3(0, 0, -ROOM.z * 0.5 + 2.8), 10 + i)
		if d != null:
			d.set_meta("dance_phase", _rng.randf() * TAU)
			dancers.append(d)
	dj = _person(self, "business_01", INSIDE + Vector3(0, 0.62, -ROOM.z * 0.5 + 3.4), "clap", INSIDE + Vector3(0, 0, 4), 40)
	bartender = _person(self, "citizen_03", INSIDE + Vector3(ROOM.x * 0.5 - 2.2, 0.08, 1.0), "idle", bar_point(), 41)
	# a few guests sitting on stools and sofas
	for idx in [1, 3, 6, 9]:
		if idx < seats.size():
			var s: Dictionary = seats[idx]
			var guest := _person(self, ["citizen_06", "citizen_08", "citizen_04", "citizen_01"][idx % 4], (s["pos"] as Vector3) - Vector3(0, 0.46, 0), "sit", (s["pos"] as Vector3) + Vector3(1, -0.46, 0), 50 + idx)
			s["taken"] = true
			if guest != null:
				guest.rotation.y = float(s["yaw"])

# ------------------------------------------------------------------ music: 124 bpm house loop made on the fly
func _build_music() -> void:
	music = AudioStreamPlayer.new()
	music.bus = "Environment"   # background noise: follows the NOISE button / slider
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.25
	music.stream = gen
	music.volume_db = -9.0
	add_child(music)

func set_music(on: bool) -> void:
	if music == null:
		return
	on = false   # owner rule (19 Dec 2026): no background music in the club
	if on and not music.playing:
		music.play()
		_playback = music.get_stream_playback() as AudioStreamGeneratorPlayback
	elif not on and music.playing:
		music.stop()
		_playback = null

const _BASS := [55.0, 55.0, 65.41, 49.0]

func _fill_music() -> void:
	if _playback == null:
		return
	var frames := _playback.get_frames_available()
	var spb := RATE * 60.0 / BPM            # samples per beat
	for i in frames:
		var s := float(_sample)
		var beat_pos := fmod(s, spb) / spb
		var beat := int(s / spb)
		var t := beat_pos * 60.0 / BPM
		# kick on every beat
		var kick := sin(TAU * (45.0 * t + 70.0 * (1.0 - exp(-t * 28.0)) / 28.0)) * exp(-t * 9.0)
		# off-beat open hat (noise)
		var hb := fmod(beat_pos + 0.5, 1.0) * 60.0 / BPM
		var hat := (_rng.randf() * 2.0 - 1.0) * exp(-hb * 38.0) * 0.22
		# off-beat bass, changes every bar
		var f: float = _BASS[int(beat / 4) % 4]
		var bass := (fmod(s * f / RATE, 1.0) * 2.0 - 1.0) * 0.18 * (1.0 if beat_pos > 0.5 else 0.0) * exp(-(beat_pos - 0.5) * 3.0)
		# soft chord stab every second beat
		var pad := 0.0
		if beat % 2 == 1:
			for m in [1.0, 1.26, 1.5]:
				pad += sin(TAU * f * 4.0 * m * s / RATE) * 0.05 * exp(-t * 5.0)
		var v := clampf(kick * 0.7 + hat + bass + pad, -1.0, 1.0)
		_playback.push_frame(Vector2(v, v))
		_sample += 1

# ------------------------------------------------------------------ animate
var _far_check := 0.0
var _far := false
## Anti-hang (19 Dec): the club's lights / lasers / tiles only animate while the hero is near.
func _club_far(delta: float) -> bool:
	_far_check -= delta
	if _far_check <= 0.0:
		_far_check = 0.5
		var p := get_tree().get_first_node_in_group("player") as Node3D
		var me: Node3D = ball if ball != null and is_instance_valid(ball) else (movers[0] if not movers.is_empty() else self)
		_far = p != null and p.global_position.distance_to(me.global_position) > 90.0
	return _far

func _process(delta: float) -> void:
	_t += delta
	if _club_far(delta):
		return
	var beat := int(_t * BPM / 60.0)
	var beat_f := fmod(_t * BPM / 60.0, 1.0)
	if beat != _beat:
		_beat = beat
		_on_beat(beat)
	var pulse := exp(-beat_f * 4.0)
	for tdata in tiles:
		var m: StandardMaterial3D = tdata["mat"]
		m.emission_energy_multiplier = 0.6 + pulse * 2.4 * float(tdata.get("on", 1.0))
	for i in movers.size():
		var s: SpotLight3D = movers[i]
		s.rotation = Vector3(-PI * 0.5 + sin(_t * 0.9 + i) * 0.7, _t * 0.6 + i * 1.2, cos(_t * 0.7 + i * 0.5) * 0.4)
		s.light_energy = 4.0 + pulse * 5.0
	for l in lasers:
		var n := l as Node3D
		if n.has_meta("spin"):
			n.rotate_y(delta * 3.4)
		elif n.has_meta("phase"):
			var ph: float = n.get_meta("phase")
			n.rotation = Vector3(-0.15 + sin(_t * 1.3 + ph) * 0.25, sin(_t * 0.8 + ph) * 1.1, 0)
	if ball != null:
		ball.rotate_y(delta * 0.8)
	# dancers bounce to the beat and turn a little
	for d in dancers:
		if is_instance_valid(d) and BQStr.of(d.get("hold_mode")) == "":
			var ph: float = d.get_meta("dance_phase")
			var base: Vector3 = (d.get("path") as Array)[0]
			d.global_position = base + Vector3(sin(_t * 1.1 + ph) * 0.18, absf(sin(_t * PI * BPM / 60.0 + ph)) * 0.09, 0)
			d.rotation.y = ph + sin(_t * 0.7 + ph) * 0.8
	if music != null and music.playing:
		_fill_music()

func _on_beat(beat: int) -> void:
	var pattern := (beat / 8) % 4
	var palette := [Color(0.05, 1.0, 0.4), Color(0.1, 0.9, 1.0), Color(0.9, 0.2, 0.8), Color(0.4, 1.0, 0.2), Color(1.0, 1.0, 1.0)]
	for tdata in tiles:
		var x: int = tdata["x"]
		var z: int = tdata["z"]
		var on := 1.0
		var c: Color = palette[0]
		match pattern:
			0:
				on = 1.0 if (x + z + beat) % 2 == 0 else 0.25
				c = palette[0] if (x + z) % 2 == 0 else palette[3]
			1:
				on = 1.0 if absi(x - beat % 8) <= 1 else 0.2
				c = palette[1] if x % 2 == 0 else palette[0]
			2:
				var r := Vector2(x - 3.5, z - 2.5).length()
				on = 1.0 if int(r + beat) % 3 == 0 else 0.3
				c = palette[(int(r) + beat) % 3]
			3:
				on = 1.0 if _rng.randf() < 0.45 else 0.15
				c = palette[_rng.randi() % palette.size()]
		var m: StandardMaterial3D = tdata["mat"]
		m.albedo_color = c * 0.6
		m.emission = c
		tdata["on"] = on
