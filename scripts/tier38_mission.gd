extends BQTierMission
class_name BQTier38Mission
## TIER 38 LIVE — "SKYFALL" (owner brief 24 Dec 2026: every tier stronger, more diverse, addictive).
## STORY: Venn's plague is beaten, so the Syndicate attacks from above. THE VULTURE QUEEN's fleet of four armoured
## airships circles Landly, raining DROP-PODS of troopers on the streets. Her FLAGSHIP waits high above the fleet.
##  AA GUNS: 5 anti-air guns around the city. Man one (stand 4 s) = a flak burst into the nearest airship (+60).
##    Each gun then reloads 20 s. 4 hits bring an airship down (+350 to the team that lands the last hit). Every hit
##    is told to the arena so the hull is the same on every phone.
##  DROP-PODS: every 40 s each airship drops a pod near a hero (red ring, then a trooper squad lands).
##  FLAGSHIP: when 3 airships are down, or at minute 6, it comes down to 70 m over the West Docks and lowers a
##    BOARDING CABLE. Hold 3 s at the cable = you are on its deck. Fall off = you are back on the street.
##  THE VULTURE QUEEN: 4-phase boss on the deck (x8.8). Every phase: WING STORM — 5 blast rings on the deck around you.
##  BOMBING RUNS: from minute 10, each airship still flying bombs the city once: every team -5 % per airship.
## Points: trooper 24, sniper 40, guard 30, flak 60, airship 350, queen 1600.
## Top 4 promoted (Tier 37 when it ships), bottom 3 -> Tier 39.

const ORBIT_R := 95.0
const ORBIT_H := 62.0
const AA_GUNS := [Vector3(157, 0, 157), Vector3(-157, 0, -100), Vector3(157, 0, -157), Vector3(0, 0, 157), Vector3(60, 0, -157)]
const FLAG_AT := Vector3(-153.0, 70.0, 153.0)
const CABLE := Vector3(-153.0, 0.0, 145.0)
const POINTS := {"trooper": 24, "sniper": 40, "guard": 30, "flak": 60, "airship": 350, "queen": 1600}

var ships: Array = []             # [{name, a0, hull, down, team, node, pod_t}]
var guns: Array = []              # [{pos, cool, label}]
var flagship: Node3D
var flag_state := "high"          # high | low (boardable) | sunk
var boarded := false
var queen: Dictionary = {}
var bombed := false
var deck_y := 0.0

func tier() -> int: return 38
func title() -> String: return "SKYFALL"
func points_table() -> Dictionary: return POINTS
func seat_default() -> Dictionary: return BQTier38.seat(1, 0)
func briefing() -> String: return BQTier38.briefing(seat)
func hud_color() -> Color: return Color(0.7, 0.8, 1.0)

func staging(team: int) -> Vector3:
	if team < 0:
		return Vector3(0, 0, 157)
	return Vector3(-130.0 + 18.0 * float(team % 15), 0.0, 157.0 if team % 2 == 0 else -157.0)

func _build() -> void:
	var hull := _mat(Color(0.25, 0.25, 0.28), 0.5, 0.7)
	var env := _mat(Color(0.55, 0.12, 0.12), 0.8)
	var names := ["CARRION", "TALON", "GRIM WING", "BLACK SKY"]
	for i in 4:
		var root := Node3D.new()
		root.name = "Airship_%d" % (i + 1)
		zone.add_child(root)
		var e := MeshInstance3D.new()
		var cap := CapsuleMesh.new(); cap.radius = 7.0; cap.height = 34.0
		e.mesh = cap
		e.material_override = env
		e.rotation_degrees = Vector3(90, 0, 0)
		root.add_child(e)
		var g := MeshInstance3D.new()
		var gb := BoxMesh.new(); gb.size = Vector3(5, 3, 14)
		g.mesh = gb
		g.material_override = hull
		g.position = Vector3(0, -8.5, 0)
		root.add_child(g)
		_mark(root, Color(1.0, 0.3, 0.3), "✈")
		var lab := Label3D.new()
		lab.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lab.font_size = 160
		lab.pixel_size = 0.05
		lab.modulate = Color(1.0, 0.5, 0.4)
		lab.position = Vector3(0, 11, 0)
		root.add_child(lab)
		var s := {"name": names[i], "a0": TAU * float(i) / 4.0, "hull": 4, "down": false, "team": -1, "node": root, "pod_t": 25.0 + 4.0 * i, "label": lab}
		ships.append(s)
		_place_ship(s)
	for k in AA_GUNS.size():
		var gp := _ground(AA_GUNS[k], 30.0)
		var root := Node3D.new()
		root.name = "AAGun_%d" % (k + 1)
		zone.add_child(root)
		_box(root, gp + Vector3(2.5, 0.6, 0), Vector3(2.4, 1.2, 2.4), hull)
		_box(root, gp + Vector3(2.5, 1.8, 0), Vector3(0.5, 0.5, 3.5), hull, false)
		var label := _sign(root, gp + Vector3.UP * 4.5, "🎯 AA GUN %d — MAN IT (4 s)" % (k + 1), Color(1.0, 0.85, 0.3), 60)
		_mark(root, Color(1.0, 0.8, 0.2), "🎯")
		guns.append({"pos": gp, "cool": 0.0, "label": label})
	for k in int(_cfg("rooftop_snipers", 9)):
		var a := TAU * float(k) / 9.0
		sniper(_ground(Vector3(cos(a) * 120.0, 0.0, sin(a) * 120.0), 90.0), "SkySniper_%d" % (k + 1), "sniper", "sniper")
	squad(Vector3(0, 0, 157), int(_cfg("start_troopers", 8)), "Troopers_Start", "trooper", 3, "trooper")

func ship_pos(s: Dictionary) -> Vector3:
	var a := float(s["a0"]) + elapsed() * float(_cfg("orbit_speed", 0.05))
	return Vector3(cos(a) * ORBIT_R, ORBIT_H, sin(a) * ORBIT_R)

func _place_ship(s: Dictionary) -> void:
	var n: Node3D = s["node"]
	if s["down"]:
		return
	var p := ship_pos(s)
	n.global_position = p
	var a := float(s["a0"]) + elapsed() * float(_cfg("orbit_speed", 0.05))
	n.rotation.y = -a
	(s["label"] as Label3D).text = "✈ %s  %s" % [s["name"], "█".repeat(int(s["hull"])) + "░".repeat(4 - int(s["hull"]))]

func ships_up() -> int:
	var n := 0
	for s in ships:
		if not s["down"]:
			n += 1
	return n

func nearest_ship(from: Vector3) -> int:
	var best := -1
	for i in ships.size():
		if ships[i]["down"]:
			continue
		if best < 0 or ship_pos(ships[i]).distance_to(from) < ship_pos(ships[best]).distance_to(from):
			best = i
	return best

func _tick(delta: float) -> void:
	for g in guns:
		g["cool"] = maxf(0.0, float(g["cool"]) - delta)
	for s in ships:
		if s["down"]:
			continue
		_place_ship(s)
		s["pod_t"] = float(s["pod_t"]) - delta
		if float(s["pod_t"]) <= 0.0 and player != null and not boarded:
			s["pod_t"] = float(_cfg("pod_seconds", 40))
			drop_pod(player.global_position + Vector3(randf_range(-14, 14), 0, randf_range(-14, 14)), s["name"])
	if flag_state == "high" and (ships_up() <= 1 or elapsed() >= float(_cfg("flagship_seconds", 360))):
		lower_flagship()
	if boarded and player != null and player.global_position.y < deck_y - 12.0:
		boarded = false
		_say("YOU FELL OFF THE FLAGSHIP — BACK TO THE CABLE!")
	if not bombed and elapsed() >= float(_cfg("bomb_seconds", 600)):
		bombing_runs()

## A drop-pod: red ring now, a trooper squad when it lands.
func drop_pod(at: Vector3, from: String) -> void:
	shell_at(at, 2.5)
	var n := mini(4 + int(elapsed() / 120.0), int(_cfg("pod_cap", 9)))
	squad(_ground(at, 30.0), n, "Pod_%s_%d" % [from.replace(" ", ""), int(elapsed())], "trooper", 3, "trooper")
	_say("DROP-POD FROM THE %s — %d TROOPERS!" % [from, n])

func flak(ship_i: int, team: int, mine: bool) -> void:
	if ship_i < 0 or ship_i >= ships.size() or ships[ship_i]["down"]:
		return
	var s: Dictionary = ships[ship_i]
	s["hull"] = int(s["hull"]) - 1
	_boom(ship_pos(s))
	if int(s["hull"]) <= 0:
		s["down"] = true
		s["team"] = team
		var n: Node3D = s["node"]
		var fall := create_tween()
		fall.tween_property(n, "global_position", _ground(Vector3(n.global_position.x, 0, n.global_position.z), 80.0), 3.0)
		fall.tween_callback(func(): _boom(n.global_position); n.visible = false)
		(n as Node).remove_from_group("map_markers")
		if mine:
			_add_points(_pts("airship"))
			_say("THE %s IS GOING DOWN! +%d — %d AIRSHIPS LEFT" % [s["name"], _pts("airship"), ships_up()])
		else:
			team_points[team] = float(team_points.get(team, 0)) + _pts("airship")
			_say("TEAM %d SHOT DOWN THE %s — %d LEFT" % [team + 1, s["name"], ships_up()])
	else:
		_place_ship(s)

func lower_flagship() -> void:
	if flag_state != "high":
		return
	flag_state = "low"
	flagship = Node3D.new()
	flagship.name = "Flagship"
	zone.add_child(flagship)
	var steel := _mat(Color(0.2, 0.2, 0.24), 0.45, 0.8)
	_box(flagship, FLAG_AT, Vector3(18.0, 1.0, 40.0), steel)
	_box(flagship, FLAG_AT + Vector3(0, 3.0, 14.0), Vector3(10.0, 5.0, 8.0), steel)
	_box(flagship, FLAG_AT + Vector3(8.6, 1.2, 0), Vector3(0.6, 1.4, 40.0), steel)
	_box(flagship, FLAG_AT + Vector3(-8.6, 1.2, 0), Vector3(0.6, 1.4, 40.0), steel)
	var cab := _ground(CABLE, 30.0)
	_box(flagship, Vector3(cab.x, (cab.y + FLAG_AT.y) * 0.5, cab.z), Vector3(0.25, FLAG_AT.y - cab.y, 0.25), _mat(Color(0.9, 0.9, 0.2), 0.4, 0.0, 1.5), false)
	_sign(flagship, cab + Vector3.UP * 4.0, "🪢 BOARDING CABLE — HOLD 3 s TO CLIMB", Color(1.0, 0.95, 0.4), 72)
	_mark(flagship, Color(1.0, 0.9, 0.3), "🪢")
	deck_y = FLAG_AT.y + 0.5
	queen = boss("THE VULTURE QUEEN", FLAG_AT + Vector3(0, 0.6, 6.0), float(_cfg("queen_life", 8.8)), [0.75, 0.5, 0.25], int(_cfg("boss_summon", 6)), "queen")
	_say("THE FLAGSHIP IS DOWN LOW OVER THE WEST DOCKS — CLIMB THE CABLE AND KILL THE VULTURE QUEEN!")

func _on_boss_phase(b: Dictionary, _phase: int) -> void:
	if b != queen or player == null:
		return
	var at := player.global_position if boarded else (b["node"] as Node3D).global_position
	for k in 5:
		var a := TAU * float(k) / 5.0
		shell_at(at + Vector3(cos(a), 0, sin(a)) * 5.0 + Vector3.UP * 2.0, 2.0)
	_say("WING STORM — GET OUT OF THE RINGS!")

func _on_boss_down(b: Dictionary) -> void:
	if b == queen:
		flag_state = "sunk"
		_say("THE VULTURE QUEEN IS DOWN — HER FLAGSHIP IS DRIFTING!")

func bombing_runs() -> void:
	bombed = true
	var n := ships_up()
	if n <= 0:
		_say("NO AIRSHIPS LEFT TO BOMB LANDLY — THE SKY IS YOURS!")
		return
	var cut := float(_cfg("bomb_cut", 0.05)) * n
	for t in team_points.keys():
		team_points[t] = float(team_points[t]) * (1.0 - cut)
	for s in ships:
		if not s["down"]:
			_boom(_ground(Vector3(ship_pos(s).x, 0, ship_pos(s).z), 80.0))
	_say("BOMBING RUN! %d AIRSHIPS HIT THE CITY — EVERY TEAM -%d%%." % [n, int(round(cut * 100.0))])

func _channel_spots() -> Array:
	var out := []
	if ships_up() > 0:
		for k in guns.size():
			if float(guns[k]["cool"]) <= 0.0:
				out.append(["man gun %d" % (k + 1), guns[k]["pos"], 3.5, float(_cfg("gun_seconds", 4.0))])
	if flag_state == "low" and not boarded:
		out.append(["climb cable", _ground(CABLE, 30.0), 3.5, float(_cfg("climb_seconds", 3.0))])
	return out

func _on_channel_done(id: String) -> void:
	if id == "climb cable":
		boarded = true
		player.global_position = FLAG_AT + Vector3(0, 1.6, -12.0)
		_chime(1)
		_say("YOU'RE ON THE FLAGSHIP DECK!")
		return
	var k := int(id.get_slice(" ", 2)) - 1
	if k < 0 or k >= guns.size():
		return
	guns[k]["cool"] = float(_cfg("gun_reload", 20.0))
	var si := nearest_ship(guns[k]["pos"])
	if si < 0:
		return
	_add_points(_pts("flak"))
	_send("s_hit", {"ship": si, "team": my_team(), "hull": int(ships[si]["hull"])})
	_chime(0)
	_say("FLAK HIT ON THE %s! +%d" % [ships[si]["name"], _pts("flak")])
	flak(si, my_team(), true)

func _on_tier_event(kind: String, d: Dictionary) -> void:
	var i := int(d.get("ship", -1))
	if kind == "s_hit" and i >= 0 and i < ships.size() and not ships[i]["down"]:
		# only count a hit once: the sender's hull reading must match ours
		if int(d.get("hull", -1)) != int(ships[i]["hull"]):
			return
		flak(i, int(d.get("team", 0)), false)

func _outcome() -> String:
	return ("THE QUEEN FELL — PLACE %d" % finish_place) if flag_state == "sunk" else ("THE SKY HELD — PLACE %d" % finish_place)

func _status_text() -> String:
	var q := "FLAGSHIP: HIGH"
	if flag_state == "low":
		q = "QUEEN %d%%%s" % [int(100.0 * boss_ratio(queen)), " (ON DECK)" if boarded else ""]
	elif flag_state == "sunk":
		q = "QUEEN: DOWN"
	var b := "BOMBS DROPPED" if bombed else "BOMBING IN %d:%02d" % [int(maxf(0.0, float(_cfg("bomb_seconds", 600)) - elapsed())) / 60, int(maxf(0.0, float(_cfg("bomb_seconds", 600)) - elapsed())) % 60]
	return "AIRSHIPS %d/4  •  %s  •  %s" % [ships_up(), q, b]

func _goal_text() -> String:
	if flag_state == "low" and not boarded:
		return "BOARDING CABLE — %d m — CLIMB (3 s)" % int(player.global_position.distance_to(CABLE))
	if boarded:
		return "KILL THE VULTURE QUEEN ON THE DECK"
	var best := -1
	for k in guns.size():
		if float(guns[k]["cool"]) <= 0.0 and (best < 0 or player.global_position.distance_to(guns[k]["pos"]) < player.global_position.distance_to(guns[best]["pos"])):
			best = k
	if best < 0 or ships_up() == 0:
		return "CLEAR THE DROP-POD TROOPERS"
	return "AA GUN %d — %d m — MAN IT (4 s)" % [best + 1, int(player.global_position.distance_to(guns[best]["pos"]))]

func _result_rows() -> Array:
	var mine := 0
	for s in ships:
		if s["down"] and int(s["team"]) == my_team():
			mine += 1
	return [["Airships you shot down", mine], ["Flak hits", int(kills.get("flak", 0))], ["Vulture Queen", "DOWN" if flag_state == "sunk" else "ESCAPED"]]
