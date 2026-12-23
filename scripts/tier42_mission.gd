extends BQTierMission
class_name BQTier42Mission
## TIER 42 LIVE — "WARLORD'S DAWN" (owner brief 23 Dec 2026: the hardest tier built so far; the ladder stops here
## for now). STORY: Kovač's Iron Wolves and Cipher's Null both worked for one man — GENERAL MARROK of the IRON
## LEGION, a warlord with a real army. With the city's lights back and his warlords gone, he comes himself. At dawn
## the Legion lands on the Landly waterfront.
##  ACT 1 — BEACHHEAD: three ARTILLERY BATTERIES (Harbour, Cargo Port, Beachfront) shell the city. While any is
##    standing, a BARRAGE of shells hunts your hero every 20 s. Each battery has 7 Legionnaires. Clear it, PLANT A
##    CHARGE (stand 8 s — any hit restarts it), get clear: 5 s later it blows. +250 to the team that planted it.
##  ACT 2 — LANDING WAVES: every 60 s a bigger wave of Legion storms up from the harbour (10, 13, 16 ... up to 24).
##    Legion snipers hold the waterfront roofs.
##  ACT 3 — THE GENERAL: when all three batteries are gone — or at minute 8 anyway — MARROK comes ashore with his
##    honour guard. A 7-phase war boss: at every phase IRON SKIN, a bigger guard squad, and an artillery ring
##    around him. +1000.
##  DOOM: if Marrok is still standing when time runs out, LANDLY FALLS — every team loses 20 % of its points.
## Points: Legionnaire 20, sniper 35, honour guard 25, charge 250, Marrok 1000.  Top 4 promoted (Tier 41 when it
## ships), bottom 3 -> Tier 43.

const CENTRE := Vector3(-40.0, 0.0, -200.0)
const BATTERIES := [["HARBOUR", Vector3(-150, 0, -330)], ["CARGO PORT", Vector3(-165, 0, -215)], ["BEACHFRONT", Vector3(-215, 0, -70)]]
const LANDING := Vector3(-150, 0, -345)
const POINTS := {"legion": 20, "sniper": 35, "guard": 25, "charge": 250, "marrok": 1000}

var batteries: Array = []         # [{name, pos, state: firing|planted|destroyed, fuse, team, label, node}]
var barrage_t := 20.0
var wave := 0
var wave_t := 45.0
var marrok: Dictionary = {}
var marrok_state := "at_sea"      # at_sea | ashore | dead
var landly_fell := false
var team_charges := {}

func tier() -> int: return 42
func title() -> String: return "WARLORD'S DAWN"
func points_table() -> Dictionary: return POINTS
func seat_default() -> Dictionary: return BQTier42.seat(1, 0)
func briefing() -> String: return BQTier42.briefing(seat)
func hud_color() -> Color: return Color(1.0, 0.35, 0.25)

func staging(team: int) -> Vector3:
	if team < 0:
		return CENTRE
	var a := -PI * 0.5 + PI * float(team) / float(BQTier42.TEAMS - 1)
	return CENTRE + Vector3(cos(a) * 90.0 + 40.0, 0.0, sin(a) * 140.0)

func _build() -> void:
	for i in BATTERIES.size():
		var pos := _ground(BATTERIES[i][1], 3.0)
		var root := Node3D.new()
		root.name = "Battery_%d" % (i + 1)
		zone.add_child(root)
		root.global_position = pos
		var steel := _mat(Color(0.28, 0.3, 0.24), 0.6, 0.6)
		_box(root, pos + Vector3(0, 0.6, 0), Vector3(4.0, 1.2, 3.0), steel)
		for k in 2:   # twin barrels
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new(); cm.top_radius = 0.22; cm.bottom_radius = 0.3; cm.height = 5.0
			mi.mesh = cm
			mi.material_override = _mat(Color(0.18, 0.19, 0.17), 0.5, 0.8)
			root.add_child(mi)
			mi.position = Vector3(-0.6 + 1.2 * k, 2.0, 1.4)
			mi.rotation.x = deg_to_rad(55.0)
		_box(root, pos + Vector3(0, 0.5, -2.6), Vector3(4.6, 1.0, 0.6), _mat(Color(0.55, 0.48, 0.35), 0.95), true)   # sandbags
		var label := _sign(root, pos + Vector3.UP * 5.5, "☄ %s BATTERY — FIRING" % BATTERIES[i][0], Color(1.0, 0.4, 0.25), 80)
		_mark(root, Color(1.0, 0.3, 0.2), "☄")
		batteries.append({"name": BATTERIES[i][0], "pos": pos, "state": "firing", "fuse": 0.0, "team": -1, "label": label, "node": root})
		squad(pos, int(_cfg("battery_squad", 7)), "Legion_B%d" % (i + 1), "legion", 2, "legion")
	for k in int(_cfg("roof_snipers", 8)):
		var z := -360.0 + 45.0 * k
		sniper(_ground(Vector3(-120.0, 0.0, z), 90.0), "LegionSniper_%d" % (k + 1), "sniper", "sniper")

func batteries_firing() -> int:
	var n := 0
	for b in batteries:
		if b["state"] != "destroyed":
			n += 1
	return n

func battery_guarded(i: int) -> bool:
	for f in foes:
		if f["tag"] == "legion" and _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(batteries[i]["pos"]) < 14.0:
			return true
	return false

func _tick(delta: float) -> void:
	# ACT 1: artillery
	if batteries_firing() > 0:
		barrage_t -= delta
		if barrage_t <= 0.0:
			barrage_t = float(_cfg("barrage_seconds", 20))
			if player != null and player.get("defeated_state") != true:
				for k in batteries_firing():
					shell_at(player.global_position + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6)), 2.5 + 0.4 * k)
				_say("INCOMING ARTILLERY — %d SHELLS! MOVE!" % batteries_firing())
	for i in batteries.size():
		var b: Dictionary = batteries[i]
		if b["state"] == "planted":
			b["fuse"] = float(b["fuse"]) - delta
			(b["label"] as Label3D).text = "☄ %s — CHARGE %d" % [b["name"], int(ceil(maxf(0.0, float(b["fuse"]))))]
			if float(b["fuse"]) <= 0.0:
				blow(i, int(b["team"]))
	# ACT 2: landing waves
	wave_t -= delta
	if wave_t <= 0.0:
		wave_t = float(_cfg("wave_seconds", 60))
		wave += 1
		var size := mini(10 + 3 * (wave - 1), int(_cfg("wave_cap", 24)))
		squad(LANDING + Vector3(0, 0, 10), size, "Legion_W%d" % wave, "legion", 2, "legion")
		_say("LANDING WAVE %d — %d LEGIONNAIRES COMING UP FROM THE HARBOUR!" % [wave, size])
	# ACT 3: the General
	if marrok_state == "at_sea" and (batteries_firing() == 0 or elapsed() >= float(_cfg("marrok_land_seconds", 480))):
		land_marrok()

func land_marrok() -> void:
	if marrok_state != "at_sea":
		return
	marrok_state = "ashore"
	marrok = boss("GENERAL MARROK", _free_spot(LANDING, 8.0), float(_cfg("marrok_life", 6.0)), [0.85, 0.7, 0.55, 0.4, 0.25, 0.1], int(_cfg("boss_summon", 6)), "marrok")
	squad(LANDING, int(_cfg("honour_guard", 6)), "HonourGuard", "boss_guard", 1, "guard")
	_say("GENERAL MARROK IS ASHORE WITH HIS HONOUR GUARD! IF HE STANDS AT THE END, LANDLY FALLS!")

## Every Marrok phase also calls an artillery ring around him.
func _on_boss_phase(b: Dictionary, _phase: int) -> void:
	var at: Vector3 = (b["node"] as Node3D).global_position
	for k in 5:
		var a := TAU * float(k) / 5.0
		shell_at(at + Vector3(cos(a), 0, sin(a)) * 7.0, 3.0)

func _on_boss_down(_b: Dictionary) -> void:
	marrok_state = "dead"
	_say("GENERAL MARROK HAS FALLEN — THE IRON LEGION BREAKS!")

func plant(i: int, team: int) -> void:
	var b: Dictionary = batteries[i]
	if b["state"] != "firing":
		return
	b["state"] = "planted"
	b["team"] = team
	b["fuse"] = float(_cfg("fuse_seconds", 5.0))

func blow(i: int, team: int) -> void:
	var b: Dictionary = batteries[i]
	if b["state"] == "destroyed":
		return
	b["state"] = "destroyed"
	b["team"] = team
	(b["label"] as Label3D).text = "☄ %s BATTERY — DESTROYED (TEAM %d)" % [b["name"], team + 1]
	(b["label"] as Label3D).modulate = Color(0.6, 1.0, 0.5)
	(b["node"] as Node).remove_from_group("map_markers")
	_boom(b["pos"])
	if player != null and player.global_position.distance_to(b["pos"]) < 8.0 and player.has_method("take_damage"):
		player.take_damage(int(_cfg("blast_damage", 60)))
	team_charges[team] = int(team_charges.get(team, 0)) + 1
	_say("%s BATTERY DESTROYED! %d STILL FIRING" % [b["name"], batteries_firing()])

func _channel_spots() -> Array:
	var out := []
	for i in batteries.size():
		if batteries[i]["state"] == "firing" and not battery_guarded(i):
			out.append(["plant charge %d" % (i + 1), batteries[i]["pos"] + Vector3(0, 0, -1.6), 3.2, float(_cfg("plant_seconds", 8.0))])
	return out

func _on_channel_done(id: String) -> void:
	var i := int(id.get_slice(" ", 2)) - 1
	if i < 0 or i >= batteries.size() or batteries[i]["state"] != "firing":
		return
	plant(i, my_team())
	_add_points(_pts("charge"))
	_send("a_plant", {"bat": i, "team": my_team()})
	_chime(1)
	_say("CHARGE PLANTED ON %s! +%d — GET CLEAR, 5 SECONDS!" % [batteries[i]["name"], _pts("charge")])

func _on_tier_event(kind: String, d: Dictionary) -> void:
	var i := int(d.get("bat", -1))
	if kind == "a_plant" and i >= 0 and i < batteries.size() and batteries[i]["state"] == "firing":
		var tm := int(d.get("team", 0))
		plant(i, tm)
		team_points[tm] = float(team_points.get(tm, 0)) + _pts("charge")
		if channel_id == "plant charge %d" % (i + 1):
			channel_id = ""
			channel_t = 0.0

## DOOM: Marrok alive at the end = Landly falls, everyone loses 20 % (same on every phone).
func _on_finish() -> void:
	if marrok_state != "dead":
		landly_fell = true
		var cut := float(_cfg("doom_cut", 0.2))
		for t in team_points.keys():
			team_points[t] = float(team_points[t]) * (1.0 - cut)
		_say("MARROK STILL STANDS — LANDLY FALLS! EVERY TEAM LOSES %d%% OF ITS POINTS." % int(cut * 100.0))

func _outcome() -> String:
	return ("LANDLY FELL — PLACE %d" % finish_place) if landly_fell else ("LANDLY SAVED — PLACE %d" % finish_place)

func _status_text() -> String:
	var g := "MARROK: AT SEA (lands %d:%02d)" % [int(maxf(0.0, float(_cfg("marrok_land_seconds", 480)) - elapsed())) / 60, int(maxf(0.0, float(_cfg("marrok_land_seconds", 480)) - elapsed())) % 60]
	if marrok_state == "ashore":
		g = "MARROK: ASHORE — %d%%%s" % [int(100.0 * boss_ratio(marrok)), "  IRON SKIN!" if float(marrok["skin_t"]) > 0.0 else ""]
	elif marrok_state == "dead":
		g = "MARROK: FALLEN"
	return "BATTERIES FIRING %d/3  •  WAVE %d (next %ds)  •  %s" % [batteries_firing(), wave, int(maxf(0.0, wave_t)), g]

func _goal_text() -> String:
	if marrok_state == "ashore":
		return "KILL GENERAL MARROK — %d m" % int(player.global_position.distance_to(marrok["node"].global_position))
	for i in batteries.size():
		if batteries[i]["state"] == "firing":
			return "%s BATTERY — %d m — %s" % [batteries[i]["name"], int(player.global_position.distance_to(batteries[i]["pos"])), "CLEAR THE LEGION" if battery_guarded(i) else "PLANT THE CHARGE (8 s)"]
	return "HOLD THE WATERFRONT"

func _result_rows() -> Array:
	return [["Batteries destroyed", int(team_charges.get(my_team(), 0))], ["Landing waves", wave], ["Landly", "FELL" if landly_fell else "SAVED"]]
