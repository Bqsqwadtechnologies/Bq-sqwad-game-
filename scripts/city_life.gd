extends Node
class_name BQCityLife

## Landly City traffic and pedestrians, using the Blender models in
## assets/world/landly_city/models/vehicles and .../people (built by tools/city_builder/build_actors.py).
## Cars follow right-hand lanes on the boulevard, the avenue and the ring road, keep their distance
## from the car ahead and stop for the hero. Citizens walk the sidewalks, stop to idle, and a few
## stand around talking or waving. Everything far from the hero is hidden to save Android GPU time.

const HUMAN_NPC := preload("res://scripts/landly_human_npc.gd")
const VEHICLE_DIR := "res://assets/world/landly_city/models/vehicles/"
const PEOPLE_DIR := "res://assets/world/landly_city/models/people/"
const CITIZEN_COUNT := 8

const CULL_DISTANCE := 90.0
const CAR_GAP := 9.0
const STOP_AHEAD := 9.0

# Lane layout (must match tools/city_builder/build_city.py)
const BLVD_LANES := [3.6, 6.8]      # |z| of boulevard lanes, median is |z| < 2
const AVE_LANES := [3.6, 6.8]       # |x| of avenue lanes (avenue runs z < -8.4)
const RING_X := 64.0
const RING_ZS := -64.0
const RING_ZN := 72.0
const RING_LANE := 2.25
const EDGE := 142.0
const ROAD_Y := 0.0

# [kind, weight]
# 2026 Blender models (tools/city_builder/vehicles_2026.py): EV saloons/crossovers, supercars, luxury SUVs,
# grand coupes, Landly City Police SUVs and Landly General ambulances share the road with the classic cars.
const KINDS := [["sedan", 3], ["hatchback", 2], ["suv", 2], ["taxi", 2], ["van", 1], ["pickup", 1], ["bus", 1],
	["ev_sedan", 4], ["ev_crossover", 4], ["supercar", 2], ["luxury_suv", 2], ["grand_coupe", 2],
	["police_suv", 1], ["ambulance", 1]]
const FIXED_LIVERY := ["taxi", "bus", "police_suv", "ambulance"]
const PAINTS := [
	Color(0.85, 0.86, 0.88), Color(0.06, 0.06, 0.07), Color(0.55, 0.57, 0.6), Color(0.62, 0.07, 0.06),
	Color(0.08, 0.2, 0.42), Color(0.12, 0.3, 0.22), Color(0.75, 0.6, 0.35), Color(0.9, 0.9, 0.92)
]

var population_root: Node3D
var traffic_root: Node3D
var pedestrian_root: Node3D
var routes: Array = []           # each: {points: PackedVector3Array, lengths: PackedFloat32Array, total: float, loop: bool}
var vehicle_pool: Array[Dictionary] = []
var _bucketed := -1
var _route_cars := {}            # route index -> cars on it (spacing checks only look at their own lane)
var pedestrian_pool: Array[Node3D] = []
var player_ref: Node3D
var rng := RandomNumberGenerator.new()
var _scene_cache := {}

func build(parent: Node3D) -> void:
	rng.seed = 2026
	population_root = Node3D.new()
	population_root.name = "LandlyCityPopulation"
	parent.add_child(population_root)
	_build_routes()
	_build_expansion_routes()
	_init_vehicle_pool()
	_init_pedestrian_pool()
	_init_expansion_people()

func _exit_tree() -> void:
	vehicle_pool.clear()
	pedestrian_pool.clear()

# ------------------------------------------------------------------ routes
func _right(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0.0, d.x)

func _add_route(pts: Array, loop: bool) -> void:
	var p := PackedVector3Array(pts)
	var lengths := PackedFloat32Array()
	var total := 0.0
	var n := p.size() if loop else p.size() - 1
	for i in range(n):
		var l := p[i].distance_to(p[(i + 1) % p.size()])
		lengths.append(l)
		total += l
	routes.append({"points": p, "lengths": lengths, "total": total, "loop": loop})

func _offset_loop(corners: Array, off: float) -> Array:
	var out := []
	var n := corners.size()
	for i in range(n):
		var prev: Vector3 = corners[(i - 1 + n) % n]
		var cur: Vector3 = corners[i]
		var nxt: Vector3 = corners[(i + 1) % n]
		var d0 := (cur - prev).normalized()
		var d1 := (nxt - cur).normalized()
		out.append(cur + _right(d0) * off + _right(d1) * off)
	return out

func _build_routes() -> void:
	var y := ROAD_Y
	for lane in BLVD_LANES:
		_add_route([Vector3(-EDGE, y, lane), Vector3(EDGE, y, lane)], false)        # eastbound
		_add_route([Vector3(EDGE, y, -lane), Vector3(-EDGE, y, -lane)], false)      # westbound
	for lane in AVE_LANES:
		_add_route([Vector3(-lane, y, -EDGE), Vector3(-lane, y, -lane - 6.0), Vector3(-lane - 6.0, y, -lane), Vector3(-EDGE, y, -lane)], false)   # north then right turn west
	# east then left turn south on the avenue
	_add_route([Vector3(-EDGE, y, BLVD_LANES[0]), Vector3(-6.0, y, BLVD_LANES[0]), Vector3(AVE_LANES[0], y, -6.0), Vector3(AVE_LANES[0], y, -EDGE)], false)
	var ring := [Vector3(RING_X, y, RING_ZS), Vector3(RING_X, y, RING_ZN), Vector3(-RING_X, y, RING_ZN), Vector3(-RING_X, y, RING_ZS)]
	_add_route(_offset_loop(ring, RING_LANE), true)
	ring.reverse()
	_add_route(_offset_loop(ring, RING_LANE), true)

# ------------------------------------------------------------------ Dec 2026 expansion (photo batch 2)
## Roads of tools/city_builder/build_expansion.py (EROADS): ring road, boulevard east/west, avenue south,
## Transit Street, Financial Street and Airport Road. Appended after the core routes so their indices stay put.
const EXP_RING := 157.0
const EXP_SOUTH_ST := -205.0
const EXP_CROSS_X := 215.0

func _add_route_n(pts: Array, loop: bool, cars: int) -> void:
	_add_route(pts, loop)
	routes[routes.size() - 1]["cars"] = cars

func _build_expansion_routes() -> void:
	var y := ROAD_Y
	for lane in BLVD_LANES:
		_add_route_n([Vector3(150, y, lane), Vector3(268, y, lane)], false, 2)        # boulevard east (Financial District)
		_add_route_n([Vector3(268, y, -lane), Vector3(150, y, -lane)], false, 2)
		_add_route_n([Vector3(-238, y, lane), Vector3(-150, y, lane)], false, 1)      # boulevard west (beach)
		_add_route_n([Vector3(-150, y, -lane), Vector3(-238, y, -lane)], false, 1)
		_add_route_n([Vector3(-lane, y, -268), Vector3(-lane, y, -150)], false, 2)    # avenue south (Transit Square)
		_add_route_n([Vector3(lane, y, -150), Vector3(lane, y, -268)], false, 2)
	_add_route_n([Vector3(-58, y, EXP_SOUTH_ST + 2.5), Vector3(268, y, EXP_SOUTH_ST + 2.5)], false, 4)   # Transit Street / Landly Avenue
	_add_route_n([Vector3(268, y, EXP_SOUTH_ST - 2.5), Vector3(-58, y, EXP_SOUTH_ST - 2.5)], false, 4)
	_add_route_n([Vector3(EXP_CROSS_X - 2.2, y, -200), Vector3(EXP_CROSS_X - 2.2, y, 138)], false, 3)   # Financial Street
	_add_route_n([Vector3(EXP_CROSS_X + 2.2, y, 138), Vector3(EXP_CROSS_X + 2.2, y, -200)], false, 3)
	_add_route_n([Vector3(-2.2, y, 165), Vector3(-2.2, y, 268)], false, 1)        # Airport Road
	_add_route_n([Vector3(2.2, y, 268), Vector3(2.2, y, 165)], false, 1)
	var ring := [Vector3(EXP_RING, y, -EXP_RING), Vector3(EXP_RING, y, EXP_RING), Vector3(-EXP_RING, y, EXP_RING), Vector3(-EXP_RING, y, -EXP_RING)]
	_add_route_n(_offset_loop(ring, 2.5), true, 6)
	ring.reverse()
	_add_route_n(_offset_loop(ring, 2.5), true, 6)

func _init_expansion_people() -> void:
	var y := 0.08
	var idx := pedestrian_pool.size() + 100
	var walks := [
		# Transit Square + Daily Mart crossing, and Landly Avenue shop fronts (both sides)
		[Vector3(-40, y, -197), Vector3(-9, y, -197)], [Vector3(9, y, -197), Vector3(55, y, -197)],
		[Vector3(55, y, -213), Vector3(9, y, -213)], [Vector3(-9, y, -213), Vector3(-40, y, -213)],
		[Vector3(-9, y, -170), Vector3(-9, y, -195)], [Vector3(9, y, -250), Vector3(9, y, -216)],
		[Vector3(70, y, -197), Vector3(140, y, -197)], [Vector3(200, y, -197), Vector3(130, y, -197)],
		[Vector3(80, y, -213), Vector3(150, y, -213)], [Vector3(190, y, -213), Vector3(120, y, -213)],
		# Financial District / Central Plaza
		[Vector3(160, y, 10.6), Vector3(205, y, 10.6)], [Vector3(250, y, -10.6), Vector3(222, y, -10.6)],
		[Vector3(208, y, 20), Vector3(208, y, 60)], [Vector3(222, y, 60), Vector3(222, y, 20)],
		# Casino & Hotel front
		[Vector3(209, y, 80), Vector3(209, y, 140)], [Vector3(209, y, 135), Vector3(209, y, 90)],
		# hospital and police fronts on Financial Street
		[Vector3(208, y, -70), Vector3(208, y, -140)], [Vector3(222, y, -140), Vector3(222, y, -95)],
		[Vector3(170, y, -62), Vector3(204, y, -62)],
		# College Library Square
		[Vector3(-90, y, 205), Vector3(-50, y, 205)], [Vector3(-50, y, 228), Vector3(-90, y, 228)],
		[Vector3(-80, y, 190), Vector3(-80, y, 230)], [Vector3(-60, y, 230), Vector3(-60, y, 190)],
		# airport terminal kerb
		[Vector3(40, y, 180), Vector3(150, y, 180)], [Vector3(140, y, 180), Vector3(50, y, 180)],
		# beach boardwalk, marina and cliff road
		[Vector3(-218, y, -140), Vector3(-218, y, 40)], [Vector3(-218, y, 30), Vector3(-218, y, -120)],
		[Vector3(-212, y, -100), Vector3(-212, y, 20)], [Vector3(-212, y, 0), Vector3(-212, y, -150)],
		[Vector3(-200, y, 80), Vector3(-200, y, 150)],
		# ring road footpaths
		[Vector3(-120, y, 165), Vector3(120, y, 165)], [Vector3(165, y, -120), Vector3(165, y, 120)],
		[Vector3(120, y, -165), Vector3(-120, y, -165)], [Vector3(-165, y, 120), Vector3(-165, y, -120)],
	]
	for w in walks:
		_spawn_citizen(idx, w, "walk", Vector3.INF, String(WALKER_MODELS[idx % WALKER_MODELS.size()]))
		idx += 1
	var groups := [
		# [pos, mode, look-at, model]
		[Vector3(18, y, -196), "talk", Vector3(19.2, y, -197), "citizen_02"], [Vector3(19.2, y, -197), "talk", Vector3(18, y, -196), "citizen_05"],
		[Vector3(110, y, -196), "look_around", Vector3(110, y, -190), "citizen_06"], [Vector3(150, y, -196), "talk", Vector3(151, y, -197), "business_01"],
		[Vector3(151, y, -197), "idle", Vector3(150, y, -196), "citizen_08"],
		[Vector3(212, y, 104), "guard", Vector3(220, y, 104), "business_01"], [Vector3(212, y, 114), "guard", Vector3(220, y, 114), "business_01"],
		[Vector3(211, y, 109), "wave", Vector3(220, y, 109), "citizen_04"],
		[Vector3(224, y, -108), "radio", Vector3(215, y, -108), "police_01"], [Vector3(224, y, -118), "guard", Vector3(215, y, -118), "police_02"],
		[Vector3(225, y, -113), "salute", Vector3(215, y, -113), "police_01"],
		[Vector3(184, y, -64), "talk", Vector3(186, y, -64), "paramedic_01"], [Vector3(186, y, -64), "talk", Vector3(184, y, -64), "citizen_07"],
		[Vector3(-66, y, 212), "clap", Vector3(-70, y, 215), "citizen_03"], [Vector3(-74, y, 212), "talk", Vector3(-73, y, 211), "citizen_01"],
		[Vector3(-73, y, 211), "idle", Vector3(-74, y, 212), "citizen_05"],
		[Vector3(95, y, 181), "wave", Vector3(95, y, 170), "pilot_01"], [Vector3(-217, y, -60), "look_around", Vector3(-235, y, -60), "citizen_06"],
		[Vector3(-216, y, -20), "clap", Vector3(-235, y, -20), "citizen_08"], [Vector3(-152, y, -208), "radio", Vector3(-160, y, -228), "soldier_02"],
	]
	for g in groups:
		_spawn_citizen(idx, [g[0]], String(g[1]), g[2], String(g[3]))
		idx += 1

func _route_pos(route: Dictionary, s: float) -> Array:
	var pts: PackedVector3Array = route["points"]
	var lengths: PackedFloat32Array = route["lengths"]
	for i in range(lengths.size()):
		if s <= lengths[i] or i == lengths.size() - 1:
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			var t := clampf(s / maxf(lengths[i], 0.001), 0.0, 1.0)
			return [a.lerp(b, t), (b - a).normalized()]
		s -= lengths[i]
	return [pts[0], Vector3.FORWARD]

# ------------------------------------------------------------------ vehicles
func _scene(path: String) -> PackedScene:
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	return _scene_cache[path]

func _pick_kind() -> String:
	var total := 0
	for k in KINDS:
		total += int(k[1])
	var r := rng.randi_range(1, total)
	for k in KINDS:
		r -= int(k[1])
		if r <= 0:
			return String(k[0])
	return "sedan"

func _init_vehicle_pool() -> void:
	traffic_root = Node3D.new()
	traffic_root.name = "Traffic"
	population_root.add_child(traffic_root)
	# cars per route (long boulevard lanes get more)
	var per_route := [3, 3, 2, 2, 2, 2, 2, 3, 3]
	for r in range(routes.size()):
		var route: Dictionary = routes[r]
		var count: int = int(route.get("cars", per_route[r] if r < per_route.size() else 2))
		for c in range(count):
			var kind := _pick_kind()
			if kind == "bus" and not bool(route["loop"]) and r >= 4:
				kind = "sedan"  # no buses on the turning routes
			var packed := _scene(VEHICLE_DIR + kind + ".glb")
			if packed == null:
				continue
			var body := AnimatableBody3D.new()
			body.name = "Car_%02d_%s" % [vehicle_pool.size(), kind]
			body.sync_to_physics = false
			traffic_root.add_child(body)
			var model := packed.instantiate()
			body.add_child(model)
			if not (kind in FIXED_LIVERY):
				_paint(model, PAINTS[rng.randi_range(0, PAINTS.size() - 1)])
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			var dims := _dims(kind)
			box.size = dims
			shape.shape = box
			shape.position = Vector3(0, dims.y * 0.5, 0)
			body.add_child(shape)
			var s := float(route["total"]) * (float(c) + rng.randf_range(0.0, 0.4)) / float(count)
			var wheels: Array = []
			for w in model.find_children("wheel_*", "Node3D", true, false):
				wheels.append(w)
			vehicle_pool.append({
				"node": body, "route": r, "s": s, "speed": 0.0, "wheels": wheels,
				"wheel_r": _wheel_r(kind),
				"cruise": rng.randf_range(8.0, 11.5) * (0.8 if kind == "bus" else 1.0),
				"length": dims.z
			})


func _rebucket() -> void:
	_route_cars.clear()
	for v in vehicle_pool:
		if not _route_cars.has(v["route"]):
			_route_cars[v["route"]] = []
		_route_cars[v["route"]].append(v)
	_bucketed = vehicle_pool.size()

func _spin_wheels(v: Dictionary, distance: float) -> void:
	# roll each wheel by the distance driven (wheels rotate around their axle, the local X axis)
	var angle := distance / float(v.get("wheel_r", 0.34))
	for w in v.get("wheels", []):
		if is_instance_valid(w):
			(w as Node3D).rotate_object_local(Vector3.RIGHT, angle)

func _wheel_r(kind: String) -> float:
	match kind:
		"bus": return 0.5
		"luxury_suv": return 0.43
		"pickup", "suv": return 0.4
		"ev_crossover", "police_suv": return 0.39
		"grand_coupe", "van", "ambulance": return 0.36
		"ev_sedan", "supercar": return 0.35
	return 0.34

func _dims(kind: String) -> Vector3:
	match kind:
		"ev_sedan": return Vector3(1.9, 1.44, 4.75)
		"ev_crossover", "police_suv": return Vector3(1.96, 1.7, 4.7)
		"supercar": return Vector3(2.02, 1.2, 4.55)
		"luxury_suv": return Vector3(2.0, 2.0, 4.9)
		"grand_coupe": return Vector3(1.95, 1.34, 5.0)
		"ambulance": return Vector3(1.98, 2.25, 5.0)
		"bus": return Vector3(2.5, 3.1, 11.5)
		"van": return Vector3(1.98, 2.15, 5.0)
		"pickup": return Vector3(1.95, 1.85, 5.2)
		"suv": return Vector3(1.95, 1.86, 4.75)
		"hatchback": return Vector3(1.76, 1.48, 3.95)
	return Vector3(1.82, 1.45, 4.5)

func _paint(model: Node, color: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.55
	mat.roughness = 0.28
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in range(m.mesh.get_surface_count()):
			var sm := m.mesh.surface_get_material(i)
			if sm != null and sm.resource_name == "car_paint":
				m.set_surface_override_material(i, mat)

func _physics_process(delta: float) -> void:
	if player_ref == null or not is_instance_valid(player_ref):
		var scene := get_tree().current_scene
		player_ref = scene.get_node_or_null("Player") if scene != null else null
	var player_pos := player_ref.global_position if player_ref != null else Vector3(9999, 0, 9999)
	if _bucketed != vehicle_pool.size():
		_rebucket()     # other scripts (photo districts' buses) append to the pool after build()
	for v in vehicle_pool:
		var car: AnimatableBody3D = v["node"]
		if not is_instance_valid(car):
			continue
		var route: Dictionary = routes[v["route"]]
		var total: float = route["total"]
		var s: float = v["s"]
		var res := _route_pos(route, s)
		var pos: Vector3 = res[0]
		var dir: Vector3 = res[1]
		# brake for the hero standing in the lane ahead
		var target_speed: float = v["cruise"]
		var to_player := player_pos - pos
		to_player.y = 0.0
		var ahead := to_player.dot(dir)
		var lateral := absf(to_player.dot(_right(dir)))
		# (also when the hero is already beside/inside the car, so a car never shoves or carries the hero along)
		if ahead > -float(v["length"]) * 0.5 - 0.6 and ahead < STOP_AHEAD + float(v["length"]) * 0.5 and lateral < 1.9:
			target_speed = 0.0
		# keep distance from the car ahead on the same route
		for o in _route_cars.get(v["route"], []):
			if o == v:
				continue
			var gap: float = float(o["s"]) - s
			if bool(route["loop"]) and gap < 0.0:
				gap += total
			if gap > 0.0 and gap < CAR_GAP + (float(o["length"]) + float(v["length"])) * 0.5:
				target_speed = minf(target_speed, float(o["speed"]) * 0.9)
		var speed: float = move_toward(float(v["speed"]), target_speed, (14.0 if target_speed < float(v["speed"]) else 4.0) * delta)
		v["speed"] = speed
		s += speed * delta
		if s >= total:
			if bool(route["loop"]):
				s -= total
			else:
				# respawn at the start only if that's out of the hero's sight
				var start: Vector3 = (route["points"] as PackedVector3Array)[0]
				s = 0.0 if start.distance_to(player_pos) > 40.0 else total - 0.01
		v["s"] = s
		if car.visible and speed > 0.01:
			_spin_wheels(v, speed * delta)
		res = _route_pos(route, s)
		pos = res[0]
		dir = res[1]
		var yaw := atan2(dir.x, dir.z)
		var t := car.global_transform
		var new_basis := Basis(Vector3.UP, lerp_angle(t.basis.get_euler().y, yaw, minf(1.0, delta * 6.0)))
		car.global_transform = Transform3D(new_basis, pos)
		var visible_now := pos.distance_squared_to(player_pos) <= CULL_DISTANCE * CULL_DISTANCE
		if car.visible != visible_now:
			car.visible = visible_now

	for ped in pedestrian_pool:
		if not is_instance_valid(ped):
			continue
		var near := ped.global_position.distance_squared_to(player_pos) <= CULL_DISTANCE * CULL_DISTANCE
		if ped.visible != near:
			ped.visible = near
			ped.set_physics_process(near)

# ------------------------------------------------------------------ pedestrians
func _init_pedestrian_pool() -> void:
	pedestrian_root = Node3D.new()
	pedestrian_root.name = "Pedestrians"
	population_root.add_child(pedestrian_root)
	var y := 0.08
	var walks := [
		# boulevard sidewalks
		[Vector3(-56, y, 10.6), Vector3(-16, y, 10.6)], [Vector3(16, y, 10.6), Vector3(56, y, 10.6)],
		[Vector3(-56, y, -10.6), Vector3(-16, y, -10.6)], [Vector3(16, y, -10.6), Vector3(56, y, -10.6)],
		[Vector3(-12, y, 10.6), Vector3(12, y, 10.6)], [Vector3(74, y, -10.6), Vector3(120, y, -10.6)],
		# avenue sidewalks near the spawn
		[Vector3(10.6, y, -16), Vector3(10.6, y, -56)], [Vector3(-10.6, y, -16), Vector3(-10.6, y, -56)],
		[Vector3(10.6, y, -60), Vector3(10.6, y, -20)], [Vector3(-10.6, y, -58), Vector3(-10.6, y, -22)],
		# ring road sidewalks
		[Vector3(58, y, -40), Vector3(58, y, -4)], [Vector3(-58, y, 20), Vector3(-58, y, 60)],
		[Vector3(-40, y, 66), Vector3(40, y, 66)], [Vector3(14, y, -58), Vector3(40, y, -58)],
	]
	var idx := 0
	for w in walks:
		_spawn_citizen(idx, w, "walk", Vector3.INF, String(WALKER_MODELS[idx % WALKER_MODELS.size()]))
		idx += 1
	# people standing around: chatting by the HQ plaza, waving near the spawn, a pair near the market
	_spawn_citizen(idx, [Vector3(5.5, y, 30.0)], "talk", Vector3(6.8, y, 31.2), "citizen_03"); idx += 1
	_spawn_citizen(idx, [Vector3(6.8, y, 31.2)], "idle", Vector3(5.5, y, 30.0), "business_01"); idx += 1
	_spawn_citizen(idx, [Vector3(-10.4, y, -30.0)], "wave", Vector3(0, y, -34.0), "citizen_04"); idx += 1
	_spawn_citizen(idx, [Vector3(14.0, y, -14.5)], "talk", Vector3(15.2, y, -15.6), "paramedic_01"); idx += 1
	_spawn_citizen(idx, [Vector3(15.2, y, -15.6)], "talk", Vector3(14.0, y, -14.5), "citizen_07"); idx += 1
	# security around the city: police on the avenue corners, soldiers guarding the HQ plaza, a pilot
	# briefing a soldier, an officer on the radio
	_spawn_citizen(idx, [Vector3(10.6, y, -20.0)], "radio", Vector3(0, y, -20.0), "police_01"); idx += 1
	_spawn_citizen(idx, [Vector3(-10.6, y, -24.0)], "guard", Vector3(0, y, -24.0), "police_02"); idx += 1
	_spawn_citizen(idx, [Vector3(3.6, y, 27.6)], "guard", Vector3(3.6, y, 20.0), "soldier_01"); idx += 1
	_spawn_citizen(idx, [Vector3(8.6, y, 27.6)], "guard", Vector3(8.6, y, 20.0), "soldier_02"); idx += 1
	_spawn_citizen(idx, [Vector3(-12.0, y, 10.6)], "talk", Vector3(-13.2, y, 11.6), "pilot_01"); idx += 1
	_spawn_citizen(idx, [Vector3(-13.2, y, 11.6)], "salute", Vector3(-12.0, y, 10.6), "soldier_01"); idx += 1
	_spawn_citizen(idx, [Vector3(-10.4, y, -40.0)], "look_around", Vector3(0, y, -40.0), "citizen_06"); idx += 1
	_spawn_citizen(idx, [Vector3(10.4, y, -40.0)], "clap", Vector3(0, y, -40.0), "citizen_08"); idx += 1

## Who walks the sidewalks: everyday people mixed with police patrols and office workers.
const WALKER_MODELS := ["citizen_01", "citizen_02", "police_01", "citizen_03", "citizen_04", "business_01", "citizen_05",
	"citizen_06", "police_02", "citizen_07", "paramedic_01", "citizen_08", "citizen_02", "citizen_05"]

func _spawn_citizen(i: int, path: Array, mode: String, look_at_point := Vector3.INF, model_name := "") -> void:
	if model_name.is_empty():
		model_name = "citizen_%02d" % ((i % CITIZEN_COUNT) + 1)
	var packed := _scene(PEOPLE_DIR + model_name + ".glb")
	if packed == null:
		packed = _scene(PEOPLE_DIR + "citizen_%02d.glb" % ((i % CITIZEN_COUNT) + 1))
	if packed == null:
		return
	var person := CharacterBody3D.new()
	person.name = "Citizen_%02d" % i
	person.set_script(HUMAN_NPC)
	person.set_meta("npc_model", packed)
	person.set_meta("npc_path", path)
	person.set_meta("npc_mode", mode)
	person.set_meta("npc_speed", 1.2 + float(i % 4) * 0.12)
	person.set_meta("npc_seed", i)
	if look_at_point != Vector3.INF:
		person.set_meta("npc_face", look_at_point)
	pedestrian_root.add_child(person)
	person.global_position = path[0]
	pedestrian_pool.append(person)
