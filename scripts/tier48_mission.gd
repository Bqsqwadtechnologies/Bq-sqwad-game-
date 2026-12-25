extends Node
class_name BQTier48Mission
## TIER 48 LIVE MISSION — "GOLD RUSH" (owner brief 22 Dec 2026; seats: scripts/live_tier48.gd).
##  • Global armed robbers have robbed LANDLY CENTRAL BANK (Financial District) and loaded the gold into
##    ARMOURED TRUCKS. Each truck carries 4 gold crates and is guarded by 4 robbers. Their VIPER LIEUTENANT
##    holds the vault, SNIPERS sit on the roofs and a robber GUNSHIP circles overhead.
##  • The Landly government fights back: POLICE officers + ARMY soldiers, police SUV ROADBLOCKS with flashing
##    lights on the zone entries, a POLICE HELICOPTER and reinforcements every 30 s.
##  • THREE-WAY WAR: police shoot teams AND robbers, robbers shoot police AND teams (the police-vs-robber
##    side war runs here on a 1 s tick; those kills are nobody's points). Rival teams can hurt each other.
##  • GOLD: a truck crate can be taken once the robbers guarding that truck (10 m) are down. Walk onto a crate
##    to pick it up (you carry it on your back and move slower), bring it to YOUR team's GETAWAY VAN at your
##    staging spot = BANKED. Die while carrying and the crate drops where you fell.
##  • POINTS: banked crate 100, robber 10, police 5, helicopter 60, lieutenant 80 ("the number of people you
##    kill are those promoting" — owner). Ends at 15 min or when every crate is banked. Ranked by points →
##    BQLadder.apply(48, ...): top 4 up to Tier 47, bottom 3 back to Tier 49.
##  • Online: g_take / g_drop / g_bank / g_pts through BQOnline.t50_send (same pattern as Tier 49 c_hit).
##  • Numbers come from the live config "tier48" block — the live server page can change them.
## Also runs offline as TIER 48 PRACTICE (no online seat): you are team 1.

const CENTRE := Vector3(215.0, 0.0, 8.0)       # Financial District — Landly Central Bank
const RADIUS := 75.0
const STAGING_RADIUS := 105.0
const TRUCK_MODEL := "res://assets/world/landly_city/models/ella_fleet/armored_suv.glb"
const VAN_MODEL := "res://assets/world/landly_city/models/ella_fleet/escort_van.glb"
const HELI_MODEL := "res://assets/world/landly_city/models/vehicles/bq_helicopter.glb"
const PEOPLE := "res://assets/world/landly_city/models/people/"
const POINTS := {"bank": 100, "robber": 10, "police": 5, "heli": 60, "lieutenant": 80}
const PICK_RANGE := 2.6
const BANK_RANGE := 5.0
const TRUCK_GUARD_RANGE := 10.0
const PTS_SEND_INTERVAL := 1.0

## A flying gunship (robber or police). A body with take_damage so every hero weapon can shoot it.
class Heli extends AnimatableBody3D:
	var faction := "robber"
	var max_health := 1400
	var health := 1400
	var defeated_state := false
	var centre := Vector3.ZERO
	var orbit_r := 45.0
	var height := 35.0
	var angle := 0.0
	var fire_t := 2.0
	var dead_t := 0.0
	var last_hit_by_me := false
	signal defeated
	func take_damage(amount: int) -> void:
		if defeated_state or amount <= 0:
			return
		health = maxi(0, health - amount)
		last_hit_by_me = not has_meta("_side_hit")
		if health <= 0:
			defeated_state = true
			visible = false
			collision_layer = 0
			defeated.emit()
	func revive() -> void:
		health = max_health
		defeated_state = false
		visible = true
		collision_layer = 1
		dead_t = 0.0

var player: Node3D
var online: Node
var seat := {}
var state := "fight"             # fight | done
var zone: Node3D
var trucks: Array = []           # [{node, pos}]
var crates: Array = []           # [{node, truck, state: truck|carried|ground|banked|taken, team}]
var robbers: Array = []          # [{node, kind, spot, dead_t, respawn, counted, truck}]
var police: Array = []
var lieutenant: Node
var gunship: Heli
var police_heli: Heli
var van: Node3D
var van_spot := Vector3.ZERO
var carrying := -1               # crate index on my back
var team_points := {}            # team -> points
var team_gold := {}              # team -> crates banked
var my_kills := {"robber": 0, "police": 0, "heli": 0, "lieutenant": 0}
var my_pending_pts := 0
var _pts_t := 0.0
var _war_t := 1.0
var _reinforce_t := 30.0
var time_left := 900.0
var finish_place := 0
var ladder_result := {}
var promoted_to_tier47 := false
var ui: CanvasLayer
var objective_label: Label
# ---- coin helicopter rental (owner 22 Dec: coins buy vehicles inside the game) ----
var rented_heli: BQFlyableHeli
var heli_rentals := 0
var rent_button: Button
const AIR_BANK_RANGE := 18.0     # land the helicopter this close to your van to bank the crate on board

func _cfg(key: String, fallback):
	var c := get_node_or_null("/root/BQLiveConfig")
	return c.tier48_value(key, fallback) if c != null and c.has_method("tier48_value") else fallback

func my_team() -> int:
	return int(seat.get("team", 0))

static func staging_spot(team: int) -> Vector3:
	var a := TAU * float(team) / float(BQTier48.TEAMS)
	return CENTRE + Vector3(cos(a), 0.0, sin(a)) * STAGING_RADIUS

func setup(p: Node3D, o: Node) -> void:
	player = p
	online = o
	if o != null and "tier50_seat" in o:
		seat = o.tier50_seat.duplicate()
	if seat.is_empty():
		seat = BQTier48.seat(1, 0)
	player.set_meta("t50_team", my_team())
	van_spot = _free_spot(team_start(my_team()), 20.0)
	player.global_position = van_spot + Vector3(3.0, 0.6, 0.0)
	if o != null and o.has_signal("tier50_event"):
		o.tier50_event.connect(_on_event)
	time_left = float(_cfg("match_minutes", 15)) * 60.0
	zone = Node3D.new()
	zone.name = "GoldRushZone"
	get_tree().current_scene.add_child(zone)
	_build_van()
	_build_trucks()
	_build_roadblocks()
	_spawn_robbers()
	_spawn_police()
	_spawn_helis()
	if DisplayServer.get_name() != "headless":
		_build_ui()
	_say(BQTier48.briefing(seat))

# ------------------------------------------------------------------ helpers
func _ground(at: Vector3, from_h := 40.0) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * from_h, at + Vector3.DOWN * 30.0)
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else Vector3(at.x, 0.0, at.z)

func _free_spot(near: Vector3, max_r := 30.0) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(4, 2.5, 4)
	for r in [0.0, 6.0, 12.0, 18.0, max_r]:
		for k in 12:
			var a := TAU * float(k) / 12.0
			var p := _ground(near + Vector3(cos(a) * r, 0, sin(a) * r), 3.0)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.transform = Transform3D(Basis(), p + Vector3.UP * 1.5)
			if space.intersect_shape(q, 1).is_empty():
				return p
			if r == 0.0:
				break
	return _ground(near)

func _mat(c: Color, rough := 0.6, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m

## Models are loaded once and instanced (shared meshes) so 5 trucks + 4 SUVs + 2 helicopters stay light.
var _packed := {}
func _model(path: String) -> Node3D:
	if not _packed.has(path):
		_packed[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _packed[path]
	return ps.instantiate() as Node3D if ps != null else null

var _gold_mat: StandardMaterial3D
func _crate_mesh() -> MeshInstance3D:
	if _gold_mat == null:
		_gold_mat = _mat(Color(1.0, 0.78, 0.2), 0.25, 1.0, 0.35)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 0.45, 0.5)
	mi.mesh = bm
	mi.material_override = _gold_mat
	return mi

## A dot on the minimap / city map (city_map.gd reads group "map_markers").
func _mark(n: Node, c: Color, glyph: String) -> void:
	n.add_to_group("map_markers")
	n.set_meta("map_color", c)
	n.set_meta("map_glyph", glyph)

func _flasher(parent: Node3D, pos: Vector3, c: Color, phase: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = 7.0
	l.light_energy = 0.0
	parent.add_child(l)
	l.position = pos
	var tw := l.create_tween().set_loops()
	tw.tween_interval(phase)
	tw.tween_property(l, "light_energy", 3.0, 0.08)
	tw.tween_property(l, "light_energy", 0.0, 0.25)
	tw.tween_interval(0.3 - phase * 0.5)

# ------------------------------------------------------------------ the zone
func _build_van() -> void:
	van = _model(VAN_MODEL)
	if van == null:
		van = MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(2.2, 2.2, 5.0)
		(van as MeshInstance3D).mesh = bm
	van.name = "GetawayVan_Team%d" % (my_team() + 1)
	zone.add_child(van)
	van.global_position = van_spot
	_mark(van, Color(0.2, 1.0, 0.4), "V")
	van.look_at(Vector3(CENTRE.x, van_spot.y, CENTRE.z), Vector3.UP)
	# a tall green beacon so the team always finds its van
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.6; cm.bottom_radius = 0.6; cm.height = 30.0
	beam.mesh = cm
	var bmat := _mat(Color(0.2, 1.0, 0.4, 0.25), 1.0, 0.0, 2.0)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = bmat
	zone.add_child(beam)
	beam.global_position = van_spot + Vector3.UP * 15.0

func _build_trucks() -> void:
	var n := int(_cfg("trucks", 5))
	var per := int(_cfg("crates_per_truck", 4))
	for i in n:
		var a := TAU * float(i) / float(maxi(1, n)) + 0.4
		var spot := _free_spot(CENTRE + Vector3(cos(a), 0, sin(a)) * 30.0, 14.0)
		var t := _model(TRUCK_MODEL)
		if t == null:
			t = Node3D.new()
		t.name = "GoldTruck_%d" % (i + 1)
		t.scale = Vector3.ONE * 1.25
		zone.add_child(t)
		t.global_position = spot
		t.rotation.y = -a
		_mark(t, Color(1.0, 0.75, 0.15), "$")
		_flasher(t, Vector3(0, 2.4, 0), Color(1.0, 0.6, 0.1), 0.1 * i)
		trucks.append({"node": t, "pos": spot, "escape": false, "dir": Vector3(cos(a), 0, sin(a)), "gone": 0.0})
		var glow := OmniLight3D.new()   # one light per truck (not per crate) keeps it light on phones
		glow.light_color = Color(1.0, 0.8, 0.3)
		glow.omni_range = 5.0
		glow.light_energy = 1.4
		t.add_child(glow)
		glow.position = Vector3(0, 1.0, 3.0)
		for k in per:
			var c := _crate_mesh()
			c.name = "GoldCrate_%d_%d" % [i + 1, k + 1]
			zone.add_child(c)
			c.global_position = spot + t.global_basis.z * -3.4 + Vector3((k % 2) * 0.8 - 0.4, 0.25 + 0.47 * int(k / 2), 0)
			crates.append({"node": c, "truck": i, "state": "truck", "team": -1})

func _build_roadblocks() -> void:
	for k in 4:
		var a := TAU * float(k) / 4.0 + PI * 0.25
		var spot := _free_spot(CENTRE + Vector3(cos(a), 0, sin(a)) * (RADIUS - 8.0), 12.0)
		var suv := _model(TRUCK_MODEL)
		if suv == null:
			continue
		suv.name = "PoliceRoadblock_%d" % (k + 1)
		zone.add_child(suv)
		suv.global_position = spot
		suv.rotation.y = -a + PI * 0.5
		_flasher(suv, Vector3(-0.5, 2.1, 0), Color(1, 0.1, 0.1), 0.0)
		_flasher(suv, Vector3(0.5, 2.1, 0), Color(0.15, 0.3, 1.0), 0.25)

func _enemy(kind: String, pos: Vector3, nm: String, faction: String, model := "") -> Node:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.set("enemy_type", kind)
	if model != "":
		e.set_meta("model_path", model)
	e.set_meta("tier_health", float(_cfg("tier_health", 2.6)))
	e.set_meta("tier_damage", float(_cfg("tier_damage", 1.8)))
	e.set_meta("t48_faction", faction)
	e.name = nm
	e.add_to_group("t48_" + faction)
	get_tree().current_scene.add_child(e)
	(e as Node3D).global_position = pos + Vector3.UP * 0.9
	return e

func _spawn_robbers() -> void:
	var per := int(_cfg("robbers_per_truck", 4))
	for i in trucks.size():
		var tp: Vector3 = trucks[i]["pos"]
		for k in per:
			var a := TAU * float(k) / float(maxi(1, per))
			var spot := _free_spot(tp + Vector3(cos(a), 0, sin(a)) * 5.0, 5.0)
			var kind := "elite_guard" if k % 2 == 0 else "city_guard"
			robbers.append({"node": _enemy(kind, spot, "Robber_T%d_%d" % [i + 1, k + 1], "robbers"), "kind": kind, "spot": spot, "dead_t": 0.0, "respawn": false, "counted": false, "truck": i})
	# street crews roam the zone and come back after a while
	for k in int(_cfg("street_robbers", 8)):
		var a := TAU * float(k) / 8.0
		var spot := _free_spot(CENTRE + Vector3(cos(a), 0, sin(a)) * 50.0, 10.0)
		robbers.append({"node": _enemy("city_guard", spot, "Robber_Street_%d" % (k + 1), "robbers"), "kind": "city_guard", "spot": spot, "dead_t": 0.0, "respawn": true, "counted": false, "truck": -1})
	# roof snipers: drop a ray from 80 m so they land on the building tops
	for k in int(_cfg("roof_snipers", 4)):
		var a := TAU * float(k) / 4.0 + 0.8
		var top := _ground(CENTRE + Vector3(cos(a), 0, sin(a)) * 42.0, 80.0)
		var e := _enemy("street_drone", top, "Robber_Sniper_%d" % (k + 1), "robbers")
		e.set("detection_range", 55.0)
		e.set("attack_range", 50.0)
		robbers.append({"node": e, "kind": "street_drone", "spot": top, "dead_t": 0.0, "respawn": true, "counted": false, "truck": -1})
	# VIPER LIEUTENANT at the vault
	lieutenant = _enemy("boss", _free_spot(CENTRE, 10.0), "ViperLieutenant", "robbers")
	lieutenant.add_to_group("boss")
	lieutenant.set("patrol_radius", 8.0)
	var mult := float(_cfg("lieutenant_life", 3.0))
	lieutenant.set("max_health", int(round(int(lieutenant.get("max_health")) * mult)))
	lieutenant.set("health", int(lieutenant.get("max_health")))

func _police_model(k: int) -> String:
	var list := ["police_01", "police_02", "soldier_01", "soldier_02"]
	var p: String = PEOPLE + list[k % list.size()] + ".glb"
	return p if ResourceLoader.exists(p) else ""

func _spawn_police() -> void:
	for k in int(_cfg("police", 10)):
		var a := TAU * float(k) / 10.0 + 0.2
		var spot := _free_spot(CENTRE + Vector3(cos(a), 0, sin(a)) * (RADIUS - 14.0), 10.0)
		var kind := "city_guard" if k % 4 < 2 else "elite_guard"   # police officers + army soldiers
		police.append({"node": _enemy(kind, spot, ("Police_%d" if k % 4 < 2 else "Army_%d") % (k + 1), "police", _police_model(k)), "kind": kind, "spot": spot, "dead_t": 0.0, "respawn": true, "counted": false, "truck": -1})

func _make_heli(faction: String, nm: String, r: float, h: float, start: float) -> Heli:
	var hl := Heli.new()
	hl.name = nm
	hl.faction = faction
	hl.centre = CENTRE
	hl.orbit_r = r
	hl.height = h
	hl.angle = start
	hl.max_health = int(round(float(_cfg("heli_life", 1400)) * (1.0 if faction == "robber" else 0.8)))
	hl.health = hl.max_health
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new(); bx.size = Vector3(3.5, 3.0, 10.0)
	cs.shape = bx
	hl.add_child(cs)
	var m := _model(HELI_MODEL)
	if m != null:
		hl.add_child(m)
	_flasher(hl, Vector3(0, -1.2, 0), Color(1, 0.1, 0.1) if faction == "robber" else Color(0.2, 0.4, 1.0), 0.0)
	hl.add_to_group("enemies")
	hl.add_to_group("t48_helis")
	zone.add_child(hl)
	hl.global_position = CENTRE + Vector3(cos(start) * r, h, sin(start) * r)
	return hl

func _spawn_helis() -> void:
	gunship = _make_heli("robber", "RobberGunship", 45.0, 35.0, 0.0)
	police_heli = _make_heli("police", "PoliceHelicopter", 60.0, 42.0, PI)

# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if state != "fight":
		return
	_tick_helis(delta)
	_war_t -= delta
	if _war_t <= 0.0:
		_war_t = 1.0
		side_war()
	_count_kills()
	_respawn(robbers, float(_cfg("robber_respawn_seconds", 60)), delta)
	_reinforce_t -= delta
	if _reinforce_t <= 0.0:
		_reinforce_t = float(_cfg("police_reinforce_seconds", 30))
		_respawn(police, 0.0, 1.0)
	_tick_trucks(delta)
	_tick_gold()
	_pts_t -= delta
	if _pts_t <= 0.0 and my_pending_pts > 0:
		_pts_t = PTS_SEND_INTERVAL
		_send("g_pts", {"team": my_team(), "pts": my_pending_pts})
		my_pending_pts = 0
	time_left -= delta
	_update_ui()
	if time_left <= 0.0 or gold_left() == 0:
		_finish()

func _alive(n) -> bool:
	return n != null and is_instance_valid(n) and n.get("defeated_state") != true

func alive_of(list: Array) -> int:
	var c := 0
	for s in list:
		if _alive(s["node"]):
			c += 1
	return c

func _add_points(pts: int) -> void:
	team_points[my_team()] = int(team_points.get(my_team(), 0)) + pts
	my_pending_pts += pts

## A robber / officer / lieutenant that fell on my phone and was not killed by the side war = my kill.
func _count_kills() -> void:
	for pair in [[robbers, "robber"], [police, "police"]]:
		for s in pair[0]:
			if s["counted"] or _alive(s["node"]):
				continue
			s["counted"] = true
			if is_instance_valid(s["node"]) and s["node"].has_meta("side_kill"):
				continue
			my_kills[pair[1]] += 1
			_add_points(int(POINTS[pair[1]]))
	if lieutenant != null and not has_meta("lt_counted") and not _alive(lieutenant):
		set_meta("lt_counted", true)
		if not (is_instance_valid(lieutenant) and lieutenant.has_meta("side_kill")):
			my_kills["lieutenant"] += 1
			_add_points(int(POINTS["lieutenant"]))
			_say("VIPER LIEUTENANT DOWN! +%d POINTS" % POINTS["lieutenant"])

func _respawn(list: Array, wait: float, delta: float) -> void:
	for i in list.size():
		var s: Dictionary = list[i]
		if not s["respawn"] or _alive(s["node"]) or not s["counted"]:
			continue
		s["dead_t"] = float(s["dead_t"]) + delta
		if float(s["dead_t"]) >= wait:
			# the fallen body may already be freed (corpse clean-up): untyped + cached side/model, so a freed
			# police officer is not respawned as a robber (and no "previously freed instance" error every frame)
			var old = s["node"]
			var valid := is_instance_valid(old)
			var faction := String(old.get_meta("t48_faction", "robbers")) if valid else String(s.get("faction", "police" if is_same(list, police) else "robbers"))
			var model := String(old.get_meta("model_path", "")) if valid else String(s.get("model", ""))
			if valid:
				old.queue_free()
			s["faction"] = faction
			s["model"] = model
			s["node"] = _enemy(String(s["kind"]), s["spot"], "%s_Reinforcement_%d" % [faction.capitalize(), i + 1], faction, model)
			s["dead_t"] = 0.0
			s["counted"] = false

## POLICE vs ROBBERS: every second each side hurts the nearest enemy of the other side within 35 m.
func side_war() -> void:
	var pct := float(_cfg("side_war_pct", 6.0)) / 100.0
	_war_side(police, robbers, pct)
	_war_side(robbers, police, pct)

func _war_side(attackers: Array, targets: Array, pct: float) -> void:
	for a in attackers:
		var an = a["node"]
		if not _alive(an):
			continue
		var best = null
		var best_d := 35.0
		for t in targets:
			var tn = t["node"]
			if not _alive(tn):
				continue
			var d: float = (an as Node3D).global_position.distance_to((tn as Node3D).global_position)
			if d < best_d:
				best = tn
				best_d = d
		if best == null:
			continue
		var amount := maxi(1, int(round(float(best.get("max_health")) * pct)))
		if int(best.get("health")) <= amount:
			best.set_meta("side_kill", true)
		best.take_damage(amount)

func _tick_helis(delta: float) -> void:
	for h in [gunship, police_heli]:
		if h == null:
			continue
		if h.defeated_state:
			if not h.has_meta("counted"):
				h.set_meta("counted", true)
				if h.last_hit_by_me:
					my_kills["heli"] += 1
					_add_points(int(POINTS["heli"]))
					_say("%s SHOT DOWN! +%d POINTS" % ["ROBBER GUNSHIP" if h.faction == "robber" else "POLICE HELICOPTER", POINTS["heli"]])
			h.dead_t += delta
			if h.dead_t >= float(_cfg("heli_respawn_seconds", 90)):
				h.revive()
				h.remove_meta("counted")
			continue
		h.angle += delta * 0.18
		var p: Vector3 = h.centre + Vector3(cos(h.angle) * h.orbit_r, h.height, sin(h.angle) * h.orbit_r)
		h.global_position = p
		h.rotation.y = -h.angle
		h.fire_t -= delta
		if h.fire_t <= 0.0:
			h.fire_t = 3.0
			_heli_fire(h)

## A burst at the nearest target in 60 m: the hero, or the other side (robber gunship hits police, police
## helicopter hits robbers).
func _heli_fire(h: Heli) -> void:
	var foes: Array = police if h.faction == "robber" else robbers
	var best = null
	var best_d := 60.0
	if player != null and player.get("defeated_state") != true:
		best_d = player.global_position.distance_to(h.global_position)
		best = player if best_d < 60.0 else null
		best_d = minf(best_d, 60.0)
	for s in foes:
		if _alive(s["node"]):
			var d: float = (s["node"] as Node3D).global_position.distance_to(h.global_position)
			if d < best_d:
				best = s["node"]
				best_d = d
	if best == null:
		return
	if best == player:
		if player.has_method("take_damage"):
			player.take_damage(int(round(14 * float(_cfg("tier_damage", 1.8)))))
	else:
		var amount := maxi(1, int(round(float(best.get("max_health")) * 0.12)))
		if int(best.get("health")) <= amount:
			best.set_meta("side_kill", true)
		best.take_damage(amount)

# ------------------------------------------------------------------ gold
func gold_left() -> int:
	var n := 0
	for c in crates:
		if String(c["state"]) != "banked":
			n += 1
	return n

## When only one guard is left, the truck tries to GET AWAY: it drives for the zone edge at 3 m/s with its
## gold still on board — chase it and drop the last guard to stop it. At the edge it stops (roadblock).
func _tick_trucks(delta: float) -> void:
	var speed := float(_cfg("truck_escape_speed", 3.0))
	for i in trucks.size():
		var tr: Dictionary = trucks[i]
		var left := _guards_left(i)
		if not tr["escape"] and left == 1 and _gold_on_truck(i) > 0:
			tr["escape"] = true
			_say("GOLD TRUCK %d IS GETTING AWAY — STOP IT!" % (i + 1))
		if not tr["escape"] or left == 0 or float(tr["gone"]) >= RADIUS - 30.0:
			continue
		var step_v: Vector3 = tr["dir"] * speed * delta
		tr["gone"] = float(tr["gone"]) + step_v.length()
		tr["pos"] = (tr["pos"] as Vector3) + step_v
		(tr["node"] as Node3D).global_position += step_v
		for c in crates:
			if int(c["truck"]) == i and String(c["state"]) == "truck":
				(c["node"] as Node3D).global_position += step_v
		for s in robbers:
			if int(s["truck"]) == i and _alive(s["node"]):
				(s["node"] as Node3D).global_position += step_v   # the last guard rides along

func _guards_left(i: int) -> int:
	var n := 0
	for s in robbers:
		if int(s["truck"]) == i and _alive(s["node"]):
			n += 1
	return n

func _gold_on_truck(i: int) -> int:
	var n := 0
	for c in crates:
		if int(c["truck"]) == i and String(c["state"]) == "truck":
			n += 1
	return n

func truck_guarded(i: int) -> bool:
	var tp: Vector3 = trucks[i]["pos"]
	for s in robbers:
		if int(s["truck"]) == i and _alive(s["node"]) and (s["node"] as Node3D).global_position.distance_to(tp) < TRUCK_GUARD_RANGE:
			return true
	return false

func can_take(i: int) -> bool:
	var c: Dictionary = crates[i]
	match String(c["state"]):
		"ground": return true
		"truck": return not truck_guarded(int(c["truck"]))
	return false

func _tick_gold() -> void:
	if player == null:
		return
	if carrying >= 0:
		var c: Dictionary = crates[carrying]
		if player.get("defeated_state") == true:
			drop_gold()
			return
		(c["node"] as Node3D).global_position = player.global_position + Vector3.UP * 1.9
		if player.global_position.distance_to(van_spot) < BANK_RANGE or _landed_at_van():
			bank_gold()
		return
	if player.get("defeated_state") == true:
		return
	for i in crates.size():
		if can_take(i) and (crates[i]["node"] as Node3D).global_position.distance_to(player.global_position) < PICK_RANGE:
			take_gold(i)
			return

# ------------------------------------------------------------------ coin helicopter rental
## Rent a BQ helicopter at your van's pad for BQ Coins (a vehicle, so coins are allowed). Carry a crate on board,
## fly it out over the robbers and land next to your van to bank it. One at a time, max `heli_rent_max` per match.
func heli_rent_price() -> int:
	return int(_cfg("heli_rent_coins", 600))

func heli_pad_spot() -> Vector3:
	var out := (van_spot - CENTRE); out.y = 0.0
	out = out.normalized() if out.length() > 0.1 else Vector3.FORWARD
	return _free_spot(van_spot + out * 14.0, 10.0)

func can_rent_heli() -> String:
	if state != "fight": return "match_over"
	if is_instance_valid(rented_heli): return "already_rented"
	if heli_rentals >= int(_cfg("heli_rent_max", 3)): return "no_more_rentals"
	return ""

func rent_heli() -> Dictionary:
	var why := can_rent_heli()
	if why != "":
		return {"ok": false, "reason": why}
	var gs := get_node_or_null("/root/BQGameState")
	var price := heli_rent_price()
	if gs == null or not gs.spend_coins(price):
		_say("You need %d BQ Coins to rent a helicopter. Kill robbers and bank gold to earn coins." % price)
		return {"ok": false, "reason": "not_enough_coins", "missing": price - (int(gs.bq_coins) if gs != null else 0)}
	var pad := heli_pad_spot()
	var out := (pad - CENTRE); out.y = 0.0
	rented_heli = BQFlyableHeli.spawn(zone, pad, atan2(-out.x, -out.z))
	rented_heli.name = "RentedHeli_Team%d" % (my_team() + 1)
	_mark(rented_heli, Color(0.35, 0.85, 1.0), "H")
	heli_rentals += 1
	if gs.has_method("save_profile"):
		gs.save_profile()
	_send("g_heli", {"team": my_team(), "x": pad.x, "z": pad.z})
	_say("HELICOPTER RENTED — -%d BQ Coins. It waits on the pad by your van. Carry gold on board, land by the van to bank it." % price)
	return {"ok": true, "reason": "", "heli": rented_heli}

func _landed_at_van() -> bool:
	if not is_instance_valid(rented_heli) or rented_heli.pilot != player:
		return false
	var d := Vector2(rented_heli.global_position.x - van_spot.x, rented_heli.global_position.z - van_spot.z).length()
	return d < AIR_BANK_RANGE and rented_heli.height_above_ground < 2.5 and rented_heli.mode != "flying"

func _update_rent_button() -> void:
	if rent_button == null or player == null:
		return
	var near := player.global_position.distance_to(van_spot) < 30.0
	rent_button.visible = near and can_rent_heli() == ""
	rent_button.text = "🚁 RENT HELICOPTER  •  ◎ %d BQ COINS" % heli_rent_price()

func _chime(k: int) -> void:
	var path := "res://assets/audio/sfx/coins_%d.ogg" % k
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	var a := AudioStreamPlayer.new()
	a.stream = load(path)
	a.volume_db = -4.0
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)

func take_gold(i: int) -> void:
	if carrying >= 0 or not can_take(i):
		return
	carrying = i
	(crates[i]["node"] as Node).remove_from_group("map_markers")
	crates[i]["state"] = "carried"
	crates[i]["team"] = my_team()
	player.set_meta("carry_speed", float(_cfg("carry_speed", 0.7)))
	_send("g_take", {"crate": i, "team": my_team()})
	_chime(0)
	_say("YOU GRABBED A GOLD CRATE — RUN IT TO YOUR GETAWAY VAN (green beacon)!")

func drop_gold() -> void:
	if carrying < 0:
		return
	var i := carrying
	carrying = -1
	player.remove_meta("carry_speed")
	var at := _ground(player.global_position, 2.0) + Vector3.UP * 0.25
	crates[i]["state"] = "ground"
	crates[i]["team"] = -1
	(crates[i]["node"] as Node3D).global_position = at
	_mark(crates[i]["node"], Color(1.0, 0.9, 0.3), "◆")
	_send("g_drop", {"crate": i, "x": at.x, "y": at.y, "z": at.z})
	_say("YOU DROPPED THE GOLD!")

func bank_gold() -> void:
	if carrying < 0:
		return
	var i := carrying
	carrying = -1
	player.remove_meta("carry_speed")
	crates[i]["state"] = "banked"
	(crates[i]["node"] as Node3D).visible = false
	(crates[i]["node"] as Node).remove_from_group("map_markers")
	team_gold[my_team()] = int(team_gold.get(my_team(), 0)) + 1
	team_points[my_team()] = int(team_points.get(my_team(), 0)) + int(POINTS["bank"])
	_send("g_bank", {"crate": i, "team": my_team()})
	_chime(1)
	_say("GOLD BANKED! +%d POINTS  •  %d CRATES LEFT" % [POINTS["bank"], gold_left()])
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null and gs.has_method("add_stat"):
		gs.add_stat("gold_banked", 1)

func _on_event(kind: String, d: Dictionary) -> void:
	if online != null and String(d.get("id", "")) == BQStr.of(online.get("player_id")):
		return
	var i := int(d.get("crate", -1))
	var valid := i >= 0 and i < crates.size()
	match kind:
		"g_heli":
			if int(d.get("team", -1)) == my_team():
				_say("A team-mate rented a helicopter — fly the gold out together.")
		"g_take":
			if valid and i != carrying:
				crates[i]["state"] = "taken"
				(crates[i]["node"] as Node).remove_from_group("map_markers")
				crates[i]["team"] = int(d.get("team", -1))
				(crates[i]["node"] as Node3D).visible = false
		"g_drop":
			if valid and i != carrying:
				crates[i]["state"] = "ground"
				crates[i]["team"] = -1
				var n := crates[i]["node"] as Node3D
				_mark(n, Color(1.0, 0.9, 0.3), "◆")
				n.visible = true
				n.global_position = Vector3(float(d.get("x", 0)), float(d.get("y", 0)), float(d.get("z", 0)))
		"g_bank":
			if valid:
				if i == carrying:
					return
				crates[i]["state"] = "banked"
				(crates[i]["node"] as Node3D).visible = false
				var t := int(d.get("team", -1))
				team_gold[t] = int(team_gold.get(t, 0)) + 1
				team_points[t] = int(team_points.get(t, 0)) + int(POINTS["bank"])
		"g_pts":
			var t := int(d.get("team", -1))
			team_points[t] = int(team_points.get(t, 0)) + int(d.get("pts", 0))

# ------------------------------------------------------------------ result
func teams_present() -> int:
	var seen := {my_team(): true}
	for t in team_points:
		seen[int(t)] = true
	return maxi(seen.size(), 1)

func place_of(team: int) -> int:
	var ranked := []
	for t in team_points:
		ranked.append([int(team_points[t]), int(t)])
	if not team_points.has(team):
		ranked.append([0, team])
	ranked.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
	for k in ranked.size():
		if int(ranked[k][1]) == team:
			return k + 1
	return ranked.size()

func _finish() -> void:
	if state != "fight":
		return
	if carrying >= 0:
		drop_gold()
	state = "done"
	finish_place = place_of(my_team())
	var gs := get_node_or_null("/root/BQGameState")
	var scored := int(team_points.get(my_team(), 0)) > 0
	var result := BQLadder.result_for(48, finish_place, teams_present(), scored, true)
	ladder_result = BQLadder.apply(gs, 48, result)
	promoted_to_tier47 = String(ladder_result["result"]) == "promoted"
	if gs != null and gs.has_method("add_stat"):
		for k in my_kills:
			if int(my_kills[k]) > 0:
				gs.add_stat("t48_kills_" + String(k), int(my_kills[k]))
	_say("GOLD RUSH OVER — TEAM %d: %d POINTS, %d GOLD.  %s" % [my_team() + 1, int(team_points.get(my_team(), 0)), int(team_gold.get(my_team(), 0)), BQLadder.describe(48, finish_place, ladder_result)])
	BQTierResults.for_tier(self, 48, "GOLD RUSH", "PLACE %d" % finish_place, promoted_to_tier47 or finish_place == 1, ladder_result,
		[["Gold banked", int(team_gold.get(my_team(), 0))]])

func _send(kind: String, payload: Dictionary) -> void:
	if online != null and online.has_method("t50_send") and online.get("in_room") == true:
		online.t50_send(kind, payload)

# ------------------------------------------------------------------ HUD
func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 40
	add_child(ui)
	objective_label = Label.new()
	objective_label.position = Vector2(16, 120)
	objective_label.custom_minimum_size = Vector2(330, 0)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 14)
	objective_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
	objective_label.add_theme_color_override("font_outline_color", Color.BLACK)
	objective_label.add_theme_constant_override("outline_size", 4)
	ui.add_child(objective_label)
	rent_button = Button.new()
	rent_button.name = "RentHeliButton"
	rent_button.position = Vector2(16, 210)
	rent_button.custom_minimum_size = Vector2(300, 48)
	rent_button.add_theme_font_size_override("font_size", 16)
	rent_button.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	rent_button.pressed.connect(func(): rent_heli())
	ui.add_child(rent_button)

func _update_ui() -> void:
	_update_rent_button()
	if objective_label == null:
		return
	var goal := "RUN TO YOUR VAN %d m" % int(player.global_position.distance_to(van_spot)) if carrying >= 0 else "BANK %d m" % int(player.global_position.distance_to(CENTRE))
	objective_label.text = "★ TIER 48 — GOLD RUSH  •  TEAM %d  •  %d:%02d\nGOLD %d left  •  YOUR TEAM %d pts / %d crates  •  PLACE #%d\nRobbers %d  •  Police %d  •  %s" % [my_team() + 1, int(time_left) / 60, int(time_left) % 60, gold_left(), int(team_points.get(my_team(), 0)), int(team_gold.get(my_team(), 0)), place_of(my_team()), alive_of(robbers), alive_of(police), goal]

func _say(text: String) -> void:
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		gs.notification_requested.emit("TIER 48", text)
	print("[T48] ", text)

## Team start for any of the 15 teams, pulled back onto land if the spot is past the city wall.
func team_start(team: int) -> Vector3:
	var ex: Array[RID] = []
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	return BQTierParts.on_land(player.get_world_3d().direct_space_state, staging_spot(team), CENTRE, ex)
