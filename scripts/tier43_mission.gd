extends BQTierMission
class_name BQTier43Mission
## TIER 43 LIVE — "BLACKOUT PROTOCOL" (owner brief 23 Dec 2026: tougher and thicker than Tier 44).
## STORY: Kovač was only the muscle. The brain is CIPHER, leader of THE NULL — a cyber-terror cell that paid the
## Iron Wolves with stolen bank gold (Tier 48). Tonight the Null runs BLACKOUT PROTOCOL: they have hacked the six
## RELAY STATIONS that power Landly — City Hall, the Fire Station, the Financial District, Central Park, the
## Freight Rail Yard and the Cargo Port. Hospitals are on batteries, the police radios are dead.
##  - Every hacked relay is held by a Null squad (rifles + gunners) and a drone sniper.
##  - REBOOT a relay: clear it, stand at the console 10 s — any hit restarts it. +150, and the relay pays your team
##    every second while it stays online (worked out the same on every phone from the shared ownership).
##  - The Null fight back: every 90 s a NULL STRIKE TEAM re-hacks the relay that has been online longest and digs
##    in there. Null DRONE STRIKES hunt heroes (a red ring, then a blast) every 30 s.
##  - CIPHER waits on the City Hall roof inside a SHIELD DOME. The dome only drops while 4+ relays are online at once.
##    He is a 5-phase war boss: at 80/60/40/20 % he re-hacks two relays (so the dome can come back), puts on IRON
##    SKIN and calls more Null. Kill him: +700.
## Points: Null 18, drone sniper 30, strike team 25, Cipher guard 22, reboot 150, relay 1/s, Cipher 700.
## Top 4 -> Tier 42, bottom 3 -> Tier 44.

const CENTRE := Vector3(150.0, 0.0, -120.0)
const RELAYS := [
	["CITY HALL", Vector3(352, 0, 60)],
	["FIRE STATION", Vector3(305, 0, 26)],
	["FINANCIAL", Vector3(215, 0, 8)],
	["CENTRAL PARK", Vector3(218, 0, -362)],
	["RAIL YARD", Vector3(80, 0, -323)],
	["CARGO PORT", Vector3(-150, 0, -210)],
]
const CIPHER_SPOT := Vector3(363, 0, 72)
const POINTS := {"null": 18, "drone": 30, "strike": 25, "guard": 22, "reboot": 150, "cipher": 700}

var relays: Array = []            # [{name, pos, state: hacked|online, owner, since, label, light, node}]
var rehack_t := 90.0
var strike_t := 30.0
var cipher: Dictionary = {}
var shield_up := true
var shield: MeshInstance3D
var team_reboots := {}

func tier() -> int: return 43
func title() -> String: return "BLACKOUT PROTOCOL"
func points_table() -> Dictionary: return POINTS
func seat_default() -> Dictionary: return BQTier43.seat(1, 0)
func briefing() -> String: return BQTier43.briefing(seat)
func hud_color() -> Color: return Color(0.35, 1.0, 0.75)

func staging(team: int) -> Vector3:
	if team < 0:
		return CENTRE
	var a := TAU * float(team) / float(BQTier43.TEAMS)
	return CENTRE + Vector3(cos(a), 0.0, sin(a)) * 120.0

func _build() -> void:
	for i in RELAYS.size():
		var pos := _ground(RELAYS[i][1], 3.0)
		var root := Node3D.new()
		root.name = "Relay_%d" % (i + 1)
		zone.add_child(root)
		root.global_position = pos
		_box(root, pos + Vector3(0, 1.2, 0), Vector3(1.4, 2.4, 1.0), _mat(Color(0.14, 0.15, 0.18), 0.45, 0.7))
		_box(root, pos + Vector3(0, 1.6, 0.52), Vector3(1.0, 0.7, 0.04), _mat(Color(0.2, 1.0, 0.6), 0.3, 0.0, 1.5), false)
		for k in 2:   # antenna mast
			_box(root, pos + Vector3(-0.5 + k, 4.0, 0), Vector3(0.12, 3.2, 0.12), _mat(Color(0.6, 0.62, 0.65), 0.4, 0.8), false)
		var light := OmniLight3D.new()
		light.omni_range = 8.0
		root.add_child(light)
		light.position = Vector3(0, 3.0, 0)
		var label := _sign(root, pos + Vector3.UP * 6.2, "", Color.WHITE, 80)
		_mark(root, Color(1.0, 0.2, 0.3), "⌁")
		relays.append({"name": RELAYS[i][0], "pos": pos, "state": "online", "owner": -1, "since": 0.0, "label": label, "light": light, "node": root})
		hack(i, false)
		squad(pos, int(_cfg("relay_squad", 5)), "Null_R%d" % (i + 1), "null", 2, "null")
		sniper(_ground(pos + Vector3(14, 0, -10), 70.0), "NullDrone_R%d" % (i + 1), "drone", "drone")
	# Cipher behind his dome
	var top := _ground(CIPHER_SPOT, 120.0)
	cipher = boss("CIPHER", top, float(_cfg("cipher_life", 5.0)), [0.8, 0.6, 0.4, 0.2], int(_cfg("boss_summon", 5)), "cipher")
	squad(top, 4, "CipherGuard", "boss_guard", 1, "guard")
	shield = MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 9.0; sm.height = 18.0
	shield.mesh = sm
	var m := _mat(Color(0.3, 0.9, 1.0, 0.18), 0.1, 0.0, 1.2)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield.material_override = m
	zone.add_child(shield)
	shield.global_position = top
	_sign(zone, top + Vector3.UP * 11.0, "CIPHER — SHIELD DOME", Color(0.4, 0.95, 1.0), 110)
	_set_shield(true)

func relays_online() -> int:
	var n := 0
	for r in relays:
		if r["state"] == "online":
			n += 1
	return n

func hack(i: int, announce: bool) -> void:
	var r: Dictionary = relays[i]
	if r["state"] == "hacked":
		return
	r["state"] = "hacked"
	r["owner"] = -1
	(r["label"] as Label3D).text = "⌁ %s\nHACKED BY THE NULL" % r["name"]
	(r["label"] as Label3D).modulate = Color(1.0, 0.25, 0.35)
	(r["light"] as OmniLight3D).light_color = Color(1.0, 0.1, 0.2)
	(r["light"] as OmniLight3D).light_energy = 1.4
	(r["node"] as Node).set_meta("map_color", Color(1.0, 0.2, 0.3))
	if announce:
		_say("THE NULL RE-HACKED %s! %d RELAYS ONLINE" % [r["name"], relays_online()])

func reboot(i: int, team: int) -> void:
	var r: Dictionary = relays[i]
	if r["state"] != "hacked":
		return
	r["state"] = "online"
	r["owner"] = team
	r["since"] = elapsed()
	var c := Color(0.3, 1.0, 0.6) if team == my_team() else Color(0.95, 0.85, 0.3)
	(r["label"] as Label3D).text = "⌁ %s\nONLINE — TEAM %d" % [r["name"], team + 1]
	(r["label"] as Label3D).modulate = c
	(r["light"] as OmniLight3D).light_color = c
	(r["node"] as Node).set_meta("map_color", c)
	team_reboots[team] = int(team_reboots.get(team, 0)) + 1

func relay_guarded(i: int) -> bool:
	for f in foes:
		if f["tag"] in ["null", "strike"] and _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(relays[i]["pos"]) < 14.0:
			return true
	return false

func _set_shield(on: bool) -> void:
	shield_up = on
	if shield != null:
		shield.visible = on
	if _alive(cipher.get("node")):
		var base := float(_cfg("tier_health", 4.5))
		cipher["node"].set_meta("tier_health", base * float(_cfg("shield_mult", 60.0)) if on else base)
		cipher["skin_t"] = 0.0

func _tick(delta: float) -> void:
	# relay income for every team, the same on every phone
	for r in relays:
		if r["state"] == "online" and int(r["owner"]) >= 0:
			team_points[int(r["owner"])] = float(team_points.get(int(r["owner"]), 0)) + float(_cfg("relay_pps", 1.0)) * delta
	rehack_t -= delta
	if rehack_t <= 0.0:
		rehack_t = float(_cfg("rehack_seconds", 90))
		var oldest := -1
		for i in relays.size():
			if relays[i]["state"] == "online" and (oldest < 0 or float(relays[i]["since"]) < float(relays[oldest]["since"])):
				oldest = i
		if oldest >= 0:
			strike_team(oldest, true)
	strike_t -= delta
	if strike_t <= 0.0:
		strike_t = float(_cfg("drone_strike_seconds", 30))
		if player != null and player.get("defeated_state") != true:
			shell_at(player.global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), 2.5)
			_say("NULL DRONE STRIKE ON YOUR POSITION — MOVE!")
	var want := relays_online() < int(_cfg("relays_to_drop_shield", 4))
	if _alive(cipher.get("node")) and want != shield_up:
		_set_shield(want)
		_say("CIPHER'S SHIELD DOME IS DOWN — GO FOR THE CITY HALL ROOF!" if not want else "CIPHER'S SHIELD DOME IS BACK UP — REBOOT MORE RELAYS!")

func strike_team(i: int, tell: bool) -> void:
	hack(i, true)
	squad(relays[i]["pos"], int(_cfg("strike_size", 6)), "NullStrike_R%d_%d" % [i + 1, int(elapsed())], "strike", 2, "strike")
	if tell:
		_send("r_hack", {"relay": i, "team": my_team()})

## Cipher's phases re-hack the two oldest online relays (so the dome can come back up).
func _on_boss_phase(_b: Dictionary, _phase: int) -> void:
	for n in 2:
		var oldest := -1
		for i in relays.size():
			if relays[i]["state"] == "online" and (oldest < 0 or float(relays[i]["since"]) < float(relays[oldest]["since"])):
				oldest = i
		if oldest >= 0:
			strike_team(oldest, true)

func _on_boss_down(_b: Dictionary) -> void:
	_set_shield(false)
	shield.visible = false

func _channel_spots() -> Array:
	var out := []
	for i in relays.size():
		if relays[i]["state"] == "hacked" and not relay_guarded(i):
			out.append(["reboot %s" % String(relays[i]["name"]).to_lower(), relays[i]["pos"], 3.0, float(_cfg("reboot_seconds", 10.0)), i])
	return out

func _relay_by_channel(id: String) -> int:
	for i in relays.size():
		if id == "reboot %s" % String(relays[i]["name"]).to_lower():
			return i
	return -1

func _on_channel_done(id: String) -> void:
	var i := _relay_by_channel(id)
	if i < 0 or relays[i]["state"] != "hacked":
		return
	reboot(i, my_team())
	_add_points(_pts("reboot"))
	_send("r_on", {"relay": i, "team": my_team()})
	_chime(1)
	_say("%s REBOOTED! +%d — it pays your team every second. %d/6 ONLINE" % [relays[i]["name"], _pts("reboot"), relays_online()])

func _on_tier_event(kind: String, d: Dictionary) -> void:
	var i := int(d.get("relay", -1))
	if i < 0 or i >= relays.size():
		return
	var tm := int(d.get("team", 0))
	match kind:
		"r_on":
			if relays[i]["state"] == "hacked":
				reboot(i, tm)
				team_points[tm] = float(team_points.get(tm, 0)) + _pts("reboot")
				if _relay_by_channel(channel_id) == i:
					channel_id = ""
					channel_t = 0.0
		"r_hack":
			if relays[i]["state"] == "online":
				strike_team(i, false)

func _status_text() -> String:
	var c := "CIPHER: SHIELDED" if shield_up else "CIPHER: EXPOSED"
	if not _alive(cipher.get("node")):
		c = "CIPHER: DOWN"
	elif not shield_up:
		c += " — %d%%" % int(100.0 * boss_ratio(cipher))
	return "RELAYS ONLINE %d/6 (4 drop the dome)  •  RE-HACK IN %ds  •  %s" % [relays_online(), int(maxf(0.0, rehack_t)), c]

func _goal_text() -> String:
	if not shield_up and _alive(cipher.get("node")):
		return "THE DOME IS DOWN — CITY HALL ROOF, %d m" % int(player.global_position.distance_to(cipher["node"].global_position))
	var best := -1
	var bd := INF
	for i in relays.size():
		if relays[i]["state"] == "hacked":
			var dd := player.global_position.distance_to(relays[i]["pos"])
			if dd < bd:
				bd = dd
				best = i
	if best < 0:
		return "HOLD THE GRID"
	return "%s RELAY — %d m — %s" % [relays[best]["name"], int(bd), "CLEAR THE NULL" if relay_guarded(best) else "STAND AT THE CONSOLE 10 s"]

func _result_rows() -> Array:
	return [["Relays rebooted", int(team_reboots.get(my_team(), 0))], ["Cipher", "DOWN" if not _alive(cipher.get("node")) else "ESCAPED"]]
