extends BQTierMission
class_name BQTier39Mission
## TIER 39 LIVE — "RED QUARANTINE" (owner brief 24 Dec 2026: every tier stronger, more diverse, addictive).
## STORY: Silt's missile never flew, so the Syndicate's scientist, DR. VENN, opens his last box — a plague. Landly is
## sealed off. The heroes must carry antidote from the BIOLAB to four field CLINICS on the Ring Road before the
## OUTBREAK swallows the city.
##  ANTIDOTE: stand 3 s at the Biolab = you carry one dose (+40). One dose at a time.
##  CLINICS: clear the infected at a clinic, stand 5 s with a dose = CURED (+260, told to the arena). A cured clinic
##    burns away every poison cloud within 40 m and stops outbreaks there.
##  POISON CLOUDS: every 55 s a green cloud starts near you and grows (6 m -> 26 m). Inside it you take poison damage.
##  OUTBREAK METER: climbs every second and +4 % per outbreak wave; each cure -15 %. At 100 % THE CITY FALLS:
##    every team -20 %, and the fallen city keeps poisoning you everywhere until the end.
##  DR. VENN: comes out of the Biolab at minute 5 or once 2 clinics are cured. 4 MUTATIONS: ARMOUR (iron skin twice
##    as long), SPEED (x1.8), SPLIT (two VENN SPAWNS +300 each), GIANT (x1.7 size, toxic cloud at his feet).
## Points: infected 24, sniper 40, guard 30, dose 40, cure 260, spawn 300, Venn 1500.
## Top 4 promoted (Tier 38 when it ships), bottom 3 -> Tier 40.

const BIOLAB := Vector3(153.0, 0.0, -153.0)
const CLINICS := [["NORTH CLINIC", Vector3(0, 0, -153)], ["EAST CLINIC", Vector3(153, 0, 0)], ["SOUTH CLINIC", Vector3(0, 0, 153)], ["WEST CLINIC", Vector3(-153, 0, 0)]]
const POINTS := {"infected": 24, "sniper": 40, "guard": 30, "dose": 40, "cure": 260, "spawn": 300, "venn": 1500}

var clinics: Array = []           # [{name, pos, cured, team, label, node}]
var clouds: Array = []            # [{pos, r, node}]
var carrying := false
var outbreak := 0.0               # percent
var fallen := false
var wave := 0
var wave_t := 45.0
var cloud_t := 30.0
var poison_acc := 0.0
var venn: Dictionary = {}
var venn_state := "lab"           # lab | out | dead
var mutation := 0
var spawns: Array = []

func tier() -> int: return 39
func title() -> String: return "RED QUARANTINE"
func points_table() -> Dictionary: return POINTS
func seat_default() -> Dictionary: return BQTier39.seat(1, 0)
func briefing() -> String: return BQTier39.briefing(seat)
func hud_color() -> Color: return Color(0.5, 1.0, 0.45)

func staging(team: int) -> Vector3:
	if team < 0:
		return Vector3(100, 0, -100)
	return Vector3(-120.0 + 18.0 * float(team % 15), 0.0, 157.0 if team % 2 == 0 else -157.0)

func _build() -> void:
	var tent := _mat(Color(0.95, 0.95, 0.95), 0.7)
	var red := _mat(Color(0.85, 0.1, 0.1), 0.5, 0.0, 0.6)
	var lab := Node3D.new()
	lab.name = "Biolab"
	zone.add_child(lab)
	var lp := _ground(BIOLAB, 30.0)
	_box(lab, lp + Vector3(5, 1.5, 0), Vector3(3, 3, 6), _mat(Color(0.3, 0.35, 0.4), 0.4, 0.6))
	_sign(lab, lp + Vector3.UP * 5.0, "☣ BIOLAB — PICK UP ANTIDOTE (3 s)", Color(0.5, 1.0, 0.5), 72)
	_mark(lab, Color(0.4, 1.0, 0.4), "☣")
	for c in CLINICS:
		var cp := _ground(c[1], 30.0)
		var root := Node3D.new()
		root.name = "Clinic_" + String(c[0]).get_slice(" ", 0)
		zone.add_child(root)
		_box(root, cp + Vector3(4.5, 1.4, 0), Vector3(3.0, 2.8, 5.0), tent)
		_box(root, cp + Vector3(4.5, 2.9, 0), Vector3(0.4, 0.4, 2.0), red, false)
		var label := _sign(root, cp + Vector3.UP * 5.0, "✚ %s — BRING ANTIDOTE" % c[0], Color(1.0, 0.4, 0.4), 64)
		_mark(root, Color(1.0, 0.3, 0.3), "✚")
		clinics.append({"name": c[0], "pos": cp, "cured": false, "team": -1, "label": label, "node": root})
		squad(cp, int(_cfg("clinic_infected", 6)), "Infected_" + String(c[0]).get_slice(" ", 0), "infected", 3, "infected")
	for k in int(_cfg("rooftop_snipers", 8)):
		var a := TAU * float(k) / 8.0
		sniper(_ground(Vector3(cos(a) * 110.0, 0.0, sin(a) * 110.0), 90.0), "QuarantineSniper_%d" % (k + 1), "sniper", "sniper")

func cures() -> int:
	var n := 0
	for c in clinics:
		if c["cured"]:
			n += 1
	return n

func clinic_clear(i: int) -> bool:
	for f in foes:
		if f["tag"] == "infected" and _alive(f["node"]) and (f["node"] as Node3D).global_position.distance_to(clinics[i]["pos"]) < 18.0:
			return false
	return true

## Poison clouds grow; cured clinics burn them away; you bleed inside one (or anywhere once the city has fallen).
func add_cloud(at: Vector3) -> Dictionary:
	var m := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 1.0
	cy.bottom_radius = 1.0
	cy.height = 4.0
	m.mesh = cy
	var mat := _mat(Color(0.35, 0.95, 0.25), 0.9, 0.0, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a = 0.28
	m.material_override = mat
	zone.add_child(m)
	m.global_position = at + Vector3.UP * 2.0
	var c := {"pos": Vector3(at.x, 0, at.z), "r": float(_cfg("cloud_start_r", 6.0)), "node": m}
	clouds.append(c)
	_scale_cloud(c)
	return c

func _scale_cloud(c: Dictionary) -> void:
	(c["node"] as Node3D).scale = Vector3(float(c["r"]), 1.0, float(c["r"]))

func in_poison(p: Vector3) -> bool:
	if fallen:
		return true
	for c in clouds:
		if Vector2(p.x - c["pos"].x, p.z - c["pos"].z).length() < float(c["r"]):
			return true
	return false

func _burn_clouds(at: Vector3, r: float) -> void:
	for c in clouds.duplicate():
		if Vector3(c["pos"]).distance_to(Vector3(at.x, 0, at.z)) < r:
			(c["node"] as Node).queue_free()
			clouds.erase(c)

func _tick(delta: float) -> void:
	# outbreak meter
	if not fallen:
		outbreak = minf(100.0, outbreak + float(_cfg("outbreak_per_second", 0.09)) * delta)
		if outbreak >= 100.0:
			city_falls()
	# clouds
	var grow := float(_cfg("cloud_grow", 0.4))
	var rmax := float(_cfg("cloud_max_r", 26.0))
	for c in clouds:
		c["r"] = minf(rmax, float(c["r"]) + grow * delta)
		_scale_cloud(c)
	cloud_t -= delta
	if cloud_t <= 0.0 and player != null:
		cloud_t = float(_cfg("cloud_seconds", 55))
		var a := elapsed() * 1.7
		add_cloud(player.global_position + Vector3(cos(a), 0, sin(a)) * 14.0)
		_say("A POISON CLOUD IS SPREADING NEAR YOU — MOVE!")
	if player != null and in_poison(player.global_position):
		poison_acc += float(_cfg("poison_dps", 14.0)) * delta
		if poison_acc >= 1.0 and player.has_method("take_damage"):
			player.take_damage(int(poison_acc))
			poison_acc -= float(int(poison_acc))
	# outbreak waves from a sick clinic
	wave_t -= delta
	if wave_t <= 0.0:
		wave_t = float(_cfg("wave_seconds", 65))
		var sick := []
		for i in clinics.size():
			if not clinics[i]["cured"]:
				sick.append(i)
		if not sick.is_empty():
			wave += 1
			var ci: int = sick[wave % sick.size()]
			var size := mini(6 + 2 * wave, int(_cfg("wave_cap", 20)))
			squad(clinics[ci]["pos"], size, "Outbreak_W%d" % wave, "infected", 3, "infected")
			outbreak = minf(100.0, outbreak + float(_cfg("outbreak_per_wave", 4.0)))
			_say("OUTBREAK AT THE %s — %d INFECTED! (+%d%%)" % [clinics[ci]["name"], size, int(_cfg("outbreak_per_wave", 4.0))])
	# Venn
	if venn_state == "lab" and (cures() >= 2 or elapsed() >= float(_cfg("venn_seconds", 300))):
		release_venn()

func city_falls() -> void:
	if fallen:
		return
	fallen = true
	outbreak = 100.0
	var cut := float(_cfg("fall_cut", 0.2))
	for t in team_points.keys():
		team_points[t] = float(team_points[t]) * (1.0 - cut)
	_say("THE OUTBREAK HIT 100%% — LANDLY HAS FALLEN! EVERY TEAM -%d%% AND THE AIR IS POISON EVERYWHERE." % int(cut * 100.0))

func release_venn() -> void:
	if venn_state != "lab":
		return
	venn_state = "out"
	venn = boss("DR. VENN", _ground(BIOLAB, 30.0) + Vector3(-3, 0, 3), float(_cfg("venn_life", 8.2)), [0.8, 0.6, 0.4, 0.2], int(_cfg("boss_summon", 7)), "venn")
	_say("DR. VENN HAS LEFT THE BIOLAB! EVERY WOUND MAKES HIM MUTATE.")

func _on_boss_phase(b: Dictionary, phase: int) -> void:
	if b != venn:
		return
	mutation = phase
	var n: Node3D = b["node"]
	match phase:
		1:
			b["skin_t"] = float(b["skin_t"]) * 2.0
			_say("MUTATION 1 — ARMOUR! VENN'S SKIN HARDENS FOR %d s." % int(b["skin_t"]))
		2:
			n.set("move_speed", float(n.get("move_speed")) * float(_cfg("venn_speed", 1.8)))
			_say("MUTATION 2 — SPEED! VENN IS FAST NOW.")
		3:
			for k in 2:
				var s := boss("VENN SPAWN %d" % (k + 1), n.global_position + Vector3(4.0 - 8.0 * k, 0, 3), float(_cfg("spawn_life", 2.6)), [], 0, "spawn")
				spawns.append(s)
			_say("MUTATION 3 — HE SPLITS! TWO VENN SPAWNS!")
		4:
			n.scale = Vector3.ONE * float(_cfg("venn_giant", 1.7))
			add_cloud(n.global_position)
			_say("MUTATION 4 — GIANT VENN! A TOXIC CLOUD AT HIS FEET!")

func _on_boss_down(b: Dictionary) -> void:
	if b == venn:
		venn_state = "dead"
		_say("DR. VENN IS DOWN — THE PLAGUE HAS NO MASTER!")

func cure(i: int, team: int) -> void:
	var c: Dictionary = clinics[i]
	if c["cured"]:
		return
	c["cured"] = true
	c["team"] = team
	(c["label"] as Label3D).text = "✚ %s — CURED (TEAM %d)" % [c["name"], team + 1]
	(c["label"] as Label3D).modulate = Color(0.5, 1.0, 0.5)
	(c["node"] as Node).remove_from_group("map_markers")
	_burn_clouds(c["pos"], 40.0)
	if not fallen:
		outbreak = maxf(0.0, outbreak - float(_cfg("cure_drop", 15.0)))

func _channel_spots() -> Array:
	var out := []
	if not carrying:
		out.append(["pick antidote", _ground(BIOLAB, 30.0), 4.0, float(_cfg("dose_seconds", 3.0))])
	else:
		for i in clinics.size():
			if not clinics[i]["cured"] and clinic_clear(i):
				out.append(["cure clinic %d" % (i + 1), clinics[i]["pos"], 4.0, float(_cfg("cure_seconds", 5.0))])
	return out

func _on_channel_done(id: String) -> void:
	if id == "pick antidote":
		carrying = true
		_add_points(_pts("dose"))
		_chime(0)
		_say("ANTIDOTE IN HAND! +%d — RUN IT TO A CLINIC." % _pts("dose"))
		return
	var i := int(id.get_slice(" ", 2)) - 1
	if i < 0 or i >= clinics.size() or clinics[i]["cured"]:
		return
	carrying = false
	cure(i, my_team())
	_add_points(_pts("cure"))
	_send("q_cure", {"clinic": i, "team": my_team()})
	_chime(2)
	_say("%s CURED! +%d — OUTBREAK %d%%" % [clinics[i]["name"], _pts("cure"), int(outbreak)])

func _on_tier_event(kind: String, d: Dictionary) -> void:
	var i := int(d.get("clinic", -1))
	if kind == "q_cure" and i >= 0 and i < clinics.size() and not clinics[i]["cured"]:
		var tm := int(d.get("team", 0))
		cure(i, tm)
		team_points[tm] = float(team_points.get(tm, 0)) + _pts("cure")
		if channel_id == "cure clinic %d" % (i + 1):
			channel_id = ""
			channel_t = 0.0

func _outcome() -> String:
	return ("LANDLY FELL — PLACE %d" % finish_place) if fallen else ("PLAGUE HELD — PLACE %d" % finish_place)

func _status_text() -> String:
	var v := "VENN: IN THE LAB"
	if venn_state == "out":
		v = "VENN %d%% M%d" % [int(100.0 * boss_ratio(venn)), mutation]
	elif venn_state == "dead":
		v = "VENN: DOWN"
	return "OUTBREAK %d%%  •  CLINICS %d/4  •  %s%s%s" % [int(outbreak), cures(), v, "  •  DOSE ✓" if carrying else "", "  •  POISON!" if player != null and in_poison(player.global_position) else ""]

func _goal_text() -> String:
	if not carrying:
		return "BIOLAB — %d m — PICK UP ANTIDOTE" % int(player.global_position.distance_to(BIOLAB))
	var best := -1
	for i in clinics.size():
		if not clinics[i]["cured"] and (best < 0 or player.global_position.distance_to(clinics[i]["pos"]) < player.global_position.distance_to(clinics[best]["pos"])):
			best = i
	if best < 0:
		return "HUNT DR. VENN" if venn_state == "out" else "HOLD THE CITY"
	return "%s — %d m — %s" % [clinics[best]["name"], int(player.global_position.distance_to(clinics[best]["pos"])), "CURE IT (5 s)" if clinic_clear(best) else "CLEAR THE INFECTED"]

func _result_rows() -> Array:
	var mine := 0
	for c in clinics:
		if int(c["team"]) == my_team():
			mine += 1
	return [["Clinics cured", mine], ["Outbreak", "CITY FELL" if fallen else "%d%%" % int(outbreak)], ["Dr. Venn", "DOWN" if venn_state == "dead" else "ESCAPED"]]
