extends BQTierMission
class_name BQTier41Mission
## TIER 41 LIVE — "IRON CONVOY" (owner brief 24 Dec 2026: "from 42 to 35 — stronger, more diverse, addictive").
## STORY: Marrok fell on the waterfront, but the Iron Legion still holds its last weapon: three EMP WARHEADS able to
## switch off every light, phone and map in Landly. They are being moved out of the city in a six-truck ARMOURED
## CONVOY that circles the Landly Ring Road and never stops. Three trucks carry warheads; three are DECOYS packed with
## gunmen. Nobody knows which is which until a truck is stopped.
##  CHASE: buy a car with BQ Coins (vehicles only — never agents or weapons) and run the convoy down.
##  HALT A TRUCK: every truck has riders on its roof. Kill them all — or WRECK the truck with car guns / powers — and
##    the driver bails out. Riders jump down and fight when a hero comes within 28 m.
##  CUT THE CARGO: stand at a halted truck for 6 s (any hit restarts). Warhead = +300 and it is SECURED for your team.
##    Decoy = +80, and an 8-man AMBUSH bursts out.
##  DELIVERY: a warhead truck that finishes its laps reaches the Legion depot: EMP — every map goes dark for 2 minutes
##    and, at the end, every team loses 8 % per delivered warhead.
##  ROOK, THE ROAD KING: at minute 6 (or as soon as 2 warheads are secured) the convoy's commander arrives. A 4-phase
##    war boss who RAMS: a red ring marks the hero he charges and he crashes through it. Every phase he rams faster.
## Points: rider 22, sniper 38, ambush 25, guard 28, warhead 300, decoy 80, Rook 1200. Top 4 promoted (Tier 40 when it
## ships), bottom 3 -> Tier 42.

const R := 153.0                      # Landly Ring Road (lane centre), clockwise square
const ROUTE := [Vector3(-R, 0, -R), Vector3(R, 0, -R), Vector3(R, 0, R), Vector3(-R, 0, R)]
const CENTRE := Vector3(0.0, 0.0, -R)
const DEPOT := Vector3(-R, 0.0, -R)
const POINTS := {"rider": 22, "sniper": 38, "ambush": 25, "guard": 28, "warhead": 300, "decoy": 80, "rook": 1200}
const VEHICLES := "res://assets/world/landly_city/models/vehicles/"

var trucks: Array = []            # [{i, cargo: warhead|decoy, s0, s, state: moving|halted|secured|cut|delivered, node, label, riders: [foe], team}]
var secured := {}                 # team -> warheads secured
var delivered := 0
var blackout_t := 0.0
var rook: Dictionary = {}
var rook_state := "waiting"       # waiting | hunting | dead
var ram_t := 0.0
var ram_target := Vector3.ZERO
var ram_armed := false
var rented_car: BQCityCar
var car_rentals := 0
var car_button: Button

func tier() -> int: return 41
func title() -> String: return "IRON CONVOY"
func points_table() -> Dictionary: return POINTS
func seat_default() -> Dictionary: return BQTier41.seat(1, 0)
func briefing() -> String: return BQTier41.briefing(seat)
func hud_color() -> Color: return Color(1.0, 0.62, 0.18)

func staging(team: int) -> Vector3:
	if team < 0:
		return CENTRE
	# teams wait along the inside of the south ring road, spread out so everyone has a fair chase
	return Vector3(-120.0 + 240.0 * float(team) / float(BQTier41.TEAMS - 1), 0.0, -R + 22.0)

static func perimeter() -> float:
	return 8.0 * R

## Point on the ring at distance s (clockwise from the depot corner) and the driving direction there.
static func route_at(s: float) -> Array:
	var side := 2.0 * R
	var d := fposmod(s, 8.0 * R)
	var k := int(d / side) % 4
	var a: Vector3 = ROUTE[k]
	var b: Vector3 = ROUTE[(k + 1) % 4]
	var dir := (b - a).normalized()
	return [a + dir * (d - side * k), dir]

## Which trucks carry warheads: the same on every phone in the arena (seeded by the arena code), different per arena.
static func cargo_plan(code: String) -> Array:
	var order := [0, 1, 2, 3, 4, 5]
	var h := absi(hash(code))
	for i in range(5, 0, -1):
		var j := h % (i + 1)
		h = int(h / 7) + 13 * i
		var t = order[i]; order[i] = order[j]; order[j] = t
	var out := ["decoy", "decoy", "decoy", "decoy", "decoy", "decoy"]
	for k in 3:
		out[order[k]] = "warhead"
	return out

func _build() -> void:
	var plan := cargo_plan(String(seat.get("code", "T41-1")))
	var n := int(_cfg("trucks", 6))
	for i in n:
		var s0 := perimeter() * float(i) / float(n) + 40.0
		var t := {"i": i, "cargo": plan[i % plan.size()], "s0": s0, "s": s0, "state": "moving", "team": -1, "riders": [], "node": null, "label": null}
		var car := _truck(i)
		t["node"] = car
		var root: Node3D = car if car != null else _stub(i)
		t["label"] = _sign(root, root.global_position + Vector3.UP * 4.2, "⛟ IRON CONVOY %d — ?" % (i + 1), Color(1.0, 0.6, 0.2), 72)
		_mark(root, Color(1.0, 0.55, 0.15), "⛟")
		trucks.append(t)
		_place(t)
		for k in int(_cfg("riders", 4)):
			t["riders"].append(foe("elite_guard" if k == 0 else "city_guard", (root as Node3D).global_position + Vector3(0, 2.4, 0), "Rider_T%d_%d" % [i + 1, k + 1], "rider", "rider"))
	for k in int(_cfg("overpass_snipers", 8)):
		var at: Vector3 = route_at(perimeter() * float(k) / 8.0 + 20.0)[0]
		sniper(_ground(at * 0.82, 90.0), "ConvoySniper_%d" % (k + 1), "sniper", "sniper")

func _truck(i: int) -> BQCityCar:
	var path := VEHICLES + "van.glb"
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var car := BQCityCar.new()
	car.name = "ConvoyTruck_%d" % (i + 1)
	zone.add_child(car)
	car.setup(packed, "IRON CONVOY %d" % (i + 1), "convoy", 0)
	car.armoured = true
	car.mode = "convoy"           # driven by this mission along the ring (same position on every phone)
	return car

func _stub(i: int) -> Node3D:
	var n := Node3D.new()
	n.name = "ConvoyTruck_%d" % (i + 1)
	zone.add_child(n)
	return n

func truck_node(t: Dictionary) -> Node3D:
	if t["node"] != null and is_instance_valid(t["node"]):
		return t["node"]
	return (t["label"] as Node).get_parent() as Node3D

func truck_pos(i: int) -> Vector3:
	return truck_node(trucks[i]).global_position

func _place(t: Dictionary) -> void:
	var at: Array = route_at(float(t["s"]))
	var n := truck_node(t)
	n.global_position = at[0]
	var dir: Vector3 = at[1]
	n.rotation.y = atan2(dir.x, dir.z)

func riders_left(i: int) -> int:
	var c := 0
	for r in trucks[i]["riders"]:
		if _alive(r):
			c += 1
	return c

func moving() -> int:
	var c := 0
	for t in trucks:
		if t["state"] == "moving":
			c += 1
	return c

func secured_total() -> int:
	var c := 0
	for k in secured:
		c += int(secured[k])
	return c

func _tick(delta: float) -> void:
	var spd := float(_cfg("convoy_speed", 9.0))
	var laps := float(_cfg("laps_to_deliver", 3.0))
	for t in trucks:
		var n := truck_node(t)
		if t["state"] == "moving":
			var car = t["node"]
			if (car != null and is_instance_valid(car) and car.is_wrecked) or riders_left(int(t["i"])) == 0:
				halt(int(t["i"]), "WRECKED" if car != null and is_instance_valid(car) and car.is_wrecked else "RIDERS DOWN")
				continue
			t["s"] = float(t["s"]) + spd * delta
			if car != null and is_instance_valid(car):
				car.speed = spd
			_place(t)
			if t["cargo"] == "warhead" and float(t["s"]) - float(t["s0"]) >= laps * perimeter():
				deliver(int(t["i"]))
				continue
			# riders stay on the roof until a hero is close, then jump down and fight
			var near := player != null and player.global_position.distance_to(n.global_position) < float(_cfg("dismount_range", 28.0))
			for k in t["riders"].size():
				var r = t["riders"][k]
				if not _alive(r) or r.get_meta("dismounted", false):
					continue
				if near:
					r.set_meta("dismounted", true)
					(r as Node3D).global_position = _ground(n.global_position + n.global_transform.basis.x * (2.5 if k % 2 == 0 else -2.5), 4.0) + Vector3.UP * 0.9
				else:
					(r as Node3D).global_position = n.global_position + Vector3(-0.5 + 0.35 * k, 2.3, -1.0 + 0.6 * k)
	if blackout_t > 0.0:
		blackout_t -= delta
		if blackout_t <= 0.0:
			_set_maps(true)
			_say("MAPS ARE BACK ONLINE.")
	if rook_state == "waiting" and (elapsed() >= float(_cfg("rook_seconds", 360)) or secured_total() >= 2):
		arrive_rook()
	if rook_state == "hunting":
		_tick_rook(delta)

func halt(i: int, why: String) -> void:
	var t: Dictionary = trucks[i]
	if t["state"] != "moving":
		return
	t["state"] = "halted"
	var car = t["node"]
	if car != null and is_instance_valid(car):
		car.speed = 0.0
	(t["label"] as Label3D).text = "⛟ CONVOY %d HALTED (%s) — CUT THE CARGO" % [i + 1, why]
	_say("CONVOY TRUCK %d IS STOPPED — %s! CUT THE CARGO LOOSE (6 s)." % [i + 1, why])

func deliver(i: int) -> void:
	var t: Dictionary = trucks[i]
	if t["state"] in ["delivered", "secured", "cut"]:
		return
	t["state"] = "delivered"
	delivered += 1
	(t["label"] as Label3D).text = "⛟ CONVOY %d — WARHEAD DELIVERED" % (i + 1)
	(t["label"] as Label3D).modulate = Color(1.0, 0.2, 0.2)
	truck_node(t).remove_from_group("map_markers")
	blackout_t = float(_cfg("blackout_seconds", 120.0))
	_set_maps(false)
	_boom(DEPOT)
	_say("A WARHEAD REACHED THE DEPOT — EMP! ALL MAPS ARE DARK FOR %d SECONDS." % int(blackout_t))

## EMP blackout: hide every city minimap / full map on this phone (they come back when the timer ends).
func _set_maps(on: bool) -> void:
	var sc := get_tree().current_scene
	if sc == null:
		return
	var stack: Array = [sc]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is BQCityMap:
			var mp = (n as BQCityMap).map_panel
			if mp != null:
				mp.visible = on
		stack.append_array(n.get_children())

func cut(i: int, team: int) -> void:
	var t: Dictionary = trucks[i]
	if t["state"] != "halted":
		return
	t["team"] = team
	var lbl := t["label"] as Label3D
	truck_node(t).remove_from_group("map_markers")
	if t["cargo"] == "warhead":
		t["state"] = "secured"
		secured[team] = int(secured.get(team, 0)) + 1
		lbl.text = "⛟ CONVOY %d — WARHEAD SECURED (TEAM %d)" % [i + 1, team + 1]
		lbl.modulate = Color(0.5, 1.0, 0.5)
	else:
		t["state"] = "cut"
		lbl.text = "⛟ CONVOY %d — DECOY!" % (i + 1)
		lbl.modulate = Color(0.8, 0.8, 0.8)

func _channel_spots() -> Array:
	var out := []
	for t in trucks:
		if t["state"] == "halted":
			out.append(["cut cargo %d" % (int(t["i"]) + 1), truck_node(t).global_position, 5.0, float(_cfg("cut_seconds", 6.0))])
	return out

func _on_channel_done(id: String) -> void:
	var i := int(id.get_slice(" ", 2)) - 1
	if i < 0 or i >= trucks.size() or trucks[i]["state"] != "halted":
		return
	var cargo := String(trucks[i]["cargo"])
	cut(i, my_team())
	_send("c_cut", {"truck": i, "team": my_team()})
	if cargo == "warhead":
		_add_points(_pts("warhead"))
		_chime(2)
		_say("WARHEAD SECURED! +%d — %d OF 3 OFF THE STREETS" % [_pts("warhead"), secured_total()])
	else:
		_add_points(_pts("decoy"))
		_chime(0)
		squad(truck_pos(i), int(_cfg("ambush", 8)), "Ambush_T%d" % (i + 1), "ambush", 2, "ambush")
		_say("DECOY! +%d — AN AMBUSH BURSTS OUT OF THE TRUCK!" % _pts("decoy"))

func _on_tier_event(kind: String, d: Dictionary) -> void:
	var i := int(d.get("truck", -1))
	if kind == "c_cut" and i >= 0 and i < trucks.size() and trucks[i]["state"] in ["moving", "halted"]:
		var tm := int(d.get("team", 0))
		trucks[i]["state"] = "halted"
		var cargo := String(trucks[i]["cargo"])
		cut(i, tm)
		team_points[tm] = float(team_points.get(tm, 0)) + _pts(cargo)
		for r in trucks[i]["riders"]:
			if _alive(r):
				r.set_meta("dismounted", true)
		if channel_id == "cut cargo %d" % (i + 1):
			channel_id = ""
			channel_t = 0.0
		_say("TEAM %d CUT CONVOY %d — %s." % [tm + 1, i + 1, "A WARHEAD" if cargo == "warhead" else "A DECOY"])

# ------------------------------------------------------------------ ROOK, THE ROAD KING
func arrive_rook() -> void:
	if rook_state != "waiting":
		return
	rook_state = "hunting"
	var at: Vector3 = route_at(float(trucks[0]["s"]) + 30.0)[0] if not trucks.is_empty() else CENTRE
	rook = boss("ROOK THE ROAD KING", _free_spot(at, 10.0), float(_cfg("rook_life", 6.8)), [0.75, 0.5, 0.25], int(_cfg("boss_summon", 7)), "rook")
	squad(at, int(_cfg("rook_crew", 6)), "RookCrew", "boss_guard", 1, "guard")
	ram_t = float(_cfg("ram_seconds", 12.0))
	_say("ROOK THE ROAD KING HAS JOINED THE CONVOY! WATCH FOR THE RED RING — HE RAMS!")

func ram_interval() -> float:
	return maxf(4.0, float(_cfg("ram_seconds", 12.0)) - float(_cfg("ram_faster", 2.0)) * int(rook.get("done", 0)))

func _tick_rook(delta: float) -> void:
	if not _alive(rook.get("node")):
		return
	ram_t -= delta
	if not ram_armed and ram_t <= float(_cfg("ram_warn", 1.6)) and player != null and player.get("defeated_state") != true \
			and player.global_position.distance_to((rook["node"] as Node3D).global_position) < float(_cfg("ram_range", 45.0)):
		ram_armed = true
		ram_target = player.global_position
		shell_at(ram_target, maxf(0.2, ram_t))      # the red ring is his charge line; standing in it hurts
		_say("ROOK IS CHARGING YOU — MOVE!")
	if ram_t <= 0.0:
		if ram_armed:
			(rook["node"] as Node3D).global_position = _ground(ram_target, 4.0) + Vector3.UP * 0.9
		ram_armed = false
		ram_t = ram_interval()

func _on_boss_phase(_b: Dictionary, phase: int) -> void:
	_say("ROOK FLOORS IT — HE RAMS EVERY %d s NOW!" % int(ram_interval()))
	if phase >= 2:
		for t in trucks:     # in his rage he calls the decoys' gunmen down on you
			if t["state"] == "moving":
				for r in t["riders"]:
					if _alive(r):
						r.set_meta("dismounted", true)

func _on_boss_down(_b: Dictionary) -> void:
	rook_state = "dead"
	_say("ROOK THE ROAD KING IS FINISHED — THE CONVOY HAS NO COMMANDER!")

# ------------------------------------------------------------------ coin car (vehicles are the one thing coins buy)
func car_price() -> int:
	return int(_cfg("car_rent_coins", 250))

func rent_car() -> Dictionary:
	if state != "fight":
		return {"ok": false, "reason": "match_over"}
	if is_instance_valid(rented_car) and not rented_car.is_wrecked:
		return {"ok": false, "reason": "already_rented"}
	if car_rentals >= int(_cfg("car_rent_max", 4)):
		return {"ok": false, "reason": "no_more_rentals"}
	var gs := get_node_or_null("/root/BQGameState")
	if gs == null or not gs.spend_coins(car_price()):
		_say("You need %d BQ Coins for an interceptor." % car_price())
		return {"ok": false, "reason": "not_enough_coins"}
	var path := VEHICLES + "supercar.glb"
	var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if packed == null:
		return {"ok": false, "reason": "no_model"}
	rented_car = BQCityCar.new()
	rented_car.name = "Interceptor_Team%d" % (my_team() + 1)
	zone.add_child(rented_car)
	rented_car.setup(packed, "INTERCEPTOR", "own", 0)
	rented_car.global_position = _free_spot(start_spot + Vector3(-6, 0, 0), 10.0)
	rented_car.rotation.y = PI * 0.5
	var interact := player.get_node_or_null("CityInteract")
	if interact != null and interact.get("cars") is Array:
		interact.cars.append(rented_car)
	_mark(rented_car, Color(0.35, 0.85, 1.0), "C")
	car_rentals += 1
	if gs.has_method("save_profile"):
		gs.save_profile()
	_say("INTERCEPTOR READY — -%d BQ Coins. CATCH THAT CONVOY!" % car_price())
	return {"ok": true, "car": rented_car}

func _build_ui() -> void:
	super._build_ui()
	car_button = Button.new()
	car_button.name = "RentCarButton"
	car_button.position = Vector2(16, 314)
	car_button.custom_minimum_size = Vector2(300, 48)
	car_button.add_theme_font_size_override("font_size", 16)
	car_button.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	car_button.pressed.connect(func(): rent_car())
	ui.add_child(car_button)

func _update_ui() -> void:
	super._update_ui()
	if car_button != null and player != null:
		car_button.visible = player.global_position.distance_to(start_spot) < 35.0 and not (is_instance_valid(rented_car) and not rented_car.is_wrecked)
		car_button.text = "🚗 INTERCEPTOR CAR  •  ◎ %d BQ COINS" % car_price()

# ------------------------------------------------------------------ end
func _on_finish() -> void:
	if delivered > 0:
		var cut_pct := float(_cfg("emp_cut", 0.08)) * delivered
		for t in team_points.keys():
			team_points[t] = float(team_points[t]) * (1.0 - cut_pct)
		_say("%d WARHEAD(S) GOT THROUGH — EVERY TEAM LOSES %d%% OF ITS POINTS." % [delivered, int(cut_pct * 100.0)])
	if blackout_t > 0.0:
		_set_maps(true)

func _outcome() -> String:
	return ("CONVOY BROKEN — PLACE %d" % finish_place) if delivered == 0 else ("%d WARHEAD(S) LOST — PLACE %d" % [delivered, finish_place])

func _status_text() -> String:
	var r := "ROOK: JOINS %d:%02d" % [int(maxf(0.0, float(_cfg("rook_seconds", 360)) - elapsed())) / 60, int(maxf(0.0, float(_cfg("rook_seconds", 360)) - elapsed())) % 60]
	if rook_state == "hunting":
		r = "ROOK: %d%%%s" % [int(100.0 * boss_ratio(rook)), "  IRON SKIN!" if float(rook["skin_t"]) > 0.0 else ""]
	elif rook_state == "dead":
		r = "ROOK: DOWN"
	var bo := "  •  EMP BLACKOUT %ds" % int(blackout_t) if blackout_t > 0.0 else ""
	return "CONVOY MOVING %d/%d  •  WARHEADS SECURED %d/3  •  DELIVERED %d  •  %s%s" % [moving(), trucks.size(), secured_total(), delivered, r, bo]

func _goal_text() -> String:
	if rook_state == "hunting" and player.global_position.distance_to(rook["node"].global_position) < 60.0:
		return "KILL ROOK THE ROAD KING — %d m" % int(player.global_position.distance_to(rook["node"].global_position))
	var best := -1
	var bd := INF
	for t in trucks:
		if t["state"] in ["moving", "halted"]:
			var d := player.global_position.distance_to(truck_node(t).global_position)
			if t["state"] == "halted":
				d *= 0.5
			if d < bd:
				bd = d
				best = int(t["i"])
	if best < 0:
		return "HUNT DOWN WHAT IS LEFT OF THE LEGION"
	var tb: Dictionary = trucks[best]
	if tb["state"] == "halted":
		return "CONVOY %d HALTED — %d m — CUT THE CARGO (6 s)" % [best + 1, int(bd * 2.0)]
	return "CHASE CONVOY %d — %d m — KILL ITS %d RIDERS OR WRECK IT" % [best + 1, int(bd), riders_left(best)]

func _result_rows() -> Array:
	return [["Warheads secured", int(secured.get(my_team(), 0))], ["Warheads delivered", delivered], ["Rook", "DOWN" if rook_state == "dead" else "ESCAPED"]]
