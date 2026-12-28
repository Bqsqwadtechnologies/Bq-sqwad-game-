extends Node3D
class_name BQCityTraffic
## LANDLY CITY street life: the game's own real-proportion car models (assets/cast/vehicles) drive the road grid of
## scripts/bq_city.gd on the right-hand lane, take smooth curves through junctions, pick a new street at
## random, and brake for the hero and for the car in front. Citizens (the rigged cast models) stroll
## the park promenades and boulevard sidewalks.
## Phone budget: CAR_COUNT plain nodes, no physics simulation (each car is one AnimatableBody3D box that
## moves with it), far cars (> FAR m) only update 1 frame in 4. No per-car lights or sounds.

const CAR_DIR := "res://assets/cast/vehicles/"
const CAR_MODELS := ["sedan", "suv", "taxi", "police_suv", "van", "hatchback", "pickup", "ev_sedan", "taxi", "luxury_suv", "ev_crossover", "ambulance", "grand_coupe"]
const CAR_COUNT := 16
const CAR_SCALE := 1.0
const SPEED := 11.0
const TURN_IN := 6.0           # start the junction curve this far before the centre
const FAR := 140.0
const PEOPLE_DIR := "res://assets/cast/people/"
const PEOPLE := ["citizen_01", "citizen_02", "citizen_03", "citizen_04", "citizen_05", "citizen_06", "citizen_07", "citizen_08", "business_01"]
const WALKER_COUNT := 12

## also exposed as `vehicle_pool` so the hero can walk up to any traffic car and get in (city_interact.gd
## nearest_street_car / borrow_street_car and the BOARD button); the borrowed car leaves the traffic loop
var vehicle_pool: Array:
	get: return cars
var cars: Array = []           # each: Dictionary (node, body, node_i, node_j, dir, pos, speed, curve...)
var walkers: Array = []
var player: Node3D
var rng := RandomNumberGenerator.new()
var _frame := 0

func setup(hero: Node3D) -> void:
	name = "CityTraffic"
	player = hero
	rng.seed = 2612
	var n := BQCity.ROADS.size()
	var used := {}
	var k := 0
	var tries := 0
	while k < CAR_COUNT and tries < 400:
		tries += 1
		var axis := rng.randi() % 2
		var line := rng.randi() % n
		var seg := rng.randi() % (n - 1)
		var key := "%d_%d_%d" % [axis, line, seg]
		if used.has(key):
			continue
		used[key] = true
		_spawn_car(k, axis, line, seg)
		k += 1
	_spawn_walkers()

# ---------------------------------------------------------------- cars
func _spawn_car(idx: int, axis: int, line: int, seg: int) -> void:
	var kind := String(CAR_MODELS[idx % CAR_MODELS.size()])
	var packed := load(CAR_DIR + kind + ".glb") as PackedScene
	if packed == null:
		return
	var root := Node3D.new()
	root.name = "Car_%02d_%s" % [idx, kind]      # BQCityInteract.street_kind() reads the model from the name
	root.set_meta("nose_minus_z", true)            # drives towards -Z (BQCityCar faces +Z)
	add_child(root)
	var model := packed.instantiate() as Node3D
	model.scale = Vector3.ONE * CAR_SCALE
	model.rotation.y = PI                  # model noses point +Z; our cars drive towards -Z (forward)
	root.add_child(model)
	for gi in model.find_children("*", "GeometryInstance3D", true, false):
		(gi as GeometryInstance3D).visibility_range_end = 260.0
	var body := AnimatableBody3D.new()
	body.name = "Body"
	body.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 1.6, 4.8) * CAR_SCALE
	cs.shape = box
	cs.position.y = box.size.y * 0.5
	body.add_child(cs)
	root.add_child(body)
	var roads := BQCity.ROADS
	var forward := rng.randf() < 0.5
	var d: Vector3
	var a: Vector2i
	var b: Vector2i
	if axis == 0:     # east-west road z = roads[line], between x nodes seg / seg+1
		a = Vector2i(seg, line)
		b = Vector2i(seg + 1, line)
	else:             # north-south road x = roads[line]
		a = Vector2i(line, seg)
		b = Vector2i(line, seg + 1)
	if not forward:
		var t := a
		a = b
		b = t
	var pa := _node_pos(a)
	var pb := _node_pos(b)
	d = (pb - pa).normalized()
	var start := pa.lerp(pb, rng.randf_range(0.3, 0.7))
	var c := {"node": root, "target": b, "dir": d, "pos": start, "speed": SPEED * rng.randf_range(0.8, 1.1),
		"top": SPEED * rng.randf_range(0.8, 1.1), "curve": [], "curve_t": 0.0, "next_dir": Vector3.ZERO, "length": 4.8}
	cars.append(c)
	_place(c, start + _right(d) * BQEllaRoads.LANE, d)

func _node_pos(n: Vector2i) -> Vector3:
	return Vector3(BQCity.ROADS[n.x], 0, BQCity.ROADS[n.y])

static func _right(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0, d.x)

func _place(c: Dictionary, p: Vector3, d: Vector3) -> void:
	var root := c["node"] as Node3D
	root.global_position = p
	if d.length() > 0.01:
		root.rotation.y = atan2(-d.x, -d.z)

func _physics_process(delta: float) -> void:
	_frame += 1
	var hero := player.global_position if is_instance_valid(player) else Vector3(99999, 0, 0)
	for i in cars.size():
		var c: Dictionary = cars[i]
		var root := c["node"] as Node3D
		var far := root.global_position.distance_to(hero) > FAR
		if far and (_frame + i) % 4 != 0:
			continue
		_drive(c, delta * (4.0 if far else 1.0), hero)

func _drive(c: Dictionary, dt: float, hero: Vector3) -> void:
	var root := c["node"] as Node3D
	var here := root.global_position
	var fwd := -root.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	# brake for the hero and for any car in front
	var want := float(c["top"])
	var to_h := hero - here
	to_h.y = 0
	if to_h.length() < 9.0 and to_h.normalized().dot(fwd) > 0.6:
		want = 0.0
	# a hero walking up to the side of the car: it stops so they can open the door and get in
	if to_h.length() < 4.2:
		want = 0.0
	for o in cars:
		if o == c:
			continue
		var rel := (o["node"] as Node3D).global_position - here
		rel.y = 0
		if rel.length() < 10.0 and rel.normalized().dot(fwd) > 0.85:
			want = minf(want, maxf(0.0, (rel.length() - 6.0) * 1.5))
	c["speed"] = move_toward(float(c["speed"]), want, (14.0 if want < float(c["speed"]) else 4.0) * dt)
	var step := float(c["speed"]) * dt
	if step <= 0.0001:
		return
	var curve: Array = c["curve"]
	if not curve.is_empty():
		# quadratic curve through the junction
		var p0: Vector3 = curve[0]
		var p1: Vector3 = curve[1]
		var p2: Vector3 = curve[2]
		var length := p0.distance_to(p1) + p1.distance_to(p2)
		c["curve_t"] = minf(1.0, float(c["curve_t"]) + step / maxf(length, 0.1))
		var t := float(c["curve_t"])
		var p := p0.lerp(p1, t).lerp(p1.lerp(p2, t), t)
		var tan := (p1 - p0).lerp(p2 - p1, t)
		_place(c, p, tan.normalized())
		if t >= 1.0:
			c["curve"] = []
			c["dir"] = c["next_dir"]
		return
	var d: Vector3 = c["dir"]
	var tgt := _node_pos(c["target"])
	var lane_pos := c["pos"] as Vector3 + d * step
	c["pos"] = lane_pos
	var left := (tgt - lane_pos).dot(d)
	if left <= TURN_IN:
		_start_curve(c)
		return
	_place(c, lane_pos + _right(d) * BQEllaRoads.LANE, d)

func _start_curve(c: Dictionary) -> void:
	var node: Vector2i = c["target"]
	var d: Vector3 = c["dir"]
	var n := BQCity.ROADS.size()
	var opts: Array = []
	for dd in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nn: Vector2i = node + dd
		if nn.x < 0 or nn.y < 0 or nn.x >= n or nn.y >= n:
			continue
		var nd := Vector3(dd.x, 0, dd.y)
		if nd.dot(d) < -0.5:
			continue                      # no U-turns
		opts.append(nd)
		if nd.dot(d) > 0.5:
			opts.append(nd)               # going straight on is twice as likely
	if opts.is_empty():
		opts.append(-d)
	var nd: Vector3 = opts[rng.randi() % opts.size()]
	var centre := _node_pos(node)
	var lane := BQEllaRoads.LANE
	var p0 := centre - d * TURN_IN + _right(d) * lane
	var p2 := centre + nd * TURN_IN + _right(nd) * lane
	var p1 := (p0 + p2) * 0.5
	if absf(nd.dot(d)) < 0.5:
		p1 = centre + _right(d) * lane + _right(nd) * lane
	elif nd.dot(d) < 0.0:
		p1 = centre + d * lane
	c["curve"] = [p0, p1, p2]
	c["curve_t"] = 0.0
	c["next_dir"] = nd
	var next := node + Vector2i(roundi(nd.x), roundi(nd.z))
	c["target"] = next
	c["pos"] = centre + nd * TURN_IN

# ---------------------------------------------------------------- walkers
func _spawn_walkers() -> void:
	var routes := [
		[Vector3(-2.2, 0, -64), Vector3(-2.2, 0, -16)], [Vector3(2.2, 0, 16), Vector3(2.2, 0, 64)],
		[Vector3(-64, 0, 2.2), Vector3(-16, 0, 2.2)], [Vector3(16, 0, -2.2), Vector3(64, 0, -2.2)],
		[Vector3(-12, 0, -12), Vector3(12, 0, -12), Vector3(12, 0, 12), Vector3(-12, 0, 12)],
		[Vector3(-66, 0, -66), Vector3(66, 0, -66)], [Vector3(66, 0, -60), Vector3(66, 0, 60)],
		[Vector3(-60, 0, 66), Vector3(60, 0, 66)], [Vector3(-66, 0, 60), Vector3(-66, 0, -60)],
		[Vector3(-60, 0, -76.5), Vector3(60, 0, -76.5)], [Vector3(76.5, 0, -60), Vector3(76.5, 0, 60)],
		[Vector3(-60, 0, 76.5), Vector3(60, 0, 76.5)],
	]
	var npc_script := load("res://scripts/landly_human_npc.gd")
	for i in mini(WALKER_COUNT, routes.size()):
		var packed := load(PEOPLE_DIR + String(PEOPLE[i % PEOPLE.size()]) + ".glb") as PackedScene
		if packed == null or npc_script == null:
			continue
		var p := CharacterBody3D.new()
		p.name = "Walker_%d" % i
		p.set_script(npc_script)
		p.set_meta("npc_model", packed)
		p.set_meta("npc_path", routes[i])
		p.set_meta("npc_mode", "walk")
		p.set_meta("npc_seed", 700 + i)
		p.set_meta("npc_speed", rng.randf_range(1.1, 1.5))
		add_child(p)
		p.global_position = routes[i][0]
		walkers.append(p)
