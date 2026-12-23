extends Node3D
class_name BQPhotoDistricts
## Live Landly City places built from the owner's photos (assets/world/landly_city/reference_photos/).
## Each build_* function = one photo place; see docs/LANDLY_LIVE_CITY.md for the photo → place table.
## Moving things that every online player must see identically (monorail train, cyclists, aircraft)
## are driven by the shared Unix clock, so all devices show them at the same spot at the same time.

const K := preload("res://scripts/landly_build_kit.gd")
const LIVE_CULL := 85.0              # people/riders further than this from the hero sleep (mobile cost)

var player: Node3D
var city_life: Node                  # CityLifeManager (scripts/city_life.gd), for Landly City buses
var train: Node3D
var train_cars: Array[Node3D] = []
var riders: Array[Dictionary] = []   # cyclists: {node, lane_z, x0, x1, speed, phase, anim}
var buses: Array[Node3D] = []
var boats: Array[Dictionary] = []
var turntables: Array[Node3D] = []
var helicopters: Array[Dictionary] = []   # {node, rotor, pad, phase}
var jet: Node3D = null    # {node, x0, x1, z, speed, phase}
var built_places: PackedStringArray = []
var _cull_t := 0.0

# monorail timetable (one shared loop): x positions, stations, speed
const RAIL_Y := 9.0
const RAIL_X0 := -140.0
const RAIL_X1 := 140.0
const STATIONS := [-40.0, 100.0]
const TRAIN_SPEED := 13.0
const DWELL := 12.0

func build(p_player: Node3D, p_city_life: Node) -> void:
	player = p_player
	city_life = p_city_life
	build_monorail_boulevard()
	build_cafe_row()
	build_welcome_gate()
	build_grand_arch_waterfront()
	build_college_towers()
	build_villa_life()
	build_landly_auto()
	build_airfield()

static func shared_time() -> float:
	return fmod(Time.get_unix_time_from_system(), 86400.0)

func _mark(id: String) -> void:
	built_places.append(id)

# =====================================================================================
# PHOTO 1  grok_1789481912498.jpg — boulevard with Landly City electric bus, elevated
# monorail, cyclists, palms, apartments, airport/helicopters in the distance.
# =====================================================================================
func build_monorail_boulevard() -> void:
	var root := Node3D.new()
	root.name = "MonorailBoulevard"
	add_child(root)
	var concrete := K.mat(Color(0.86, 0.86, 0.84), 0.85)
	var beam_mat := K.mat(Color(0.93, 0.94, 0.95), 0.6)
	var blue := K.mat(Color(0.18, 0.55, 0.92), 0.5, 0.2)
	# pillars in the boulevard median (none inside the avenue junction |x| < 14)
	var x := -140.0
	while x <= 140.0:
		if absf(x) >= 14.0:
			K.box(root, Vector3(x, RAIL_Y * 0.5 - 0.4, 0), Vector3(1.3, RAIL_Y - 0.8, 1.3), concrete, true)
			K.box(root, Vector3(x, RAIL_Y - 0.6, 0), Vector3(1.6, 0.8, 3.4), concrete)
		x += 20.0
	# guideway beam with a blue light strip (glows at night)
	K.box(root, Vector3(0, RAIL_Y, 0), Vector3(284, 0.9, 1.4), beam_mat, true, "Guideway")
	K.box(root, Vector3(0, RAIL_Y - 0.25, 0.72), Vector3(284, 0.12, 0.04), K.neon(Color(0.3, 0.75, 1.0), 1.5))
	K.box(root, Vector3(0, RAIL_Y - 0.25, -0.72), Vector3(284, 0.12, 0.04), K.neon(Color(0.3, 0.75, 1.0), 1.5))
	# stations
	_station(root, STATIONS[0], "LANDLY CENTRAL")
	_station(root, STATIONS[1], "DOWNTOWN")
	# boulevard palms + lamps on both sidewalks (photo: palm-lined, lamps)
	for px in range(-130, 131, 26):
		if absf(px) < 20:
			continue
		for side in [-1.0, 1.0]:
			K.palm(root, Vector3(px + 13, 0.08, side * 12.4), 7.5)
			K.lamp(root, Vector3(px, 0.08, side * 12.6), 6.0)
	_build_train(root)
	_build_cyclists(root)
	_build_landly_buses()
	# people waiting on the platforms
	var i := 0
	for sx in STATIONS:
		for k in 3:
			K.person(root, [Vector3(sx - 6 + k * 5, RAIL_Y + 0.55, 2.2 + (k % 2) * 0.6)], ["idle", "talk", "look_around"][k], ["citizen_02", "business_01", "citizen_05"][k], 900 + i, Vector3(sx, RAIL_Y + 0.55, 0))
			i += 1
	_mark("boulevard")
	_mark("station_west")
	_mark("station_east")

func _station(root: Node3D, sx: float, title: String) -> void:
	var white := K.mat(Color(0.95, 0.96, 0.97), 0.5)
	var floor_m := K.mat(Color(0.7, 0.72, 0.74), 0.8)
	var y := RAIL_Y + 0.45
	# platforms both sides of the beam
	K.box(root, Vector3(sx, y - 0.15, 3.0), Vector3(26, 0.3, 3.6), floor_m, true)
	K.box(root, Vector3(sx, y - 0.15, -3.0), Vector3(26, 0.3, 3.6), floor_m, true)
	# canopy roof + glass wind screens
	for cz in [-4.6, 4.6]:
		for k in 4:
			K.box(root, Vector3(sx - 11 + k * 7.3, y + 1.8, cz), Vector3(0.2, 3.6, 0.2), white)
		K.box(root, Vector3(sx, y + 1.3, cz), Vector3(26, 2.0, 0.06), K.glass())
	K.box(root, Vector3(sx, y + 3.75, 0), Vector3(28, 0.3, 10.4), white)
	K.box(root, Vector3(sx, y + 3.55, 0), Vector3(26, 0.08, 9.4), K.neon(Color(0.9, 0.95, 1.0), 0.8))
	# station support (thicker pillars)
	for dx in [-9.0, 9.0]:
		K.box(root, Vector3(sx + dx, (RAIL_Y - 0.3) * 0.5, 0), Vector3(1.6, RAIL_Y - 0.3, 1.6), white, true)
	# lift towers down to both sidewalks
	for side in [-1.0, 1.0]:
		K.box(root, Vector3(sx + 14, y * 0.5, side * 10.2), Vector3(2.6, y + 3.5, 2.6), K.glass(Color(0.6, 0.85, 0.95, 0.5)), true)
		K.box(root, Vector3(sx + 14, y + 1.0, side * 7.3), Vector3(2.2, 0.25, 6.0), floor_m, true)
		K.text_sign(root, Vector3(sx, y + 4.3, side * 5.25), title, Color(1, 1, 1), 1.1, 0.0 if side > 0 else 180.0, 2.0, false)
	K.text_sign(root, Vector3(sx + 14, y + 4.6, 11.55), "M", Color(0.3, 0.75, 1.0), 2.0, 0.0, 2.0, false)

func _build_train(root: Node3D) -> void:
	train = Node3D.new()
	train.name = "MonorailTrain"
	root.add_child(train)
	var body := K.mat(Color(0.97, 0.97, 0.98), 0.25, 0.3)
	var stripe := K.mat(Color(0.12, 0.5, 0.95), 0.3, 0.2)
	var win := K.mat(Color(0.12, 0.2, 0.28), 0.1, 0.5, Color(1.0, 0.92, 0.75), 0.6, true)
	for c in 3:
		var car := Node3D.new()
		car.position = Vector3(-c * 12.4, 0, 0)
		train.add_child(car)
		K.box(car, Vector3(0, 1.9, 0), Vector3(12, 2.6, 2.9), body)
		K.box(car, Vector3(0, 1.05, 0), Vector3(12, 0.35, 2.95), stripe)
		K.box(car, Vector3(0, 2.25, 0), Vector3(11.0, 1.0, 2.96), win)
		K.box(car, Vector3(0, 0.45, 0), Vector3(10.5, 0.7, 1.6), K.mat(Color(0.3, 0.32, 0.35), 0.6, 0.5))
		var lab := K.text_sign(car, Vector3(0, 1.55, 1.5), "LANDLY CITY", Color(0.12, 0.45, 0.9), 0.9, 0.0, 0.0, false)
		lab.outline_size = 4
		var lab2 := K.text_sign(car, Vector3(0, 1.55, -1.5), "LANDLY CITY", Color(0.12, 0.45, 0.9), 0.9, 180.0, 0.0, false)
		lab2.outline_size = 4
		train_cars.append(car)
	# rounded noses
	K.sphere(train, Vector3(6.4, 1.9, 0), 1.45, body, 10).scale = Vector3(0.6, 0.9, 1.0)
	K.sphere(train, Vector3(-24.8 - 6.4, 1.9, 0), 1.45, body, 10).scale = Vector3(0.6, 0.9, 1.0)
	train.position = Vector3(train_x_at(shared_time()), RAIL_Y + 0.45, 0)

## Shared timetable: west terminus → Landly Central (stop) → Downtown (stop) → east terminus → back.
static func _legs() -> Array:
	var stops := [RAIL_X0 + 26.0, STATIONS[0], STATIONS[1], RAIL_X1 - 6.0]
	var legs: Array = []
	for i in range(stops.size() - 1):
		legs.append([stops[i], stops[i + 1]])
	for i in range(stops.size() - 1, 0, -1):
		legs.append([stops[i], stops[i - 1]])
	return legs

static func train_cycle() -> float:
	var total := 0.0
	for l in _legs():
		total += absf(float(l[1]) - float(l[0])) / TRAIN_SPEED + DWELL
	return total

static func train_x_at(t: float) -> float:
	var tt := fmod(t, train_cycle())
	for l in _legs():
		var a := float(l[0]); var b := float(l[1])
		var dur := absf(b - a) / TRAIN_SPEED
		if tt < DWELL:
			return a
		tt -= DWELL
		if tt < dur:
			var f := tt / dur
			f = f * f * (3.0 - 2.0 * f)     # ease in/out like a real train
			return lerpf(a, b, f)
		tt -= dur
	return RAIL_X0 + 26.0

func _build_cyclists(root: Node3D) -> void:
	var frame := K.mat(Color(0.1, 0.45, 0.85), 0.4, 0.6)
	var tyre := K.mat(Color(0.08, 0.08, 0.09), 0.9)
	var models := ["citizen_01", "citizen_04", "citizen_06", "citizen_03", "citizen_07", "citizen_08"]
	for i in 6:
		var lane := 9.3 if i % 2 == 0 else -9.3
		var bike := Node3D.new()
		bike.name = "Cyclist_%d" % i
		root.add_child(bike)
		for wx in [-0.55, 0.55]:
			var w := K.cyl(bike, Vector3(0, 0.0, wx), 0.34, 0.06, tyre, false, -1.0, 14)
			w.rotation_degrees = Vector3(90, 0, 0)
			w.position = Vector3(0, 0.34, wx)
		K.box(bike, Vector3(0, 0.6, 0), Vector3(0.05, 0.05, 1.0), frame).rotation_degrees.x = 0
		K.box(bike, Vector3(0, 0.75, -0.25), Vector3(0.05, 0.6, 0.05), frame)
		K.box(bike, Vector3(0, 0.95, 0.45), Vector3(0.5, 0.04, 0.04), frame)
		var packed := K._scene(K.PEOPLE_DIR + models[i] + ".glb")
		var anim: AnimationPlayer = null
		if packed != null:
			var rider := packed.instantiate() as Node3D
			rider.position = Vector3(0, 0.38, -0.2)
			bike.add_child(rider)
			var aps := rider.find_children("*", "AnimationPlayer", true, false)
			if not aps.is_empty():
				anim = aps[0]
				if anim.has_animation("sit"):
					anim.get_animation("sit").loop_mode = Animation.LOOP_LINEAR
					anim.play("sit")
		riders.append({"node": bike, "lane_z": lane, "x0": -125.0, "x1": 125.0, "speed": 4.2 + (i % 3) * 0.6, "phase": float(i) * 37.0, "dir": 1.0 if lane > 0.0 else -1.0})
	_update_riders()

func _update_riders() -> void:
	var t := shared_time()
	for r in riders:
		var span: float = float(r["x1"]) - float(r["x0"])
		var d := fmod(t * float(r["speed"]) + float(r["phase"]), span)
		var xx: float = float(r["x0"]) + d if float(r["dir"]) > 0.0 else float(r["x1"]) - d
		var n: Node3D = r["node"]
		n.position = Vector3(xx, 0.08, float(r["lane_z"]))
		n.rotation.y = PI * 0.5 if float(r["dir"]) > 0.0 else -PI * 0.5

## Landly City electric buses (photo 1): sky-blue/white, "LANDLY CITY" + "ELECTRIC" on both sides,
## driving the boulevard's outer lanes inside the existing CityLifeManager traffic (keeps its braking).
func _build_landly_buses() -> void:
	if city_life == null or not ("vehicle_pool" in city_life):
		return
	var packed := K.vehicle_scene("bus")
	if packed == null:
		return
	var paint := K.mat(Color(0.22, 0.62, 0.95), 0.3, 0.4)
	for i in 3:
		var route_idx := 2 if i != 1 else 3       # outer boulevard lanes (eastbound 2, westbound 3)
		if route_idx >= city_life.routes.size():
			continue
		var body := AnimatableBody3D.new()
		body.name = "LandlyElectricBus_%d" % i
		body.sync_to_physics = false
		city_life.traffic_root.add_child(body)
		var model := packed.instantiate()
		body.add_child(model)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for s in range(m.mesh.get_surface_count()):
				var sm := m.mesh.surface_get_material(s)
				if sm != null and sm.resource_name == "bus_paint":
					m.set_surface_override_material(s, paint)
		for side in [-1.0, 1.0]:
			var l := K.text_sign(body, Vector3(side * 1.3, 2.1, 0), "LANDLY CITY", Color(1, 1, 1), 0.9, 90.0 * side, 0.0, false)
			l.outline_size = 6
			var e := K.text_sign(body, Vector3(side * 1.3, 1.5, 1.5), "⚡ ELECTRIC", Color(0.8, 1.0, 0.85), 0.55, 90.0 * side, 0.0, false)
			e.outline_size = 4
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.5, 3.1, 11.5)
		shape.shape = box
		shape.position = Vector3(0, 1.55, 0)
		body.add_child(shape)
		var wheels: Array = []
		for w in model.find_children("wheel_*", "Node3D", true, false):
			wheels.append(w)
		var route: Dictionary = city_life.routes[route_idx]
		city_life.vehicle_pool.append({"node": body, "route": route_idx, "s": float(route["total"]) * (0.15 + 0.5 * i) , "speed": 0.0,
			"wheels": wheels, "wheel_r": 0.5, "cruise": 7.5, "length": 11.5})
		buses.append(body)

# =====================================================================================
# PHOTO 4  grok_1789481899017.jpg — palm-lined boulevard with traffic, sidewalks,
# apartment blocks and pavement cafés.  Café Row: north sidewalk, x 22…56.
# =====================================================================================
func build_cafe_row() -> void:
	var root := Node3D.new()
	root.name = "CafeRow"
	add_child(root)
	var cafes := [
		[27.0, "CAFÉ LANDLY", Color(0.85, 0.25, 0.2), Color(1, 1, 1)],
		[34.5, "PALM BREW", Color(0.15, 0.5, 0.35), Color(0.95, 0.9, 0.75)],
		[45.5, "SUNSET BAKERY", Color(0.95, 0.6, 0.15), Color(1, 1, 1)],
		[52.5, "BLUE TIDE JUICE", Color(0.15, 0.45, 0.85), Color(1, 1, 1)],
	]
	var wood := K.mat(Color(0.45, 0.3, 0.18), 0.8)
	var metal := K.mat(Color(0.2, 0.2, 0.22), 0.4, 0.7)
	var seed := 1000
	for c in cafes:
		var cx: float = c[0]
		var col: Color = c[2]
		# striped awning over the shop front (shops line the building face at z = 14.5)
		for k in 6:
			var stripe := K.mat(col if k % 2 == 0 else c[3], 0.9)
			var a := K.box(root, Vector3(cx - 2.5 + k * 1.0, 3.1, 13.7), Vector3(1.0, 0.08, 1.8), stripe)
			a.rotation_degrees.x = 14.0
		K.box(root, Vector3(cx, 2.95, 12.85), Vector3(6.0, 0.3, 0.06), K.mat(col, 0.8))
		K.text_sign(root, Vector3(cx, 3.75, 14.3), c[1], c[3].lerp(col, 0.2), 0.75, 180.0, 2.0, false)
		# warm window glow (brighter at night)
		K.box(root, Vector3(cx, 1.5, 14.42), Vector3(5.2, 2.2, 0.05), K.mat(Color(0.25, 0.2, 0.15), 0.2, 0.0, Color(1.0, 0.78, 0.5), 0.9, true))
		# menu board
		K.box(root, Vector3(cx + 2.6, 0.6, 12.2), Vector3(0.6, 1.0, 0.06), K.mat(Color(0.1, 0.1, 0.1), 0.9)).rotation_degrees.x = -12.0
		# two tables with chairs + umbrella, people sitting and chatting
		for t in 2:
			var tx := cx - 1.6 + t * 3.2
			if absf(tx - 39.0) < 2.0:
				continue
			var tz := 12.25
			K.cyl(root, Vector3(tx, 0.08, tz), 0.05, 0.72, metal, false, -1.0, 6)
			K.cyl(root, Vector3(tx, 0.8, tz), 0.42, 0.04, K.mat(Color(0.95, 0.95, 0.93), 0.5), true, -1.0, 12)
			K.cyl(root, Vector3(tx, 0.84, tz), 0.03, 1.6, metal, false, -1.0, 4)
			K.cyl(root, Vector3(tx, 2.35, tz), 0.0, 0.4, K.mat(col, 0.9), false, 1.15, 10)
			for side in [-1.0, 1.0]:
				K.box(root, Vector3(tx + side * 0.7, 0.45, tz), Vector3(0.42, 0.06, 0.42), wood)
				K.box(root, Vector3(tx + side * 0.9, 0.75, tz), Vector3(0.05, 0.6, 0.42), wood)
			var models := ["citizen_02", "citizen_05", "business_01", "citizen_07", "citizen_03", "citizen_08"]
			K.person(root, [Vector3(tx - 0.7, 0.08, tz)], "sit", models[seed % models.size()], seed, Vector3(tx, 0, tz)); seed += 1
			K.person(root, [Vector3(tx + 0.7, 0.08, tz)], "talk" if t == 0 else "sit", models[seed % models.size()], seed, Vector3(tx, 0, tz)); seed += 1
	# waiter walking between the tables, friends chatting under the palms, a jogger
	K.person(root, [Vector3(24, 0.08, 11.6), Vector3(55, 0.08, 11.6)], "walk", "citizen_06", seed, Vector3.INF); seed += 1
	K.person(root, [Vector3(41.0, 0.08, 11.9)], "talk", "citizen_04", seed, Vector3(42.2, 0, 11.4)); seed += 1
	K.person(root, [Vector3(42.2, 0.08, 11.4)], "clap", "citizen_01", seed, Vector3(41.0, 0, 11.9)); seed += 1
	K.person(root, [Vector3(20, 0.08, 9.6), Vector3(58, 0.08, 9.6)], "walk", "citizen_08", seed, Vector3.INF); seed += 1
	_mark("cafe_row")

# =====================================================================================
# PHOTO 5  grok_1789481894997.jpg — night: illuminated LANDLY CITY entrance arch,
# "WELCOME HOME", palms, luxury cars and a bus.  The arch itself is in the Blender city
# model at z = -94 (tools/city_builder/build_city.py landly_gate); here it gets its lights,
# WELCOME HOME lettering, palms, luxury cars and people.
# =====================================================================================
func build_welcome_gate() -> void:
	var root := Node3D.new()
	root.name = "WelcomeHomeGate"
	root.position = Vector3(0, 0, -94)
	add_child(root)
	var gold := Color(1.0, 0.82, 0.35)
	# the arch panel (city model texture) already reads LANDLY CITY / WELCOME HOME; the photo also has
	# big LANDLY CITY letters standing on top of the arch, readable from both directions
	K.text_sign(root, Vector3(0, 15.6, -1.5), "LANDLY CITY", Color(1, 1, 1), 2.4, 180.0, 2.5, false)
	K.text_sign(root, Vector3(0, 15.6, 1.5), "LANDLY CITY", Color(1, 1, 1), 2.4, 0.0, 2.5, false)
	# warm uplight strips along the beam underside and the pillars
	K.box(root, Vector3(0, 10.75, 0), Vector3(36.5, 0.12, 2.2), K.neon(gold, 2.2))
	for sx in [-16.5, 16.5]:
		for face in [-2.35, 2.35]:
			K.box(root, Vector3(sx, 7.0, face), Vector3(0.18, 12.5, 0.06), K.neon(gold, 1.6))
		K.lamp(root, Vector3(sx + (3.2 if sx > 0 else -3.2), 0.08, -3.0), 7.0, Color(1.0, 0.84, 0.55))
	# palms lining the avenue on both sides of the gate (photo)
	for dz in [-24.0, -14.0, 14.0, 24.0]:
		for sx in [-11.6, 11.6]:
			K.palm(root, Vector3(sx, 0.08, dz), 8.5)
	# luxury cars parked beside the gate
	var lux := [["emerald_coupe", Vector3(-26, 0.08, 2), 0.0], ["executive_sedan", Vector3(26, 0.08, 2), 180.0], ["emerald_coupe", Vector3(26, 0.08, -4), 180.0]]
	for l in lux:
		var packed := K._scene("res://assets/world/landly_city/models/ella_fleet/%s.glb" % l[0])
		if packed != null:
			var car := packed.instantiate() as Node3D
			car.position = l[1]
			car.rotation_degrees.y = l[2]
			root.add_child(car)
	# visitors taking photos and greeting at the gate, guards at the pillars
	var s := 1100
	K.person(root, [Vector3(-11.0, 0.08, -6.0)], "point", "citizen_03", s, Vector3(0, 10, 0)); s += 1
	K.person(root, [Vector3(-11.8, 0.08, -5.0)], "clap", "citizen_05", s, Vector3(0, 10, 0)); s += 1
	K.person(root, [Vector3(11.4, 0.08, -6.5)], "wave", "citizen_02", s, Vector3(0, 1, -20)); s += 1
	K.person(root, [Vector3(-13.8, 0.08, 2.6)], "guard", "police_01", s, Vector3(0, 0, 2.6)); s += 1
	K.person(root, [Vector3(13.8, 0.08, 2.6)], "guard", "police_02", s, Vector3(0, 0, 2.6)); s += 1
	K.person(root, [Vector3(10.6, 0.08, -24), Vector3(10.6, 0.08, 20)], "walk", "citizen_07", s, Vector3.INF); s += 1
	K.person(root, [Vector3(-10.6, 0.08, 20), Vector3(-10.6, 0.08, -24)], "walk", "business_01", s, Vector3.INF); s += 1
	_mark("gate")

# =====================================================================================
# PHOTO 3  grok_1789481903780.jpg — sunset aerial: hilltop tower + LANDLY sign (already
# in the city model), waterfront skyline, ornate city arch, Landly College.
# Grand Arch (-112,-112), Heritage Hall (-136,-112), Waterfront Promenade z -138…-131.
# =====================================================================================
func build_grand_arch_waterfront() -> void:
	var root := Node3D.new()
	root.name = "GrandArchWaterfront"
	add_child(root)
	var stone := K.mat(Color(0.92, 0.86, 0.74), 0.85)
	var stone_dark := K.mat(Color(0.8, 0.73, 0.6), 0.9)
	var gold := K.mat(Color(0.95, 0.75, 0.3), 0.35, 0.8)
	var plaza := K.mat(Color(0.82, 0.8, 0.76), 0.9)
	K.box(root, Vector3(-112, 0.12, -112), Vector3(60, 0.1, 34), plaza)
	var ax := -112.0
	var az := -112.0
	for side in [-1.0, 1.0]:
		var px: float = ax + side * 8.5
		K.box(root, Vector3(px, 8.0, az), Vector3(9.0, 16.0, 10.0), stone, true)
		K.box(root, Vector3(px, 0.9, az), Vector3(9.8, 1.6, 10.8), stone_dark)
		for face in [-1.0, 1.0]:
			for cx in [-3.2, 3.2]:
				K.cyl(root, Vector3(px + cx, 1.7, az + face * 5.1), 0.45, 11.5, stone_dark, false, -1.0, 10)
			K.box(root, Vector3(px, 9.0, az + face * 5.06), Vector3(4.2, 5.0, 0.12), gold)
			K.box(root, Vector3(px, 9.0, az + face * 5.1), Vector3(3.6, 4.4, 0.08), K.mat(Color(0.86, 0.79, 0.64), 0.8))
	for k in 9:
		var a := PI * float(k) / 8.0
		K.box(root, Vector3(ax + cos(a) * 4.2, 14.0 + sin(a) * 3.0, az), Vector3(1.6, 2.0, 10.0), stone)
	K.box(root, Vector3(ax, 19.0, az), Vector3(26.0, 6.0, 10.4), stone, true)
	K.box(root, Vector3(ax, 16.2, az), Vector3(27.0, 0.6, 11.2), stone_dark)
	K.box(root, Vector3(ax, 22.3, az), Vector3(27.4, 0.8, 11.4), stone_dark)
	K.box(root, Vector3(ax, 22.9, az), Vector3(25.0, 0.4, 9.0), gold)
	for face in [-1.0, 1.0]:
		K.text_sign(root, Vector3(ax, 19.2, az + face * 5.25), "LANDLY CITY", Color(0.95, 0.78, 0.35), 2.2, 0.0 if face > 0 else 180.0, 2.0, false)
		K.text_sign(root, Vector3(ax, 17.4, az + face * 5.25), "MMXXVI", Color(0.95, 0.85, 0.6), 0.9, 0.0 if face > 0 else 180.0, 1.0, false)
	for side in [-1.0, 1.0]:
		for face in [-1.0, 1.0]:
			K.box(root, Vector3(ax + side * 8.5, 0.35, az + face * 7.5), Vector3(1.0, 0.5, 0.6), K.neon(Color(1.0, 0.85, 0.6), 2.0))
	K.cyl(root, Vector3(ax, 0.12, az + 13.0), 4.0, 0.6, stone_dark, true, -1.0, 20)
	K.cyl(root, Vector3(ax, 0.5, az + 13.0), 3.6, 0.15, K.mat(Color(0.3, 0.6, 0.85, 0.85), 0.05, 0.3), false, -1.0, 20)
	K.cyl(root, Vector3(ax, 0.6, az + 13.0), 0.5, 2.0, stone, false, 0.3, 10)
	var jet := K.cyl(root, Vector3(ax, 2.6, az + 13.0), 0.15, 1.6, K.mat(Color(0.85, 0.95, 1.0, 0.6), 0.05, 0.0, Color(0.7, 0.9, 1.0), 0.6, true), false, 0.05, 8)
	jet.name = "FountainJet"
	var hx := -136.0
	var hz := -112.0
	K.box(root, Vector3(hx, 0.6, hz), Vector3(20, 1.2, 26), stone_dark, true)
	_heritage_interior(root, hx, hz, stone, stone_dark, gold)
	for k in 6:
		K.cyl(root, Vector3(hx + 9.0, 1.2, hz - 8.75 + k * 3.5), 0.55, 9.0, stone, true, -1.0, 10)
	K.box(root, Vector3(hx + 9.0, 10.8, hz), Vector3(2.4, 1.2, 22.0), stone_dark)
	K.text_sign(root, Vector3(hx + 10.25, 10.8, hz), "HERITAGE HALL", Color(0.35, 0.25, 0.12), 1.2, 90.0, 0.0, false)
	K.cyl(root, Vector3(hx, 11.2, hz), 6.5, 3.0, stone, true, -1.0, 20)
	var dome := K.sphere(root, Vector3(hx, 14.2, hz), 6.6, K.mat(Color(0.35, 0.62, 0.58), 0.4, 0.5), 20)
	dome.scale = Vector3(1, 0.8, 1)
	K.cyl(root, Vector3(hx, 19.2, hz), 0.9, 2.2, gold, false, 0.5, 10)
	K.sphere(root, Vector3(hx, 21.7, hz), 0.45, K.neon(Color(1.0, 0.85, 0.4), 2.0), 8)
	K.box(root, Vector3(hx + 8.05, 6.45, hz), Vector3(0.12, 0.25, 3.8), K.neon(Color(1.0, 0.8, 0.5), 1.5))
	var water := K.mat(Color(0.12, 0.42, 0.62, 0.92), 0.04, 0.4, Color(0.05, 0.15, 0.25), 0.3)
	K.box(root, Vector3(-112, 0.1, -144.5), Vector3(76, 0.1, 11), water, false, "Water")
	K.box(root, Vector3(-112, 0.3, -134.5), Vector3(76, 0.45, 7), K.mat(Color(0.62, 0.5, 0.38), 0.85), true)
	var rail := K.mat(Color(0.85, 0.87, 0.9), 0.3, 0.8)
	K.box(root, Vector3(-112, 0.95, -138.0), Vector3(76, 0.08, 0.08), rail)
	for rx in range(-148, -75, 3):
		K.box(root, Vector3(rx, 0.75, -138.0), Vector3(0.06, 0.5, 0.06), rail)
	K._collider(root, Vector3(-112, 1.0, -138.2), Vector3(76, 1.6, 0.3))
	for lx in range(-146, -76, 12):
		K.lamp(root, Vector3(lx, 0.52, -132.0), 5.0, Color(1.0, 0.85, 0.6))
		K.palm(root, Vector3(lx + 6, 0.52, -131.6), 6.5)
		K.box(root, Vector3(lx + 3, 0.75, -136.8), Vector3(1.8, 0.1, 0.5), K.mat(Color(0.45, 0.3, 0.18), 0.8))
	var hull := K.mat(Color(0.97, 0.97, 0.98), 0.3)
	for b in 3:
		var boat := Node3D.new()
		boat.name = "Boat_%d" % b
		root.add_child(boat)
		K.box(boat, Vector3(0, 0.45, 0), Vector3(1.8, 0.7, 5.0 + b), hull)
		K.box(boat, Vector3(0, 1.05, -0.5), Vector3(1.4, 0.6, 2.0), K.mat(Color(0.15, 0.3, 0.45), 0.1, 0.4))
		K.box(boat, Vector3(0, 0.25, 0), Vector3(1.85, 0.12, 5.05 + b), K.mat(Color(0.12, 0.45, 0.85), 0.4))
		boats.append({"node": boat, "x0": -146.0, "x1": -78.0, "z": -142.5 - (b % 2) * 3.5, "speed": 2.0 + b * 0.7, "phase": b * 23.0})
	var s := 1200
	K.person(root, [Vector3(-146, 0.52, -134.0), Vector3(-78, 0.52, -134.0)], "walk", "citizen_02", s, Vector3.INF); s += 1
	K.person(root, [Vector3(-80, 0.52, -135.5), Vector3(-144, 0.52, -135.5)], "walk", "citizen_07", s, Vector3.INF); s += 1
	K.person(root, [Vector3(-120, 0.52, -136.0)], "look_around", "citizen_05", s, Vector3(-120, 0, -145)); s += 1
	K.person(root, [Vector3(-104, 0.52, -136.2)], "talk", "citizen_03", s, Vector3(-103, 0, -136.2)); s += 1
	K.person(root, [Vector3(-103, 0.52, -136.2)], "talk", "citizen_08", s, Vector3(-104, 0, -136.2)); s += 1
	K.person(root, [Vector3(-112, 0.17, -99.0)], "point", "citizen_04", s, Vector3(ax, 18, az)); s += 1
	K.person(root, [Vector3(-110, 0.17, -100.0)], "clap", "citizen_01", s, Vector3(ax, 18, az)); s += 1
	K.person(root, [Vector3(-130, 0.17, -96), Vector3(-94, 0.17, -96)], "walk", "business_01", s, Vector3.INF); s += 1
	K.person(root, [Vector3(-124.5, 1.2, -110)], "talk", "citizen_06", s, Vector3(-115, 1, -110)); s += 1
	_mark("grand_arch")
	_mark("heritage_hall")
	_mark("waterfront")

# =====================================================================================
# PHOTO 6  grok_1789481886855.jpg — Landly College among modern glass towers.
# Two glass towers west of the college (-138,-52) and (-138,-28), campus walk + students.
# =====================================================================================
func build_college_towers() -> void:
	var root := Node3D.new()
	root.name = "CollegeTowers"
	add_child(root)
	var specs := [[Vector3(-138, 0, -52), Vector2(14, 14), 46.0, Color(0.45, 0.68, 0.85)], [Vector3(-138, 0, -27), Vector2(12, 14), 62.0, Color(0.5, 0.75, 0.88)]]
	var white := K.mat(Color(0.95, 0.95, 0.95), 0.5)
	for t in specs:
		var p: Vector3 = t[0]
		var sz: Vector2 = t[1]
		var hgt: float = t[2]
		K.box(root, p + Vector3(0, hgt * 0.5, 0), Vector3(sz.x, hgt, sz.y), K.mat(t[3], 0.08, 0.6, Color(1.0, 0.85, 0.55), 0.5, true), true)
		for fl in range(4, int(hgt), 4):
			K.box(root, p + Vector3(0, fl, 0), Vector3(sz.x + 0.3, 0.35, sz.y + 0.3), white)
		K.box(root, p + Vector3(0, hgt + 0.6, 0), Vector3(sz.x - 2, 1.2, sz.y - 2), white)
		K.box(root, p + Vector3(0, hgt + 1.25, 0), Vector3(sz.x - 1.8, 0.1, sz.y - 1.8), K.neon(Color(0.5, 0.85, 1.0), 1.5))
	K.text_sign(root, Vector3(-130.9, 40.0, -27), "LANDLY COLLEGE  •  SCIENCE TOWER", Color(0.85, 0.95, 1.0), 1.6, 90.0, 1.8, false)
	# campus walk between the towers and the college with students
	K.box(root, Vector3(-127, 0.12, -40), Vector3(8, 0.1, 44), K.mat(Color(0.78, 0.76, 0.72), 0.9))
	for z in [-58.0, -46.0, -34.0, -22.0]:
		K.palm(root, Vector3(-124, 0.17, z), 7.0)
		K.lamp(root, Vector3(-130, 0.17, z + 6), 5.0, Color(0.85, 0.92, 1.0))
	var s := 1400
	for i in 6:
		var z0 := -60.0 + i * 3.0
		var path := [Vector3(-126.5 + (i % 2), 0.17, z0), Vector3(-126.5 + (i % 2), 0.17, z0 + 38.0)] if i % 2 == 0 else [Vector3(-127.5, 0.17, z0 + 38.0), Vector3(-127.5, 0.17, z0)]
		K.person(root, path, "walk", "citizen_%02d" % ((i % 8) + 1), s, Vector3.INF); s += 1
	K.person(root, [Vector3(-125.5, 0.17, -40.0)], "talk", "citizen_04", s, Vector3(-125.5, 0, -39)); s += 1
	K.person(root, [Vector3(-125.5, 0.17, -39.0)], "talk", "citizen_06", s, Vector3(-125.5, 0, -40)); s += 1
	_mark("college_towers")

# =====================================================================================
# PHOTO 7  IMG-20261212-WA0028.jpg — luxury villas with pools and palms.
# The villas are in the city model (x=-84 yaw 90, x=-118 yaw 270); here they get pool life:
# loungers + umbrellas, sunbathers, pool lights at night, cars in the driveways, garden lamps.
# =====================================================================================
const VILLAS := [[-84.0, 30.0, 90.0], [-84.0, 55.0, 90.0], [-84.0, 80.0, 90.0], [-84.0, 105.0, 90.0], [-84.0, 130.0, 90.0],
	[-118.0, 30.0, 270.0], [-118.0, 55.0, 270.0], [-118.0, 80.0, 270.0], [-118.0, 105.0, 270.0]]

static func villa_point(v: Array, local: Vector3) -> Vector3:
	return Vector3(v[0], 0, v[1]) + Basis(Vector3.UP, deg_to_rad(v[2])) * local

func build_villa_life() -> void:
	var root := Node3D.new()
	root.name = "VillaLife"
	add_child(root)
	var cars := ["emerald_coupe", "executive_sedan", "armored_suv", "convoy_suv"]
	var stripe := [Color(0.95, 0.35, 0.3), Color(0.2, 0.6, 0.9), Color(0.98, 0.8, 0.25)]
	var s := 1500
	for i in VILLAS.size():
		var v: Array = VILLAS[i]
		var yaw: float = v[2]
		# glowing pool light (pool is at local (4.5, -6), 8 x 4)
		var glow := K.box(root, villa_point(v, Vector3(4.5, 0.26, -6)), Vector3(7.4, 0.02, 3.4), K.mat(Color(0.2, 0.7, 0.9, 0.6), 0.05, 0.0, Color(0.3, 0.85, 1.0), 1.2, true))
		glow.rotation_degrees.y = yaw
		# two loungers + umbrella beside the pool
		for k in 2:
			var lp := villa_point(v, Vector3(2.5 + k * 3.0, 0.3, -9.4))
			var l := K.box(root, lp, Vector3(0.8, 0.12, 2.0), K.mat(Color(0.97, 0.97, 0.95), 0.6))
			l.rotation_degrees.y = yaw + 90.0
		var up := villa_point(v, Vector3(4.0, 0.1, -9.4))
		K.cyl(root, up, 0.04, 2.3, K.mat(Color(0.9, 0.9, 0.9), 0.4), false, -1.0, 4)
		K.cyl(root, up + Vector3(0, 2.0, 0), 0.0, 0.45, K.mat(stripe[i % 3], 0.9), false, 1.4, 10)
		# sunbather / family on the lawn
		K.person(root, [villa_point(v, Vector3(2.5, 0.2, -9.4))], "sit", "citizen_%02d" % ((i % 8) + 1), s, villa_point(v, Vector3(4.5, 0, -6))); s += 1
		if i % 2 == 0:
			K.person(root, [villa_point(v, Vector3(-6, 0.1, -5)), villa_point(v, Vector3(-6, 0.1, 6))], "walk", "citizen_%02d" % (((i + 3) % 8) + 1), s, Vector3.INF); s += 1
		# car in the driveway (street side = local +z)
		var packed := K._scene("res://assets/world/landly_city/models/ella_fleet/%s.glb" % cars[i % cars.size()])
		if packed != null and i % 3 != 2:
			var car := packed.instantiate() as Node3D
			car.position = villa_point(v, Vector3(-7.0, 0.1, 7.5))
			car.rotation_degrees.y = yaw
			root.add_child(car)
		# garden lamps at the gate, palms
		for gx in [-9.5, 9.5]:
			K.lamp(root, villa_point(v, Vector3(gx, 0.1, 10.2)), 3.2, Color(1.0, 0.85, 0.6))
		K.palm(root, villa_point(v, Vector3(9.0, 0.1, -9.5)), 7.5)
	_mark("villas")

# =====================================================================================
# PHOTO 8  IMG-20261212-WA0031.jpg — neon LANDLY AUTO supercar showroom (night).
# Walk-in showroom at (110,-134): glass front facing north, supercars on glowing turntables.
# =====================================================================================
func build_landly_auto() -> void:
	var root := Node3D.new()
	root.name = "LandlyAuto"
	root.position = Vector3(110, 0, -134)
	add_child(root)
	var dark := K.mat(Color(0.08, 0.08, 0.1), 0.3, 0.4)
	var pink := Color(1.0, 0.25, 0.75)
	var cyan := Color(0.25, 0.9, 1.0)
	var W := 28.0
	var D := 18.0
	var H := 8.0
	# floor (glossy), back + side walls (solid), roof, glass front (walk-in doorway in the middle)
	K.box(root, Vector3(0, 0.12, 0), Vector3(W, 0.1, D), K.mat(Color(0.12, 0.12, 0.15), 0.08, 0.5))
	K.box(root, Vector3(0, H * 0.5, -D * 0.5), Vector3(W, H, 0.4), dark, true)
	K.box(root, Vector3(-W * 0.5, H * 0.5, 0), Vector3(0.4, H, D), dark, true)
	K.box(root, Vector3(W * 0.5, H * 0.5, 0), Vector3(0.4, H, D), dark, true)
	K.box(root, Vector3(0, H, 0), Vector3(W + 0.6, 0.5, D + 0.6), dark, true)
	for side in [-1.0, 1.0]:
		K.box(root, Vector3(side * (W * 0.25 + 1.5), H * 0.5, D * 0.5), Vector3(W * 0.5 - 3.0, H, 0.1), K.glass(Color(0.35, 0.3, 0.5, 0.35)))
		K._collider(root, Vector3(side * (W * 0.25 + 1.5), H * 0.5, D * 0.5), Vector3(W * 0.5 - 3.0, H, 0.3))
	# neon outline + big sign
	K.box(root, Vector3(0, H + 0.3, D * 0.5 + 0.35), Vector3(W + 0.6, 0.15, 0.15), K.neon(pink, 3.0))
	K.box(root, Vector3(0, 0.25, D * 0.5 + 0.35), Vector3(W + 0.6, 0.12, 0.12), K.neon(cyan, 3.0))
	for side in [-1.0, 1.0]:
		K.box(root, Vector3(side * (W * 0.5 + 0.3), H * 0.5, D * 0.5 + 0.35), Vector3(0.15, H, 0.15), K.neon(pink, 3.0))
	K.text_sign(root, Vector3(0, H + 2.0, D * 0.5 + 0.2), "LANDLY AUTO", pink, 3.4, 0.0, 4.0, false)
	K.text_sign(root, Vector3(0, H - 1.0, D * 0.5 + 0.25), "SUPERCARS  •  EXOTICS  •  RENTALS", cyan, 0.9, 0.0, 3.0, false)
	# ceiling neon strips + lights inside
	for x in [-9.0, 0.0, 9.0]:
		K.box(root, Vector3(x, H - 0.3, 0), Vector3(0.2, 0.08, D - 2), K.neon(pink if x == 0.0 else cyan, 2.5))
	for lp in [Vector3(-8, 6, 0), Vector3(8, 6, 0)]:
		var l := OmniLight3D.new()
		l.position = lp
		l.omni_range = 16.0
		l.light_energy = 1.2
		l.light_color = Color(1.0, 0.75, 0.95)
		root.add_child(l)
	# roof access (owner 23 Dec: rooftops for snipers): service lift in the back corner + parapet
	var alift := BQLift.new()
	alift.name = "LandlyAutoLift"
	alift.stops = [[root.position + Vector3(-W * 0.5 + 2.0, 0.17, -D * 0.5 + 2.6), "SHOWROOM"], [root.position + Vector3(-W * 0.5 + 4.0, H + 0.3, -D * 0.5 + 3.0), "ROOF"]]
	root.add_child(alift)
	K.box(root, Vector3(-W * 0.5 + 2.0, H * 0.5, -D * 0.5 + 1.0), Vector3(2.4, H, 1.6), K.mat(Color(0.2, 0.2, 0.24), 0.3, 0.6), true)
	K.box(root, Vector3(-W * 0.5 + 2.0, 2.6, -D * 0.5 + 1.82), Vector3(1.4, 0.2, 0.05), K.neon(Color(0.3, 1.0, 0.5), 2.5))
	K.box(root, Vector3(-W * 0.5 + 2.0, H + 1.5, -D * 0.5 + 1.0), Vector3(2.6, 2.6, 2.0), dark, true)
	for pz in [-1.0, 1.0]:
		K.box(root, Vector3(0, H + 0.75, pz * (D * 0.5 + 0.15)), Vector3(W + 0.6, 1.0, 0.3), dark, true)
		K.box(root, Vector3(pz * (W * 0.5 + 0.15), H + 0.75, 0), Vector3(0.3, 1.0, D + 0.6), dark, true)
	# supercars on glowing turntables (they slowly rotate)
	var showcase := [["emerald_coupe", Vector3(-8.5, 0.2, -2.5)], ["executive_sedan", Vector3(0, 0.2, -4)], ["emerald_coupe", Vector3(8.5, 0.2, -2.5)], ["armored_suv", Vector3(0, 0.2, 3.5)]]
	turntables.clear()
	for c in showcase:
		var tt := Node3D.new()
		tt.position = c[1]
		root.add_child(tt)
		K.cyl(tt, Vector3(0, -0.08, 0), 3.0, 0.12, K.mat(Color(0.15, 0.15, 0.18), 0.1, 0.7), false, -1.0, 24)
		K.cyl(tt, Vector3(0, -0.1, 0), 3.15, 0.08, K.neon(cyan if turntables.size() % 2 == 0 else pink, 2.5), false, -1.0, 24)
		var packed := K._scene("res://assets/world/landly_city/models/ella_fleet/%s.glb" % c[0])
		if packed != null:
			tt.add_child(packed.instantiate())
		turntables.append(tt)
	# forecourt: two cars on display, spotlights
	for side in [-1.0, 1.0]:
		var packed := K._scene("res://assets/world/landly_city/models/ella_fleet/emerald_coupe.glb")
		if packed != null:
			var car := packed.instantiate() as Node3D
			car.position = Vector3(side * 8.0, 0.12, D * 0.5 + 5.0)
			car.rotation_degrees.y = 35.0 * side
			root.add_child(car)
		K.box(root, Vector3(side * 8.0, 0.13, D * 0.5 + 5.0), Vector3(5.5, 0.02, 3.2), K.neon(pink, 1.2))
	# salespeople + customers
	var s := 1600
	K.person(root, [Vector3(-5.5, 0.17, -0.5)], "talk", "business_01", s, Vector3(-7, 0, -1.5)); s += 1
	K.person(root, [Vector3(-6.8, 0.17, 0.6)], "point", "citizen_03", s, Vector3(-8.5, 0, -2.5)); s += 1
	K.person(root, [Vector3(3.5, 0.17, 0.5)], "look_around", "citizen_07", s, Vector3(0, 0, 3.5)); s += 1
	K.person(root, [Vector3(10.5, 0.17, 2.0)], "talk", "citizen_05", s, Vector3(9.5, 0, 2.8)); s += 1
	K.person(root, [Vector3(9.5, 0.17, 2.8)], "talk", "citizen_02", s, Vector3(10.5, 0, 2.0)); s += 1
	K.person(root, [Vector3(-12, 0.17, D * 0.5 + 3.0), Vector3(12, 0.17, D * 0.5 + 3.0)], "walk", "citizen_08", s, Vector3.INF); s += 1
	_mark("landly_auto")

# =====================================================================================
# PHOTO 1 (background)  grok_1789481912498.jpg — airport with helicopters.
# Landly Airfield north-east: runway x 72…148, z 128…140; heliport pads H1 (92,122), H2 (112,122);
# hangar, control tower. Helicopters and the BQ jet fly on the shared clock (same for every player).
# =====================================================================================
const RUNWAY_Z := 134.0
const HELI_CYCLE := 120.0
const JET_CYCLE := 160.0

func build_airfield() -> void:
	var root := Node3D.new()
	root.name = "LandlyAirfield"
	add_child(root)
	var asphalt := K.mat(Color(0.17, 0.18, 0.2), 0.9)
	var white := K.mat(Color(0.95, 0.95, 0.95), 0.6)
	K.box(root, Vector3(110, 0.11, RUNWAY_Z), Vector3(78, 0.06, 12), asphalt)
	for x in range(76, 146, 8):
		K.box(root, Vector3(x, 0.15, RUNWAY_Z), Vector3(4, 0.02, 0.35), white)
	for side in [-1.0, 1.0]:
		K.box(root, Vector3(110, 0.15, RUNWAY_Z + side * 5.6), Vector3(78, 0.02, 0.2), white)
		for x in range(72, 150, 6):
			K.box(root, Vector3(x, 0.2, RUNWAY_Z + side * 6.3), Vector3(0.3, 0.12, 0.3), K.neon(Color(0.3, 0.6, 1.0) if side > 0 else Color(1.0, 0.85, 0.4), 2.5))
	K.text_sign(root, Vector3(110, 0.16, RUNWAY_Z), "LANDLY", Color(1, 1, 1), 3.0, 0.0, 0.0, false).rotation_degrees.x = -90.0
	# heliport pads
	for pad in [Vector3(92, 0, 122), Vector3(112, 0, 122)]:
		K.cyl(root, pad + Vector3(0, 0.1, 0), 4.2, 0.1, K.mat(Color(0.25, 0.27, 0.3), 0.8), false, -1.0, 24)
		K.cyl(root, pad + Vector3(0, 0.16, 0), 3.6, 0.02, K.mat(Color(1.0, 0.8, 0.2), 0.6), false, -1.0, 24)
		K.cyl(root, pad + Vector3(0, 0.17, 0), 3.3, 0.02, K.mat(Color(0.25, 0.27, 0.3), 0.8), false, -1.0, 24)
		var h := K.text_sign(root, pad + Vector3(0, 0.2, 0), "H", Color(1, 1, 1), 5.0, 0.0, 0.5, false)
		h.rotation_degrees.x = -90.0
		for k in 8:
			var a := TAU * k / 8.0
			K.box(root, pad + Vector3(cos(a) * 4.3, 0.2, sin(a) * 4.3), Vector3(0.25, 0.12, 0.25), K.neon(Color(0.3, 1.0, 0.5), 2.5))
	# hangar + control tower
	_hangar_interior(root, K.mat(Color(0.85, 0.87, 0.9), 0.5, 0.3))
	K.text_sign(root, Vector3(139, 5.6, 126.1), "BQ AIR", Color(0.2, 0.55, 0.95), 1.6, 0.0, 1.0, false)
	K.cyl(root, Vector3(76, 0.1, 122), 1.6, 14.0, white, true, 1.3, 12)
	K.cyl(root, Vector3(76, 14.0, 122), 3.0, 3.0, K.glass(Color(0.3, 0.6, 0.8, 0.6)), false, 3.4, 12)
	K.cyl(root, Vector3(76, 17.0, 122), 3.5, 0.5, white, false, -1.0, 12)
	K.sphere(root, Vector3(76, 18.2, 122), 0.4, K.neon(Color(1.0, 0.2, 0.2), 3.0), 8)
	# ground crew
	var s := 1700
	K.person(root, [Vector3(96.5, 0.17, 122)], "point", "police_01", s, Vector3(92, 0, 122)); s += 1
	K.person(root, [Vector3(134, 0.17, 127.5)], "radio", "citizen_06", s, Vector3(140, 0, RUNWAY_Z)); s += 1
	K.person(root, [Vector3(80, 0.17, 125), Vector3(130, 0.17, 125)], "walk", "citizen_02", s, Vector3.INF); s += 1
	# helicopters
	var heli_scene := K._scene("res://assets/world/landly_city/models/vehicles/bq_helicopter.glb")
	for i in 2:
		var hn := Node3D.new()
		hn.name = "Helicopter_%d" % i
		root.add_child(hn)
		if heli_scene != null:
			hn.add_child(heli_scene.instantiate())
		var rotor := K.cyl(hn, Vector3(0, 3.1, 0), 5.0, 0.04, K.mat(Color(0.1, 0.1, 0.1, 0.35), 0.5), false, -1.0, 20)
		rotor.name = "RotorBlur"
		helicopters.append({"node": hn, "rotor": rotor, "pad": Vector3(92, 0.2, 122) if i == 0 else Vector3(112, 0.2, 122), "phase": i * HELI_CYCLE * 0.5})
	# BQ private jet
	var jet_scene := K._scene("res://assets/world/landly_city/models/ella_fleet/private_jet.glb")
	jet = Node3D.new()
	jet.name = "BQJet"
	root.add_child(jet)
	if jet_scene != null:
		jet.add_child(jet_scene.instantiate())
	_update_air()
	_mark("airfield")
	_mark("heliport")

## Helicopter: on the pad, lift off, circle the city at 45 m, come back and land. Same for every player.
static func heli_state(t: float, pad: Vector3, phase: float) -> Array:
	var c := fmod(t + phase, HELI_CYCLE)
	var center := Vector3(0, 45, 20)
	var r := 85.0
	var start_a := atan2(pad.z - center.z, pad.x - center.x)
	var circle_pt := func(a: float) -> Vector3: return center + Vector3(cos(a) * r, 0, sin(a) * r)
	if c < 15.0:
		return [pad, 0.0, c > 10.0]
	if c < 25.0:
		var k := (c - 15.0) / 10.0
		var top: Vector3 = circle_pt.call(start_a)
		var lift := pad + Vector3(0, 12.0, 0)
		if k <= 0.3:
			return [pad + Vector3(0, k / 0.3 * 12.0, 0), -start_a, true]
		return [lift.lerp(top, smoothstep(0.0, 1.0, (k - 0.3) / 0.7)), -start_a, true]
	if c < 100.0:
		var a := start_a + TAU * (c - 25.0) / 75.0
		return [circle_pt.call(a), -a - PI * 0.5, true]
	var k2 := (c - 100.0) / 20.0
	var top2: Vector3 = circle_pt.call(start_a)
	return [top2.lerp(pad, smoothstep(0.0, 1.0, k2)), -start_a, k2 < 0.95]

## Jet: parked east end → takeoff west → climb out → wide loop south of the city → approach
## from the east → land → roll out → taxi back. Model faces +z, so yaw = atan2(dir.x, dir.z).
static func jet_state(t: float) -> Array:
	var c := fmod(t, JET_CYCLE)
	var west := -PI * 0.5
	if c < 25.0:
		return [Vector3(144, 0.2, RUNWAY_Z), west]
	if c < 37.0:                                  # takeoff roll + rotate
		var k := (c - 25.0) / 12.0
		return [Vector3(lerpf(144.0, 60.0, k * k), 0.2 + maxf(0.0, (k - 0.55) / 0.45) * 22.0, RUNWAY_Z), west]
	if c < 60.0:                                  # climb out west
		var k := (c - 37.0) / 23.0
		return [Vector3(lerpf(60.0, -260.0, k), lerpf(22.0, 90.0, k), RUNWAY_Z), west]
	if c < 100.0:                                 # wide loop south, back to the east
		var a := PI + PI * (c - 60.0) / 40.0
		var p := Vector3(-20.0 + 240.0 * cos(a), 90.0, RUNWAY_Z + 400.0 * sin(a))
		var d := Vector3(-240.0 * sin(a), 0, 400.0 * cos(a))
		return [p, atan2(d.x, d.z)]
	if c < 118.0:                                 # final approach from the east
		var k := (c - 100.0) / 18.0
		return [Vector3(lerpf(220.0, 146.0, k), lerpf(90.0, 0.2, k), RUNWAY_Z), west]
	if c < 130.0:                                 # roll out
		var k := (c - 118.0) / 12.0
		return [Vector3(lerpf(146.0, 80.0, 1.0 - (1.0 - k) * (1.0 - k)), 0.2, RUNWAY_Z), west]
	var k3 := (c - 130.0) / 30.0                  # taxi back to the stand
	return [Vector3(lerpf(80.0, 144.0, k3), 0.2, RUNWAY_Z), PI * 0.5 if k3 < 0.97 else west]

func _update_air() -> void:
	var t := shared_time()
	for h in helicopters:
		var st := heli_state(t, h["pad"], float(h["phase"]))
		var n: Node3D = h["node"]
		n.position = st[0]
		n.rotation.y = float(st[1])
		(h["rotor"] as Node3D).visible = bool(st[2])
	if jet != null:
		var js := jet_state(t)
		jet.position = js[0]
		jet.rotation.y = float(js[1])

func _update_boats() -> void:
	var t := shared_time()
	for b in boats:
		var span: float = float(b["x1"]) - float(b["x0"])
		var d := fmod(t * float(b["speed"]) + float(b["phase"]), span * 2.0)
		var forward := d < span
		var xx: float = float(b["x0"]) + (d if forward else span * 2.0 - d)
		var n: Node3D = b["node"]
		n.position = Vector3(xx, 0.1 + sin(t * 1.3 + float(b["phase"])) * 0.05, float(b["z"]))
		n.rotation.y = PI * 0.5 if forward else -PI * 0.5
		n.rotation.z = sin(t * 0.9 + float(b["phase"])) * 0.03

# =====================================================================================
func _process(delta: float) -> void:
	if train != null:
		train.position.x = train_x_at(shared_time())
	_update_riders()
	_update_boats()
	_update_air()
	for tt in turntables:
		tt.rotation.y += delta * 0.25
	_cull_t += delta
	if _cull_t > 0.5:
		_cull_t = 0.0
		_cull_people()

func _cull_people() -> void:
	if player == null or not is_instance_valid(player):
		return
	var pp := player.global_position
	for n in get_tree().get_nodes_in_group("bq_live_people"):
		var p := n as Node3D
		var near := p.global_position.distance_squared_to(pp) < LIVE_CULL * LIVE_CULL
		if p.visible != near:
			p.visible = near
			p.set_physics_process(near)
	for r in riders:
		var b: Node3D = r["node"]
		b.visible = b.global_position.distance_squared_to(pp) < LIVE_CULL * LIVE_CULL


## sloped walk-on collider from a (low) to b (high); width across
static func _ramp(parent: Node3D, a: Vector3, b: Vector3, width: float) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	var d := b - a
	var flat := Vector2(d.x, d.z).length()
	sh.size = Vector3(width, 0.24, d.length())
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	var yaw := atan2(d.x, d.z)
	var pitch := -atan2(d.y, flat)
	body.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), (a + b) * 0.5 - Vector3(0, 0.12, 0))

## HERITAGE HALL (owner 23 Dec: no painted buildings): hollow museum hall on its plinth - doors on the plaza side
## (north, with a ramp) and between the colonnade (east), exhibits, paintings, benches, and a lift to the roof
## terrace around the dome (sniper parapet).
func _heritage_interior(root: Node3D, hx: float, hz: float, stone: Material, stone_dark: Material, gold: Material) -> void:
	var y0 := 1.2
	var top := 11.2
	var hw := 8.0
	var hd := 11.0
	var wh := top - y0
	# west + south walls full; east + north walls with a 3.6 x 5 m doorway
	K.box(root, Vector3(hx - hw + 0.25, y0 + wh * 0.5, hz), Vector3(0.5, wh, hd * 2.0), stone, true)
	K.box(root, Vector3(hx, y0 + wh * 0.5, hz - hd + 0.25), Vector3(hw * 2.0, wh, 0.5), stone, true)
	for sd in [-1.0, 1.0]:
		K.box(root, Vector3(hx + hw - 0.25, y0 + wh * 0.5, hz + sd * (1.8 + (hd - 1.8) * 0.5)), Vector3(0.5, wh, hd - 1.8), stone, true)
		K.box(root, Vector3(hx + sd * (1.8 + (hw - 1.8) * 0.5), y0 + wh * 0.5, hz + hd - 0.25), Vector3(hw - 1.8, wh, 0.5), stone, true)
	K.box(root, Vector3(hx + hw - 0.25, y0 + 5.0 + (wh - 5.0) * 0.5, hz), Vector3(0.5, wh - 5.0, 3.6), stone, true)
	K.box(root, Vector3(hx, y0 + 5.0 + (wh - 5.0) * 0.5, hz + hd - 0.25), Vector3(3.6, wh - 5.0, 0.5), stone, true)
	K.box(root, Vector3(hx, top - 0.25, hz), Vector3(hw * 2.0, 0.5, hd * 2.0), stone, true)
	K.box(root, Vector3(hx, y0 + 5.2, hz + hd + 0.06), Vector3(4.0, 0.25, 0.1), K.neon(Color(1.0, 0.8, 0.5), 1.5))
	K.text_sign(root, Vector3(hx, y0 + 6.4, hz + hd + 0.08), "HERITAGE HALL  •  MUSEUM", Color(0.35, 0.25, 0.12), 0.8, 0.0, 0.0, false)
	# plaza ramp up to the north door
	for st in 4:
		K.box(root, Vector3(hx, 0.15 * (st + 1), hz + 16.0 - st * 0.75 - 0.375), Vector3(4.4, 0.3 * (st + 1), 0.75), stone_dark)
	_ramp(root, Vector3(hx, 0.0, hz + 16.0), Vector3(hx, y0, hz + 13.0), 4.4)
	# interior: marble floor, exhibits, paintings, benches, chandelier
	K.box(root, Vector3(hx, y0 + 0.03, hz), Vector3(hw * 2.0 - 1.0, 0.06, hd * 2.0 - 1.0), K.mat(Color(0.93, 0.9, 0.84), 0.25, 0.1))
	var bronze := K.mat(Color(0.55, 0.38, 0.2), 0.4, 0.7)
	for e in [Vector3(-3.5, 0, -6), Vector3(3.5, 0, -6), Vector3(-3.5, 0, 5), Vector3(3.5, 0, 5)]:
		K.box(root, Vector3(hx + e.x, y0 + 0.5, hz + e.z), Vector3(1.4, 1.0, 1.4), stone_dark, true)
		K.cyl(root, Vector3(hx + e.x, y0 + 1.0, hz + e.z), 0.28, 1.3, bronze, false, 0.2, 10)
		K.sphere(root, Vector3(hx + e.x, y0 + 2.55, hz + e.z), 0.3, bronze, 8)
	K.box(root, Vector3(hx, y0 + 0.6, hz - 0.5), Vector3(2.4, 1.2, 4.0), K.glass(Color(0.6, 0.8, 0.9, 0.35)), true)
	K.box(root, Vector3(hx, y0 + 0.9, hz - 0.5), Vector3(1.2, 0.3, 2.6), gold)
	var frames := [Color(0.85, 0.45, 0.25), Color(0.25, 0.5, 0.8), Color(0.35, 0.65, 0.35), Color(0.8, 0.7, 0.3)]
	for k in 4:
		var pz := hz - 8.0 + k * 4.5
		K.box(root, Vector3(hx - hw + 0.55, y0 + 3.2, pz), Vector3(0.08, 2.0, 2.8), gold)
		K.box(root, Vector3(hx - hw + 0.6, y0 + 3.2, pz), Vector3(0.05, 1.7, 2.5), K.mat(frames[k], 0.8, 0.0, frames[k], 0.35, false))
	for bz in [-2.5, 2.5]:
		K.box(root, Vector3(hx + 4.5, y0 + 0.45, hz + bz), Vector3(0.7, 0.12, 2.6), K.mat(Color(0.35, 0.22, 0.12), 0.6), true)
	K.sphere(root, Vector3(hx, top - 1.6, hz), 0.7, K.neon(Color(1.0, 0.85, 0.6), 1.8), 10)
	var l := OmniLight3D.new()
	l.position = Vector3(hx, top - 2.5, hz)
	l.omni_range = 16.0
	l.light_energy = 1.2
	l.light_color = Color(1.0, 0.88, 0.7)
	root.add_child(l)
	# lift (south-west corner) to the roof terrace + parapet + lift hut
	K.box(root, Vector3(hx - hw + 1.8, y0 + wh * 0.5, hz - hd + 1.6), Vector3(2.4, wh, 2.2), K.mat(Color(0.3, 0.32, 0.35), 0.3, 0.7), true)
	K.box(root, Vector3(hx - hw + 1.8, y0 + 2.6, hz - hd + 2.75), Vector3(1.4, 0.2, 0.05), K.neon(Color(0.3, 1.0, 0.5), 2.5))
	K.box(root, Vector3(hx - hw + 1.8, top + 1.3, hz - hd + 1.6), Vector3(2.6, 2.6, 2.4), stone, true)
	for sd in [-1.0, 1.0]:
		K.box(root, Vector3(hx, top + 0.5, hz + sd * (hd - 0.15)), Vector3(hw * 2.0, 1.0, 0.3), stone_dark, true)
		K.box(root, Vector3(hx + sd * (hw - 0.15), top + 0.5, hz), Vector3(0.3, 1.0, hd * 2.0), stone_dark, true)
	var lift := BQLift.new()
	lift.name = "HeritageLift"
	lift.stops = [[Vector3(hx - hw + 1.8, y0 + 0.05, hz - hd + 3.8), "HALL"], [Vector3(hx - hw + 4.2, top + 0.05, hz - hd + 2.0), "ROOF"]]
	root.add_child(lift)

## BQ AIR HANGAR (airfield): open-front walk-in hangar with a light aircraft, workbench, drums, and a service
## lift to the roof (parapet, overlooks the runway).
func _hangar_interior(root: Node3D, metal: Material) -> void:
	var c := Vector3(139, 0, 122)
	var hw := 7.0
	var hd := 4.0
	var h := 7.0
	K.box(root, c + Vector3(0, h * 0.5, -hd + 0.15), Vector3(hw * 2.0, h, 0.3), metal, true)
	for sd in [-1.0, 1.0]:
		K.box(root, c + Vector3(sd * (hw - 0.15), h * 0.5, 0), Vector3(0.3, h, hd * 2.0), metal, true)
		K.box(root, c + Vector3(sd * (hw - 1.0), h * 0.5, hd - 0.15), Vector3(2.0, h, 0.3), metal, true)
	K.box(root, c + Vector3(0, 5.5 + (h - 5.5) * 0.5, hd - 0.15), Vector3(10.0, h - 5.5, 0.3), metal, true)
	K.box(root, c + Vector3(0, h - 0.15, 0), Vector3(hw * 2.0, 0.3, hd * 2.0), metal, true)
	K.box(root, c + Vector3(0, 0.13, 0), Vector3(hw * 2.0 - 0.6, 0.04, hd * 2.0 - 0.6), K.mat(Color(0.35, 0.37, 0.4), 0.6))
	for x in [-4.0, 0.0, 4.0]:
		K.box(root, c + Vector3(x, h - 0.4, 0), Vector3(0.2, 0.06, hd * 2.0 - 1.0), K.neon(Color(0.9, 0.95, 1.0), 2.0))
	# light aircraft
	var white := K.mat(Color(0.95, 0.95, 0.97), 0.4, 0.2)
	var blue := K.mat(Color(0.2, 0.5, 0.95), 0.4, 0.3)
	var fus := K.cyl(root, c + Vector3(0, 1.2, -2.6), 0.55, 5.2, white, false, 0.3, 12)
	fus.rotation_degrees.x = 90.0
	K.box(root, c + Vector3(0, 1.35, 0.2), Vector3(8.0, 0.12, 1.2), white)
	K.box(root, c + Vector3(0, 1.25, 0.2), Vector3(8.0, 0.04, 1.25), blue)
	K._collider(root, c + Vector3(0, 1.0, 0), Vector3(1.4, 2.0, 5.4))
	# workbench + drums
	K.box(root, c + Vector3(-5.6, 0.5, -2.8), Vector3(2.4, 1.0, 1.0), K.mat(Color(0.45, 0.3, 0.15), 0.7), true)
	K.box(root, c + Vector3(-5.6, 2.0, -3.75), Vector3(2.4, 1.6, 0.08), K.mat(Color(0.25, 0.25, 0.28), 0.6, 0.5))
	for k in 3:
		K.cyl(root, c + Vector3(2.8 + k * 0.9, 0.1, -3.3), 0.38, 1.0, K.mat([Color(0.85, 0.2, 0.15), Color(0.2, 0.5, 0.9), Color(0.95, 0.75, 0.2)][k], 0.5, 0.4), true, -1.0, 10)
	var l := OmniLight3D.new()
	l.position = c + Vector3(0, 5.5, 0)
	l.omni_range = 12.0
	l.light_energy = 1.0
	root.add_child(l)
	# lift to the roof + parapet
	K.box(root, c + Vector3(hw - 1.4, h * 0.5, -hd + 1.0), Vector3(2.0, h, 1.6), K.mat(Color(0.3, 0.32, 0.35), 0.3, 0.7), true)
	K.box(root, c + Vector3(hw - 1.4, 2.6, -hd + 1.82), Vector3(1.2, 0.2, 0.05), K.neon(Color(0.3, 1.0, 0.5), 2.5))
	for sd in [-1.0, 1.0]:
		K.box(root, c + Vector3(0, h + 0.5, sd * (hd - 0.15)), Vector3(hw * 2.0, 1.0, 0.3), metal, true)
		K.box(root, c + Vector3(sd * (hw - 0.15), h + 0.5, 0), Vector3(0.3, 1.0, hd * 2.0), metal, true)
	var lift := BQLift.new()
	lift.name = "HangarLift"
	lift.stops = [[c + Vector3(hw - 1.4, 0.17, -hd + 2.8), "HANGAR"], [c + Vector3(0, h + 0.05, 0), "ROOF"]]
	root.add_child(lift)
