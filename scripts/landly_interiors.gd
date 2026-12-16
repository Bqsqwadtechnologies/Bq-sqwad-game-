extends Node3D
class_name BQInteriors
## BIG, BEAUTIFUL INTERIORS (Step 5). Ten important Landly City buildings can be walked into, and the inside
## matches the outside: Neon Strip club, Casino, Hotel lobby, BQ HQ, Daily Mart, Harbour restaurant,
## Police precinct, General Hospital, International Airport terminal and the Stadium concourse.
## Each has its own furniture, lights, background sound and crowd of rigged people who dance, sit, eat,
## queue, work and walk around. A glowing door with ENTER <PLACE> stands outside each building.
## To keep phones fast, a room is built when the hero walks in and removed again when they leave.

const PEOPLE_DIR := "res://assets/world/landly_city/models/people/"
const HUMAN_NPC := preload("res://scripts/landly_human_npc.gd")
const PLACE_DIR := "res://assets/audio/places/"
const DEPTH := -160.0          # rooms are built far below the streets

## id, sign, the city place the door belongs to, room size, colours, background sound
const ROOMS := [
	{"id": "neon_club", "name": "NEON STRIP CLUB", "place": "nightlife", "size": Vector3(34, 8, 26), "floor": Color(0.04, 0.03, 0.06), "wall": Color(0.07, 0.04, 0.1), "accent": Color(1.0, 0.25, 0.8), "accent2": Color(0.2, 0.8, 1.0), "sound": "club_afrobeats_loop", "light": 0.25},
	{"id": "casino", "name": "LANDLY CASINO", "place": "casino", "size": Vector3(40, 9, 30), "floor": Color(0.35, 0.05, 0.08), "wall": Color(0.12, 0.05, 0.05), "accent": Color(1.0, 0.8, 0.3), "accent2": Color(1.0, 0.25, 0.4), "sound": "casino_lounge_loop", "light": 0.5},
	{"id": "hotel", "name": "GRAND HOTEL LOBBY", "place": "casino", "door_shift": 14.0, "size": Vector3(34, 10, 26), "floor": Color(0.9, 0.88, 0.82), "wall": Color(0.85, 0.8, 0.7), "accent": Color(1.0, 0.85, 0.5), "accent2": Color(0.3, 0.2, 0.12), "sound": "casino_lounge_loop", "light": 0.9},
	{"id": "bq_hq", "name": "BQ SQWAD HQ", "place": "hq", "size": Vector3(36, 9, 28), "floor": Color(0.12, 0.14, 0.18), "wall": Color(0.16, 0.19, 0.25), "accent": Color(0.2, 0.65, 1.0), "accent2": Color(0.3, 1.0, 0.8), "sound": "crowd_murmur", "light": 0.6},
	{"id": "daily_mart", "name": "DAILY MART", "place": "transit_square", "size": Vector3(32, 6, 24), "floor": Color(0.88, 0.9, 0.92), "wall": Color(0.95, 0.95, 0.97), "accent": Color(0.1, 0.6, 0.25), "accent2": Color(1.0, 0.6, 0.1), "sound": "crowd_murmur", "light": 1.1},
	{"id": "restaurant", "name": "HARBOUR RESTAURANT", "place": "harbour", "size": Vector3(30, 6, 22), "floor": Color(0.45, 0.3, 0.18), "wall": Color(0.92, 0.88, 0.8), "accent": Color(1.0, 0.7, 0.35), "accent2": Color(0.15, 0.4, 0.6), "sound": "harbour_restaurant_loop", "light": 0.75},
	{"id": "police", "name": "POLICE PRECINCT 12", "place": "police", "size": Vector3(32, 6, 24), "floor": Color(0.55, 0.57, 0.6), "wall": Color(0.82, 0.85, 0.9), "accent": Color(0.2, 0.4, 1.0), "accent2": Color(1.0, 0.2, 0.2), "sound": "crowd_murmur", "light": 1.0},
	{"id": "hospital", "name": "GENERAL HOSPITAL", "place": "hospital", "size": Vector3(34, 6, 26), "floor": Color(0.85, 0.92, 0.92), "wall": Color(0.96, 0.98, 0.98), "accent": Color(0.1, 0.65, 0.6), "accent2": Color(1.0, 0.25, 0.25), "sound": "crowd_murmur", "light": 1.15},
	{"id": "airport", "name": "AIRPORT TERMINAL", "place": "intl_airport", "size": Vector3(48, 12, 32), "floor": Color(0.75, 0.77, 0.8), "wall": Color(0.6, 0.75, 0.9), "accent": Color(0.25, 0.6, 1.0), "accent2": Color(1.0, 0.8, 0.2), "sound": "crowd_murmur", "light": 1.1},
	{"id": "stadium", "name": "STADIUM CONCOURSE", "place": "stadium", "size": Vector3(44, 8, 26), "floor": Color(0.3, 0.32, 0.36), "wall": Color(0.2, 0.3, 0.5), "accent": Color(0.3, 0.7, 1.0), "accent2": Color(1.0, 0.85, 0.2), "sound": "stadium_crowd", "light": 0.9},
]

const CITIZENS := ["citizen_01", "citizen_02", "citizen_03", "citizen_04", "citizen_05", "citizen_06", "citizen_07", "citizen_08", "business_01"]

var doors := {}          # id -> street door position (Vector3)
var door_nodes := {}
var current_id := ""     # room the hero is in ("" = outside)
var room: Node3D         # the built room (only one at a time)
var people: Array = []
var seats: Array = []    # free chairs in the open room: {pos (seat, world), yaw, taken, h} — heroes can SIT
var _animated: Array = []   # [node, kind, phase]
var _music: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _placed := false

func build() -> void:
	name = "LandlyInteriors"
	_music = AudioStreamPlayer.new()
	_music.bus = "Environment"   # background noise: follows the NOISE button / slider
	_music.volume_db = -8.0
	add_child(_music)
	_place_doors.call_deferred()

static func room_def(id: String) -> Dictionary:
	for r in ROOMS:
		if r["id"] == id:
			return r
	return {}

static func room_center(id: String) -> Vector3:
	for i in ROOMS.size():
		if ROOMS[i]["id"] == id:
			return Vector3(-270.0 + i * 60.0, DEPTH, 0.0)
	return Vector3(0, DEPTH, 0)

# ------------------------------------------------------------------ street doors
func _place_doors() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for r in ROOMS:
		var place := BQLandlyPlaces.get_place(String(r["place"]))
		if place.is_empty():
			continue
		var center: Vector3 = place["pos"]
		center.x += float(r.get("door_shift", 0.0))
		var spot := _free_spot(center)
		doors[r["id"]] = spot
		_build_door(r, spot, center)
	_placed = true

## Nearest open, ground-level spot around a building where a door can stand.
func _free_spot(center: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.9
	for radius in [6.0, 9.0, 12.0, 15.0, 19.0, 24.0, 30.0, 38.0]:
		for k in 16:
			var a := TAU * k / 16.0
			var p: Vector3 = center + Vector3(cos(a), 0, sin(a)) * radius
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 60, p.z), Vector3(p.x, -5, p.z))
			var hit := space.intersect_ray(q)
			if hit.is_empty() or float(hit.position.y) > 0.8:
				continue
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = shape
			sq.transform = Transform3D(Basis(), Vector3(p.x, float(hit.position.y) + 1.1, p.z))
			if space.intersect_shape(sq, 1).is_empty():
				return Vector3(p.x, float(hit.position.y), p.z)
	return Vector3(center.x, 0, center.z)

func _build_door(r: Dictionary, at: Vector3, building: Vector3) -> void:
	var d := Node3D.new()
	d.name = "Door_" + String(r["id"])
	add_child(d)
	d.global_position = at
	var to := building - at
	to.y = 0
	if to.length() > 0.1:
		d.rotation.y = atan2(to.x, to.z)
	var acc: Color = r["accent"]
	var dark := _mat(Color(0.06, 0.06, 0.08), 0.0, 0.5, 0.3)
	_box(d, Vector3(0.4, 3.8, 0.4), Vector3(-1.7, 1.9, 0), dark)
	_box(d, Vector3(0.4, 3.8, 0.4), Vector3(1.7, 1.9, 0), dark)
	_box(d, Vector3(3.8, 0.5, 0.45), Vector3(0, 3.95, 0), dark)
	var glass := _box(d, Vector3(3.0, 3.6, 0.06), Vector3(0, 1.8, 0.05), _mat(Color(acc.r, acc.g, acc.b, 0.4), 1.4))
	(glass.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box(d, Vector3(3.6, 0.05, 0.05), Vector3(0, 3.7, -0.26), _mat(acc, 4.0))
	var ring := _cyl(d, 1.4, 0.03, Vector3(0, 0.03, -1.6), _mat(acc, 2.0))
	ring.name = "DoorRing"
	_label(d, String(r["name"]), Vector3(0, 4.55, -0.1), 70, acc.lerp(Color.WHITE, 0.3), PI)
	_label(d, "ENTER", Vector3(0, 3.1, -0.15), 46, Color.WHITE, PI)
	var l := OmniLight3D.new()
	l.light_color = acc
	l.light_energy = 2.0
	l.omni_range = 7.0
	l.position = Vector3(0, 2.8, -1.4)
	d.add_child(l)
	door_nodes[r["id"]] = d

func door_point(id: String) -> Vector3:
	var d: Node3D = door_nodes.get(id)
	return d.global_transform * Vector3(0, 0, -1.6) if d != null else doors.get(id, Vector3.ZERO)

func street_exit_point(id: String) -> Vector3:
	var d: Node3D = door_nodes.get(id)
	return d.global_transform * Vector3(0, 0.2, -3.2) if d != null else door_point(id)

func inside_spawn(id: String) -> Vector3:
	var r := room_def(id)
	return room_center(id) + Vector3(0, 0.6, (r["size"] as Vector3).z * 0.5 - 2.6)

func exit_point(id: String) -> Vector3:
	var r := room_def(id)
	return room_center(id) + Vector3(0, 0, (r["size"] as Vector3).z * 0.5 - 1.0)

func is_inside(p: Vector3, id := "") -> bool:
	for r in ROOMS:
		if id != "" and r["id"] != id:
			continue
		var c := room_center(String(r["id"]))
		var s: Vector3 = r["size"]
		if absf(p.y - c.y) < 14.0 and absf(p.x - c.x) < s.x * 0.5 + 1.0 and absf(p.z - c.z) < s.z * 0.5 + 1.0:
			return true
	return false

func room_at(p: Vector3) -> String:
	for r in ROOMS:
		if is_inside(p, String(r["id"])):
			return String(r["id"])
	return ""

## What the ACTION button offers here: {"label": ..., "id": ...} or {}.
func context_at(p: Vector3) -> Dictionary:
	var inside := room_at(p)
	if inside != "":
		if _flat(p, exit_point(inside)) < 2.6:
			return {"label": "LEAVE " + _short(inside), "id": inside, "action": "leave"}
		return {}
	for id in door_nodes:
		if _flat(p, door_point(id)) < 2.8:
			return {"label": "ENTER " + _short(id), "id": id, "action": "enter"}
	return {}

static func _short(id: String) -> String:
	return {"neon_club": "NEON CLUB", "casino": "CASINO", "hotel": "HOTEL", "bq_hq": "HQ", "daily_mart": "SHOP", "restaurant": "RESTAURANT",
		"police": "PRECINCT", "hospital": "HOSPITAL", "airport": "TERMINAL", "stadium": "STADIUM"}.get(id, id.to_upper())

static func id_for_label(label: String) -> String:
	for r in ROOMS:
		var s := _short(String(r["id"]))
		if label == "ENTER " + s or label == "LEAVE " + s:
			return String(r["id"])
	return ""

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# ------------------------------------------------------------------ open / close a room
## Builds the room (and its people) and starts its sound. Returns the spawn point.
func open_room(id: String) -> Vector3:
	close_room()
	var r := room_def(id)
	if r.is_empty():
		return Vector3.ZERO
	current_id = id
	_rng.seed = hash(id)
	room = Node3D.new()
	room.name = "Room_" + id
	add_child(room)
	room.global_position = room_center(id)
	_shell(r)
	match id:
		"neon_club": _club(r)
		"casino": _casino(r)
		"hotel": _hotel(r)
		"bq_hq": _hq(r)
		"daily_mart": _mart(r)
		"restaurant": _restaurant(r)
		"police": _police(r)
		"hospital": _hospital(r)
		"airport": _airport(r)
		"stadium": _stadium(r)
	BQHomes.furnish_public(room, id, r["size"])   # a working TV, vending machine and water cooler
	var gfx := get_node_or_null("/root/BQGraphics")
	if gfx != null:
		gfx.tune_interior(room, r["size"])   # reflections + shadowed lights (scripts/bq_graphics.gd)
	var path := PLACE_DIR + String(r["sound"]) + ".ogg"
	if ResourceLoader.exists(path):
		var st = load(path)
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		_music.stream = st
		_music.play()
	return inside_spawn(id)

func close_room() -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	room = null
	people.clear()
	seats.clear()
	_animated.clear()
	current_id = ""
	if _music != null:
		_music.stop()

# ------------------------------------------------------------------ shared pieces
func _shell(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	var fl := _mat(r["floor"], 0.0, 0.2, 0.35)
	var wall := _mat(r["wall"], 0.0, 0.0, 0.8)
	_box(room, Vector3(s.x, 0.4, s.z), Vector3(0, -0.2, 0), fl, true)
	_box(room, Vector3(s.x, 0.3, s.z), Vector3(0, s.y + 0.15, 0), _mat((r["wall"] as Color).darkened(0.3)), true)
	_box(room, Vector3(s.x, s.y, 0.4), Vector3(0, s.y * 0.5, -s.z * 0.5), wall, true)
	_box(room, Vector3(s.x, s.y, 0.4), Vector3(0, s.y * 0.5, s.z * 0.5), wall, true)
	_box(room, Vector3(0.4, s.y, s.z), Vector3(-s.x * 0.5, s.y * 0.5, 0), wall, true)
	_box(room, Vector3(0.4, s.y, s.z), Vector3(s.x * 0.5, s.y * 0.5, 0), wall, true)
	_finish_walls(r, s, wall)
	# accent strips along the walls
	var acc := _mat(r["accent"], 2.5)
	for z in [-s.z * 0.5 + 0.22, s.z * 0.5 - 0.22]:
		_box(room, Vector3(s.x - 0.6, 0.08, 0.04), Vector3(0, s.y - 0.4, z), acc)
	for x in [-s.x * 0.5 + 0.22, s.x * 0.5 - 0.22]:
		_box(room, Vector3(0.04, 0.08, s.z - 0.6), Vector3(x, s.y - 0.4, 0), acc)
	# ceiling lights in a grid
	var lvl := float(r["light"])
	var nx := int(s.x / 10.0) + 1
	var nz := int(s.z / 10.0) + 1
	for i in nx:
		for j in nz:
			var p := Vector3(-s.x * 0.5 + (i + 0.5) * s.x / nx, s.y - 0.6, -s.z * 0.5 + (j + 0.5) * s.z / nz)
			var l := OmniLight3D.new()
			l.position = p
			l.light_energy = 1.6 * lvl
			l.omni_range = 13.0
			l.light_color = (r["accent"] as Color).lerp(Color.WHITE, 0.75)
			room.add_child(l)
			_box(room, Vector3(1.6, 0.06, 1.6), p + Vector3(0, 0.5, 0), _mat(Color(1, 0.97, 0.9), 1.5 * lvl + 0.3))
	# the exit door inside
	var ex := Node3D.new()
	ex.position = Vector3(0, 0, s.z * 0.5 - 0.25)
	room.add_child(ex)
	_box(ex, Vector3(3.2, 3.6, 0.1), Vector3(0, 1.8, 0), _mat(Color(0.1, 0.12, 0.14, 0.8), 0.6))
	_label(ex, "EXIT", Vector3(0, 3.9, -0.15), 56, Color(0.3, 1.0, 0.4), PI)
	_label(room, String(r["name"]), Vector3(0, s.y - 1.4, -s.z * 0.5 + 0.3), 120, (r["accent"] as Color).lerp(Color.WHITE, 0.25))

## Architectural finish so rooms stop looking like empty boxes: skirting boards, wall pilasters,
## a lower wall panel (wainscot), a two-tone floor border, a ceiling cove and a centre rug.
func _finish_walls(r: Dictionary, s: Vector3, wall: Material) -> void:
	var wc: Color = r["wall"]
	var fc: Color = r["floor"]
	var trim := _mat(wc.darkened(0.45), 0.0, 0.1, 0.45)
	var panel := _mat(wc.darkened(0.18), 0.0, 0.0, 0.7)
	var border := _mat(fc.darkened(0.35), 0.0, 0.2, 0.3)
	var hx := s.x * 0.5 - 0.22
	var hz := s.z * 0.5 - 0.22
	# skirting + wainscot (lower 1.1 m panel with a rail on top)
	for z in [-hz, hz]:
		var sd := 1.0 if z < 0 else -1.0
		_box(room, Vector3(s.x - 0.5, 0.18, 0.06), Vector3(0, 0.09, z + sd * 0.03), trim)
		_box(room, Vector3(s.x - 0.5, 1.1, 0.03), Vector3(0, 0.55, z + sd * 0.015), panel)
		_box(room, Vector3(s.x - 0.5, 0.06, 0.08), Vector3(0, 1.12, z + sd * 0.04), trim)
	for x in [-hx, hx]:
		var sd := 1.0 if x < 0 else -1.0
		_box(room, Vector3(0.06, 0.18, s.z - 0.5), Vector3(x + sd * 0.03, 0.09, 0), trim)
		_box(room, Vector3(0.03, 1.1, s.z - 0.5), Vector3(x + sd * 0.015, 0.55, 0), panel)
		_box(room, Vector3(0.08, 0.06, s.z - 0.5), Vector3(x + sd * 0.04, 1.12, 0), trim)
	# pilasters every ~7 m on the long walls
	var n := maxi(2, int(s.x / 7.0))
	for i in range(1, n):
		var px := -s.x * 0.5 + i * s.x / n
		for z in [-hz, hz]:
			var sd := 1.0 if z < 0 else -1.0
			_box(room, Vector3(0.5, s.y - 0.2, 0.18), Vector3(px, (s.y - 0.2) * 0.5, z + sd * 0.09), wall)
	# ceiling cove (dropped band round the edge) + floor border
	var cove := _mat(wc.lightened(0.1), 0.0, 0.0, 0.8)
	for z in [-hz + 0.5, hz - 0.5]:
		_box(room, Vector3(s.x - 0.5, 0.35, 1.0), Vector3(0, s.y - 0.18, z), cove)
	for x in [-hx + 0.5, hx - 0.5]:
		_box(room, Vector3(1.0, 0.35, s.z - 2.5), Vector3(x, s.y - 0.18, 0), cove)
	for z in [-hz + 0.6, hz - 0.6]:
		_box(room, Vector3(s.x - 0.6, 0.012, 1.1), Vector3(0, 0.006, z), border)
	for x in [-hx + 0.6, hx - 0.6]:
		_box(room, Vector3(1.1, 0.012, s.z - 2.8), Vector3(x, 0.006, 0), border)
	var rug_size := Vector3(minf(8.0, s.x * 0.3), 0.015, minf(5.0, s.z * 0.25))
	var rug_at := Vector3(0, 0.008, s.z * 0.18)
	_box(room, rug_size + Vector3(0.5, 0, 0.5), rug_at, _mat((r["accent"] as Color).darkened(0.15), 0.4, 0.0, 0.9))
	_box(room, rug_size + Vector3(0, 0.004, 0), rug_at, _mat((r["accent"] as Color).lerp(fc, 0.5).darkened(0.45), 0.0, 0.0, 0.95))

func _person(model: String, pos: Vector3, mode: String, face: Vector3, kind: String, path: Array = []) -> Node3D:
	var file := PEOPLE_DIR + model + ".glb"
	if not ResourceLoader.exists(file):
		return null
	var packed := load(file) as PackedScene
	var p := CharacterBody3D.new()
	p.name = "%s_%s_%d" % [current_id, model, people.size()]
	p.set_script(HUMAN_NPC)
	p.set_meta("npc_model", packed)
	var world := room.global_position
	var wpath: Array = []
	for q in (path if not path.is_empty() else [pos]):
		wpath.append(world + (q as Vector3))
	p.set_meta("npc_path", wpath)
	p.set_meta("npc_mode", mode)
	p.set_meta("npc_seed", 3000 + people.size())
	p.set_meta("npc_face", world + face)
	p.set_meta("npc_speed", _rng.randf_range(0.9, 1.4))
	p.set_meta("speaker_kind", kind)
	room.add_child(p)
	p.global_position = world + pos
	people.append(p)
	return p

func _citizen() -> String:
	return CITIZENS[_rng.randi() % CITIZENS.size()]

func _walker(kind: String, a: Vector3, b: Vector3) -> void:
	_person(_citizen(), a, "walk", b, kind, [a, b])

func _sitter(kind: String, seat: Vector3, face: Vector3, model := "") -> void:
	var p := _person(model if model != "" else _citizen(), seat + Vector3(0, -0.02, 0), "sit", face, kind)
	if p != null:
		p.set_meta("seated", true)
	for st in seats:
		if st.has("lp") and (st["lp"] as Vector3).distance_to(seat) < 0.3:
			st["taken"] = true
			st["npc"] = true

func _chair(pos: Vector3, yaw: float, col: Color) -> Vector3:
	var c := Node3D.new()
	c.position = pos
	c.rotation.y = yaw
	room.add_child(c)
	var m := _mat(col, 0.0, 0.2, 0.6)
	_box(c, Vector3(0.5, 0.08, 0.5), Vector3(0, 0.45, 0), m)
	_box(c, Vector3(0.5, 0.55, 0.08), Vector3(0, 0.75, -0.22), m)
	for x in [-0.2, 0.2]:
		for z in [-0.2, 0.2]:
			_box(c, Vector3(0.04, 0.45, 0.04), Vector3(x, 0.22, z), _mat(Color(0.15, 0.15, 0.15), 0.0, 0.8))
	seats.append({"lp": pos, "pos": room.to_global(pos) + Vector3(0, 0.47, 0), "yaw": yaw + room.global_rotation.y, "taken": false, "h": 0.47})
	return pos

## Nearest free chair within r of p, or {}.
func free_seat_near(p: Vector3, r := 1.3) -> Dictionary:
	var best := {}
	var bd := r
	for st in seats:
		if bool(st["taken"]):
			continue
		var sp: Vector3 = st["pos"]
		var d := Vector2(sp.x - p.x, sp.z - p.z).length()
		if d < bd and absf(sp.y - p.y) < 2.0:
			bd = d
			best = st
	return best

func _table(pos: Vector3, size: Vector3, top: Color, solid := true) -> void:
	_box(room, Vector3(size.x, 0.06, size.z), pos + Vector3(0, size.y, 0), _mat(top, 0.0, 0.1, 0.4), solid)
	_box(room, Vector3(0.12, size.y, 0.12), pos + Vector3(0, size.y * 0.5, 0), _mat(Color(0.12, 0.12, 0.12), 0.0, 0.8))

func _plant(pos: Vector3) -> void:
	_cyl(room, 0.35, 0.6, pos + Vector3(0, 0.3, 0), _mat(Color(0.85, 0.85, 0.8)))
	var leaves := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.6; sm.height = 1.4
	leaves.mesh = sm
	leaves.position = pos + Vector3(0, 1.3, 0)
	leaves.material_override = _mat(Color(0.15, 0.5, 0.2))
	room.add_child(leaves)

func _screen(pos: Vector3, size: Vector2, col: Color, text: String, yaw := 0.0) -> MeshInstance3D:
	var s := _box(room, Vector3(size.x, size.y, 0.08), pos, _mat(col, 1.8))
	s.rotation.y = yaw
	if text != "":
		var l := _label(room, text, pos + Vector3(0, 0, 0.06).rotated(Vector3.UP, yaw), int(size.y * 34), Color.WHITE, yaw + PI)
		l.outline_size = 6
	return s

func _anim(node: Node3D, kind: String) -> void:
	_animated.append([node, kind, _rng.randf() * TAU])

func _process(delta: float) -> void:
	_t += delta
	for d in door_nodes.values():
		var ring := (d as Node3D).get_node_or_null("DoorRing") as MeshInstance3D
		if ring != null:
			ring.scale = Vector3.ONE * (1.0 + 0.08 * sin(_t * 3.0))
	if room == null:
		return
	for a in _animated:
		var n: Node3D = a[0]
		if not is_instance_valid(n):
			continue
		var ph: float = a[2]
		match String(a[1]):
			"spin": n.rotation.y += delta * 2.5
			"spin_slow": n.rotation.y += delta * 0.4
			"pulse":
				var m := (n as MeshInstance3D).material_override as StandardMaterial3D
				if m != null: m.emission_energy_multiplier = 1.5 + 2.5 * maxf(0.0, sin(_t * 8.2 + ph))
			"blink":
				var m2 := (n as MeshInstance3D).material_override as StandardMaterial3D
				if m2 != null: m2.emission_energy_multiplier = 0.6 + 2.0 * float(int(_t * 2.0 + ph) % 2)
			"sweep": n.rotation.y = sin(_t * 0.9 + ph) * 0.9
			"bob": n.position.y = float(n.get_meta("base_y", n.position.y)) + sin(_t * 3.0 + ph) * 0.12
			"dance":
				n.rotation.y += delta * 0.8 * sin(_t * 0.5 + ph)

# ------------------------------------------------------------------ the rooms
func _club(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	# dance floor of glowing tiles
	for i in 8:
		for j in 6:
			var col: Color = [r["accent"], r["accent2"], Color(0.6, 0.2, 1.0)][(i + j) % 3]
			var t := _box(room, Vector3(1.9, 0.05, 1.9), Vector3(-7.0 + i * 2.0, 0.03, -5.0 + j * 2.0), _mat(col, 2.0))
			_anim(t, "pulse")
	# DJ booth on a stage
	_box(room, Vector3(10, 0.6, 3.5), Vector3(0, 0.3, -s.z * 0.5 + 2.2), _mat(Color(0.08, 0.08, 0.1)), true)
	_box(room, Vector3(3.2, 1.0, 1.0), Vector3(0, 1.1, -s.z * 0.5 + 2.6), _mat(Color(0.1, 0.1, 0.12), 0.0, 0.8))
	var deck := _box(room, Vector3(3.0, 0.05, 0.8), Vector3(0, 1.63, -s.z * 0.5 + 2.6), _mat(r["accent2"], 3.0))
	_anim(deck, "pulse")
	_screen(Vector3(0, 4.6, -s.z * 0.5 + 0.35), Vector2(12, 3.2), Color(0.3, 0.05, 0.4), "NEON STRIP")
	_person("business_01", Vector3(0, 0.6, -s.z * 0.5 + 3.4), "clap", Vector3(0, 0, 4), "dj")
	# mirror ball + sweeping lights
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.7; sm.height = 1.4
	ball.mesh = sm
	ball.material_override = _mat(Color(0.9, 0.9, 1.0), 1.5, 1.0, 0.05)
	ball.position = Vector3(0, s.y - 1.6, -1)
	room.add_child(ball)
	_anim(ball, "spin")
	for k in 6:
		var sp := SpotLight3D.new()
		sp.position = Vector3(-10 + k * 4, s.y - 0.5, -2)
		sp.rotation_degrees = Vector3(-70, 0, 0)
		sp.light_color = [r["accent"], r["accent2"]][k % 2]
		sp.light_energy = 6.0
		sp.spot_range = 14.0
		sp.spot_angle = 18.0
		room.add_child(sp)
		_anim(sp, "sweep")
	# bar along the right wall with bartender and stools
	_box(room, Vector3(1.2, 1.1, 12), Vector3(s.x * 0.5 - 3.0, 0.55, 2), _mat(Color(0.1, 0.05, 0.12), 0.0, 0.5, 0.2), true)
	_box(room, Vector3(1.25, 0.05, 12), Vector3(s.x * 0.5 - 3.0, 1.12, 2), _mat(r["accent"], 2.0))
	_box(room, Vector3(0.4, 2.4, 12), Vector3(s.x * 0.5 - 0.6, 2.2, 2), _mat(Color(0.2, 0.6, 0.9, 0.7), 1.2))
	_person("citizen_03", Vector3(s.x * 0.5 - 1.8, 0, 2), "idle", Vector3(0, 0, 2), "bartender")
	for k in 5:
		_sitter("club", Vector3(s.x * 0.5 - 4.2, 0, -2 + k * 2.0), Vector3(s.x * 0.5, 0, -2 + k * 2.0))
	# dancers
	for k in 16:
		var p := _person(_citizen(), Vector3(-7 + (k % 6) * 2.6 + _rng.randf_range(-0.4, 0.4), 0, -4.5 + int(k / 6) * 3.4), ["clap", "wave", "clap", "talk"][k % 4], Vector3(0, 0, -s.z * 0.5), "club")
		if p != null:
			_anim(p, "dance")
	# VIP sofas
	for k in 3:
		_box(room, Vector3(3.0, 0.5, 1.0), Vector3(-s.x * 0.5 + 3.0, 0.25, -4 + k * 5.0), _mat(Color(0.5, 0.05, 0.3)), true)
		_sitter("club", Vector3(-s.x * 0.5 + 3.0, 0, -4 + k * 5.0 + 0.6), Vector3(0, 0, -4 + k * 5.0))
	_person("bodyguard_02", Vector3(-3, 0, s.z * 0.5 - 2.5), "guard", Vector3(0, 0, 0), "bouncer")

func _casino(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	var felt := Color(0.05, 0.4, 0.15)
	# card tables with dealers and players
	for k in 4:
		var c := Vector3(-12 + (k % 2) * 9.0, 0, -6 + int(k / 2) * 9.0)
		_box(room, Vector3(3.2, 0.9, 1.8), c + Vector3(0, 0.45, 0), _mat(Color(0.25, 0.12, 0.05)), true)
		_box(room, Vector3(3.0, 0.03, 1.6), c + Vector3(0, 0.92, 0), _mat(felt))
		_person("business_01", c + Vector3(0, 0, -1.5), "idle", c, "dealer")
		for x in [-1.0, 0.0, 1.0]:
			var seat := _chair(c + Vector3(x, 0, 1.5), PI, Color(0.6, 0.1, 0.12))
			if x < 0.5:   # the right-hand seat stays free for the hero
				_sitter("casino", seat, c)
	# roulette wheel
	var rc := Vector3(10, 0, -6)
	_box(room, Vector3(4.0, 0.9, 2.2), rc + Vector3(0, 0.45, 0), _mat(Color(0.25, 0.12, 0.05)), true)
	var wheel := _cyl(room, 0.7, 0.12, rc + Vector3(-1.2, 1.0, 0), _mat(Color(0.6, 0.1, 0.1), 0.6, 0.6))
	_anim(wheel, "spin")
	_person("citizen_03", rc + Vector3(0, 0, -1.6), "idle", rc, "dealer")
	for x in [-1.0, 0.5, 1.5]:
		_person(_citizen(), rc + Vector3(x, 0, 1.6), ["clap", "talk", "idle"][_rng.randi() % 3], rc, "casino")
	# rows of slot machines with blinking screens
	for k in 10:
		var p := Vector3(-s.x * 0.5 + 2.0 + k * 2.2, 0, s.z * 0.5 - 6.0)
		_box(room, Vector3(1.2, 1.8, 0.9), p + Vector3(0, 0.9, 0), _mat(Color(0.15, 0.05, 0.2), 0.0, 0.6), true)
		var scr := _box(room, Vector3(0.9, 0.7, 0.05), p + Vector3(0, 1.3, 0.47), _mat([r["accent"], r["accent2"], Color(0.3, 0.8, 1.0)][k % 3], 2.0))
		_anim(scr, "blink")
		if k % 2 == 0:
			_sitter("casino", p + Vector3(0, 0, 1.0), p)
	# chandeliers
	for x in [-10.0, 0.0, 10.0]:
		var ch := _cyl(room, 1.4, 0.5, Vector3(x, s.y - 1.2, 0), _mat(Color(1.0, 0.85, 0.5), 3.0, 1.0, 0.1))
		_anim(ch, "spin_slow")
	# cashier cage
	_box(room, Vector3(8, 1.2, 1), Vector3(s.x * 0.5 - 5, 0.6, 6), _mat(Color(0.3, 0.2, 0.05), 0.0, 0.8), true)
	_label(room, "CASHIER", Vector3(s.x * 0.5 - 5, 3.0, 5.4), 70, r["accent"], PI)
	_person("business_01", Vector3(s.x * 0.5 - 5, 0, 7), "idle", Vector3(s.x * 0.5 - 5, 0, 0), "dealer")
	for k in 3:
		_person(_citizen(), Vector3(s.x * 0.5 - 5, 0, 4.4 - k * 1.1), "idle", Vector3(s.x * 0.5 - 5, 0, 7), "casino")
	for k in 4:
		_walker("casino", Vector3(-15 + k * 6, 0, 2), Vector3(-15 + k * 6, 0, 10))
	_person("bodyguard_01", Vector3(4, 0, s.z * 0.5 - 2.5), "guard", Vector3.ZERO, "bouncer")

func _hotel(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	# marble pattern + gold reception desk
	for i in 8:
		_box(room, Vector3(s.x - 2, 0.01, 0.15), Vector3(0, 0.01, -s.z * 0.5 + 2 + i * 3.0), _mat(Color(0.7, 0.62, 0.45), 0.0, 0.6))
	_box(room, Vector3(10, 1.15, 1.2), Vector3(0, 0.58, -s.z * 0.5 + 4), _mat(Color(0.3, 0.2, 0.12), 0.0, 0.3), true)
	_box(room, Vector3(10.1, 0.06, 1.3), Vector3(0, 1.18, -s.z * 0.5 + 4), _mat(r["accent"], 1.2, 1.0, 0.2))
	_label(room, "RECEPTION", Vector3(0, 3.4, -s.z * 0.5 + 0.35), 90, r["accent"])
	# lounge: low tables with chairs round them — sit and wait for someone
	for lx in [-9.0, 9.0]:
		var lc := Vector3(lx, 0, 3.0)
		_table(lc, Vector3(1.4, 0.42, 1.4), Color(0.2, 0.14, 0.08))
		for d in [Vector3(0, 0, -1.3), Vector3(0, 0, 1.3), Vector3(-1.3, 0, 0), Vector3(1.3, 0, 0)]:
			_chair(lc + d, atan2(-d.x, -d.z), Color(0.55, 0.42, 0.25))
	for x in [-3.0, 0.0, 3.0]:
		_person(["business_01", "citizen_03", "citizen_06"][int(x / 3.0 + 1)], Vector3(x, 0, -s.z * 0.5 + 2.8), "idle", Vector3(x, 0, 0), "receptionist")
	# guests queueing at check-in
	for k in 5:
		_person(_citizen(), Vector3(-1.5 + (k % 2) * 3.0, 0, -s.z * 0.5 + 6 + int(k / 2) * 1.2), "idle", Vector3(0, 0, -s.z * 0.5), "hotel")
	# lounge sofas around low tables
	for side in [-1, 1]:
		var c := Vector3(side * 10.0, 0, 2)
		_table(c, Vector3(1.6, 0.4, 1.0), Color(0.2, 0.15, 0.1))
		for dz in [-1.6, 1.6]:
			_box(room, Vector3(2.6, 0.5, 0.9), c + Vector3(0, 0.25, dz), _mat(Color(0.75, 0.68, 0.55)), true)
			_sitter("hotel", c + Vector3(0, 0, dz * 0.85), c)
	# elevators
	for k in 3:
		var p := Vector3(-s.x * 0.5 + 0.3, 0, -6 + k * 4.0)
		var e := _box(room, Vector3(0.1, 3.2, 2.2), p + Vector3(0.1, 1.6, 0), _mat(Color(0.75, 0.65, 0.4), 0.3, 1.0, 0.15))
		e.name = "Elevator%d" % k
		_box(room, Vector3(0.06, 0.25, 0.6), p + Vector3(0.18, 3.5, 0), _mat(r["accent"], 3.0))
	# chandelier, plants, luggage trolley, bellboy and walkers
	var ch := _cyl(room, 2.2, 0.8, Vector3(0, s.y - 1.5, 0), _mat(Color(1.0, 0.9, 0.6), 3.5, 1.0, 0.1))
	_anim(ch, "spin_slow")
	for p in [Vector3(-14, 0, -10), Vector3(14, 0, -10), Vector3(-14, 0, 10), Vector3(14, 0, 10)]:
		_plant(p)
	_box(room, Vector3(1.2, 1.6, 0.7), Vector3(5, 0.8, 8), _mat(Color(0.8, 0.65, 0.3), 0.0, 1.0, 0.2), true)
	_person("citizen_02", Vector3(6.2, 0, 8), "idle", Vector3(0, 0, 0), "bellboy")
	for k in 4:
		_walker("hotel", Vector3(-8 + k * 5, 0, s.z * 0.5 - 3), Vector3(-8 + k * 5, 0, -s.z * 0.5 + 8))

func _hq(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	# giant wall screens
	_screen(Vector3(0, 4.5, -s.z * 0.5 + 0.35), Vector2(16, 5), Color(0.05, 0.25, 0.5), "LANDLY CITY  •  LIVE OPS")
	_screen(Vector3(-s.x * 0.5 + 0.35, 4.0, -4), Vector2(9, 3.5), Color(0.05, 0.35, 0.3), "SQUAD STATUS", PI / 2)
	_screen(Vector3(s.x * 0.5 - 0.35, 4.0, -4), Vector2(9, 3.5), Color(0.35, 0.1, 0.1), "THREAT MAP", -PI / 2)
	# holo table in the middle with a spinning city
	_cyl(room, 3.0, 1.0, Vector3(0, 0.5, 0), _mat(Color(0.1, 0.12, 0.16), 0.0, 0.8))
	var holo := _cyl(room, 2.6, 0.04, Vector3(0, 1.05, 0), _mat(r["accent"], 3.0))
	_anim(holo, "pulse")
	var city := Node3D.new()
	city.position = Vector3(0, 1.1, 0)
	room.add_child(city)
	for k in 14:
		var h := _rng.randf_range(0.3, 1.6)
		var b := _box(city, Vector3(0.3, h, 0.3), Vector3(_rng.randf_range(-1.6, 1.6), h * 0.5, _rng.randf_range(-1.6, 1.6)), _mat(Color(0.3, 0.8, 1.0, 0.6), 2.0))
		(b.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_anim(city, "spin_slow")
	_label(room, "BQ", Vector3(0, 3.6, 0), 200, r["accent"])
	for k in 4:
		var a := TAU * k / 4.0
		_person(["soldier_01", "business_01", "soldier_02", "citizen_05"][k], Vector3(cos(a) * 3.8, 0, sin(a) * 3.8), ["point", "talk", "radio", "talk"][k], Vector3(0, 0, 0), "operator")
	# operator desks with monitors in two rows
	for row in 2:
		for k in 6:
			var p := Vector3(-12 + k * 4.8, 0, -8 + row * 16.0)
			_table(p, Vector3(2.2, 0.75, 1.0), Color(0.15, 0.17, 0.2))
			var mon := _box(room, Vector3(1.2, 0.7, 0.05), p + Vector3(0, 1.2, -0.3 if row == 0 else 0.3), _mat([r["accent"], r["accent2"]][k % 2], 1.8))
			_anim(mon, "blink")
			var seat := _chair(p + Vector3(0, 0, 0.9 if row == 0 else -0.9), PI if row == 0 else 0.0, Color(0.1, 0.1, 0.12))
			_sitter("operator", seat, p)
	for p in [Vector3(-s.x * 0.5 + 2, 0, s.z * 0.5 - 2.5), Vector3(s.x * 0.5 - 2, 0, s.z * 0.5 - 2.5)]:
		_person("soldier_01", p, "guard", Vector3(0, 0, 0), "soldier")
	_walker("operator", Vector3(-10, 0, 3), Vector3(10, 0, 3))
	_walker("operator", Vector3(10, 0, -3), Vector3(-10, 0, -3))

func _mart(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	var colors := [Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.9), Color(1.0, 0.8, 0.2), Color(0.3, 0.8, 0.3), Color(0.9, 0.5, 0.1), Color(0.7, 0.3, 0.8)]
	# aisles of shelves full of products
	for a in 5:
		var x := -12.0 + a * 4.5
		_box(room, Vector3(1.2, 2.0, 12), Vector3(x, 1.0, -3), _mat(Color(0.85, 0.85, 0.88), 0.0, 0.4), true)
		for lvl in 4:
			for k in 10:
				var col: Color = colors[(a + lvl + k) % colors.size()]
				_box(room, Vector3(1.3, 0.3, 1.0), Vector3(x, 0.35 + lvl * 0.5, -8.4 + k * 1.2), _mat(col, 0.15))
		_label(room, ["DRINKS", "SNACKS", "FRESH", "HOME", "BAKERY"][a], Vector3(x, 2.8, -3), 60, r["accent"])
	# glowing fridges on the back wall
	for k in 8:
		var f := _box(room, Vector3(1.8, 2.4, 0.8), Vector3(-12.6 + k * 3.6, 1.2, -s.z * 0.5 + 0.7), _mat(Color(0.75, 0.92, 1.0, 0.8), 1.2))
		(f.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# checkouts with cashiers and queues
	for k in 3:
		var c := Vector3(-6 + k * 6.0, 0, 7)
		_box(room, Vector3(1.0, 1.0, 3.0), c + Vector3(0, 0.5, 0), _mat(Color(0.2, 0.22, 0.25)), true)
		_box(room, Vector3(0.4, 0.4, 0.05), c + Vector3(0, 1.35, -1.0), _mat(r["accent2"], 1.5))
		_person("citizen_0%d" % (k + 3), c + Vector3(1.0, 0, 0), "idle", c, "cashier")
		for q in 3:
			_person(_citizen(), c + Vector3(-1.0, 0, -1.8 - q * 1.0), ["idle", "look_around", "talk"][q], c, "shopper")
	_box(room, Vector3(s.x - 4, 0.6, 0.06), Vector3(0, s.y - 1.0, -s.z * 0.5 + 0.3), _mat(r["accent"], 1.5))
	for k in 6:
		_walker("shopper", Vector3(-14 + k * 4.5 + 2.2, 0, -9), Vector3(-14 + k * 4.5 + 2.2, 0, 3))

func _restaurant(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	# tables with diners eating and talking
	for i in 4:
		for j in 3:
			var c := Vector3(-10 + i * 5.5, 0, -6 + j * 5.0)
			_cyl(room, 0.75, 0.05, c + Vector3(0, 0.78, 0), _mat(Color(0.97, 0.97, 0.95)))
			_cyl(room, 0.08, 0.78, c + Vector3(0, 0.39, 0), _mat(Color(0.2, 0.2, 0.2), 0.0, 0.8))
			_cyl(room, 0.05, 0.12, c + Vector3(0, 0.88, 0), _mat(r["accent"], 3.0))  # candle
			for d in [Vector3(0, 0, -1.0), Vector3(0, 0, 1.0)]:
				var seat := _chair(c + d, 0.0 if d.z < 0 else PI, Color(0.4, 0.25, 0.12))
				if _rng.randf() < 0.75:
					_sitter("diner", seat, c)
			for p in [Vector3(-0.3, 0.83, -0.35), Vector3(0.3, 0.83, 0.35)]:
				_cyl(room, 0.18, 0.02, c + p, _mat(Color(1, 1, 1)))
	# open kitchen with chefs
	_box(room, Vector3(14, 1.0, 1.2), Vector3(0, 0.5, -s.z * 0.5 + 2.4), _mat(Color(0.7, 0.72, 0.75), 0.0, 0.9, 0.2), true)
	for k in 3:
		_person("citizen_0%d" % (k + 1), Vector3(-4 + k * 4, 0, -s.z * 0.5 + 1.2), "idle", Vector3(-4 + k * 4, 0, 0), "chef")
		var fire := _box(room, Vector3(0.8, 0.05, 0.6), Vector3(-4 + k * 4, 1.03, -s.z * 0.5 + 2.4), _mat(Color(1.0, 0.4, 0.1), 3.0))
		_anim(fire, "pulse")
	_label(room, "OPEN KITCHEN", Vector3(0, 3.6, -s.z * 0.5 + 0.35), 70, r["accent"])
	# big sea windows
	_box(room, Vector3(0.1, 3.0, 14), Vector3(s.x * 0.5 - 0.3, 2.2, 0), _mat(Color(0.3, 0.6, 0.9), 1.0))
	# waiters walking between kitchen and tables
	for k in 3:
		_walker("waiter", Vector3(-8 + k * 7, 0, -s.z * 0.5 + 4), Vector3(-8 + k * 7, 0, 7))
	_person("business_01", Vector3(-3, 0, s.z * 0.5 - 3), "idle", Vector3(0, 0, s.z * 0.5), "host")
	for k in 3:
		_person(_citizen(), Vector3(-3 + k * 0.9, 0, s.z * 0.5 - 1.8), "idle", Vector3(-3, 0, 0), "diner")

func _police(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	_box(room, Vector3(9, 1.2, 1.2), Vector3(0, 0.6, 2), _mat(Color(0.2, 0.25, 0.35)), true)
	_label(room, "FRONT DESK", Vector3(0, 3.0, 1.3), 70, r["accent"], PI)
	_person("police_01", Vector3(-2, 0, 0.8), "idle", Vector3(0, 0, 6), "police")
	_person("police_02", Vector3(2, 0, 0.8), "radio", Vector3(0, 0, 6), "police")
	for k in 4:
		_person(_citizen(), Vector3(-1.5 + (k % 2) * 3.0, 0, 3.6 + int(k / 2) * 1.1), "idle", Vector3(0, 0, 0), "visitor")
	# desks with officers working
	for k in 6:
		var p := Vector3(-12 + (k % 3) * 4.5, 0, -8 + int(k / 3) * 4.5)
		_table(p, Vector3(2.0, 0.75, 1.0), Color(0.35, 0.3, 0.25))
		var mon := _box(room, Vector3(0.9, 0.55, 0.05), p + Vector3(0, 1.1, -0.3), _mat(r["accent"], 1.5))
		_anim(mon, "blink")
		var seat := _chair(p + Vector3(0, 0, 0.9), PI, Color(0.1, 0.1, 0.12))
		_sitter("police", seat, p, ["police_01", "police_02"][k % 2])
	# holding cells with bars
	for k in 3:
		var c := Vector3(6 + k * 3.6, 0, -s.z * 0.5 + 2.5)
		_box(room, Vector3(0.15, 3.0, 4.0), c + Vector3(-1.8, 1.5, 0), _mat(Color(0.6, 0.6, 0.65)), true)
		for b in 8:
			_box(room, Vector3(0.05, 3.0, 0.05), c + Vector3(-1.6 + b * 0.45, 1.5, 2.0), _mat(Color(0.4, 0.4, 0.45), 0.0, 1.0, 0.3), b % 2 == 0)
	_screen(Vector3(-s.x * 0.5 + 0.35, 3.2, 0), Vector2(8, 3), Color(0.1, 0.15, 0.35), "WANTED  •  CITY CCTV", PI / 2)
	var siren := _box(room, Vector3(s.x - 2, 0.1, 0.1), Vector3(0, s.y - 0.3, s.z * 0.5 - 0.3), _mat(r["accent2"], 2.0))
	_anim(siren, "blink")
	for k in 3:
		_walker("police", Vector3(-12 + k * 6, 0, 6), Vector3(-12 + k * 6, 0, -10))

func _hospital(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	_box(room, Vector3(8, 1.1, 1.2), Vector3(0, 0.55, 0), _mat(Color(0.9, 0.95, 0.95)), true)
	_box(room, Vector3(8.1, 0.06, 1.3), Vector3(0, 1.12, 0), _mat(r["accent"], 1.0))
	_label(room, "EMERGENCY  •  RECEPTION", Vector3(0, 3.4, -s.z * 0.5 + 0.35), 70, r["accent2"])
	_person("paramedic_01", Vector3(-1.5, 0, -1.2), "idle", Vector3(0, 0, 5), "nurse")
	_person("citizen_06", Vector3(1.5, 0, -1.2), "talk", Vector3(0, 0, 5), "nurse")
	# waiting chairs with patients
	for row in 3:
		for k in 6:
			var seat := _chair(Vector3(-6 + k * 1.2, 0, 5 + row * 1.8), PI, Color(0.15, 0.55, 0.6))
			if _rng.randf() < 0.6:
				_sitter("patient", seat, Vector3(0, 0, 0))
	# ward beds with curtains
	for k in 5:
		var b := Vector3(-s.x * 0.5 + 3.0 + k * 3.6, 0, -s.z * 0.5 + 3.5)
		_box(room, Vector3(1.1, 0.6, 2.2), b + Vector3(0, 0.3, 0), _mat(Color(0.95, 0.95, 0.97)), true)
		_box(room, Vector3(1.0, 0.15, 0.4), b + Vector3(0, 0.68, -0.85), _mat(Color(1, 1, 1)))
		_box(room, Vector3(0.05, 2.4, 2.4), b + Vector3(1.6, 1.2, 0), _mat(Color(0.6, 0.85, 0.85)))
		var mon := _box(room, Vector3(0.5, 0.4, 0.05), b + Vector3(-0.9, 1.6, -1.0), _mat(Color(0.2, 1.0, 0.4), 1.5))
		_anim(mon, "blink")
	var cross := _box(room, Vector3(0.6, 2.0, 0.05), Vector3(s.x * 0.5 - 4, 4, -s.z * 0.5 + 0.3), _mat(r["accent2"], 3.0))
	_box(room, Vector3(2.0, 0.6, 0.05), Vector3(s.x * 0.5 - 4, 4, -s.z * 0.5 + 0.3), _mat(r["accent2"], 3.0))
	_anim(cross, "pulse")
	for k in 3:
		_person("paramedic_01", Vector3(-12 + k * 9, 0, 9), "walk", Vector3.ZERO, "nurse", [Vector3(-12 + k * 9, 0, 9), Vector3(-12 + k * 9, 0, -6)])
	_walker("patient", Vector3(10, 0, 8), Vector3(10, 0, -4))

func _airport(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	# glass wall with planes outside
	_box(room, Vector3(s.x - 1, s.y - 2, 0.1), Vector3(0, s.y * 0.5, -s.z * 0.5 + 0.3), _mat(Color(0.5, 0.75, 1.0), 1.0))
	# departures board
	var board := _screen(Vector3(0, s.y - 3.2, -s.z * 0.5 + 0.5), Vector2(14, 3.2), Color(0.03, 0.03, 0.08), "DEPARTURES   LAG 09:40   DXB 10:15   LHR 11:05   JFK 12:30")
	_anim(board, "blink")
	# check-in counters with queues
	for k in 5:
		var c := Vector3(-16 + k * 8, 0, -6)
		_box(room, Vector3(4.5, 1.1, 1.0), c + Vector3(0, 0.55, 0), _mat(Color(0.85, 0.87, 0.9)), true)
		_box(room, Vector3(4.6, 0.6, 0.05), c + Vector3(0, 2.6, -0.6), _mat(r["accent"], 1.6))
		_label(room, "CHECK-IN %d" % (k + 1), c + Vector3(0, 2.6, -0.55), 44, Color.WHITE, PI)
		_person(["pilot_01", "business_01", "citizen_06", "citizen_03", "business_01"][k], c + Vector3(0, 0, -1.2), "idle", c + Vector3(0, 0, 5), "agent")
		for q in 4:
			var p := _person(_citizen(), c + Vector3(_rng.randf_range(-0.3, 0.3), 0, 1.4 + q * 1.1), ["idle", "look_around", "talk", "idle"][q], c, "traveller")
			if p != null and q == 0:
				_box(room, Vector3(0.45, 0.6, 0.3), c + Vector3(0.6, 0.3, 1.4), _mat(Color(_rng.randf(), 0.3, 0.5)))
	# rows of gate seating
	for row in 2:
		for k in 12:
			var seat := _chair(Vector3(-14 + k * 1.1, 0, 6 + row * 2.4), PI if row == 0 else 0.0, Color(0.2, 0.3, 0.45))
			if _rng.randf() < 0.45:
				_sitter("traveller", seat, Vector3(-8, 0, 7))
	# security gate
	for k in 3:
		var g := Vector3(10 + k * 3, 0, 6)
		_box(room, Vector3(0.2, 2.4, 1.0), g + Vector3(-0.9, 1.2, 0), _mat(Color(0.7, 0.7, 0.72)), true)
		_box(room, Vector3(0.2, 2.4, 1.0), g + Vector3(0.9, 1.2, 0), _mat(Color(0.7, 0.7, 0.72)), true)
		_box(room, Vector3(2.0, 0.2, 1.0), g + Vector3(0, 2.4, 0), _mat(r["accent2"], 1.5))
	_person("police_01", Vector3(13, 0, 8), "guard", Vector3(13, 0, 0), "security")
	for k in 6:
		_walker("traveller", Vector3(-20 + k * 7, 0, 12), Vector3(-20 + k * 7, 0, 2))

func _stadium(r: Dictionary) -> void:
	var s: Vector3 = r["size"]
	# food and merch stands along the back wall
	var stands := ["BURGERS", "JOLLOF", "DRINKS", "BQ MERCH", "SUYA", "ICE CREAM"]
	for k in stands.size():
		var c := Vector3(-18 + k * 7.2, 0, -s.z * 0.5 + 2.2)
		_box(room, Vector3(5.0, 1.1, 1.2), c + Vector3(0, 0.55, 0), _mat(Color(0.25, 0.25, 0.3)), true)
		var sign := _box(room, Vector3(5.0, 0.9, 0.1), c + Vector3(0, 3.2, -0.5), _mat([r["accent"], r["accent2"]][k % 2], 2.0))
		_anim(sign, "pulse")
		_label(room, stands[k], c + Vector3(0, 3.2, -0.42), 60, Color.WHITE, PI)
		_person(_citizen(), c + Vector3(0, 0, -1.0), "idle", c + Vector3(0, 0, 4), "vendor")
		for q in 3:
			_person(_citizen(), c + Vector3(_rng.randf_range(-0.6, 0.6), 0, 1.5 + q * 1.0), ["idle", "talk", "clap"][q], c, "fan")
	# giant screen with the match
	_screen(Vector3(-s.x * 0.5 + 0.35, 4.6, 2), Vector2(14, 5), Color(0.1, 0.5, 0.15), "LANDLY FC  2 - 1  BQ UNITED", PI / 2)
	# turnstiles
	for k in 6:
		var g := Vector3(-6 + k * 2.4, 0, s.z * 0.5 - 4)
		_box(room, Vector3(0.3, 1.0, 1.2), g + Vector3(0, 0.5, 0), _mat(Color(0.7, 0.7, 0.75), 0.0, 0.9), true)
		var l := _box(room, Vector3(0.12, 0.12, 0.12), g + Vector3(0, 1.1, 0), _mat(Color(0.2, 1.0, 0.3), 3.0))
		_anim(l, "blink")
	# fans walking and cheering
	for k in 10:
		_walker("fan", Vector3(-18 + k * 4, 0, 6), Vector3(-18 + k * 4 + _rng.randf_range(-3, 3), 0, -6))
	for k in 6:
		_person(_citizen(), Vector3(-12 + k * 2.0, 0, 9), "clap", Vector3(-s.x * 0.5, 0, 2), "fan")
	_person("police_02", Vector3(s.x * 0.5 - 3, 0, s.z * 0.5 - 3), "guard", Vector3.ZERO, "security")

# ------------------------------------------------------------------ small helpers
func _mat(c: Color, emit := 0.0, metal := 0.0, rough := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if c.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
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
	l.outline_size = 12
	l.modulate = col
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.position = pos
	l.rotation.y = yaw
	l.shaded = false
	parent.add_child(l)
	return l
