extends Node3D
class_name BQHomes
## EVERY BUILDING HAS A DOOR. All 126 houses, villas, beach houses, apartment blocks and office towers of
## Landly City (scripts/landly_buildings_data.gd) get a real front door - frame, hinged walnut leaf, brass
## pull, wall lamp, step and doormat - on their open street side. Walk up, tap ENTER HOUSE / ENTER
## APARTMENTS / ENTER OFFICES: the door swings open and you are inside a finished interior:
##   HOUSE & APARTMENTS - living room (sofa, armchairs, rug, coffee table, TV wall, bookshelves, plants,
##     floor lamp, curtains, a window onto the city), dining table for six, kitchen (cabinets, granite
##     worktop, sink, hob, oven, hood, microwave, kettle, island, fridge full of food) and a bedroom (bed,
##     nightstands, wardrobe, second TV). Each home has its own floor, colours, fabrics and view.
##   OFFICES - marble lobby, reception, lounge, video wall, lifts, vending machine and water cooler.
## Things you can use (the ACTION button changes near them): CHANGE CHANNEL on any TV, OPEN FRIDGE (eat
## jollof rice, a sandwich or fruit, drink juice, milk or water), DRINK WATER at the sink / cooler, MAKE TEA,
## HEAT FOOD in the microwave, OPEN WARDROBE, LAMP ON/OFF, SLEEP in the bed, SIT on any sofa or chair,
## BUY SNACK at vending machines. Public rooms (scripts/landly_interiors.gd) get TVs and vending too.
## Doors are created only near the hero and the interior only while inside, so phones stay fast.

const ORIGIN := Vector3(0, -160.0, 230.0)       # interiors are built under the city, away from the public rooms
const SHOW_R := 55.0
const HIDE_R := 75.0
const VIEW_DIR := "res://assets/world/interiors/views/"
const VIEWS := ["view_street", "view_cliffs", "view_marina", "view_park", "view_avenue", "view_skyline"]
const PEOPLE_DIR := "res://assets/world/landly_city/models/people/"
const HUMAN_NPC := preload("res://scripts/landly_human_npc.gd")
const RESIDENTS := ["citizen_01", "citizen_02", "citizen_03", "citizen_04", "citizen_05", "citizen_06", "citizen_07", "citizen_08", "business_01"]
const FOODS := [["JOLLOF RICE", 30, "plate_food"], ["CHICKEN SANDWICH", 22, "plate_food"], ["FRESH FRUIT", 12, "plate_food"]]
const FRIDGE_DRINKS := [["ORANGE JUICE", 15, "juice_glass"], ["COLD MILK", 12, "juice_glass"], ["CHILLED WATER", 8, "juice_glass"]]

var interact: Node            # BQCityInteract
var player: CharacterBody3D
var interiors: Node           # BQInteriors (its doors are skipped)
var doors := {}               # building index -> door Node3D (only near the hero)
var spots := {}               # building index -> {ok, pos, yaw}
var current := -1             # building the hero is inside (-1 = outside)
var home: Node3D
var seats: Array = []
var _scan := 0.0
var _rng := RandomNumberGenerator.new()
var _lamp: OmniLight3D
var _busy := false
var roof_hut: Node3D          # stair hut on the roof the hero went up to (only while up there)
var roof_i := -1
const ROOF_MIN_H := 4.5      # taller than this = more than one storey: stairs (or a lift) to the roof

func build(ci: Node) -> void:
	name = "LandlyHomes"
	interact = ci
	player = ci.get("player")
	interiors = ci.get("interiors")

static func kind_label(kind: String) -> String:
	return {"house": "HOUSE", "apartments": "APARTMENTS", "office": "OFFICES"}.get(kind, "BUILDING")

func building(i: int) -> Array:
	return BQBuildingsData.BUILDINGS[i]

# ================================================================== street doors
func _process(delta: float) -> void:
	_scan -= delta
	if _scan > 0.0 or not is_instance_valid(player):
		return
	_scan = 0.5
	if current >= 0:
		return
	var p := player.global_position
	if roof_hut != null and is_instance_valid(roof_hut) and roof_hut.global_position.distance_to(p) > 70.0:
		roof_hut.queue_free()
		roof_hut = null
		roof_i = -1
	if p.y < -40.0:
		return
	var budget := 4          # placing a door runs a few physics probes: spread them over frames
	for i in BQBuildingsData.BUILDINGS.size():
		var c: Vector3 = building(i)[0]
		var d := Vector2(c.x - p.x, c.z - p.z).length()
		if d < SHOW_R and not doors.has(i):
			if not spots.has(i):
				if budget <= 0:
					continue
				budget -= 1
				spots[i] = _find_spot(i)
			if bool(spots[i]["ok"]):
				doors[i] = _make_door(i)
		elif d > HIDE_R and doors.has(i):
			var n: Node3D = doors[i]
			if is_instance_valid(n):
				n.queue_free()
			doors.erase(i)

func _blocked_by_other_door(c: Vector3) -> bool:
	if interiors != null:
		for id in interiors.get("doors"):
			var dp: Vector3 = interiors.doors[id]
			if Vector2(dp.x - c.x, dp.z - c.z).length() < 16.0:
				return true
	var ci := interact
	for k in ["club", "atrium"]:
		var o = ci.get(k)
		if o != null and o.has_method("entrance_point"):
			var e: Vector3 = o.entrance_point()
			if Vector2(e.x - c.x, e.z - c.z).length() < 16.0:
				return true
	return false

## Finds the open street side of a building and the real wall surface there. A second, looser pass
## (garden walls, pool decks, raised plots) makes sure every building still gets its entrance.
func _find_spot(i: int) -> Dictionary:
	var sp := _find_spot_pass(i, 2.5, 1.2, 0.5)
	if not bool(sp.get("ok", false)) and not _blocked_by_other_door(building(i)[0]):
		sp = _find_spot_pass(i, 1.0, 2.6, 0.3)
	return sp

func _find_spot_pass(i: int, min_open: float, max_ground: float, probe_r: float) -> Dictionary:
	var b := building(i)
	var c: Vector3 = b[0]
	var s: Vector3 = b[1]
	var basis := Basis(Vector3.UP, float(b[2]))
	if _blocked_by_other_door(c):
		return {"ok": false}
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = probe_r
	var faces := [[Vector3(0, 0, -1), s.z * 0.5, s.x], [Vector3(0, 0, 1), s.z * 0.5, s.x], [Vector3(-1, 0, 0), s.x * 0.5, s.z], [Vector3(1, 0, 0), s.x * 0.5, s.z]]
	var best := {"ok": false}
	var best_score := -1.0
	for fi in faces.size():
		var f: Array = faces[fi]
		var n: Vector3 = basis * (f[0] as Vector3)
		var tan := Vector3(n.z, 0, -n.x)
		for off in [0.0, 0.22, -0.22, 0.38, -0.38]:
			var wall: Vector3 = c + n * float(f[1]) + tan * float(off) * float(f[2])
			var probe := wall + n * 1.6
			var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(probe.x, 40.0 if probe_r > 0.4 else 6.0, probe.z), Vector3(probe.x, -5, probe.z)))
			if down.is_empty() or float(down.position.y) > max_ground:
				continue
			var gy := float(down.position.y)
			var sq := PhysicsShapeQueryParameters3D.new()
			sq.shape = shape
			sq.transform = Transform3D(Basis(), Vector3(probe.x, gy + 1.1, probe.z))
			if not space.intersect_shape(sq, 1).is_empty():
				continue
			# real wall surface: ray from the probe back towards the building
			var back := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(probe.x, gy + 1.2, probe.z), Vector3(wall.x, gy + 1.2, wall.z) - n * 2.5))
			var at := wall
			if not back.is_empty():
				at = back.position
				if (back.normal as Vector3).dot(n) < 0.6:
					continue      # hit something slanted or a side wall, not this face
			# how open the street is in front of the door
			var o0 := Vector3(at.x, gy + 1.2, at.z) + n * 0.8
			var fwd := space.intersect_ray(PhysicsRayQueryParameters3D.create(o0, o0 + n * 14.0))
			var openness := 14.0 if fwd.is_empty() else o0.distance_to(fwd.position)
			var score := openness + (1.5 if fi == 0 else 0.0) - absf(float(off)) * 2.0
			if openness >= min_open and score > best_score:
				best_score = score
				best = {"ok": true, "pos": Vector3(at.x, gy, at.z), "yaw": atan2(n.x, n.z), "face_w": float(f[2])}
		if best_score >= 12.0:
			break
	return best

## Full-size street entrance: a portico double door for houses and villas, a glass lobby entrance with a
## canopy for apartment blocks and offices (tools/interiors/build_entrances.py). Sized for the building:
## narrow fronts get a slightly smaller entrance, towers a slightly taller one.
func entrance_piece(i: int) -> String:
	return "entrance_house" if String(building(i)[3]) == "house" else "entrance_lobby"

func entrance_scale(i: int) -> float:
	var sp: Dictionary = spots.get(i, {})
	var face := float(sp.get("face_w", 12.0))
	var h := float((building(i)[1] as Vector3).y)
	var k := 1.0
	if face < 9.0:
		k = 0.82
	elif h > 22.0:
		k = 1.12
	return k

func _make_door(i: int) -> Node3D:
	var sp: Dictionary = spots[i]
	var root := Node3D.new()
	root.name = "HomeDoor_%d" % i
	add_child(root)
	root.global_position = (sp["pos"] as Vector3)
	root.rotation.y = float(sp["yaw"])
	var k := entrance_scale(i)
	var d := BQHomeKit.place(root, entrance_piece(i), Vector3(0, 0, 0.02), 0.0)
	if d == null:
		d = BQHomeKit.place(root, "door", Vector3(0, 0, 0.03), 0.0)
	if d != null:
		d.scale = Vector3.ONE * k
	var kind := String(building(i)[3])
	var house := kind == "house"
	var l := Label3D.new()
	l.text = "%s  %d" % [kind_label(kind), i + 1]
	l.font_size = 64
	l.pixel_size = 0.006
	l.outline_size = 14
	l.position = Vector3(0, (4.42 if house else 4.35) * k, (2.66 if house else 2.62) * k)
	l.modulate = Color(1, 0.95, 0.85) if house else Color(0.9, 0.97, 1.0)
	l.outline_modulate = Color(0, 0, 0, 0.8)
	l.shaded = false
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	root.add_child(l)
	for sx in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.84, 0.6)
		lamp.light_energy = 0.8
		lamp.omni_range = 5.0
		lamp.position = Vector3(sx * 2.05, 2.3, 0.5) * k if house else Vector3(sx * 1.8, 3.7, 1.6) * k
		root.add_child(lamp)
	var leaves := []
	if d != null:
		for nm in ["DoorLeafL", "DoorLeafR", "DoorLeaf"]:
			var lf := d.find_child(nm, true, false)
			if lf != null:
				leaves.append(lf)
	root.set_meta("leaves", leaves)
	root.set_meta("leaf", leaves[0] if not leaves.is_empty() else null)
	root.set_meta("scale", k)
	return root

func door_point(i: int) -> Vector3:
	var sp: Dictionary = spots.get(i, {})
	if sp.is_empty() or not bool(sp.get("ok", false)):
		return Vector3.INF
	var yaw := float(sp["yaw"])
	return (sp["pos"] as Vector3) + Vector3(sin(yaw), 0, cos(yaw)) * 1.6

func _swing(door: Node3D, open: bool) -> void:
	if door == null or not is_instance_valid(door):
		return
	var tw: Tween
	for lf in door.get_meta("leaves", []):
		var leaf := lf as Node3D
		if leaf == null or not is_instance_valid(leaf):
			continue
		if tw == null:
			tw = door.create_tween().set_parallel(true)
		# left leaf turns one way, right leaf the other; both swing out onto the step
		var ang := -1.45 if String(leaf.name).ends_with("R") == false else 1.45
		tw.tween_property(leaf, "rotation:y", ang if open else 0.0, 0.5).set_trans(Tween.TRANS_SINE)

# ================================================================== context
func is_inside(p: Vector3) -> bool:
	return current >= 0 and absf(p.y - ORIGIN.y) < 12.0 and Vector2(p.x - ORIGIN.x, p.z - ORIGIN.z).length() < 30.0

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() if absf(a.y - b.y) < 3.0 else INF

## {"label", "homes": true, "act", ...} or {}.
func context_at(p: Vector3) -> Dictionary:
	if is_inside(p):
		if _flat(p, home.to_global(home.get_meta("exit_point"))) < 1.6:
			return {"label": "LEAVE " + kind_label(String(building(current)[3])), "homes": true, "act": "leave"}
		if home.has_meta("roof_point") and p.distance_to(home.to_global(home.get_meta("roof_point"))) < 1.7:
			return {"label": String(home.get_meta("roof_label", "GO UP TO THE ROOF")), "homes": true, "act": "roof"}
	# appliances: homes and the public rooms
	var best: Node3D
	var bd := 1.45
	for n in get_tree().get_nodes_in_group("bq_appliances"):
		var a := n as Node3D
		if a == null or not a.is_visible_in_tree():
			continue
		var d := _flat(p, a.to_global(a.get_meta("point", Vector3.ZERO)))
		if d < bd:
			bd = d
			best = a
	if best != null:
		return {"label": _appliance_label(best), "homes": true, "act": "use", "node": best}
	if current < 0 and roof_hut != null and is_instance_valid(roof_hut) and roof_i >= 0:
		if p.distance_to(roof_hut.to_global(roof_hut.get_meta("door_point"))) < 1.8:
			return {"label": "GO DOWNSTAIRS", "homes": true, "act": "down"}
	if current < 0 and p.y > -40.0:
		for i in doors:
			if _flat(p, door_point(i)) < 2.4:
				return {"label": "ENTER " + kind_label(String(building(i)[3])), "homes": true, "act": "enter", "i": i}
	return {}

func _appliance_label(a: Node3D) -> String:
	match String(a.get_meta("kind")):
		"tv": return "CHANGE CHANNEL"
		"fridge": return "OPEN FRIDGE"
		"sink", "cooler": return "DRINK WATER"
		"kettle": return "MAKE TEA"
		"microwave": return "HEAT FOOD"
		"wardrobe": return "CLOSE WARDROBE" if bool(a.get_meta("open", false)) else "OPEN WARDROBE"
		"lamp": return "LAMP OFF" if bool(a.get_meta("on", true)) else "LAMP ON"
		"bed": return "SLEEP"
		"vending": return "BUY SNACK"
	return "USE"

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

# ================================================================== actions
func do_action(ctx: Dictionary) -> void:
	if _busy:
		return
	match String(ctx.get("act", "")):
		"enter": enter(int(ctx["i"]))
		"leave": leave()
		"use": use(ctx["node"])
		"roof": go_to_roof()
		"down": go_downstairs()

func enter(i: int) -> void:
	_busy = true
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null:
		sfx.play("door_open", null, -4.0)
	_swing(doors.get(i), true)
	await get_tree().create_timer(0.35).timeout
	await interact._fade(true)
	current = i
	_build_interior(i)
	player.global_position = home.to_global(home.get_meta("spawn")) + Vector3(0, interact._player_feet_offset(), 0)
	player.velocity = Vector3.ZERO
	player.set("camera_yaw", 0.0)
	interact._set_city_lights(false)
	_indoor_light()
	_swing(doors.get(i), false)
	await interact._fade(false)
	_busy = false
	var who := interact.hero_name() as String
	var kind := String(building(i)[3])
	interact.say(null, kind_label(kind), ("Welcome home, %s! Make yourself comfortable - the fridge is full." if kind != "office" else "Welcome to Landly Towers, %s.") % who, [], 3.5)

func leave() -> void:
	if current < 0:
		return
	_busy = true
	if not (interact.seated as Dictionary).is_empty():
		interact.stand_up()
	var i := current
	await interact._fade(true)
	_close()
	interact._set_city_lights(true)
	_outdoor_light()
	var dp := door_point(i)
	if dp != Vector3.INF:
		player.global_position = dp + Vector3(0, 0.2 + interact._player_feet_offset(), 0) + Vector3(sin(float(spots[i]["yaw"])), 0, cos(float(spots[i]["yaw"]))) * 0.6
		player.set("camera_yaw", float(spots[i]["yaw"]) + PI)
	player.velocity = Vector3.ZERO
	await interact._fade(false)
	_busy = false

func _close() -> void:
	if home != null and is_instance_valid(home):
		home.queue_free()
	home = null
	seats.clear()
	current = -1

var _env_saved := {}

func _env() -> Environment:
	var scene := get_tree().current_scene
	var env_node := scene.get_node_or_null("Environment") as WorldEnvironment if scene != null else null
	return env_node.environment if env_node != null else null

## Indoor exposure: soft warm fill, no outdoor bloom, so white walls and marble keep their texture.
func _indoor_light() -> void:
	var env := _env()
	if env == null:
		return
	_env_saved = {"exp": env.tonemap_exposure, "glow": env.glow_intensity, "bloom": env.glow_bloom}
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.93, 0.84)
	env.ambient_light_energy = 0.32
	env.tonemap_exposure = 0.9
	env.glow_intensity = 0.25
	env.glow_bloom = 0.0

func _outdoor_light() -> void:
	var env := _env()
	if env == null or _env_saved.is_empty():
		return
	env.tonemap_exposure = float(_env_saved["exp"])
	env.glow_intensity = float(_env_saved["glow"])
	env.glow_bloom = float(_env_saved["bloom"])
	_env_saved = {}

func use(a: Node3D) -> void:
	if a == null or not is_instance_valid(a):
		return
	var kind := String(a.get_meta("kind"))
	match kind:
		"tv":
			if a.has_method("next_channel"):
				var nm: String = a.next_channel()
				interact.say(null, "TV", "Channel: %s" % nm, [], 1.6)
		"fridge":
			_fridge(a, true)
			var opts: Array = []
			for f in FOODS:
				var fn: String = f[0]; var heal: int = f[1]; var prop: String = f[2]
				opts.append(["EAT " + fn, func(): _consume(a, "You eat some %s. Delicious!" % fn.to_lower(), heal, prop, true)])
			for f in FRIDGE_DRINKS:
				var dn: String = f[0]; var dh: int = f[1]; var dp: String = f[2]
				opts.append(["DRINK " + dn, func(): _consume(a, "Ahh, %s." % dn.to_lower(), dh, dp, false)])
			opts.append(["CLOSE FRIDGE", func(): _fridge(a, false)])
			interact.say(null, "FRIDGE", "Rice, sandwiches, fruit, juice, milk and cold water. What will you have?", opts)
		"sink", "cooler":
			_consume(null, "Fresh cold water.", 6, "juice_glass", false)
		"kettle":
			var sfx := get_node_or_null("/root/BQSfx")
			if sfx != null:
				sfx.play("computer", a.global_position, -10.0)
			interact.say(null, "KITCHEN", "The kettle boils... a hot cup of tea.", [], 2.5)
			await get_tree().create_timer(1.2).timeout
			_consume(null, "", 10, "juice_glass", false)
		"microwave":
			var door := a.find_child("MicroDoor", true, false) as Node3D
			interact.say(null, "KITCHEN", "Heating your jollof rice... ding!", [], 3.0)
			if door != null:
				var tw := a.create_tween()
				tw.tween_property(door, "rotation:y", -1.5, 0.35)
				tw.tween_interval(0.5)
				tw.tween_property(door, "rotation:y", 0.0, 0.35)
			await get_tree().create_timer(2.2).timeout
			_consume(null, "", 32, "plate_food", true)
		"wardrobe":
			var open := not bool(a.get_meta("open", false))
			a.set_meta("open", open)
			var l := a.find_child("WardrobeDoorL", true, false) as Node3D
			var r := a.find_child("WardrobeDoorR", true, false) as Node3D
			var tw2 := a.create_tween().set_parallel(true)
			if l != null: tw2.tween_property(l, "rotation:y", 1.7 if open else 0.0, 0.5)
			if r != null: tw2.tween_property(r, "rotation:y", -1.7 if open else 0.0, 0.5)
		"lamp":
			var on := not bool(a.get_meta("on", true))
			a.set_meta("on", on)
			var lt := a.get_meta("light", null) as Light3D
			if lt != null and is_instance_valid(lt):
				lt.visible = on
		"bed":
			_busy = true
			await interact._fade(true)
			if player.has_method("heal"):
				player.heal(1000)
			await get_tree().create_timer(1.2).timeout
			await interact._fade(false)
			_busy = false
			interact.say(null, interact.hero_name(), "What a good sleep. Fully rested!", [], 3.0)
		"vending":
			var opts2: Array = []
			for s in [["VOLT COLA", 3, 12, "juice_glass", false], ["CHIN CHIN SNACK", 2, 10, "plate_food", true], ["WATER", 1, 6, "juice_glass", false]]:
				var sn: String = s[0]; var price: int = s[1]; var sh: int = s[2]; var spp: String = s[3]; var food: bool = s[4]
				opts2.append(["%s • %d" % [sn, price], func():
					if interact._spend(price):
						_consume(null, "Enjoy your %s!" % sn.to_lower(), sh, spp, food)
					else:
						interact.say(null, "VENDING", "Not enough coins.", [], 2.0)])
			opts2.append(["NO THANKS", func(): interact.close_dialog()])
			interact.say(null, "VENDING", "Cold drinks and snacks.", opts2)

func _fridge(a: Node3D, open: bool) -> void:
	var door := a.find_child("FridgeDoor", true, false) as Node3D
	if door == null:
		return
	var tw := a.create_tween()
	tw.tween_property(door, "rotation:y", -1.9 if open else 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	var lt := a.get_meta("light", null) as Light3D
	if lt != null and is_instance_valid(lt):
		lt.visible = open

func _consume(fridge: Node3D, line: String, heal: int, prop: String, food: bool) -> void:
	if fridge != null:
		_fridge(fridge, false)
	if line != "":
		interact.say(null, interact.hero_name(), line, [], 2.5)
	if interact.has_method("consume"):
		interact.consume(heal, prop, food)

# ================================================================== interiors
func _build_interior(i: int) -> void:
	_close()
	current = i
	_rng.seed = 7919 * (i + 1)
	home = Node3D.new()
	home.name = "Home_%d" % i
	add_child(home)
	home.global_position = ORIGIN
	if String(building(i)[3]) == "office":
		_office(i)
	else:
		_house(i)
	var gfx := get_node_or_null("/root/BQGraphics")
	if gfx != null:
		gfx.tune_interior_auto(home)

func _solid(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null, yaw := 0.0) -> MeshInstance3D:
	var par := parent if parent != null else home
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	par.add_child(mi)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	mi.add_child(sb)
	return mi

func _vis(size: Vector3, pos: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	(parent if parent != null else home).add_child(mi)
	return mi

## Invisible blocker so the hero walks around furniture, not through it.
func _block(size: Vector3, pos: Vector3, yaw := 0.0) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	sb.position = pos + Vector3(0, size.y * 0.5, 0)
	sb.rotation.y = yaw
	home.add_child(sb)

func _put(piece: String, pos: Vector3, yaw := 0.0, swaps := {}, block := Vector3.ZERO) -> Node3D:
	var n := BQHomeKit.place(home, piece, pos, yaw, swaps)
	if block != Vector3.ZERO:
		_block(block, pos, yaw)
	return n

func _appliance(n: Node3D, kind: String, point_world_local: Vector3) -> void:
	if n == null:
		return
	n.set_meta("kind", kind)
	n.set_meta("point", n.to_local(home.to_global(point_world_local)))
	n.add_to_group("bq_appliances")

func _seat(local: Vector3, yaw: float, h := 0.5) -> void:
	seats.append({"pos": home.to_global(local) + Vector3(0, h, 0), "yaw": yaw, "taken": false, "h": h})

func _seat_on(piece: Node3D, local_pts: Array, h := 0.5) -> void:
	for lp in local_pts:
		var g := piece.to_global(lp)
		seats.append({"pos": Vector3(g.x, g.y + h, g.z), "yaw": piece.rotation.y, "taken": false, "h": h})

func _light(pos: Vector3, col: Color, energy: float, rng: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.shadow_enabled = shadow
	home.add_child(l)
	return l

func _window(center: Vector3, w: float, h: float, yaw: float, view: String) -> void:
	## a window on a wall (centre on the wall's inner face): frame, mullions, sill, the city outside, daylight
	var wn := Node3D.new()
	wn.position = center
	wn.rotation.y = yaw
	home.add_child(wn)
	var vm := StandardMaterial3D.new()
	vm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var vp := VIEW_DIR + view + ".jpg"
	if ResourceLoader.exists(vp):
		vm.albedo_texture = load(vp)
	vm.albedo_color = Color(1.05, 1.05, 1.05)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	q.mesh = qm
	q.material_override = vm
	q.position = Vector3(0, 0, 0.012)
	wn.add_child(q)
	var frame := BQHomeKit.plain(Color(0.08, 0.08, 0.09), 0.4, 0.6)
	for s in [-1.0, 1.0]:
		_vis(Vector3(0.07, h + 0.14, 0.1), Vector3(s * (w * 0.5 + 0.035), 0, 0.04), frame, wn)
		_vis(Vector3(w + 0.14, 0.07, 0.1), Vector3(0, s * (h * 0.5 + 0.035), 0.04), frame, wn)
	var panes := maxi(1, int(round(w / 1.3)))
	for k in range(1, panes):
		_vis(Vector3(0.04, h, 0.06), Vector3(-w * 0.5 + w * k / panes, 0, 0.03), frame, wn)
	_vis(Vector3(w + 0.3, 0.04, 0.22), Vector3(0, -h * 0.5 - 0.06, 0.1), BQHomeKit.mat("M_marble"), wn)
	var glass := BQHomeKit.plain(Color(0.8, 0.9, 1.0, 0.12), 0.05, 0.0)
	_vis(Vector3(w, h, 0.01), Vector3(0, 0, 0.03), glass, wn)
	# daylight pouring in
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.2, 1.4)
	l.light_color = Color(0.92, 0.96, 1.0)
	l.light_energy = 0.6
	l.omni_range = 6.0
	wn.add_child(l)

func _resident(model: String, pos: Vector3, mode: String, face: Vector3) -> void:
	var file := PEOPLE_DIR + model + ".glb"
	if not ResourceLoader.exists(file):
		return
	var p := CharacterBody3D.new()
	p.name = "Resident_%s" % model
	p.set_script(HUMAN_NPC)
	p.set_meta("npc_model", load(file))
	var w := home.to_global(pos)
	p.set_meta("npc_path", [w])
	p.set_meta("npc_mode", mode)
	p.set_meta("npc_seed", 5000 + current)
	p.set_meta("npc_face", home.to_global(face))
	p.set_meta("npc_speed", 1.0)
	p.set_meta("speaker_kind", "citizen")
	home.add_child(p)
	p.global_position = w

func _shell(W: float, D: float, H: float, floor_mat: Material, wall_mat: Material, hole := Rect2()) -> void:
	_solid(Vector3(W + 0.4, 0.2, D + 0.4), Vector3(0, -0.1, 0), floor_mat)
	var ceil_mat := BQHomeKit.mat("plaster", Color(0.95, 0.95, 0.94))
	if hole.has_area():
		# ceiling in four pieces around the stairwell opening (hole is x/z in room space)
		var x0 := -W * 0.5 - 0.2
		var x1 := W * 0.5 + 0.2
		var z0 := -D * 0.5 - 0.2
		var z1 := D * 0.5 + 0.2
		var hx0 := hole.position.x
		var hx1 := hole.end.x
		var hz0 := hole.position.y
		var hz1 := hole.end.y
		for r in [[x0, x1, hz1, z1], [x0, x1, z0, hz0], [x0, hx0, hz0, hz1], [hx1, x1, hz0, hz1]]:
			var w: float = r[1] - r[0]
			var d: float = r[3] - r[2]
			if w > 0.05 and d > 0.05:
				_solid(Vector3(w, 0.2, d), Vector3((r[0] + r[1]) * 0.5, H + 0.1, (r[2] + r[3]) * 0.5), ceil_mat)
	else:
		_solid(Vector3(W + 0.4, 0.2, D + 0.4), Vector3(0, H + 0.1, 0), ceil_mat)
	_solid(Vector3(W, H, 0.2), Vector3(0, H * 0.5, -D * 0.5 - 0.1), wall_mat)
	_solid(Vector3(W, H, 0.2), Vector3(0, H * 0.5, D * 0.5 + 0.1), wall_mat)
	_solid(Vector3(0.2, H, D), Vector3(-W * 0.5 - 0.1, H * 0.5, 0), wall_mat)
	_solid(Vector3(0.2, H, D), Vector3(W * 0.5 + 0.1, H * 0.5, 0), wall_mat)
	var trim := BQHomeKit.plain(Color(0.95, 0.95, 0.93), 0.35)
	for z in [-D * 0.5 + 0.01, D * 0.5 - 0.01]:
		_vis(Vector3(W, 0.11, 0.025), Vector3(0, 0.055, z), trim)
		_vis(Vector3(W, 0.08, 0.06), Vector3(0, H - 0.04, z), trim)
	for x in [-W * 0.5 + 0.01, W * 0.5 - 0.01]:
		_vis(Vector3(0.025, 0.11, D), Vector3(x, 0.055, 0), trim)
		_vis(Vector3(0.06, 0.08, D), Vector3(x, H - 0.04, 0), trim)
	# recessed ceiling downlights
	var glow := BQHomeKit.plain(Color(1.0, 0.95, 0.85), 0.3, 0.0, 1.6)
	var ring := BQHomeKit.plain(Color(0.85, 0.85, 0.85), 0.3, 0.6)
	var x := -W * 0.5 + 1.8
	while x < W * 0.5 - 1.0:
		var z := -D * 0.5 + 1.8
		while z < D * 0.5 - 1.0:
			var c := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.07; cm.bottom_radius = 0.07; cm.height = 0.012
			c.mesh = cm
			c.material_override = glow
			c.position = Vector3(x, H - 0.006, z)
			home.add_child(c)
			var r := MeshInstance3D.new()
			var rm := CylinderMesh.new()
			rm.top_radius = 0.09; rm.bottom_radius = 0.09; rm.height = 0.006
			r.mesh = rm
			r.material_override = ring
			r.position = Vector3(x, H - 0.003, z)
			home.add_child(r)
			z += 3.0
		x += 3.0

func _house(i: int) -> void:
	var kind := String(building(i)[3])
	var W := 18.0
	var D := 13.0
	var H := 3.0
	var floors := ["oak_floor", "walnut_floor", "marble_tile"]
	var tints := [Color(0.9, 0.87, 0.82), Color(0.84, 0.8, 0.74), Color(0.76, 0.8, 0.74), Color(0.76, 0.8, 0.86), Color(0.88, 0.8, 0.7)]
	var fabrics := ["M_fabric_grey", "M_fabric_navy", "M_fabric_green", "M_fabric_sand"]
	var fk: String = floors[_rng.randi() % floors.size()] if kind == "house" else floors[_rng.randi() % 2]
	var wall := BQHomeKit.mat("plaster", tints[_rng.randi() % tints.size()])
	var sofa_fab: String = fabrics[_rng.randi() % fabrics.size()]
	var chair_mat := "M_leather_brown" if _rng.randf() < 0.5 else "M_leather_black"
	var view: String = VIEWS[_rng.randi() % VIEWS.size()]
	var stairs := is_multi_storey(i)
	var hole := Rect2(-W * 0.5, -D * 0.5, 6.6, 1.35) if stairs else Rect2()
	_shell(W, D, H, BQHomeKit.mat(fk, Color(0.92, 0.92, 0.92) if fk == "marble_tile" else Color(1, 1, 1), 0.9 if fk == "marble_tile" else -1.0), wall, hole)
	if stairs:
		_stairs(W, D, H, wall)
		_upstairs(W, D, H, wall, sofa_fab, view)
	# ---- entrance (south wall, +z)
	var front := _put("door", Vector3(1.2, 0, D * 0.5 - 0.02), PI)
	home.set_meta("exit_point", Vector3(1.2, 0, D * 0.5 - 0.9))
	home.set_meta("spawn", Vector3(1.2, 0.6, D * 0.5 - 1.6))
	if front != null:
		var leaf := front.find_child("DoorLeaf", true, false)
		if leaf != null:
			pass
	# ---- living room (west half)
	_put("rug", Vector3(-5.3, 0, 2.4), PI * 0.5)
	var tvu := _put("tv_unit", Vector3(-8.76, 0, 2.4), PI * 0.5, {}, Vector3(0.46, 0.6, 2.0))
	var tv := BQTv.new().setup(_rng.randi() % 4, 1.0)
	tv.position = Vector3(-8.96, 0.98, 2.4)
	tv.rotation.y = PI * 0.5
	home.add_child(tv)
	_appliance(tv, "tv", Vector3(-7.7, 0, 2.4))
	_put("bookshelf", Vector3(-8.81, 0, 0.3), PI * 0.5, {}, Vector3(1.2, 2.0, 0.36))
	_put("bookshelf", Vector3(-8.81, 0, 4.5), PI * 0.5, {}, Vector3(1.2, 2.0, 0.36))
	_put("coffee_table", Vector3(-5.6, 0, 2.4), PI * 0.5, {}, Vector3(1.2, 0.42, 0.62))
	var sofa := _put("sofa", Vector3(-3.35, 0, 2.4), -PI * 0.5, {"M_fabric_grey": sofa_fab}, Vector3(2.3, 0.8, 0.98))
	if sofa != null:
		_seat_on(sofa, [Vector3(-0.63, 0, 0.12), Vector3(0, 0, 0.12), Vector3(0.63, 0, 0.12)], 0.52)
	var a1 := _put("armchair", Vector3(-5.6, 0, 4.75), PI, {"M_leather_brown": chair_mat}, Vector3(0.86, 0.8, 0.86))
	var a2 := _put("armchair", Vector3(-5.6, 0, 0.05), 0.0, {"M_leather_brown": chair_mat}, Vector3(0.86, 0.8, 0.86))
	if a1 != null: _seat_on(a1, [Vector3(0, 0, 0.08)], 0.5)
	if a2 != null: _seat_on(a2, [Vector3(0, 0, 0.08)], 0.5)
	var lamp := _put("floor_lamp", Vector3(-2.9, 0, 4.4), 0.0)
	_lamp = _light(Vector3(-2.9, 1.5, 4.4), Color(1.0, 0.8, 0.55), 0.8, 4.5)
	if lamp != null:
		lamp.set_meta("light", _lamp)
		_appliance(lamp, "lamp", Vector3(-2.4, 0, 5.0))
	_put("plant", Vector3(-8.4, 0, 6.0), 0.0, {}, Vector3(0.5, 1.5, 0.5))
	_put("plant", Vector3(-8.4, 0, -1.3), 0.0, {}, Vector3(0.5, 1.5, 0.5))
	_window(Vector3(-5.3, 1.65, D * 0.5 - 0.005), 4.6, 2.1, PI, view)
	_put("curtains", Vector3(-5.3, 0, D * 0.5 - 0.14), PI)
	var art := _put("wall_art", Vector3(-5.3, 1.25, -D * 0.5 + 0.01), 0.0) if not stairs else null
	if art != null:
		var canvas := art.find_child("canvas*", true, false) as MeshInstance3D
		if canvas != null:
			canvas.material_override = _art_material()
	# ---- dining
	var table := _put("dining_table", Vector3(-0.6, 0, -3.6), 0.0, {}, Vector3(1.9, 0.78, 0.95))
	for k in 3:
		var x := -1.2 + k * 0.6
		var c1 := _put("dining_chair", Vector3(x, 0, -4.32), 0.0, {"M_fabric_sand": sofa_fab})
		var c2 := _put("dining_chair", Vector3(x, 0, -2.88), PI, {"M_fabric_sand": sofa_fab})
		if c1 != null: _seat_on(c1, [Vector3(0, 0, 0.02)], 0.5)
		if c2 != null: _seat_on(c2, [Vector3(0, 0, 0.02)], 0.5)
	for x in [-1.2, 0.0]:
		_put("pendant_lamp", Vector3(x, H, -3.6), 0.0)
	_light(Vector3(-0.6, 2.0, -3.6), Color(1.0, 0.85, 0.65), 0.9, 5.0)
	# ---- kitchen along the north wall
	var kz := -D * 0.5 + 0.31
	for x in [1.9, 2.5, 3.9, 5.1, 5.7, 6.3, 6.9, 7.5]:
		_put("base_cabinet", Vector3(x, 0, kz), 0.0)
	var sink := _put("sink_cabinet", Vector3(3.2, 0, kz), 0.0)
	_put("hob_cabinet", Vector3(4.5, 0, kz), 0.0)
	_block(Vector3(6.4, 0.95, 0.62), Vector3(4.8, 0, kz))
	_vis(Vector3(6.44, 0.04, 0.64), Vector3(4.8, 0.9, kz + 0.01), BQHomeKit.mat("M_granite"))
	_vis(Vector3(6.44, 0.6, 0.02), Vector3(4.8, 1.22, -D * 0.5 + 0.01), BQHomeKit.mat("subway_tile", Color(1, 1, 1), 1.8))
	for x in [1.9, 2.5, 3.9, 5.1, 5.7, 6.3, 6.9, 7.5]:
		_put("wall_cabinet", Vector3(x, 1.55, -D * 0.5 + 0.17), 0.0)
	_put("range_hood", Vector3(4.5, 1.62, -D * 0.5 + 0.25), 0.0)
	_window(Vector3(3.2, 1.75, -D * 0.5 + 0.005), 0.9, 0.9, 0.0, view)
	var fridge := _put("fridge", Vector3(8.45, 0, -D * 0.5 + 0.36), 0.0, {}, Vector3(0.8, 1.9, 0.7))
	if fridge != null:
		var fl := OmniLight3D.new()
		fl.position = Vector3(0, 1.4, 0.2)
		fl.light_color = Color(0.85, 0.92, 1.0)
		fl.light_energy = 0.8
		fl.omni_range = 2.0
		fl.visible = false
		fridge.add_child(fl)
		fridge.set_meta("light", fl)
		_appliance(fridge, "fridge", Vector3(8.3, 0, -D * 0.5 + 1.5))
	if sink != null:
		_appliance(sink, "sink", Vector3(3.2, 0, -D * 0.5 + 1.25))
	var micro := _put("microwave", Vector3(6.4, 0.92, kz - 0.04), 0.0)
	_appliance(micro, "microwave", Vector3(6.1, 0, -D * 0.5 + 1.25))
	var kettle := _put("kettle", Vector3(7.3, 0.92, kz), 0.0)
	_appliance(kettle, "kettle", Vector3(7.35, 0, -D * 0.5 + 1.25))
	# island with a marble top
	for x in [3.9, 4.5, 5.1, 5.7]:
		_put("base_cabinet", Vector3(x, 0, -3.95), 0.0)
	_vis(Vector3(2.7, 0.05, 1.0), Vector3(4.8, 0.905, -3.8), BQHomeKit.mat("M_marble"))
	_block(Vector3(2.7, 0.95, 1.0), Vector3(4.8, 0, -3.8))
	_put("pendant_lamp", Vector3(4.2, H, -3.8), 0.0)
	_put("pendant_lamp", Vector3(5.4, H, -3.8), 0.0)
	_put("plate_food", Vector3(4.4, 0.93, -3.7), 0.0)
	_put("juice_glass", Vector3(4.7, 0.93, -3.6), 0.0)
	_light(Vector3(5.0, 2.6, -4.5), Color(1.0, 0.95, 0.88), 1.0, 7.0)
	# ---- bedroom (south-east) behind a partition with a doorway
	var pw := BQHomeKit.mat("plaster", Color(0.88, 0.86, 0.82))
	_solid(Vector3(0.5, H, 0.12), Vector3(3.75, H * 0.5, 0.0), pw)
	_solid(Vector3(4.0, H, 0.12), Vector3(7.0, H * 0.5, 0.0), pw)
	_solid(Vector3(1.0, 0.8, 0.12), Vector3(4.5, H - 0.4, 0.0), pw)
	_solid(Vector3(0.12, H, D * 0.5), Vector3(3.5, H * 0.5, D * 0.25), pw)
	var bed := _put("bed", Vector3(7.85, 0, 3.3), -PI * 0.5, {"M_fabric_navy": sofa_fab if sofa_fab != "M_fabric_grey" else "M_fabric_navy"}, Vector3(1.8, 0.65, 2.2))
	_appliance(bed, "bed", Vector3(6.3, 0, 3.3))
	_put("nightstand", Vector3(8.7, 0, 2.05), -PI * 0.5, {}, Vector3(0.5, 0.56, 0.4))
	_put("nightstand", Vector3(8.7, 0, 4.55), -PI * 0.5, {}, Vector3(0.5, 0.56, 0.4))
	var wr := _put("wardrobe", Vector3(7.6, 0, 0.37), 0.0, {}, Vector3(1.8, 2.3, 0.6))
	_appliance(wr, "wardrobe", Vector3(7.6, 0, 1.35))
	var tv2 := BQTv.new().setup((_rng.randi() % 4) + 1, 0.8)
	tv2.position = Vector3(3.6, 1.1, 3.3)
	tv2.rotation.y = PI * 0.5
	home.add_child(tv2)
	_appliance(tv2, "tv", Vector3(4.6, 0, 3.3))
	_window(Vector3(6.2, 1.65, D * 0.5 - 0.005), 2.4, 1.8, PI, VIEWS[(VIEWS.find(view) + 2) % VIEWS.size()])
	_put("rug", Vector3(6.2, 0, 3.3), 0.0)
	_put("plant", Vector3(4.0, 0, 6.0), 0.0, {}, Vector3(0.5, 1.5, 0.5))
	# entrance hall: sideboard on the bedroom partition with art, a plant and a lamp
	_put("tv_unit", Vector3(3.2, 0, 2.6), -PI * 0.5, {"M_oak": "M_walnut"}, Vector3(0.46, 0.6, 2.0))
	var art2 := _put("wall_art", Vector3(3.43, 1.35, 2.6), -PI * 0.5)
	if art2 != null:
		art2.scale = Vector3(1.4, 1.4, 1.0)
		var cv := art2.find_child("canvas*", true, false) as MeshInstance3D
		if cv != null:
			cv.material_override = _art_material()
	_put("nightstand", Vector3(3.15, 0.54, 3.25), -PI * 0.5)
	_put("plant", Vector3(3.0, 0, 0.7), 0.0, {}, Vector3(0.5, 1.5, 0.5))
	_put("rug", Vector3(1.2, 0, 3.2), 0.0)
	_light(Vector3(6.5, 2.6, 3.3), Color(1.0, 0.88, 0.72), 0.85, 6.0)
	# main living light casts soft shadows (one shadowed light keeps phones fast)
	_light(Vector3(-4.5, 2.7, 1.5), Color(1.0, 0.93, 0.84), 1.1, 9.0, true)
	var sky := DirectionalLight3D.new()
	sky.rotation = Vector3(deg_to_rad(-55), deg_to_rad(20), 0)
	sky.light_energy = 0.35
	sky.light_color = Color(0.95, 0.97, 1.0)
	home.add_child(sky)
	# someone lives here: relaxing in the armchair watching TV
	if _rng.randf() < 0.75 and a2 != null:
		_resident(RESIDENTS[_rng.randi() % RESIDENTS.size()], Vector3(-5.6, 0.0, 0.13), "sit", Vector3(-8.0, 0, 2.4))
		for st in seats:
			if (st["pos"] as Vector3).distance_to(home.to_global(Vector3(-5.6, 0.5, 0.13))) < 0.5:
				st["taken"] = true

func _art_material() -> Material:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nuniform vec3 a; uniform vec3 b; uniform vec3 c;\nvoid fragment(){ vec2 u=UV; float w=sin(u.x*7.0+sin(u.y*5.0)*1.5)*0.5+0.5; float s=smoothstep(0.35,0.37,length(u-vec2(0.68,0.38))); vec3 col=mix(a,b,w); col=mix(c,col,s); ALBEDO=col; ROUGHNESS=0.8; }"
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("a", Color.from_hsv(_rng.randf(), 0.5, 0.8))
	m.set_shader_parameter("b", Color.from_hsv(_rng.randf(), 0.4, 0.95))
	m.set_shader_parameter("c", Color.from_hsv(_rng.randf(), 0.7, 0.6))
	return m

func _office(i: int) -> void:
	var W := 24.0
	var D := 16.0
	var H := 4.5
	_shell(W, D, H, BQHomeKit.mat("marble_tile", Color(0.86, 0.86, 0.86), 0.5), BQHomeKit.mat("plaster", Color(0.82, 0.83, 0.85)))
	_put("door", Vector3(0, 0, D * 0.5 - 0.02), PI)
	home.set_meta("exit_point", Vector3(0, 0, D * 0.5 - 0.9))
	home.set_meta("spawn", Vector3(0, 0.6, D * 0.5 - 1.8))
	var view: String = VIEWS[_rng.randi() % VIEWS.size()]
	for x in [-7.0, 7.0]:
		_window(Vector3(x, 2.1, D * 0.5 - 0.005), 7.0, 3.4, PI, view)
	# walnut feature wall with the company sign
	_vis(Vector3(10, H, 0.06), Vector3(0, H * 0.5, -D * 0.5 + 0.03), BQHomeKit.mat("M_walnut", Color(1, 1, 1), 0.6))
	var sign := Label3D.new()
	sign.text = "LANDLY TOWERS"
	sign.font_size = 110
	sign.modulate = Color(0.95, 0.82, 0.5)
	sign.position = Vector3(0, 3.3, -D * 0.5 + 0.08)
	sign.shaded = false
	home.add_child(sign)
	var desk := _put("reception_desk", Vector3(0, 0, -3.0), 0.0, {}, Vector3(3.0, 1.1, 0.9))
	_resident("business_01", Vector3(0.6, 0, -3.9), "idle", Vector3(0, 0, 4))
	# lifts
	for x in [-9.5, 9.5]:
		_vis(Vector3(1.8, 2.6, 0.06), Vector3(x, 1.3, -D * 0.5 + 0.04), BQHomeKit.mat("M_steel"))
		_vis(Vector3(0.02, 2.6, 0.08), Vector3(x, 1.3, -D * 0.5 + 0.05), BQHomeKit.plain(Color(0.1, 0.1, 0.1)))
		_vis(Vector3(0.3, 0.12, 0.03), Vector3(x, 2.85, -D * 0.5 + 0.06), BQHomeKit.plain(Color(1.0, 0.6, 0.2), 0.3, 0.0, 3.0))
	var lift_sign := Label3D.new()
	lift_sign.text = "LIFT  ▲ ROOF"
	lift_sign.font_size = 48
	lift_sign.modulate = Color(1.0, 0.85, 0.5)
	lift_sign.shaded = false
	lift_sign.position = Vector3(9.5, 3.15, -D * 0.5 + 0.08)
	home.add_child(lift_sign)
	home.set_meta("roof_point", Vector3(9.5, 0, -D * 0.5 + 1.0))
	home.set_meta("roof_label", "TAKE LIFT TO ROOF")
	# lounge
	for k in 2:
		var b := _put("lounge_bench", Vector3(-6.5, 0, -0.5 + k * 3.5), PI * 0.5, {}, Vector3(1.8, 0.46, 0.6))
		if b != null:
			_seat_on(b, [Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0)], 0.46)
	_put("rug", Vector3(-4.8, 0, 1.2), PI * 0.5)
	_put("coffee_table", Vector3(-4.8, 0, 1.2), PI * 0.5, {}, Vector3(1.2, 0.42, 0.62))
	for z in [-0.2, 2.6]:
		var a := _put("armchair", Vector3(-3.2, 0, z), -PI * 0.5, {"M_leather_brown": "M_leather_black"}, Vector3(0.86, 0.8, 0.86))
		if a != null: _seat_on(a, [Vector3(0, 0, 0.08)], 0.5)
	var tv := BQTv.new().setup(0, 1.7)
	tv.position = Vector3(-W * 0.5 + 0.06, 1.3, 1.2)
	tv.rotation.y = PI * 0.5
	home.add_child(tv)
	_appliance(tv, "tv", Vector3(-W * 0.5 + 2.6, 0, 1.2))
	var vend := _put("vending_machine", Vector3(W * 0.5 - 0.45, 0, 0.5), -PI * 0.5, {}, Vector3(0.9, 1.9, 0.8))
	_appliance(vend, "vending", Vector3(W * 0.5 - 1.6, 0, 0.5))
	var cool := _put("water_cooler", Vector3(W * 0.5 - 0.3, 0, 2.6), -PI * 0.5, {}, Vector3(0.35, 1.4, 0.35))
	_appliance(cool, "cooler", Vector3(W * 0.5 - 1.3, 0, 2.6))
	for p in [Vector3(-11, 0, -7), Vector3(11, 0, -7), Vector3(-11, 0, 7), Vector3(11, 0, 7), Vector3(-2.2, 0, -3.0), Vector3(2.2, 0, -3.0)]:
		_put("plant", p, 0.0, {}, Vector3(0.5, 1.5, 0.5))
	for x in [-6.0, 0.0, 6.0]:
		for z in [-4.0, 2.0]:
			_light(Vector3(x, H - 0.4, z), Color(1.0, 0.96, 0.9), 0.9, 9.0, x == 0.0 and z == 2.0)
	var sky := DirectionalLight3D.new()
	sky.rotation = Vector3(deg_to_rad(-55), deg_to_rad(20), 0)
	sky.light_energy = 0.4
	home.add_child(sky)


# ================================================================== stairs + roof
## More than one storey (taller than ROOF_MIN_H): the home gets a staircase up to a roof door.
func is_multi_storey(i: int) -> bool:
	return i >= 0 and i < BQBuildingsData.BUILDINGS.size() and (building(i)[1] as Vector3).y > ROOF_MIN_H

## A real staircase along the north wall: 16 oak steps (walkable ramp under them), glass balustrade,
## a landing at the top, a lit stair hall above the ceiling and a door marked ROOF.
func _stairs(W: float, D: float, H: float, wall_mat: Material) -> void:
	var n := 16
	var S := H + 0.2                  # top of the ceiling slab = upstairs floor level
	var rise := S / n
	var run := 0.28
	var zc := -D * 0.5 + 0.6          # centre line of the 1.2 m wide flight
	var xb := -W * 0.5 + 6.4          # bottom step (stairs climb toward the west wall)
	var tread := BQHomeKit.mat("oak_floor")
	var riser := BQHomeKit.plain(Color(0.96, 0.96, 0.94), 0.5)
	for k in n:
		var top := (k + 1) * rise
		var x := xb - (k + 0.5) * run
		_vis(Vector3(run, 0.04, 1.2), Vector3(x, top - 0.02, zc), tread)
		_vis(Vector3(run, top - 0.04, 1.16), Vector3(x, (top - 0.04) * 0.5, zc), riser)
	var x_top := xb - n * run
	# walkable slope under the steps (smooth climb, no snagging on each step)
	var dx := xb - x_top
	var L := sqrt(dx * dx + S * S)
	var ang := atan2(S, dx)
	var ramp := StaticBody3D.new()
	var rc := CollisionShape3D.new()
	var rs := BoxShape3D.new()
	rs.size = Vector3(L, 0.1, 1.2)
	rc.shape = rs
	ramp.add_child(rc)
	ramp.position = Vector3((xb + x_top) * 0.5, S * 0.5 - 0.05, zc)
	ramp.rotation.z = -ang
	home.add_child(ramp)
	# landing
	var lw := x_top - (-W * 0.5)
	_solid(Vector3(lw, 0.2, 1.3), Vector3(-W * 0.5 + lw * 0.5, S - 0.1, zc + 0.05), tread)
	# glass balustrade on the open side + steel handrail
	var glass := BQHomeKit.plain(Color(0.8, 0.9, 1.0), 0.05, 0.2)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.25
	var steel := BQHomeKit.plain(Color(0.75, 0.76, 0.78), 0.25, 0.9)
	var rail_z := zc + 0.62
	var gp := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(L, 0.9, 0.02)
	gp.mesh = gm
	gp.material_override = glass
	gp.position = Vector3((xb + x_top) * 0.5, S * 0.5 + 0.45, rail_z)
	gp.rotation.z = -ang
	home.add_child(gp)
	var hr := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(L, 0.05, 0.06)
	hr.mesh = hm
	hr.material_override = steel
	hr.position = Vector3((xb + x_top) * 0.5, S * 0.5 + 0.92, rail_z)
	hr.rotation.z = -ang
	home.add_child(hr)
	# invisible side guard where the flight is high enough to fall from
	var guard := StaticBody3D.new()
	var gc := CollisionShape3D.new()
	var gs := BoxShape3D.new()
	gs.size = Vector3(dx * 0.7, 2.4, 0.08)
	gc.shape = gs
	guard.add_child(gc)
	guard.position = Vector3(x_top + dx * 0.35, S * 0.5 + 0.9, rail_z + 0.03)
	home.add_child(guard)
	# stair hall above the ceiling: walls, ceiling, light
	var top_h := 2.9
	var hx0 := -W * 0.5
	var hx1 := -W * 0.5 + 6.6
	var hz1 := -D * 0.5 + 1.35
	# south wall of the hall with a doorway (x -8.7..-7.5, right off the landing) onto the upstairs floor
	var dw0 := -W * 0.5 + 0.3
	var dw1 := dw0 + 1.2
	_solid(Vector3(dw0 - hx0 + 0.1, top_h, 0.12), Vector3((hx0 - 0.1 + dw0) * 0.5, S + top_h * 0.5, hz1 + 0.06), wall_mat)
	_solid(Vector3(hx1 + 0.1 - dw1, top_h, 0.12), Vector3((dw1 + hx1 + 0.1) * 0.5, S + top_h * 0.5, hz1 + 0.06), wall_mat)
	_solid(Vector3(1.2, top_h - 2.2, 0.12), Vector3((dw0 + dw1) * 0.5, S + 2.2 + (top_h - 2.2) * 0.5, hz1 + 0.06), wall_mat)
	home.set_meta("upstairs_door", Vector3((dw0 + dw1) * 0.5, S, hz1 + 0.06))
	_solid(Vector3(6.8, top_h, 0.12), Vector3((hx0 + hx1) * 0.5, S + top_h * 0.5, -D * 0.5 - 0.06), wall_mat)
	_solid(Vector3(0.12, top_h, 1.6), Vector3(hx0 - 0.06, S + top_h * 0.5, -D * 0.5 + 0.67), wall_mat)
	_solid(Vector3(0.12, top_h, 1.6), Vector3(hx1 + 0.06, S + top_h * 0.5, -D * 0.5 + 0.67), wall_mat)
	_light(Vector3(-W * 0.5 + 3.3, S + top_h - 0.4, zc), Color(1.0, 0.92, 0.8), 0.9, 6.0)
	# roof door on the landing (north wall, facing into the house)
	var dxp := -W * 0.5 + lw * 0.5
	_put("door", Vector3(dxp, S, -D * 0.5 + 0.02), 0.0)
	var sign := Label3D.new()
	sign.text = "▲ ROOF"
	sign.font_size = 46
	sign.modulate = Color(1.0, 0.85, 0.5)
	sign.shaded = false
	sign.position = Vector3(dxp, S + 2.55, -D * 0.5 + 0.1)
	home.add_child(sign)
	home.set_meta("roof_point", Vector3(dxp, S, -D * 0.5 + 0.9))
	home.set_meta("roof_label", "GO UP TO THE ROOF")
	home.set_meta("stair_bottom", Vector3(xb + 0.6, 0, zc))

## The upper storey of a 2-storey house: walls, ceiling and a real floor you walk around on -
## a family lounge with a balcony window (west) and the master bedroom with its en-suite (east).
func _upstairs(W: float, D: float, H: float, wall_mat: Material, fab: String, view: String) -> void:
	var y0 := H + 0.2                 # floor level upstairs (top of the ground-floor ceiling)
	var UH := 2.9
	var hz1 := -D * 0.5 + 1.35        # south wall of the stair hall
	var hx1 := -W * 0.5 + 6.6         # east wall of the stair hall
	var flo := BQHomeKit.mat("walnut_floor")
	_vis(Vector3(W, 0.02, D * 0.5 - hz1), Vector3(0, y0 + 0.01, (hz1 + D * 0.5) * 0.5), flo)
	_vis(Vector3(W * 0.5 - hx1, 0.02, hz1 + D * 0.5), Vector3((hx1 + W * 0.5) * 0.5, y0 + 0.01, (hz1 - D * 0.5) * 0.5), flo)
	# outer walls and one ceiling over the whole storey (the stair hall included)
	_solid(Vector3(W, UH, 0.2), Vector3(0, y0 + UH * 0.5, D * 0.5 + 0.1), wall_mat)
	_solid(Vector3(W * 0.5 - hx1, UH, 0.2), Vector3((hx1 + W * 0.5) * 0.5, y0 + UH * 0.5, -D * 0.5 - 0.1), wall_mat)
	_solid(Vector3(0.2, UH, D), Vector3(-W * 0.5 - 0.1, y0 + UH * 0.5, 0), wall_mat)
	_solid(Vector3(0.2, UH, D), Vector3(W * 0.5 + 0.1, y0 + UH * 0.5, 0), wall_mat)
	_solid(Vector3(W + 0.4, 0.2, D + 0.4), Vector3(0, y0 + UH + 0.1, 0), BQHomeKit.mat("plaster", Color(0.95, 0.95, 0.94)))
	var trim := BQHomeKit.plain(Color(0.95, 0.95, 0.93), 0.35)
	_vis(Vector3(W, 0.11, 0.025), Vector3(0, y0 + 0.055, D * 0.5 - 0.01), trim)
	var sign := Label3D.new()
	sign.text = "UPSTAIRS"
	sign.font_size = 40
	sign.modulate = Color(1.0, 0.85, 0.5)
	sign.shaded = false
	sign.position = Vector3(-W * 0.5 + 0.9, y0 + 2.5, hz1 + 0.14)
	home.add_child(sign)
	# ---- family lounge (west): sofa, armchair, TV, bookshelf, balcony window
	_put("rug", Vector3(-5.0, y0, 2.0), 0.0)
	var sofa := _put("sofa", Vector3(-5.0, y0, 4.9), PI, {"M_fabric_grey": fab}, Vector3(2.3, 0.8, 0.98))
	if sofa != null:
		_seat_on(sofa, [Vector3(-0.63, 0, 0.12), Vector3(0, 0, 0.12), Vector3(0.63, 0, 0.12)], 0.52)
	_put("coffee_table", Vector3(-5.0, y0, 3.2), 0.0, {}, Vector3(1.2, 0.42, 0.62))
	var tv := BQTv.new().setup(_rng.randi() % 4, 1.0)
	tv.position = Vector3(-5.0, y0 + 1.3, hz1 + 0.18)
	home.add_child(tv)
	_appliance(tv, "tv", Vector3(-5.0, y0, -3.0))
	var ac := _put("armchair", Vector3(-8.2, y0, 2.4), PI * 0.5, {}, Vector3(0.86, 0.8, 0.86))
	if ac != null: _seat_on(ac, [Vector3(0, 0, 0.08)], 0.5)
	_put("bookshelf", Vector3(-8.81, y0, -1.6), PI * 0.5, {}, Vector3(1.2, 2.0, 0.36))
	var lamp := _put("floor_lamp", Vector3(-8.4, y0, 4.9), 0.0)
	var ll := _light(Vector3(-8.4, y0 + 1.5, 4.9), Color(1.0, 0.8, 0.55), 0.7, 4.5)
	if lamp != null:
		lamp.set_meta("light", ll)
		_appliance(lamp, "lamp", Vector3(-7.8, y0, 5.4))
	_put("plant", Vector3(-1.6, y0, 5.8), 0.0, {}, Vector3(0.5, 1.5, 0.5))
	_put("plant", Vector3(-3.0, y0, -4.4), 0.0, {}, Vector3(0.5, 1.5, 0.5))
	_window(Vector3(-5.0, y0 + 1.45, D * 0.5 - 0.005), 4.2, 2.3, PI, view)
	_put("curtains", Vector3(-5.0, y0, D * 0.5 - 0.14), PI)
	_light(Vector3(-4.5, y0 + UH - 0.4, 1.0), Color(1.0, 0.93, 0.84), 0.95, 9.0)
	# ---- partition with a doorway into the master bedroom (east)
	var pw := BQHomeKit.mat("plaster", Color(0.88, 0.86, 0.82))
	_solid(Vector3(0.12, UH, 4.6), Vector3(1.5, y0 + UH * 0.5, -D * 0.5 + 2.3), pw)
	_solid(Vector3(0.12, UH, D - 6.0), Vector3(1.5, y0 + UH * 0.5, D * 0.5 - (D - 6.0) * 0.5), pw)
	_solid(Vector3(0.12, UH - 2.2, 1.4), Vector3(1.5, y0 + 2.2 + (UH - 2.2) * 0.5, -D * 0.5 + 5.3), pw)
	var bed := _put("bed", Vector3(7.85, y0, 2.4), -PI * 0.5, {"M_fabric_navy": fab if fab != "M_fabric_grey" else "M_fabric_navy"}, Vector3(1.8, 0.65, 2.2))
	_appliance(bed, "bed", Vector3(6.3, y0, 2.4))
	_put("nightstand", Vector3(8.7, y0, 1.15), -PI * 0.5, {}, Vector3(0.5, 0.56, 0.4))
	_put("nightstand", Vector3(8.7, y0, 3.65), -PI * 0.5, {}, Vector3(0.5, 0.56, 0.4))
	_put("rug", Vector3(6.0, y0, 2.4), 0.0)
	var wr := _put("wardrobe", Vector3(3.0, y0, -D * 0.5 + 0.37), 0.0, {}, Vector3(1.8, 2.3, 0.6))
	_appliance(wr, "wardrobe", Vector3(3.0, y0, -D * 0.5 + 1.35))
	# en-suite corner: vanity basin you can drink from
	var van := _put("bath_vanity", Vector3(7.2, y0, -D * 0.5 + 0.3), 0.0, {}, Vector3(1.2, 0.9, 0.55))
	_appliance(van, "sink", Vector3(7.2, y0, -D * 0.5 + 1.3))
	_vis(Vector3(3.0, 1.4, 0.02), Vector3(7.2, y0 + 1.4, -D * 0.5 + 0.01), BQHomeKit.mat("subway_tile", Color(1, 1, 1), 1.8))
	_put("plant", Vector3(2.2, y0, 5.8), 0.0, {}, Vector3(0.5, 1.5, 0.5))
	_window(Vector3(5.6, y0 + 1.45, D * 0.5 - 0.005), 3.0, 2.0, PI, VIEWS[(VIEWS.find(view) + 1) % VIEWS.size()])
	_put("curtains", Vector3(5.6, y0, D * 0.5 - 0.14), PI)
	_light(Vector3(5.5, y0 + UH - 0.4, 1.5), Color(1.0, 0.88, 0.72), 0.85, 7.0)
	# study corner in the lounge and a TV facing the bed
	_put("dining_table", Vector3(-1.6, y0, -3.7), 0.0, {}, Vector3(1.9, 0.78, 0.95))
	var oc := _put("office_chair", Vector3(-1.6, y0, -2.85), PI)
	if oc != null: _seat_on(oc, [Vector3(0, 0, 0)], 0.5)
	_put("bookshelf", Vector3(1.25, y0, -3.7), -PI * 0.5, {}, Vector3(1.2, 2.0, 0.36))
	_put("floor_lamp", Vector3(-3.0, y0, -4.4), 0.0)
	_light(Vector3(-1.6, y0 + 1.9, -3.7), Color(1.0, 0.9, 0.75), 0.6, 4.0)
	var a2 := _put("armchair", Vector3(-2.2, y0, 2.4), -PI * 0.5, {}, Vector3(0.86, 0.8, 0.86))
	if a2 != null: _seat_on(a2, [Vector3(0, 0, 0.08)], 0.5)
	_put("plant", Vector3(1.0, y0, 0.8), 0.0, {}, Vector3(0.5, 1.5, 0.5))
	var tvb := BQTv.new().setup((_rng.randi() % 4) + 1, 0.8)
	tvb.position = Vector3(1.6, y0 + 1.2, 2.4)
	tvb.rotation.y = PI * 0.5
	home.add_child(tvb)
	_appliance(tvb, "tv", Vector3(2.6, y0, 2.4))
	_put("armchair", Vector3(4.2, y0, 5.6), PI * 0.75, {}, Vector3(0.86, 0.8, 0.86))
	home.set_meta("upstairs_y", y0)
	home.set_meta("upstairs_bed", Vector3(6.3, y0, 2.4))
	# someone may be relaxing upstairs too
	if _rng.randf() < 0.5 and sofa != null:
		_resident(RESIDENTS[_rng.randi() % RESIDENTS.size()], Vector3(-5.0, y0, 4.77), "sit", Vector3(-5.0, y0, -3.0))
		for st in seats:
			if (st["pos"] as Vector3).distance_to(home.to_global(Vector3(-5.0, y0 + 0.52, 4.78))) < 0.5:
				st["taken"] = true

## Point on top of building i (raycast so parapets, roof gardens and slopes are respected).
func roof_top(i: int) -> Vector3:
	var b := building(i)
	var c: Vector3 = b[0]
	var sz: Vector3 = b[1]
	var top := c.y + sz.y
	var space := get_viewport().world_3d.direct_space_state if get_viewport() != null else null
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, top + 25.0, c.z), Vector3(c.x, top - 6.0, c.z), 1)
		if player != null:
			q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			return hit["position"]
	return Vector3(c.x, top, c.z)

## Walk up the stairs (or ride the lift) and come out on the building's own roof.
func go_to_roof() -> void:
	if current < 0 or _busy:
		return
	_busy = true
	var i := current
	var sfx := get_node_or_null("/root/BQSfx")
	if sfx != null:
		sfx.play("door_open", null, -4.0)
	await interact._fade(true)
	if not (interact.seated as Dictionary).is_empty():
		interact.stand_up()
	_close()
	interact._set_city_lights(true)
	_outdoor_light()
	await get_tree().physics_frame
	var top := roof_top(i)
	_make_roof_hut(i, top)
	var yaw: float = roof_hut.rotation.y
	var out := roof_hut.to_global(roof_hut.get_meta("door_point")) + Vector3(sin(yaw), 0, cos(yaw)) * 0.6
	player.global_position = out + Vector3(0, 0.25 + interact._player_feet_offset(), 0)
	player.velocity = Vector3.ZERO
	player.set("camera_yaw", yaw + PI)
	await interact._fade(false)
	_busy = false
	interact.say(null, "ROOFTOP", "You're on the roof, %s. Take aim from up here - snipers zoom with SCOPE." % interact.hero_name(), [], 3.0)

func go_downstairs() -> void:
	if roof_i < 0 or _busy:
		return
	_busy = true
	var i := roof_i
	await interact._fade(true)
	if roof_hut != null and is_instance_valid(roof_hut):
		roof_hut.queue_free()
	roof_hut = null
	roof_i = -1
	current = i
	_build_interior(i)
	var rp: Vector3 = home.get_meta("roof_point", home.get_meta("spawn"))
	player.global_position = home.to_global(rp + Vector3(0, 0.6, 0.4)) + Vector3(0, interact._player_feet_offset(), 0)
	player.velocity = Vector3.ZERO
	player.set("camera_yaw", PI)
	interact._set_city_lights(false)
	_indoor_light()
	await interact._fade(false)
	_busy = false

## Small stair hut with a door on the roof (so the way back down is obvious).
func _make_roof_hut(i: int, top: Vector3) -> void:
	if roof_hut != null and is_instance_valid(roof_hut):
		roof_hut.queue_free()
	var b := building(i)
	var sz: Vector3 = b[1]
	var yaw: float = b[2]
	roof_hut = Node3D.new()
	roof_hut.name = "RoofHut_%d" % i
	add_child(roof_hut)
	# set back toward a corner so the middle of the roof stays open
	var off := Vector3(-sz.x * 0.25, 0, -sz.z * 0.25).rotated(Vector3.UP, yaw)
	var hp := top + off
	var space := get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(hp + Vector3(0, 20, 0), hp + Vector3(0, -6, 0), 1, [player.get_rid()])
	var hit := space.intersect_ray(q)
	if not hit.is_empty() and absf(float(hit["position"].y) - top.y) < 2.5:
		hp = hit["position"]
	else:
		hp = top
	roof_hut.global_position = hp
	roof_hut.rotation.y = yaw
	roof_i = i
	var wall := BQHomeKit.mat("plaster", Color(0.78, 0.78, 0.76))
	var cap := BQHomeKit.plain(Color(0.25, 0.26, 0.28), 0.6, 0.3)
	for w in [[Vector3(2.6, 2.7, 0.15), Vector3(0, 1.35, -1.2)], [Vector3(0.15, 2.7, 2.4), Vector3(-1.25, 1.35, 0)], [Vector3(0.15, 2.7, 2.4), Vector3(1.25, 1.35, 0)],
			[Vector3(0.75, 2.7, 0.15), Vector3(-0.92, 1.35, 1.2)], [Vector3(0.75, 2.7, 0.15), Vector3(0.92, 1.35, 1.2)], [Vector3(1.1, 0.4, 0.15), Vector3(0, 2.5, 1.2)]]:
		_solid(w[0], w[1], wall, roof_hut)
	_solid(Vector3(2.9, 0.18, 2.7), Vector3(0, 2.79, 0), cap, roof_hut)
	BQHomeKit.place(roof_hut, "door", Vector3(0, 0, 1.18), PI)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.4, 1.6)
	lamp.light_color = Color(1.0, 0.85, 0.6)
	lamp.light_energy = 0.9
	lamp.omni_range = 5.0
	roof_hut.add_child(lamp)
	var sign := Label3D.new()
	sign.text = "STAIRS ▼"
	sign.font_size = 52
	sign.modulate = Color(1.0, 0.85, 0.5)
	sign.shaded = false
	sign.position = Vector3(0, 2.45, 1.3)
	roof_hut.add_child(sign)
	roof_hut.set_meta("door_point", Vector3(0, 0, 1.9))

# ================================================================== public rooms get TVs and vending
## Called by scripts/landly_interiors.gd after a public room is built.
static func furnish_public(room: Node3D, id: String, size: Vector3) -> void:
	if id in ["neon_club"]:
		return
	var tv := BQTv.new().setup(0 if id in ["police", "hospital", "airport", "bq_hq", "hotel"] else 1, 1.6)
	tv.position = Vector3(size.x * 0.3, 2.2, -size.z * 0.5 + 0.26)
	room.add_child(tv)
	tv.set_meta("kind", "tv")
	tv.set_meta("point", Vector3(0, -2.2, 2.4))
	tv.add_to_group("bq_appliances")
	if id in ["hospital", "airport", "police", "stadium", "hotel", "bq_hq", "daily_mart", "casino"]:
		var v := BQHomeKit.place(room, "vending_machine", Vector3(size.x * 0.5 - 0.65, 0, size.z * 0.18), -PI * 0.5)
		if v != null:
			v.set_meta("kind", "vending")
			v.set_meta("point", Vector3(0, 0, 1.2))
			v.add_to_group("bq_appliances")
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(0.9, 1.9, 0.8)
			cs.shape = sh
			cs.position = Vector3(0, 0.95, 0)
			sb.add_child(cs)
			v.add_child(sb)
		var c := BQHomeKit.place(room, "water_cooler", Vector3(size.x * 0.5 - 0.5, 0, size.z * 0.18 + 1.6), -PI * 0.5)
		if c != null:
			c.set_meta("kind", "cooler")
			c.set_meta("point", Vector3(0, 0, 1.0))
			c.add_to_group("bq_appliances")
