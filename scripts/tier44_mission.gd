extends BQTierMission
class_name BQTier44Mission
## TIER 44 LIVE — "SIEGE OF PRECINCT 12" (owner brief 23 Dec 2026: every tier tougher than the one before).
## STORY: GRIM KOVAČ, warlord of the IRON WOLVES — a private army of ex-soldiers who sold their guns to every gang
## the heroes beat in Tiers 50-45 — was caught at the airport. He sits in the Precinct 12 holding cells waiting for
## his dawn transfer. The police are down. Four power GENERATORS around the precinct keep the magnetic cell locks
## shut. The Iron Wolves are coming to break him out: an assault WAVE every 75 s from a different street, every
## wave bigger than the last, with SAPPERS who rappel onto a generator and blow it if they live 12 s.
##  - Kill sappers fast. A blown generator can be REPAIRED: stand at it 6 s — any hit on you restarts the repair.
##  - If ALL FOUR generators are down at once: JAILBREAK — Kovač walks out early.
##  - At minute 10 he breaks out anyway ("he rips the cell door off its hinges").
##  - KOVAČ is a war boss with 4 phases: at 75 / 50 / 25 % life he roars, puts on IRON SKIN and calls more Wolves.
##  - Rooftop snipers watch every street.  Kill him and the Wolves send one last REVENGE wave.
## Points: Wolf 15, sapper 30, sniper 25, Kovač guard 20, repair 120, Kovač 500.  15 minutes, ranked by points.
## Top 4 -> Tier 43, bottom 3 -> Tier 45.

const PRECINCT := Vector3(226.0, 0.0, -113.0)
const GEN_OFFSETS := [Vector3(-18, 0, -14), Vector3(18, 0, -14), Vector3(18, 0, 14), Vector3(-18, 0, 14)]
const STREETS := [Vector3(0, 0, -70), Vector3(70, 0, 0), Vector3(0, 0, 70), Vector3(-70, 0, 0)]
const POINTS := {"wolf": 15, "sapper": 30, "sniper": 25, "guard": 20, "repair": 120, "kovac": 500}

var gens: Array = []              # [{pos, state: online|down, label, light, sap_t, team}]
var wave := 0
var wave_t := 20.0
var kovac: Dictionary = {}
var kovac_state := "caged"        # caged | free | dead
var revenge_sent := false
var team_repairs := {}

func tier() -> int: return 44
func title() -> String: return "SIEGE OF PRECINCT 12"
func points_table() -> Dictionary: return POINTS
func seat_default() -> Dictionary: return BQTier44.seat(1, 0)
func briefing() -> String: return BQTier44.briefing(seat)
func hud_color() -> Color: return Color(0.55, 0.75, 1.0)

func staging(team: int) -> Vector3:
	if team < 0:
		return PRECINCT
	var a := TAU * float(team) / float(BQTier44.TEAMS) + 0.2
	return PRECINCT + Vector3(cos(a), 0.0, sin(a)) * 95.0

func _build() -> void:
	for i in GEN_OFFSETS.size():
		var pos := _ground(PRECINCT + GEN_OFFSETS[i], 3.0)
		var root := Node3D.new()
		root.name = "Generator_%d" % (i + 1)
		zone.add_child(root)
		root.global_position = pos
		_box(root, pos + Vector3(0, 0.8, 0), Vector3(2.2, 1.6, 1.2), _mat(Color(0.2, 0.32, 0.25), 0.55, 0.5))
		_box(root, pos + Vector3(0, 1.75, 0), Vector3(0.5, 0.3, 0.5), _mat(Color(0.8, 0.75, 0.2), 0.4, 0.6), false)
		var light := OmniLight3D.new()
		light.light_color = Color(0.3, 0.8, 1.0)
		light.omni_range = 7.0
		light.light_energy = 1.5
		root.add_child(light)
		light.position = Vector3(0, 2.4, 0)
		var label := _sign(root, pos + Vector3.UP * 3.0, "⚡ GEN %d  ONLINE" % (i + 1), Color(0.4, 0.85, 1.0), 72)
		_mark(root, Color(0.3, 0.8, 1.0), "⚡")
		gens.append({"pos": pos, "state": "online", "label": label, "light": light, "sap_t": 0.0, "node": root})
	_sign(zone, _ground(PRECINCT, 3.0) + Vector3.UP * 9.0, "POLICE PRECINCT 12 — HOLDING CELLS", Color(0.6, 0.8, 1.0), 110)
	for k in int(_cfg("roof_snipers", 6)):
		var a := TAU * float(k) / 6.0
		sniper(_ground(PRECINCT + Vector3(cos(a), 0, sin(a)) * 48.0, 90.0), "WolfSniper_%d" % (k + 1), "sniper", "sniper")
	squad(PRECINCT + Vector3(0, 0, -30), int(_cfg("first_squad", 6)), "IronWolf_Front", "wolf", 3, "wolf")

func gens_online() -> int:
	var n := 0
	for g in gens:
		if g["state"] == "online":
			n += 1
	return n

func _tick(delta: float) -> void:
	wave_t -= delta
	if wave_t <= 0.0 and not (kovac_state == "dead" and revenge_sent):
		wave_t = float(_cfg("wave_seconds", 75))
		spawn_wave()
	for i in gens.size():
		var g: Dictionary = gens[i]
		if g["state"] != "online":
			continue
		var sapping := false
		for f in foes:
			if f["tag"] == "sapper_%d" % i and _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(g["pos"]) < 6.0:
				sapping = true
				break
		g["sap_t"] = float(g["sap_t"]) + delta if sapping else 0.0
		if sapping:
			(g["label"] as Label3D).text = "⚡ GEN %d  SAPPERS! %d" % [i + 1, int(maxf(0.0, float(_cfg("sap_seconds", 12.0)) - float(g["sap_t"])))]
		if float(g["sap_t"]) >= float(_cfg("sap_seconds", 12.0)):
			gen_down(i, true)
	if kovac_state == "caged" and elapsed() >= float(_cfg("kovac_release_seconds", 600)):
		release_kovac("KOVAČ RIPS THE CELL DOOR OFF ITS HINGES!")

func spawn_wave() -> void:
	wave += 1
	var from: Vector3 = PRECINCT + STREETS[wave % STREETS.size()]
	var size := mini(6 + 2 * wave, int(_cfg("wave_cap", 18)))
	if kovac_state == "dead":
		size = int(_cfg("revenge_size", 20))
		revenge_sent = true
		_say("REVENGE WAVE — %d IRON WOLVES WANT BLOOD FOR KOVAČ!" % size)
	else:
		_say("WAVE %d — %d IRON WOLVES FROM THE %s STREET!" % [wave, size, ["NORTH", "EAST", "SOUTH", "WEST"][wave % 4]])
	squad(from, size, "IronWolf_W%d" % wave, "wolf", 3, "wolf")
	# sappers rappel onto the generators that are still running
	var targets := []
	for i in gens.size():
		if gens[i]["state"] == "online":
			targets.append(i)
	for k in mini(targets.size(), 1 + wave / 3):
		var gi: int = targets[(wave + k) % targets.size()]
		for s in 2:
			var e := foe("city_guard", _free_spot(gens[gi]["pos"] + Vector3(1.5 * (s * 2 - 1), 0, 1.5), 3.0), "Sapper_G%d_W%d_%d" % [gi + 1, wave, s + 1], "sapper_%d" % gi, "sapper")
			e.set("patrol_radius", 1.5)

func gen_down(i: int, tell: bool) -> void:
	var g: Dictionary = gens[i]
	if g["state"] != "online":
		return
	g["state"] = "down"
	g["sap_t"] = 0.0
	(g["label"] as Label3D).text = "⚡ GEN %d  DOWN — REPAIR!" % (i + 1)
	(g["label"] as Label3D).modulate = Color(1.0, 0.35, 0.2)
	(g["light"] as OmniLight3D).light_energy = 0.0
	(g["node"] as Node).set_meta("map_color", Color(1.0, 0.3, 0.2))
	_boom(g["pos"])
	if tell:
		_send("p_down", {"gen": i, "team": my_team()})
	_say("GENERATOR %d BLOWN! %d OF 4 STILL HOLDING THE CELLS" % [i + 1, gens_online()])
	if gens_online() == 0 and kovac_state == "caged":
		release_kovac("ALL FOUR GENERATORS DOWN — JAILBREAK! KOVAČ IS FREE!")

func gen_fix(i: int, team: int) -> void:
	var g: Dictionary = gens[i]
	if g["state"] != "down":
		return
	g["state"] = "online"
	(g["label"] as Label3D).text = "⚡ GEN %d  ONLINE (TEAM %d)" % [i + 1, team + 1]
	(g["label"] as Label3D).modulate = Color(0.4, 0.85, 1.0)
	(g["light"] as OmniLight3D).light_energy = 1.5
	(g["node"] as Node).set_meta("map_color", Color(0.3, 0.8, 1.0))
	team_repairs[team] = int(team_repairs.get(team, 0)) + 1

func release_kovac(why: String) -> void:
	if kovac_state != "caged":
		return
	kovac_state = "free"
	_say(why)
	kovac = boss("GRIM KOVAČ", _free_spot(PRECINCT, 8.0), float(_cfg("kovac_life", 4.5)), [0.75, 0.5, 0.25], int(_cfg("boss_summon", 4)), "kovac")
	squad(PRECINCT, 4, "KovacGuard", "boss_guard", 1, "guard")

func _on_boss_down(_b: Dictionary) -> void:
	kovac_state = "dead"
	wave_t = minf(wave_t, 8.0)

func _channel_spots() -> Array:
	var out := []
	for i in gens.size():
		if gens[i]["state"] == "down":
			out.append(["repair gen %d" % (i + 1), gens[i]["pos"], 3.0, float(_cfg("repair_seconds", 6.0))])
	return out

func _on_channel_done(id: String) -> void:
	var i := int(id.get_slice(" ", 2)) - 1
	if i < 0 or i >= gens.size() or gens[i]["state"] != "down":
		return
	gen_fix(i, my_team())
	_add_points(_pts("repair"))
	_send("p_fix", {"gen": i, "team": my_team()})
	_chime(1)
	_say("GENERATOR %d BACK ONLINE! +%d" % [i + 1, _pts("repair")])

func _on_tier_event(kind: String, d: Dictionary) -> void:
	var i := int(d.get("gen", -1))
	if i < 0 or i >= gens.size():
		return
	match kind:
		"p_down":
			gen_down(i, false)
		"p_fix":
			if gens[i]["state"] == "down":
				gen_fix(i, int(d.get("team", 0)))
				team_points[int(d.get("team", 0))] = float(team_points.get(int(d.get("team", 0)), 0)) + _pts("repair")
				if channel_id == "repair gen %d" % (i + 1):
					channel_id = ""
					channel_t = 0.0

func _status_text() -> String:
	var k := "KOVAČ: CAGED (out in %d:%02d)" % [int(maxf(0.0, float(_cfg("kovac_release_seconds", 600)) - elapsed())) / 60, int(maxf(0.0, float(_cfg("kovac_release_seconds", 600)) - elapsed())) % 60]
	if kovac_state == "free":
		k = "KOVAČ: FREE — %d%% life%s" % [int(100.0 * boss_ratio(kovac)), "  IRON SKIN!" if float(kovac["skin_t"]) > 0.0 else ""]
	elif kovac_state == "dead":
		k = "KOVAČ: DOWN"
	return "GENERATORS %d/4  •  WAVE %d (next %ds)  •  %s" % [gens_online(), wave, int(maxf(0.0, wave_t)), k]

func _goal_text() -> String:
	for i in gens.size():
		if gens[i]["state"] == "down":
			return "GEN %d IS DOWN — %d m — STAND AT IT 6 s TO REPAIR" % [i + 1, int(player.global_position.distance_to(gens[i]["pos"]))]
	return "HUNT KOVAČ!" if kovac_state == "free" else "KILL THE SAPPERS BEFORE THEY BLOW A GENERATOR"

func _result_rows() -> Array:
	return [["Generators repaired", int(team_repairs.get(my_team(), 0))], ["Waves survived", wave], ["Kovač", kovac_state.to_upper()]]
