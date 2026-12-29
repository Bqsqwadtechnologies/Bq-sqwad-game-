extends SceneTree
## WALK-IN CITY (27 Dec 2026): a capsule the size of the hero really walks through a shop door to the counter and the
## store opens; walks into a house, climbs the stairs to the upper floor and rests in the bed; walks into an office lobby
## and rides the lift to a walled roof; walks into a warehouse. Every building in the city must have a door.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _frames(n: int) -> void:
	for i in n: await physics_frame
func _initialize() -> void: _run.call_deferred()

var walker: CharacterBody3D
var city: BQCity

func _make_walker() -> void:
	walker = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45                 # scenes/player.tscn
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	walker.add_child(cs)
	walker.floor_snap_length = 0.35
	walker.floor_max_angle = deg_to_rad(46.0)
	current_scene.add_child(walker)

## walk the capsule through world waypoints at 4 m/s; true when every waypoint is reached
func _walk(points: Array, tag: String) -> bool:
	for wp in points:
		var target: Vector3 = wp
		var t := 0.0
		while t < 8.0:
			var d := Vector3(target.x - walker.global_position.x, 0, target.z - walker.global_position.z)
			if d.length() < 0.3:
				break
			var v := d.normalized() * 4.0
			walker.velocity = Vector3(v.x, walker.velocity.y - 18.0 / 60.0 if not walker.is_on_floor() else -0.5, v.z)
			walker.move_and_slide()
			await physics_frame
			t += 1.0 / 60.0
		if Vector2(target.x - walker.global_position.x, target.z - walker.global_position.z).length() >= 0.3:
			print("  ", tag, " stuck at ", walker.global_position, " heading to ", target)
			return false
	return true

func _place(p: Vector3) -> void:
	walker.global_position = p + Vector3(0, 0.1, 0)
	walker.velocity = Vector3.ZERO
	await _frames(4)

func _room_of(kind: String, store := "") -> int:
	var hero := get_first_node_in_group("player") as Node3D
	var best := -1
	var bd := 1e9
	for i in city.rooms.size():
		var r: Dictionary = city.rooms[i]
		if String(r["kind"]) != kind or (store != "" and String(r["store"]) != store):
			continue
		var c: Vector3 = r["c"]
		var d := c.distance_to(hero.global_position) if hero != null else c.length()
		if d < bd:
			bd = d
			best = i
	return best

func _lp(r: Dictionary, x: float, y: float, z: float) -> Vector3:
	return (r["c"] as Vector3) + Basis(Vector3.UP, float(r["yaw"])) * Vector3(x, 0, z) + Vector3(0, y, 0)

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(40)
	city = current_scene.find_child("LandlyCity", true, false) as BQCity
	_check(city != null, "Landly City is in the World")
	if city == null:
		quit(1)
	var st: Dictionary = city.stats
	print("stats ", st)
	_check(int(st["walk_in"]) == int(st["buildings"]), "every city building has a walk-in door (%d of %d)" % [int(st["walk_in"]), int(st["buildings"])])
	_check(int(st["stores"]) > 20 and int(st["lifts"]) > 20, "stores (%d) and roof lifts (%d) all over the city" % [int(st["stores"]), int(st["lifts"])])
	_make_walker()
	var hero := get_first_node_in_group("player") as Node3D
	var ci: Node = hero.get_node_or_null("CityInteract") if hero != null else null
	_check(ci != null and hero != null, "hero and action button system present")

	# ---------------------------------------------------------------- shops: every kind of store opens at its counter
	for kind in ["weapons", "cafe", "outfits", "agency"]:
		var si := _room_of("shop", kind)
		_check(si >= 0, "a %s shop exists" % kind)
		if si < 0:
			continue
		var r: Dictionary = city.rooms[si]
		city.build_interiors_near(r["c"], 10.0)
		var outside := _lp(r, 0, 0, -float(r["hd"]) - 3.0)
		var counter := _lp(r, 0, 0, float(r["hd"]) - 2.8)
		await _place(outside)
		var ok := await _walk([_lp(r, 0, 0, -float(r["hd"]) - 0.6), _lp(r, 0, 0, -float(r["hd"]) + 1.0), counter], kind)
		_check(ok, "walked from the street through the %s shop door to the counter" % kind)
		var ctx: Dictionary = city.context_at(walker.global_position)
		_check(ctx.get("label", "") == String(BQCity.STORES[kind][1]), "the action button offers %s at the %s counter" % [String(BQCity.STORES[kind][1]), kind])
		if kind == "weapons" and not ctx.is_empty() and hero != null:
			hero.global_position = walker.global_position
			city.do_action(ctx, ci)
			await _frames(3)
			var ar := hero.get_node_or_null("HeroArsenal")
			_check(ar != null and ar.store != null and ar.store.visible, "GUN STORE really opens the hero arsenal store")
			if ar != null and ar.store != null:
				ar.store.close()
		if kind == "cafe" and hero != null:
			city._hero = hero
			hero.global_position = walker.global_position
			await _frames(40)
			_check(is_instance_valid(city._keeper) and city._keeper.global_position.distance_to(r["keeper_at"]) < 1.5, "a shopkeeper stands behind the café counter")
			city.do_action(ctx, ci)
			await _frames(3)
			var dlg := false
			for n in root.find_children("*", "Label", true, false):
				if (n as Label).is_visible_in_tree() and "Café Landly" in (n as Label).text:
					dlg = true
			_check(dlg, "the café counter shows the menu")

	# ---------------------------------------------------------------- house: in the door, up the stairs, rest in bed
	var hi := _room_of("house")
	_check(hi >= 0, "a walk-in house exists")
	if hi >= 0:
		var r: Dictionary = city.rooms[hi]
		city.build_interiors_near(r["c"], 10.0)
		var iw: float = r["hw"]
		var id: float = r["hd"]
		var sx := iw - 0.55
		var z0 := -id + 1.0
		var z1 := z0 + 4.2
		await _place(_lp(r, 0, 0, -id - 3.0))
		var ok := await _walk([_lp(r, 0, 0, -id - 0.6), _lp(r, 0, 0, -id + 0.6), _lp(r, sx, 0, z0 - 0.5), _lp(r, sx, 0, z1 + 0.5),
			_lp(r, 0, 0, z1 + 0.5)], "house")
		_check(ok, "walked in the house front door and up the stairs")
		_check(walker.global_position.y > float(r["y0"]) + 2.7, "the hero is on the upper floor (y %.2f)" % (walker.global_position.y - float(r["y0"])))
		var bed := _lp(r, -iw + 2.3, 0, id - 1.3)
		ok = await _walk([bed], "bedroom")
		var ctx: Dictionary = city.context_at(walker.global_position)
		_check(ok and ctx.get("label", "") == "REST", "the bed upstairs offers REST")
		# and back down again
		ok = await _walk([_lp(r, 0, 0, z1 + 0.5), _lp(r, sx, 0, z1 + 0.5), _lp(r, sx, 0, z0 - 0.5), _lp(r, 0, 0, -id + 0.6), _lp(r, 0, 0, -id - 2.0)], "house down")
		_check(ok and walker.global_position.y < float(r["y0"]) + 0.5, "walked back down and out of the house")

	# ---------------------------------------------------------------- office/tower: lobby -> lift menu -> floors, balcony, roof
	_check(int(st["floors"]) > 100 and int(st["balconies"]) > 50, "office floors (%d) and balconies (%d) all over the city" % [int(st["floors"]), int(st["balconies"])])
	var li := -1
	var lbd := 1e9
	for i in city.rooms.size():
		var rr: Dictionary = city.rooms[i]
		if String(rr["kind"]) == "lobby" and (rr.get("floors", []) as Array).size() >= 2:
			var dd := (rr["c"] as Vector3).length()
			if dd < lbd:
				lbd = dd
				li = i
	_check(li >= 0, "a lobby with several office floors exists")
	if li >= 0 and hero != null:
		walker.add_collision_exception_with(hero)     # the test capsule walks where the hero stands
		hero.add_collision_exception_with(walker)
		var r: Dictionary = city.rooms[li]
		city.build_interiors_near(r["c"], 10.0)
		await _place(_lp(r, 0, 0, -float(r["hd"]) - 3.0))
		var ok := await _walk([_lp(r, 0, 0, -float(r["hd"]) - 0.6), _lp(r, 0, 0, -float(r["hd"]) + 1.2), _lp(r, 0, 0, float(r["hd"]) - 1.3)], "lobby")
		_check(ok, "walked through the lobby to the lift")
		var ctx: Dictionary = city.context_at(walker.global_position)
		_check(ctx.get("label", "") == "TAKE LIFT", "the lift offers TAKE LIFT")
		var floors: Array = r["floors"]
		var names: Array = []
		if not ctx.is_empty():
			hero.global_position = walker.global_position
			city.do_action(ctx, ci)
			await _frames(5)
			for o in ci._options:
				names.append(String(o[0]))
			_check(names.has("ROOF") and names.has(String(floors[0]["label"])) and names.has(String(floors[floors.size() - 1]["label"])) and not names.has("LOBBY"),
				"the lift menu lists every floor and the roof, not the lobby you're in: %s" % [names])
			var bf: Dictionary = {}
			for f in floors:
				if f.has("balcony"):
					bf = f
			_check(not bf.is_empty(), "one office floor has a balcony")
			for o in ci._options:
				if String(o[0]) == String(bf.get("label", "")):
					ci._pick(o[1])
			await _frames(90)
			var fy: float = bf.get("y", 0.0)
			_check(absf(hero.global_position.y - fy) < 0.8, "the lift took the hero to %s (%.0f m up, hero at %.1f)" % [bf.get("label", "?"), fy, hero.global_position.y])
			await _place(hero.global_position)
			await _frames(30)
			_check(walker.is_on_floor() and absf(walker.global_position.y - fy) < 0.6, "the office floor is solid to stand on")
			var inside: Vector3 = (bf["balcony"] as Dictionary)["in"]
			ok = await _walk([_lp(r, 0, 0, 0) + Vector3(0, fy, 0), inside], "office floor")
			_check(ok and absf(walker.global_position.y - fy) < 0.6, "walked across the office floor past the desks")
			var c3: Dictionary = city.context_at(walker.global_position)
			_check(c3.get("label", "") == "STEP OUT ON BALCONY", "the glass door offers STEP OUT ON BALCONY")
			if not c3.is_empty():
				hero.global_position = walker.global_position
				city.do_action(c3, ci)
				await _frames(10)
				var outp: Vector3 = (bf["balcony"] as Dictionary)["out"]
				_check(hero.global_position.distance_to(outp) < 1.0, "the hero stepped out onto the balcony")
				await _place(outp)
				await _frames(30)
				_check(walker.is_on_floor() and absf(walker.global_position.y - fy) < 0.6, "the balcony is solid")
				var street := outp + Basis(Vector3.UP, float(r["yaw"])) * Vector3(0, 0, -10)
				await _walk([street], "balcony rail")
				_check(absf(walker.global_position.y - fy) < 0.6, "the balcony railing stops the hero falling (sniper perch)")
				var c4: Dictionary = city.context_at(outp)
				_check(c4.get("label", "") == "GO BACK INSIDE", "GO BACK INSIDE waits on the balcony")
			var lift_pt: Vector3 = bf["lift"]
			var c5: Dictionary = city.context_at(lift_pt)
			_check(c5.get("label", "") == "TAKE LIFT", "the lift waits on the office floor too")
			hero.global_position = lift_pt
			city.do_action(c5, ci)
			await _frames(5)
			for o in ci._options:
				if String(o[0]) == "ROOF":
					ci._pick(o[1])
			await _frames(90)
			var roof: Vector3 = r["roof"]
			_check(hero.global_position.distance_to(roof) < 2.0, "the lift took the hero to the roof (%.0f m up)" % roof.y)
			await _place(roof)
			await _frames(20)
			_check(walker.is_on_floor() and absf(walker.global_position.y - roof.y) < 0.6, "the roof is solid to stand on")
			var c2: Dictionary = city.context_at(walker.global_position)
			_check(c2.get("label", "") == "LIFT DOWN", "LIFT DOWN waits on the roof")
			var edge := _lp(r, 0, 0, 0) + Vector3(0, roof.y, 0) + Basis(Vector3.UP, float(r["yaw"])) * Vector3(0, 0, -40)
			await _walk([edge], "parapet")
			_check(absf(walker.global_position.y - roof.y) < 0.6, "the roof parapet keeps the hero on the roof")

	# ---------------------------------------------------------------- warehouse
	var wi := _room_of("warehouse")
	if wi >= 0:
		var r: Dictionary = city.rooms[wi]
		city.build_interiors_near(r["c"], 10.0)
		await _place(_lp(r, 0, 0, -float(r["hd"]) - 3.0))
		var ok := await _walk([_lp(r, 0, 0, -float(r["hd"]) + 1.5), _lp(r, 0, 0, -float(r["hd"]) * 0.4)], "warehouse")
		_check(ok, "walked in through the warehouse loading door")
	print("RESULT ", "OK" if failures == 0 else "FAIL %d" % failures)
	quit(0 if failures == 0 else 1)
