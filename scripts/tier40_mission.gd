extends BQTierMission
class_name BQTier40Mission
## TIER 40 LIVE — "HARBOUR OF GHOSTS" (owner brief 24 Dec 2026: every tier stronger, more diverse, addictive).
## STORY: the Iron Legion's money came from the sea. With the convoy broken, its banker shows her hand — CAPTAIN
## MARA SILT, queen of the Landly smugglers. Under a night fog so thick you can't see 30 m, her crews are loading a
## stolen cruise missile onto a submarine in the harbour. To launch, she needs three LAUNCH KEYS — one locked in the
## safe of each of her three yachts at the quay.
##  FOG: the docks are blind (real fog). LIGHTHOUSE FLARES: light one (stand 4 s) and the fog burns off for 60 s
##    around you. +50.
##  THE YACHTS: each has a crew on deck. Clear it and CRACK THE SAFE (stand 7 s — any hit restarts). LAUNCH KEY +280.
##  CONTAINER MAZE: every 70 s a bigger smuggler gang pours out of the Cargo Port containers (8, 10, 12 ... 20).
##  FROGMEN: every 50 s divers climb out of the water at the quay nearest you.
##  CAPTAIN SILT: boards her flagship when the first key is taken (or at minute 5). A 4-phase boss; at every phase she
##    JUMPS SHIP to another yacht with a fresh crew. Last phase: her SUBMARINE SURFACES and fires TORPEDO LINES along
##    the quay every 9 s.
##  DOOM: if all 3 keys are not taken by minute 12, THE MISSILE LAUNCHES — it hits the Financial District and every
##    team loses 15 %. Taking the last key ABORTS the launch: +200 to that team.
## Points: smuggler 24, sniper 40, diver 30, guard 30, key 280, flare 50, abort 200, Silt 1400.
## Top 4 promoted (Tier 39 when it ships), bottom 3 -> Tier 41.

const QUAY_X := -167.0
const YACHTS := [["SEA WITCH", Vector3(-176, 0, -235)], ["BLACK PEARL", Vector3(-176, 0, -295)], ["SILVER GHOST", Vector3(-176, 0, -355)]]
const LIGHTHOUSES := [["NORTH LIGHT", Vector3(-160, 0, -395)], ["SOUTH LIGHT", Vector3(-225, 0, -60)]]
const MAZE := Vector3(-140.0, 0.0, -215.0)
const CENTRE := Vector3(-120.0, 0.0, -290.0)
const FINANCIAL := Vector3(60.0, 0.0, 60.0)
const POINTS := {"smuggler": 24, "sniper": 40, "diver": 30, "guard": 30, "key": 280, "flare": 50, "abort": 200, "silt": 1400}

var yachts: Array = []            # [{name, pos, state: locked|taken, team, label, node}]
var flares: Array = []            # [{name, pos, cool, label}]
var clear_t := 0.0                # fog burnt off around you for this long
var wave := 0
var wave_t := 40.0
var diver_t := 50.0
var silt: Dictionary = {}
var silt_state := "ashore"        # ashore (not yet) | aboard | dead
var silt_ship := 0
var sub_up := false
var torpedo_t := 0.0
var launched := false
var aborted := false
var _env: Environment
var _fog_saved := {}

func tier() -> int: return 40
func title() -> String: return "HARBOUR OF GHOSTS"
func points_table() -> Dictionary: return POINTS
func seat_default() -> Dictionary: return BQTier40.seat(1, 0)
func briefing() -> String: return BQTier40.briefing(seat)
func hud_color() -> Color: return Color(0.55, 0.85, 1.0)

func staging(team: int) -> Vector3:
	if team < 0:
		return CENTRE
	return Vector3(-120.0 + 10.0 * float(team % 5), 0.0, -400.0 + 45.0 * float(team / 5) + 140.0 * float(team % 3))

func _build() -> void:
	var white := _mat(Color(0.92, 0.93, 0.95), 0.35, 0.2)
	var deck := _mat(Color(0.45, 0.32, 0.2), 0.8)
	for i in YACHTS.size():
		var pos: Vector3 = YACHTS[i][1]
		var root := Node3D.new()
		root.name = "Yacht_%d" % (i + 1)
		zone.add_child(root)
		root.global_position = pos
		_box(root, pos + Vector3(0, -1.2, 0), Vector3(9.0, 2.4, 24.0), white)          # hull (top at deck level)
		_box(root, pos + Vector3(0, -0.02, 0), Vector3(8.0, 0.1, 22.0), deck, false)    # teak deck
		_box(root, pos + Vector3(0, 1.4, 6.0), Vector3(6.0, 2.8, 7.0), white)          # cabin at the stern
		_box(root, pos + Vector3(4.6, -0.05, -4.0), Vector3(3.0, 0.1, 2.0), deck)      # gangway to the quay
		var label := _sign(root, pos + Vector3.UP * 6.0, "⚓ %s — LAUNCH KEY IN THE SAFE" % YACHTS[i][0], Color(0.6, 0.9, 1.0), 72)
		_mark(root, Color(0.4, 0.8, 1.0), "⚓")
		yachts.append({"name": YACHTS[i][0], "pos": pos, "state": "locked", "team": -1, "label": label, "node": root})
		squad(pos + Vector3(0, 0.1, -3.0), int(_cfg("yacht_crew", 7)), "Crew_Y%d" % (i + 1), "crew", 2, "smuggler")
	for l in LIGHTHOUSES:
		var lp := _ground(l[1], 3.0)
		var root := Node3D.new()
		root.name = "Lighthouse_" + String(l[0]).replace(" ", "")
		zone.add_child(root)
		_box(root, lp + Vector3(0, 4.0, 0), Vector3(2.2, 8.0, 2.2), _mat(Color(0.9, 0.2, 0.2), 0.6))
		var label := _sign(root, lp + Vector3.UP * 9.5, "🔥 %s — LIGHT THE FLARE" % l[0], Color(1.0, 0.7, 0.3), 64)
		_mark(root, Color(1.0, 0.6, 0.2), "🔥")
		flares.append({"name": l[0], "pos": lp + Vector3(1.8, 0, 0), "cool": 0.0, "label": label})
	for k in int(_cfg("crane_snipers", 8)):
		sniper(_ground(Vector3(-150.0, 0.0, -390.0 + 40.0 * k), 90.0), "CraneSniper_%d" % (k + 1), "sniper", "sniper")
	_fog(true)

## Real fog on the world environment (restored when the match ends / the node leaves).
func _fog(on: bool) -> void:
	if _env == null:
		var sc := get_tree().current_scene
		var we: WorldEnvironment = null
		if sc != null:
			for n in sc.find_children("*", "WorldEnvironment", true, false):
				we = n
				break
		if we == null or we.environment == null:
			return
		_env = we.environment
		_fog_saved = {"on": _env.fog_enabled, "d": _env.fog_density, "c": _env.fog_light_color}
	if on:
		_env.fog_enabled = true
		_env.fog_density = float(_cfg("fog_density", 0.045))
		_env.fog_light_color = Color(0.32, 0.38, 0.45)
	else:
		_env.fog_enabled = bool(_fog_saved.get("on", false))
		_env.fog_density = float(_fog_saved.get("d", 0.01))
		_env.fog_light_color = _fog_saved.get("c", Color(0.5, 0.6, 0.7))

func _exit_tree() -> void:
	_fog(false)

func keys_taken() -> int:
	var n := 0
	for y in yachts:
		if y["state"] == "taken":
			n += 1
	return n

func yacht_guarded(i: int) -> bool:
	for f in foes:
		if f["tag"] == "crew" and _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(yachts[i]["pos"]) < 16.0:
			return true
	return false

func launch_left() -> float:
	return float(_cfg("launch_seconds", 720)) - elapsed()

func _tick(delta: float) -> void:
	# fog: burnt away while a flare of yours burns
	if clear_t > 0.0:
		clear_t -= delta
		if clear_t <= 0.0:
			_fog(true)
			_say("THE FLARE IS OUT — THE FOG ROLLS BACK IN.")
	for f in flares:
		f["cool"] = maxf(0.0, float(f["cool"]) - delta)
	# container maze gangs
	wave_t -= delta
	if wave_t <= 0.0:
		wave_t = float(_cfg("wave_seconds", 70))
		wave += 1
		var size := mini(8 + 2 * (wave - 1), int(_cfg("wave_cap", 20)))
		squad(MAZE, size, "MazeGang_W%d" % wave, "smuggler", 2, "smuggler")
		_say("SMUGGLER GANG %d — %d GUNMEN OUT OF THE CONTAINER MAZE!" % [wave, size])
	# frogmen at the quay nearest you
	diver_t -= delta
	if diver_t <= 0.0 and player != null:
		diver_t = float(_cfg("diver_seconds", 50))
		var z := clampf(player.global_position.z, -400.0, -170.0)
		squad(Vector3(QUAY_X + 2.0, 0.0, z + 12.0), int(_cfg("divers", 4)), "Frogman_%d" % int(elapsed()), "diver", 4, "diver")
		_say("FROGMEN CLIMBING OUT OF THE WATER!")
	# Captain Silt
	if silt_state == "ashore" and (keys_taken() >= 1 or elapsed() >= float(_cfg("silt_seconds", 300))):
		board_silt()
	if sub_up and _alive(silt.get("node")):
		torpedo_t -= delta
		if torpedo_t <= 0.0:
			torpedo_t = float(_cfg("torpedo_seconds", 9.0))
			torpedo_line()
	# the missile
	if not launched and not aborted and launch_left() <= 0.0:
		launch()

func board_silt() -> void:
	if silt_state != "ashore":
		return
	silt_state = "aboard"
	silt_ship = 0
	silt = boss("CAPTAIN MARA SILT", yachts[0]["pos"] + Vector3(0, 0.2, 2.0), float(_cfg("silt_life", 7.6)), [0.75, 0.5, 0.25], int(_cfg("boss_summon", 7)), "silt")
	_say("CAPTAIN MARA SILT IS ON THE %s! SHE JUMPS SHIP WHEN HURT — CHASE HER!" % yachts[0]["name"])

## Every phase she jumps to the next yacht with a fresh crew; the last phase brings up the submarine.
func _on_boss_phase(b: Dictionary, phase: int) -> void:
	silt_ship = (silt_ship + 1) % yachts.size()
	(b["node"] as Node3D).global_position = yachts[silt_ship]["pos"] + Vector3(0, 1.1, 2.0)
	squad(yachts[silt_ship]["pos"] + Vector3(0, 0.1, -3.0), int(_cfg("jump_crew", 5)), "SiltCrew_P%d" % phase, "boss_guard", 2, "guard")
	_say("SILT JUMPS TO THE %s WITH A NEW CREW!" % yachts[silt_ship]["name"])
	if phase >= 3 and not sub_up:
		sub_up = true
		torpedo_t = 2.0
		_say("HER SUBMARINE HAS SURFACED — TORPEDOES ALONG THE QUAY!")

## A torpedo line: 6 blasts marching along the quay at your height.
func torpedo_line() -> void:
	if player == null:
		return
	var z := player.global_position.z
	for k in 6:
		shell_at(Vector3(QUAY_X + 3.0 + 4.0 * k, 0.0, z + randf_range(-2.0, 2.0)), 1.6 + 0.25 * k)
	_say("TORPEDO LINE — GET OFF THE QUAY!")

func _on_boss_down(_b: Dictionary) -> void:
	silt_state = "dead"
	sub_up = false
	_say("CAPTAIN MARA SILT IS DOWN — THE SMUGGLERS SCATTER!")

func take_key(i: int, team: int) -> void:
	var y: Dictionary = yachts[i]
	if y["state"] != "locked":
		return
	y["state"] = "taken"
	y["team"] = team
	(y["label"] as Label3D).text = "⚓ %s — KEY TAKEN (TEAM %d)" % [y["name"], team + 1]
	(y["label"] as Label3D).modulate = Color(0.5, 1.0, 0.5)
	(y["node"] as Node).remove_from_group("map_markers")
	if keys_taken() == yachts.size() and not launched:
		aborted = true
		_say("ALL THREE KEYS TAKEN — THE MISSILE LAUNCH IS ABORTED!")

func launch() -> void:
	if launched or aborted:
		return
	launched = true
	var cut := float(_cfg("missile_cut", 0.15))
	for t in team_points.keys():
		team_points[t] = float(team_points[t]) * (1.0 - cut)
	_boom(FINANCIAL)
	_say("THE MISSILE HAS LAUNCHED — IT HIT THE FINANCIAL DISTRICT! EVERY TEAM LOSES %d%%." % int(cut * 100.0))

func light_flare(i: int) -> void:
	flares[i]["cool"] = float(_cfg("flare_cooldown", 45.0))
	clear_t = float(_cfg("flare_seconds", 60.0))
	_fog(false)

func _channel_spots() -> Array:
	var out := []
	for i in yachts.size():
		if yachts[i]["state"] == "locked" and not yacht_guarded(i):
			out.append(["crack safe %d" % (i + 1), yachts[i]["pos"] + Vector3(0, 0, 4.0), 3.4, float(_cfg("safe_seconds", 7.0))])
	for i in flares.size():
		if float(flares[i]["cool"]) <= 0.0:
			out.append(["light flare %d" % (i + 1), flares[i]["pos"], 3.0, float(_cfg("flare_light_seconds", 4.0))])
	return out

func _on_channel_done(id: String) -> void:
	var i := int(id.get_slice(" ", 2)) - 1
	if id.begins_with("light flare"):
		if i < 0 or i >= flares.size():
			return
		light_flare(i)
		_add_points(_pts("flare"))
		_chime(0)
		_say("FLARE LIT! +%d — THE FOG BURNS OFF FOR %d s" % [_pts("flare"), int(clear_t)])
		return
	if i < 0 or i >= yachts.size() or yachts[i]["state"] != "locked":
		return
	take_key(i, my_team())
	_add_points(_pts("key"))
	_send("h_key", {"yacht": i, "team": my_team()})
	_chime(2)
	_say("LAUNCH KEY TAKEN FROM THE %s! +%d — %d OF 3" % [yachts[i]["name"], _pts("key"), keys_taken()])
	if aborted:
		_add_points(_pts("abort"))
		_say("YOU TOOK THE LAST KEY — LAUNCH ABORTED! +%d" % _pts("abort"))

func _on_tier_event(kind: String, d: Dictionary) -> void:
	var i := int(d.get("yacht", -1))
	if kind == "h_key" and i >= 0 and i < yachts.size() and yachts[i]["state"] == "locked":
		var tm := int(d.get("team", 0))
		take_key(i, tm)
		team_points[tm] = float(team_points.get(tm, 0)) + _pts("key") + (_pts("abort") if aborted else 0)
		if channel_id == "crack safe %d" % (i + 1):
			channel_id = ""
			channel_t = 0.0

func _on_finish() -> void:
	_fog(false)

func _outcome() -> String:
	return ("MISSILE HIT THE CITY — PLACE %d" % finish_place) if launched else ("LAUNCH STOPPED — PLACE %d" % finish_place)

func _status_text() -> String:
	var s := "SILT: BOARDS AT %d:%02d" % [int(maxf(0.0, float(_cfg("silt_seconds", 300)) - elapsed())) / 60, int(maxf(0.0, float(_cfg("silt_seconds", 300)) - elapsed())) % 60]
	if silt_state == "aboard":
		s = "SILT: %s %d%%%s" % [yachts[silt_ship]["name"], int(100.0 * boss_ratio(silt)), "  SUB UP!" if sub_up else ""]
	elif silt_state == "dead":
		s = "SILT: DOWN"
	var m := "LAUNCH ABORTED" if aborted else ("MISSILE GONE" if launched else "LAUNCH IN %d:%02d" % [int(maxf(0.0, launch_left())) / 60, int(maxf(0.0, launch_left())) % 60])
	var fog := "  •  FOG CLEAR %ds" % int(clear_t) if clear_t > 0.0 else "  •  FOG"
	return "KEYS %d/3  •  %s  •  %s%s" % [keys_taken(), m, s, fog]

func _goal_text() -> String:
	if silt_state == "aboard" and player.global_position.distance_to(silt["node"].global_position) < 50.0:
		return "KILL CAPTAIN SILT ON THE %s — %d m" % [yachts[silt_ship]["name"], int(player.global_position.distance_to(silt["node"].global_position))]
	for i in yachts.size():
		if yachts[i]["state"] == "locked":
			return "%s — %d m — %s" % [yachts[i]["name"], int(player.global_position.distance_to(yachts[i]["pos"])), "CLEAR THE CREW" if yacht_guarded(i) else "CRACK THE SAFE (7 s)"]
	return "SINK WHAT IS LEFT OF SILT'S CREWS"

func _result_rows() -> Array:
	var mine := 0
	for y in yachts:
		if int(y["team"]) == my_team():
			mine += 1
	return [["Launch keys taken", mine], ["Missile", "HIT THE CITY" if launched else "STOPPED"], ["Captain Silt", "DOWN" if silt_state == "dead" else "ESCAPED"]]
