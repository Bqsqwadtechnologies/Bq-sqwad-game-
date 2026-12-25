extends BQTierMission
class_name BQTier35Mission
## TIER 35 LIVE — "CROWN OF LANDLY", THE FINALE of the 41-35 arc (owner brief 24 Dec 2026).
## STORY: Rook, Silt, Venn, the Vulture Queen, the Mirrors and the High Judge all answered to one man — THE SOVEREIGN.
## On the last night he takes CITY HALL and crowns himself king of Landly. The BQ Sqwad takes the crown back.
##  ACT 1 — THE BREACH: 3 armoured GATES in front of City Hall, each held by a gate squad. Clear it, plant a charge
##    (5 s, a hit restarts) = gate blown (+300, told to the arena). All 3 blown = Act 2.
##  ACT 2 — THE LIEUTENANT HALLS: 4 halls high above the plaza, reached by LIFTS (stand 2 s on a pad; a pad up top
##    brings you down — NO STAIRS). Each hall has a lieutenant (x3.6, +500) who fights with an old boss's trick:
##    ROAD WARDEN rams (red ring on you, 8 s) • FOG ADMIRAL rolls fog in • PLAGUE DOCTOR grows poison •
##    SKY MARSHAL wing storms.
##  ACT 3 — THE SOVEREIGN: 3 lieutenants down or minute 9. x10.5, SEVEN phases, each a power from Tiers 41-36:
##    RAM -> FOG -> POISON -> WING STORM -> MIRROR CLONES -> SENTENCE (pods + map blackout) -> LAST STAND (iron skin
##    x2 time + every power at once).
##  DOOM: still on the throne at minute 14 -> every team -30 %.
## Points: royal 28, sniper 42, guard 32, gate 300, lieutenant 500, mirror 400, sovereign 2500.
## Top tier of the 41-35 arc: first place is crowned (promotion reward kept for future tiers).

const HALL := Vector3(340.0, 0.0, 72.0)
const GATES := [Vector3(326, 0, 52), Vector3(322, 0, 72), Vector3(326, 0, 92)]
const LIEUTENANTS := [["THE ROAD WARDEN", "ram", Vector3(300, 0, 40)], ["THE FOG ADMIRAL", "fog", Vector3(300, 0, 104)], ["THE PLAGUE DOCTOR", "poison", Vector3(270, 0, 40)], ["THE SKY MARSHAL", "storm", Vector3(270, 0, 104)]]
const HALL_H := 28.0
const POINTS := {"royal": 28, "sniper": 42, "guard": 32, "gate": 300, "lieutenant": 500, "mirror": 400, "sovereign": 2500}

var act := 1
var gates: Array = []             # [{pos, blown, team, label, node}]
var halls: Array = []             # [{name, trick, pad, top, boss, t}]
var in_hall := -1
var sov: Dictionary = {}
var sov_state := "waiting"        # waiting | out | dead
var sov_powers: Array = []
var sov_t := {}
var doomed := false
var clouds: Array = []
var poison_acc := 0.0
var blackout_t := 0.0
var fog_on := false
var _env: Environment
var _fog_saved := {}

func tier() -> int: return 35
func title() -> String: return "CROWN OF LANDLY"
func points_table() -> Dictionary: return POINTS
func seat_default() -> Dictionary: return BQTier35.seat(1, 0)
func briefing() -> String: return BQTier35.briefing(seat)
func hud_color() -> Color: return Color(1.0, 0.85, 0.3)

func staging(team: int) -> Vector3:
	if team < 0:
		return Vector3(240, 0, 72)
	return Vector3(230.0 - 4.0 * float(team % 5), 0.0, 20.0 + 8.0 * float(team))

func _build() -> void:
	var steel := _mat(Color(0.3, 0.28, 0.25), 0.4, 0.8)
	var gold := _mat(Color(0.95, 0.75, 0.25), 0.3, 0.9, 0.4)
	for k in GATES.size():
		var gp := _ground(GATES[k], 30.0)
		var root := Node3D.new()
		root.name = "Gate_%d" % (k + 1)
		zone.add_child(root)
		_box(root, gp + Vector3(0, 2.5, 0), Vector3(1.2, 5.0, 7.0), steel)
		var label := _sign(root, gp + Vector3.UP * 7.0, "🚪 GATE %d — CLEAR IT, PLANT A CHARGE (5 s)" % (k + 1), Color(1.0, 0.8, 0.3), 60)
		_mark(root, Color(1.0, 0.7, 0.2), "🚪")
		gates.append({"pos": gp + Vector3(-2.5, 0, 0), "blown": false, "team": -1, "label": label, "node": root})
		squad(gp + Vector3(-6, 0, 0), int(_cfg("gate_squad", 7)), "GateSquad_%d" % (k + 1), "gate", 3, "royal")
	for i in LIEUTENANTS.size():
		var base: Vector3 = _ground(LIEUTENANTS[i][2], 30.0)
		var top := Vector3(base.x, base.y + HALL_H, base.z)
		var root := Node3D.new()
		root.name = "Hall_%d" % (i + 1)
		zone.add_child(root)
		_box(root, top + Vector3(0, -0.5, 0), Vector3(20.0, 1.0, 20.0), steel)                 # hall floor
		_box(root, top + Vector3(0, 0.7, 9.8), Vector3(20.0, 1.4, 0.4), gold)                  # rails
		_box(root, top + Vector3(0, 0.7, -9.8), Vector3(20.0, 1.4, 0.4), gold)
		_box(root, top + Vector3(9.8, 0.7, 0), Vector3(0.4, 1.4, 20.0), gold)
		_box(root, top + Vector3(-9.8, 0.7, 0), Vector3(0.4, 1.4, 20.0), gold)
		var pad := base + Vector3(-13, 0, 0)
		_box(root, pad + Vector3(0, 0.05, 0), Vector3(3.0, 0.1, 3.0), _mat(Color(0.3, 0.8, 1.0), 0.3, 0.0, 1.5), false)
		_box(root, Vector3(pad.x, base.y + HALL_H * 0.5, pad.z), Vector3(0.3, HALL_H, 0.3), steel, false)   # lift shaft
		_sign(root, pad + Vector3.UP * 3.5, "🛗 LIFT TO %s'S HALL (2 s)" % LIEUTENANTS[i][0], Color(0.5, 0.9, 1.0), 56)
		_mark(root, Color(0.4, 0.9, 1.0), "🛗")
		halls.append({"name": LIEUTENANTS[i][0], "trick": LIEUTENANTS[i][1], "pad": pad, "top": top, "down_pad": top + Vector3(-7, 0, -7), "boss": {}, "t": 8.0})
	for k in int(_cfg("rooftop_snipers", 10)):
		var a := TAU * float(k) / 10.0
		sniper(_ground(HALL + Vector3(cos(a) * 60.0, 0.0, sin(a) * 60.0), 90.0), "RoyalSniper_%d" % (k + 1), "sniper", "sniper")

func gates_blown() -> int:
	var n := 0
	for g in gates:
		if g["blown"]:
			n += 1
	return n

func gate_guarded(k: int) -> bool:
	for f in foes:
		if f["tag"] == "gate" and _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(gates[k]["pos"]) < 16.0:
			return true
	return false

func lieutenants_down() -> int:
	var n := 0
	for h in halls:
		if not h["boss"].is_empty() and not _alive(h["boss"]["node"]):
			n += 1
	return n

func blow_gate(k: int, team: int) -> void:
	var g: Dictionary = gates[k]
	if g["blown"]:
		return
	g["blown"] = true
	g["team"] = team
	_boom(g["pos"])
	for c in (g["node"] as Node).get_children():
		if c is StaticBody3D or c is MeshInstance3D:
			c.queue_free()
	(g["label"] as Label3D).text = "🚪 GATE %d — BLOWN (TEAM %d)" % [k + 1, team + 1]
	(g["node"] as Node).remove_from_group("map_markers")
	if gates_blown() == gates.size() and act == 1:
		open_act2()

func open_act2() -> void:
	act = 2
	for h in halls:
		h["boss"] = boss(h["name"], h["top"] + Vector3(3, 0.2, 3), float(_cfg("lieutenant_life", 3.6)), [], 0, "lieutenant")
		squad(h["top"] + Vector3(-3, 0.2, 4), int(_cfg("hall_guards", 4)), "HallGuard_" + String(h["name"]).replace(" ", ""), "boss_guard", 2, "guard")
	_say("ACT 2 — THE GATES ARE DOWN! RIDE THE LIFTS TO THE FOUR LIEUTENANT HALLS.")

func _tick(delta: float) -> void:
	# lieutenant tricks while you're in their hall
	if in_hall >= 0 and player != null and player.global_position.y < halls[in_hall]["top"].y - 10.0:
		in_hall = -1
	if in_hall >= 0:
		var h: Dictionary = halls[in_hall]
		if not h["boss"].is_empty() and _alive(h["boss"]["node"]):
			h["t"] = float(h["t"]) - delta
			if float(h["t"]) <= 0.0:
				h["t"] = float(_cfg("trick_seconds", 8.0))
				use_power(h["boss"], h["trick"])
	# clouds / blackout / fog
	for c in clouds:
		c["r"] = minf(float(_cfg("cloud_max_r", 18.0)), float(c["r"]) + 0.4 * delta)
		(c["node"] as Node3D).scale = Vector3(float(c["r"]), 1.0, float(c["r"]))
	if player != null and in_poison(player.global_position):
		poison_acc += float(_cfg("poison_dps", 18.0)) * delta
		if poison_acc >= 1.0 and player.has_method("take_damage"):
			player.take_damage(int(poison_acc))
			poison_acc -= float(int(poison_acc))
	if blackout_t > 0.0:
		blackout_t -= delta
		if blackout_t <= 0.0:
			_set_maps(true)
	# act 3
	if sov_state == "waiting" and act >= 2 and (lieutenants_down() >= 3 or elapsed() >= float(_cfg("sovereign_seconds", 540))):
		crown_sovereign()
	elif sov_state == "waiting" and elapsed() >= float(_cfg("sovereign_seconds", 540)):
		crown_sovereign()
	if sov_state == "out":
		for p in sov_powers:
			sov_t[p] = float(sov_t.get(p, 3.0)) - delta
			if float(sov_t[p]) <= 0.0:
				sov_t[p] = float(_cfg("sovereign_power_seconds", 10.0))
				use_power(sov, p)
	if not doomed and sov_state != "dead" and elapsed() >= float(_cfg("doom_seconds", 840)):
		doom()

## The old bosses' tricks, reused by lieutenants and the Sovereign.
func use_power(b: Dictionary, power: String) -> void:
	if player == null or b.is_empty() or not _alive(b["node"]):
		return
	var n: Node3D = b["node"]
	match power:
		"ram":
			shell_at(player.global_position, 1.8)
			_say("%s RAMS — GET OUT OF THE RING!" % b["name"])
		"fog":
			_fog(true)
			_say("%s ROLLS IN THE FOG!" % b["name"])
		"poison":
			add_cloud(player.global_position + Vector3(4, 0, 0))
			_say("%s SPREADS THE PLAGUE!" % b["name"])
		"storm":
			for k in 5:
				var a := TAU * float(k) / 5.0
				shell_at(player.global_position + Vector3(cos(a), 0, sin(a)) * 4.5 + Vector3.UP * 1.0, 2.0)
			_say("%s — WING STORM!" % b["name"])
		"mirror":
			for k in 2:
				var mb := boss("SOVEREIGN MIRROR", _ground(n.global_position + Vector3(5.0 - 10.0 * k, 0, 4), 6.0), float(_cfg("mirror_life", 2.8)), [], 0, "mirror")
				var m := _mat(Color(0.78, 0.82, 0.95), 0.08, 1.0, 0.25)
				for c in (mb["node"] as Node).find_children("*", "MeshInstance3D", true, false):
					(c as MeshInstance3D).material_overlay = m
			_say("%s SPLITS INTO MIRRORS!" % b["name"])
		"sentence":
			blackout_t = float(_cfg("blackout_seconds", 45.0))
			_set_maps(false)
			var at := player.global_position + Vector3(10, 0, 0)
			shell_at(at, 2.5)
			squad(_ground(at, 30.0), 6, "SentencePod_%d" % int(elapsed()), "royal", 3, "royal")
			_say("%s PASSES SENTENCE — BLACKOUT AND DROP-PODS!" % b["name"])

func crown_sovereign() -> void:
	if sov_state != "waiting":
		return
	sov_state = "out"
	act = 3
	sov = boss("THE SOVEREIGN", _ground(HALL + Vector3(-8, 0, 0), 30.0), float(_cfg("sovereign_life", 10.5)), [0.86, 0.71, 0.57, 0.43, 0.29, 0.14], int(_cfg("boss_summon", 7)), "sovereign")
	(sov["node"] as Node3D).scale = Vector3.ONE * 1.35
	_say("ACT 3 — THE SOVEREIGN STEPS OFF HIS THRONE. TAKE BACK THE CROWN OF LANDLY!")

const SOV_ORDER := ["ram", "fog", "poison", "storm", "mirror", "sentence"]

func _on_boss_phase(b: Dictionary, phase: int) -> void:
	if b != sov:
		return
	if phase - 1 < SOV_ORDER.size():
		var p: String = SOV_ORDER[phase - 1]
		if not sov_powers.has(p):
			sov_powers.append(p)
		use_power(sov, p)
		_say("THE SOVEREIGN — PHASE %d: %s" % [phase + 1, p.to_upper()])
	if phase >= 6:
		b["skin_t"] = float(b["skin_t"]) * 2.0
		for p in SOV_ORDER:
			use_power(sov, p)
		_say("THE SOVEREIGN'S LAST STAND — EVERY POWER AT ONCE!")

func _on_boss_down(b: Dictionary) -> void:
	if b == sov:
		sov_state = "dead"
		_fog(false)
		_say("THE SOVEREIGN HAS FALLEN — THE CROWN OF LANDLY IS YOURS!")
	elif b.get("pts", "") == "lieutenant":
		_say("%s IS DOWN — %d OF 4 LIEUTENANTS." % [b["name"], lieutenants_down()])

func doom() -> void:
	doomed = true
	var cut := float(_cfg("doom_cut", 0.3))
	for t in team_points.keys():
		team_points[t] = float(team_points[t]) * (1.0 - cut)
	_say("MINUTE 14 — THE SOVEREIGN STILL RULES. EVERY TEAM LOSES %d%%!" % int(cut * 100.0))

func add_cloud(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new(); cy.top_radius = 1.0; cy.bottom_radius = 1.0; cy.height = 4.0
	mi.mesh = cy
	var mat := _mat(Color(0.35, 0.95, 0.25), 0.9, 0.0, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.28
	mi.material_override = mat
	zone.add_child(mi)
	mi.global_position = at + Vector3.UP * 2.0
	mi.scale = Vector3(5, 1, 5)
	clouds.append({"pos": at, "r": 5.0, "node": mi})

func in_poison(p: Vector3) -> bool:
	for c in clouds:
		if Vector2(p.x - c["pos"].x, p.z - c["pos"].z).length() < float(c["r"]) and absf(p.y - float(c["pos"].y)) < 6.0:
			return true
	return false

func _fog(on: bool) -> void:
	if _env == null:
		var sc := get_tree().current_scene
		if sc == null:
			return
		for n in sc.find_children("*", "WorldEnvironment", true, false):
			if (n as WorldEnvironment).environment != null:
				_env = (n as WorldEnvironment).environment
				break
		if _env == null:
			return
		_fog_saved = {"on": _env.fog_enabled, "d": _env.fog_density}
	fog_on = on
	_env.fog_enabled = true if on else bool(_fog_saved.get("on", false))
	_env.fog_density = float(_cfg("fog_density", 0.04)) if on else float(_fog_saved.get("d", 0.01))

func _set_maps(on: bool) -> void:
	var sc := get_tree().current_scene
	if sc == null:
		return
	var stack: Array = [sc]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.get("map_panel") != null:
			var mp = n.get("map_panel")
			if mp != null:
				mp.visible = on
		stack.append_array(n.get_children())

func _on_finish() -> void:
	_fog(false)
	_set_maps(true)

func _exit_tree() -> void:
	_fog(false)
	_set_maps(true)

func _channel_spots() -> Array:
	var out := []
	if act == 1:
		for k in gates.size():
			if not gates[k]["blown"] and not gate_guarded(k):
				out.append(["blow gate %d" % (k + 1), gates[k]["pos"], 3.5, float(_cfg("charge_seconds", 5.0))])
	elif in_hall < 0:
		for i in halls.size():
			out.append(["lift up %d" % (i + 1), halls[i]["pad"], 2.2, float(_cfg("lift_seconds", 2.0))])
	else:
		out.append(["lift down %d" % (in_hall + 1), halls[in_hall]["down_pad"], 2.2, float(_cfg("lift_seconds", 2.0))])
	return out

func _on_channel_done(id: String) -> void:
	var i := int(id.get_slice(" ", 2)) - 1
	if id.begins_with("lift up"):
		if i < 0 or i >= halls.size():
			return
		in_hall = i
		player.global_position = halls[i]["top"] + Vector3(-6, 1.2, 0)
		_say("%s'S HALL!" % halls[i]["name"])
		return
	if id.begins_with("lift down"):
		player.global_position = halls[i]["pad"] + Vector3(-3, 1.0, 0)
		in_hall = -1
		return
	if i < 0 or i >= gates.size() or gates[i]["blown"]:
		return
	blow_gate(i, my_team())
	_add_points(_pts("gate"))
	_send("c_gate", {"gate": i, "team": my_team()})
	_chime(2)
	_say("GATE %d BLOWN! +%d — %d OF 3" % [i + 1, _pts("gate"), gates_blown()])

func _on_tier_event(kind: String, d: Dictionary) -> void:
	var k := int(d.get("gate", -1))
	if kind == "c_gate" and k >= 0 and k < gates.size() and not gates[k]["blown"]:
		var tm := int(d.get("team", 0))
		team_points[tm] = float(team_points.get(tm, 0)) + _pts("gate")
		blow_gate(k, tm)
		if channel_id == "blow gate %d" % (k + 1):
			channel_id = ""
			channel_t = 0.0

func _outcome() -> String:
	return ("CROWN TAKEN — PLACE %d" % finish_place) if sov_state == "dead" else ("THE SOVEREIGN STILL RULES — PLACE %d" % finish_place)

func _status_text() -> String:
	var s := "ACT %d" % act
	if act == 1:
		s += " • GATES %d/3" % gates_blown()
	elif act == 2:
		s += " • LIEUTENANTS %d/4" % lieutenants_down()
	if sov_state == "out":
		s += " • SOVEREIGN %d%% (PHASE %d/7)" % [int(100.0 * boss_ratio(sov)), int(sov.get("done", 0)) + 1]
	elif sov_state == "dead":
		s += " • SOVEREIGN DOWN"
	return s

func _goal_text() -> String:
	if act == 1:
		for k in gates.size():
			if not gates[k]["blown"]:
				return "GATE %d — %d m — %s" % [k + 1, int(player.global_position.distance_to(gates[k]["pos"])), "CLEAR THE SQUAD" if gate_guarded(k) else "PLANT THE CHARGE (5 s)"]
	if sov_state == "out":
		return "DETHRONE THE SOVEREIGN — %d m" % int(player.global_position.distance_to(sov["node"].global_position))
	if in_hall >= 0:
		return "DEFEAT %s" % halls[in_hall]["name"]
	for h in halls:
		if not h["boss"].is_empty() and _alive(h["boss"]["node"]):
			return "LIFT TO %s — %d m" % [h["name"], int(player.global_position.distance_to(h["pad"]))]
	return "HOLD CITY HALL"

func _result_rows() -> Array:
	var mine := 0
	for g in gates:
		if int(g["team"]) == my_team():
			mine += 1
	return [["Gates you blew", mine], ["Lieutenants down", lieutenants_down()], ["The Sovereign", "DETHRONED" if sov_state == "dead" else "STILL RULES"]]
