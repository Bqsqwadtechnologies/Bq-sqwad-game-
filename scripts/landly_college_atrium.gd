extends Node3D
class_name BQCollegeAtrium
## PHOTO 2  grok_1789481886855.jpg — Landly College glass atrium, the inside.
## Walk up to the glass doors on the college's east side (-76.5, 0, -40) and press ENTER COLLEGE.
## The atrium is built below the city (like Club Verde): three white balcony floors around a
## bright hall, a glass skylight roof, planters with trees, a reception desk, benches,
## students walking, sitting, chatting and looking down from the balconies.

const K := preload("res://scripts/landly_build_kit.gd")
const INSIDE := Vector3(0, -200, 0)            # hall floor centre
const ENTRANCE := Vector3(-76.5, 0, -40)       # college east glass doors (city)
const ROOM := Vector3(40, 18, 30)

var people: Array[Node3D] = []

func build() -> void:
	name = "CollegeAtrium"
	_build_entrance()
	_build_hall()
	_build_people()

func entrance_point() -> Vector3:
	return ENTRANCE + Vector3(1.0, 0, 0)

func street_exit_point() -> Vector3:
	return ENTRANCE + Vector3(3.0, 0.4, 0)

func inside_spawn() -> Vector3:
	return INSIDE + Vector3(ROOM.x * 0.5 - 3.0, 1.0, 0)

func exit_point() -> Vector3:
	return INSIDE + Vector3(ROOM.x * 0.5 - 1.4, 0, 0)

func is_inside(p: Vector3) -> bool:
	return absf(p.y - INSIDE.y) < 20.0 and absf(p.x - INSIDE.x) < ROOM.x * 0.5 + 1.0 and absf(p.z - INSIDE.z) < ROOM.z * 0.5 + 1.0

func _build_entrance() -> void:
	var e := Node3D.new()
	e.name = "AtriumDoors"
	add_child(e)
	e.position = ENTRANCE
	# glass double doors with a glowing frame and sign on the college's glass ground floor
	K.box(e, Vector3(-0.4, 1.6, 0), Vector3(0.12, 3.2, 3.6), K.glass(Color(0.6, 0.85, 0.95, 0.5)))
	K.box(e, Vector3(-0.3, 3.3, 0), Vector3(0.2, 0.2, 4.0), K.neon(Color(0.55, 0.85, 1.0), 2.0))
	for s in [-1.0, 1.0]:
		K.box(e, Vector3(-0.3, 1.6, s * 1.9), Vector3(0.2, 3.3, 0.15), K.neon(Color(0.55, 0.85, 1.0), 1.5))
	K.text_sign(e, Vector3(-0.2, 3.9, 0), "ATRIUM  •  ENTER", Color(1, 1, 1), 0.6, 90.0, 1.5, false)

func _build_hall() -> void:
	var h := Node3D.new()
	h.name = "Hall"
	add_child(h)
	h.position = INSIDE
	var white := K.mat(Color(0.96, 0.96, 0.95), 0.6)
	var floor_m := K.mat(Color(0.9, 0.88, 0.84), 0.25, 0.1)
	var wood := K.mat(Color(0.62, 0.45, 0.28), 0.7)
	var hx := ROOM.x * 0.5
	var hz := ROOM.z * 0.5
	# floor + walls (solid) + glass skylight roof with white beams
	K.box(h, Vector3(0, -0.25, 0), Vector3(ROOM.x, 0.5, ROOM.z), floor_m, true)
	K.box(h, Vector3(0, ROOM.y * 0.5, -hz), Vector3(ROOM.x, ROOM.y, 0.4), white, true)
	K.box(h, Vector3(0, ROOM.y * 0.5, hz), Vector3(ROOM.x, ROOM.y, 0.4), white, true)
	K.box(h, Vector3(-hx, ROOM.y * 0.5, 0), Vector3(0.4, ROOM.y, ROOM.z), white, true)
	K.box(h, Vector3(hx, ROOM.y * 0.5, 0), Vector3(0.4, ROOM.y, ROOM.z), K.mat(Color(0.55, 0.75, 0.85), 0.1, 0.3, Color(0.75, 0.9, 1.0), 0.6), true)
	K.box(h, Vector3(0, ROOM.y + 0.1, 0), Vector3(ROOM.x, 0.1, ROOM.z), K.mat(Color(0.8, 0.92, 1.0), 0.1, 0.0, Color(0.85, 0.95, 1.0), 1.4))
	for bx in range(-18, 19, 6):
		K.box(h, Vector3(bx, ROOM.y, 0), Vector3(0.35, 0.5, ROOM.z), white)
	# three balcony floors on north, south and west sides with glass balustrades
	for lvl in [1, 2]:
		var y: float = 6.0 * lvl
		for side in [-1.0, 1.0]:
			K.box(h, Vector3(0, y, side * (hz - 2.5)), Vector3(ROOM.x, 0.4, 5.0), white, true)
			K.box(h, Vector3(0, y + 0.6, side * (hz - 5.0)), Vector3(ROOM.x - 10.0, 1.0, 0.06), K.glass())
			K.box(h, Vector3(0, y - 0.1, side * (hz - 5.0)), Vector3(ROOM.x, 0.2, 0.2), K.neon(Color(0.9, 0.95, 1.0), 1.2))
			for k in 7:
				K.box(h, Vector3(-15 + k * 5, y + 1.1, side * (hz - 5.2)), Vector3(0.9, 0.35, 0.5), K.mat(Color(0.3, 0.6, 0.3), 0.9))
		K.box(h, Vector3(-hx + 2.5, y, 0), Vector3(5.0, 0.4, ROOM.z - 10.0), white, true)
		K.box(h, Vector3(-hx + 5.0, y + 0.6, 0), Vector3(0.06, 1.0, ROOM.z - 10.0), K.glass())
	# classroom doors along the balcony walls
	for lvl in [0, 1, 2]:
		for k in 6:
			for side in [-1.0, 1.0]:
				K.box(h, Vector3(-15 + k * 6, 6.0 * lvl + 1.3, side * (hz - 0.25)), Vector3(1.4, 2.6, 0.1), wood)
	# white columns
	for cx in [-15.0, -5.0, 5.0, 15.0]:
		for side in [-1.0, 1.0]:
			K.cyl(h, Vector3(cx, 0, side * (hz - 5.0)), 0.35, ROOM.y, white, true, -1.0, 10)
	# reception desk with LANDLY COLLEGE sign (facing the doors)
	K.box(h, Vector3(hx - 9.0, 0.55, 0), Vector3(1.2, 1.1, 6.0), white, true)
	K.box(h, Vector3(hx - 8.4, 0.55, 0), Vector3(0.06, 0.9, 6.0), K.neon(Color(0.4, 0.75, 1.0), 1.2))
	K.text_sign(h, Vector3(-hx + 0.3, 9.0, 0), "LANDLY COLLEGE", Color(0.2, 0.45, 0.8), 2.4, 90.0, 0.6, false)
	K.text_sign(h, Vector3(-hx + 0.3, 7.6, 0), "KNOWLEDGE  •  COURAGE  •  COMMUNITY", Color(0.35, 0.4, 0.5), 0.8, 90.0, 0.0, false)
	# planters with trees, benches, study tables
	for p in [Vector3(-6, 0, -5), Vector3(-6, 0, 5), Vector3(6, 0, -5), Vector3(6, 0, 5)]:
		K.box(h, p + Vector3(0, 0.4, 0), Vector3(2.4, 0.8, 2.4), white, true)
		K.cyl(h, p + Vector3(0, 0.8, 0), 0.18, 3.2, K.mat(Color(0.4, 0.28, 0.18), 0.9), false, -1.0, 6)
		K.sphere(h, p + Vector3(0, 4.4, 0), 1.6, K.mat(Color(0.25, 0.55, 0.28), 0.9), 10)
		K.box(h, p + Vector3(0, 0.45, 2.2), Vector3(2.6, 0.12, 0.6), wood)
	for t in [Vector3(0, 0, -8.5), Vector3(0, 0, 8.5), Vector3(-12, 0, 0)]:
		K.cyl(h, t + Vector3(0, 0.75, 0), 1.0, 0.06, wood, true, -1.0, 14)
		K.cyl(h, t, 0.08, 0.75, K.mat(Color(0.2, 0.2, 0.2), 0.4, 0.6), false, -1.0, 6)
	# light: bright daylight from the skylight + warm fill (interior is lit on its own)
	for lp in [Vector3(-10, 14, 0), Vector3(10, 14, 0), Vector3(0, 14, -8), Vector3(0, 14, 8), Vector3(0, 4, 0)]:
		var l := OmniLight3D.new()
		l.position = lp
		l.omni_range = 26.0
		l.light_energy = 0.8
		l.light_color = Color(1.0, 0.97, 0.92)
		h.add_child(l)

func _build_people() -> void:
	var h := get_node("Hall") as Node3D
	var models := ["citizen_01", "citizen_02", "citizen_03", "citizen_04", "citizen_05", "citizen_06", "citizen_07", "citizen_08"]
	var specs := [
		[[Vector3(14, 0.05, -9), Vector3(-14, 0.05, -9)], "walk", Vector3.INF],
		[[Vector3(-14, 0.05, 9), Vector3(14, 0.05, 9)], "walk", Vector3.INF],
		[[Vector3(16, 0.05, 2), Vector3(-10, 0.05, 2)], "walk", Vector3.INF],
		[[Vector3(-3, 0.05, -4.5)], "talk", Vector3(-3, 0, -3.3)],
		[[Vector3(-3, 0.05, -3.3)], "talk", Vector3(-3, 0, -4.5)],
		[[Vector3(-6.6, 0.05, 7.2)], "sit", Vector3(-6.6, 0, 10)],
		[[Vector3(-5.4, 0.05, 7.2)], "sit", Vector3(-5.4, 0, 10)],
		[[Vector3(6.0, 0.05, -2.8)], "sit", Vector3(6.0, 0, 0)],
		[[Vector3(hx_desk(), 0.05, 0)], "talk", Vector3(20, 0, 0)],   # receptionist = people[8]
		[[Vector3(0.8, 0.05, 8.5)], "sit", Vector3(0, 0, 8.5)],
		[[Vector3(-0.8, 0.05, 8.5)], "sit", Vector3(0, 0, 8.5)],
		[[Vector3(-4, 6.25, -10.3)], "look_around", Vector3(-4, 0, 0)],
		[[Vector3(8, 6.25, 10.3)], "talk", Vector3(9, 6, 10.3)],
		[[Vector3(9, 6.25, 10.3)], "talk", Vector3(8, 6, 10.3)],
		[[Vector3(-16, 12.25, 11.5), Vector3(16, 12.25, 11.5)], "walk", Vector3.INF],
		[[Vector3(2, 12.25, -10.3)], "point", Vector3(0, 0, 0)],
	]
	var seed := 1300
	for sp in specs:
		var model: String = "business_01" if seed == 1308 else models[seed % models.size()]
		var p := K.person(h, sp[0], sp[1], model, seed, sp[2])
		if p != null:
			people.append(p)
		seed += 1

static func hx_desk() -> float:
	return ROOM.x * 0.5 - 10.2
