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
func _process(delta: float) -> void:
	if train != null:
		train.position.x = train_x_at(shared_time())
	_update_riders()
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
