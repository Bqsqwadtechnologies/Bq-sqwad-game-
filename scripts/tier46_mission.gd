extends Node
class_name BQTier46Mission
## TIER 46 LIVE — "AIRPORT LOCKDOWN" (docs/TIERS_45_TO_49_PLAN.md §3, owner brief 22 Dec 2026).
## The Red Wolf cell seized LANDLY INTERNATIONAL AIRPORT (apron centre 232,-220, gates x 218, jet 274,-290 - moved into the city 28 Dec 2026).
## - 5 BOMBS on the apron in front of gates A1-A5, each with its own countdown (bomb_seconds, staggered).
##   3 Red Wolf fighters guard every bomb, 4 snipers on the terminal roof.
## - DEFUSE: stand by a bomb for defuse_seconds (8). Taking damage restarts it — rival teams can stop you
##   just by hitting you. When a team starts on a bomb the whole arena sees "TEAM n DEFUSING A3".
## - A bomb that reaches 0 explodes: it is lost for everyone and hurts every hero within 12 m.
## - THE JET: a hijacked jet waits at the runway head guarded by 6 hijackers and COLONEL VOSS. Its doors open
##   when its guards are down; stand at the door for cockpit_seconds (5) to TAKE THE COCKPIT = big bonus,
##   first team only. If nobody does it before jet_takeoff_seconds, the jet takes off and escapes.
## Points: 150 per bomb defused, 15 per fighter, 90 for Voss, 400 for the cockpit.
## 15 minutes or when every bomb and the jet are settled. Top 4 -> Tier 45, bottom 3 -> Tier 47.

const CENTRE := Vector3(232.0, 0.0, -220.0)     # the apron in front of the terminal
const STAGING_RADIUS := 110.0
const GATE_X := 218.0
const GATES_Z := [-270.0, -245.0, -220.0, -195.0, -170.0]
const JET_SPOT := Vector3(274.0, 0.0, -290.0)
const JET_MODEL := "res://assets/cast/ella_fleet/private_jet.glb"
const VAN_MODEL := "res://assets/cast/vehicles/police_suv.glb"
const POINTS := {"defuse": 150, "wolf": 15, "voss": 90, "cockpit": 400}
const DEFUSE_RANGE := 2.4
const DOOR_RANGE := 4.0
const BLAST_RANGE := 12.0
const PTS_SEND_INTERVAL := 1.0

var player: Node3D
var online: Node
var seat := {}
var state := "fight"              # fight | done
var zone: Node3D
var bombs: Array = []             # [{node, label, light, pos, gate, t_left, state: armed|defused|exploded, team}]
var wolves: Array = []            # [{node, kind, spot, counted, bomb}]   bomb = -1 roof, -2 jet
var voss: Node
var jet: Node3D
var jet_state := "waiting"        # waiting | open | taken | escaped
var jet_team := -1
var jet_t := 600.0
var base_spot := Vector3.ZERO
var defuse_target := -1
var defuse_t := 0.0
var cockpit_t := 0.0
var _last_hp := -1
var team_points := {}
var team_bombs := {}
var my_kills := {"wolf": 0, "voss": 0}
var my_pending_pts := 0
var _pts_t := 0.0
var time_left := 900.0
var finish_place := 0
var ladder_result := {}
var promoted_to_tier45 := false
var ui: CanvasLayer
var objective_label: Label

func _cfg(key: String, fallback):
	var c := get_node_or_null("/root/BQLiveConfig")
	return c.tier46_value(key, fallback) if c != null and c.has_method("tier46_value") else fallback

func _pts(k: String) -> int:
	var p = _cfg("points", {})
	return int(p.get(k, POINTS[k])) if p is Dictionary else int(POINTS[k])

func my_team() -> int:
	return int(seat.get("team", 0))

## Team start points on an arc west / south of the terminal, outside the fighting.
static func staging_spot(team: int) -> Vector3:
	var a := PI * 0.5 + PI * float(team) / float(BQTier46.TEAMS - 1)
	return CENTRE + Vector3(cos(a) * STAGING_RADIUS * 0.55 - 60.0, 0.0, sin(a) * STAGING_RADIUS)

func setup(p: Node3D, o: Node) -> void:
	player = p
	online = o
	if o != null and "tier50_seat" in o:
		seat = o.tier50_seat.duplicate()
	if seat.is_empty():
		seat = BQTier46.seat(1, 0)
	player.set_meta("t50_team", my_team())
	var ex: Array[RID] = []
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	base_spot = _free_spot(BQTierParts.on_land(player.get_world_3d().direct_space_state, staging_spot(my_team()), CENTRE, ex), 20.0)
	player.global_position = base_spot + Vector3(3.0, 0.6, 0.0)
	if o != null and o.has_signal("tier50_event"):
		o.tier50_event.connect(_on_event)
	time_left = float(_cfg("match_minutes", 15)) * 60.0
	jet_t = float(_cfg("jet_takeoff_seconds", 600))
	zone = Node3D.new()
	zone.name = "AirportLockdownZone"
	get_tree().current_scene.add_child(zone)
	_build_base()
	_build_bombs()
	_build_jet()
	_spawn_wolves()
	if DisplayServer.get_name() != "headless":
		_build_ui()
	_say(BQTier46.briefing(seat))

# ------------------------------------------------------------------ helpers
func _ground(at: Vector3, from_h := 40.0) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * from_h, at + Vector3.DOWN * 30.0)
	var ex: Array[RID] = []
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	q.exclude = ex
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

var _packed := {}
func _model(path: String) -> Node3D:
	if not _packed.has(path):
		_packed[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _packed[path]
	return ps.instantiate() as Node3D if ps != null else null

func _mark(n: Node, c: Color, glyph: String) -> void:
	n.add_to_group("map_markers")
	n.set_meta("map_color", c)
	n.set_meta("map_glyph", glyph)

func _box(parent: Node3D, pos: Vector3, size: Vector3, m: Material, solid := true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm
	mi.material_override = m
	if solid:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new(); bx.size = size
		cs.shape = bx
		sb.add_child(cs)
		sb.add_child(mi)
		parent.add_child(sb)
		sb.global_position = pos
	else:
		parent.add_child(mi)
		mi.global_position = pos

func _sign(parent: Node3D, pos: Vector3, text: String, c: Color, size := 64) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.modulate = c
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	l.global_position = pos
	return l

# ------------------------------------------------------------------ build
func _build_base() -> void:
	var suv := _model(VAN_MODEL)
	if suv != null:
		zone.add_child(suv)
		suv.global_position = base_spot
		_mark(suv, Color(0.3, 0.7, 1.0), "B")
	_sign(zone, base_spot + Vector3.UP * 3.6, "TEAM %d — BOMB SQUAD" % (my_team() + 1), Color(0.45, 0.75, 1.0), 72)

func _build_bombs() -> void:
	var case_m := _mat(Color(0.12, 0.12, 0.13), 0.5, 0.6)
	var stagger := float(_cfg("bomb_stagger_seconds", 60))
	for g in GATES_Z.size():
		var pos := _ground(Vector3(GATE_X, 0, float(GATES_Z[g])), 3.0)
		var root := Node3D.new()
		root.name = "Bomb_A%d" % (g + 1)
		zone.add_child(root)
		root.global_position = pos
		_box(root, pos + Vector3(0, 0.35, 0), Vector3(1.1, 0.7, 0.7), case_m)
		for k in 3:   # explosive cylinders
			var mi := MeshInstance3D.new()
			var cm := CylinderMesh.new(); cm.top_radius = 0.12; cm.bottom_radius = 0.12; cm.height = 0.8
			mi.mesh = cm
			mi.material_override = _mat(Color(0.75, 0.55, 0.25), 0.8)
			root.add_child(mi)
			mi.position = Vector3(-0.3 + 0.3 * k, 0.95, 0.0)
			mi.rotation.z = PI * 0.5
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.1, 0.05)
		light.omni_range = 6.0
		root.add_child(light)
		light.position = Vector3(0, 1.4, 0)
		var label := _sign(root, pos + Vector3.UP * 2.4, "", Color(1.0, 0.25, 0.2), 80)
		_sign(zone, _ground(Vector3(GATE_X - 9.0, 0, float(GATES_Z[g])), 3.0) + Vector3.UP * 5.0, "GATE A%d" % (g + 1), Color(0.95, 0.95, 1.0), 90)
		_mark(root, Color(1.0, 0.2, 0.15), "✱")
		bombs.append({"node": root, "label": label, "light": light, "pos": pos, "gate": g, "state": "armed", "team": -1,
			"t_left": float(_cfg("bomb_seconds", 420)) + stagger * g})

func _build_jet() -> void:
	jet = _model(JET_MODEL)
	if jet == null:
		jet = MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(4, 3, 20)
		(jet as MeshInstance3D).mesh = bm
	jet.name = "HijackedJet"
	zone.add_child(jet)
	jet.global_position = _ground(JET_SPOT, 3.0)
	_mark(jet, Color(1.0, 0.55, 0.1), "✈")
	_sign(zone, jet.global_position + Vector3.UP * 7.0, "✈ HIJACKED JET", Color(1.0, 0.6, 0.2), 96)

func jet_door() -> Vector3:
	return jet.global_position + Vector3(-5.0, 0.0, 2.0)

func _enemy(kind: String, pos: Vector3, nm: String, model := "") -> Node:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.set("enemy_type", kind)
	if model != "":
		e.set_meta("model_path", model)
	e.set_meta("tier_health", float(_cfg("tier_health", 3.1)))
	e.set_meta("tier_damage", float(_cfg("tier_damage", 2.1)))
	e.name = nm
	e.add_to_group("t46_wolves")
	get_tree().current_scene.add_child(e)
	(e as Node3D).global_position = pos + Vector3.UP * 0.9
	return e

func _spawn_wolves() -> void:
	var per := int(_cfg("wolves_per_bomb", 3))
	for b in bombs.size():
		for k in per:
			var a := TAU * float(k) / float(maxi(1, per))
			var spot := _free_spot(bombs[b]["pos"] + Vector3(cos(a), 0, sin(a)) * 4.0, 4.0)
			var kind := "elite_guard" if k == 0 else "city_guard"
			wolves.append({"node": _enemy(kind, spot, "RedWolf_A%d_%d" % [b + 1, k + 1]), "kind": kind, "spot": spot, "counted": false, "bomb": b})
	for k in int(_cfg("roof_snipers", 4)):
		var top := _ground(Vector3(194.0, 0, -265.0 + 30.0 * k), 80.0)
		var e := _enemy("street_drone", top, "RedWolf_Sniper_%d" % (k + 1))
		e.set("detection_range", 55.0)
		e.set("attack_range", 50.0)
		wolves.append({"node": e, "kind": "street_drone", "spot": top, "counted": false, "bomb": -1})
	for k in int(_cfg("hijackers", 6)):
		var a := TAU * float(k) / 6.0
		var spot := _free_spot(JET_SPOT + Vector3(cos(a) * 9.0, 0, sin(a) * 9.0), 6.0)
		wolves.append({"node": _enemy("elite_guard", spot, "Hijacker_%d" % (k + 1)), "kind": "elite_guard", "spot": spot, "counted": false, "bomb": -2})
	voss = _enemy("boss", _free_spot(JET_SPOT + Vector3(-6, 0, 0), 5.0), "ColonelVoss")
	voss.add_to_group("boss")
	voss.set("patrol_radius", 5.0)
	var mult := float(_cfg("voss_life", 3.4))
	voss.set("max_health", int(round(int(voss.get("max_health")) * mult)))
	voss.set("health", int(voss.get("max_health")))

# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if state != "fight":
		return
	_count_kills()
	_tick_bombs(delta)
	_tick_defuse(delta)
	_tick_jet(delta)
	_pts_t -= delta
	if _pts_t <= 0.0 and my_pending_pts != 0:
		_pts_t = PTS_SEND_INTERVAL
		_send("b_pts", {"team": my_team(), "pts": my_pending_pts})
		my_pending_pts = 0
	time_left -= delta
	_update_ui()
	if time_left <= 0.0 or (bombs_armed() == 0 and jet_state in ["taken", "escaped"]):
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

func _count_kills() -> void:
	for s in wolves:
		if s["counted"] or _alive(s["node"]):
			continue
		s["counted"] = true
		my_kills["wolf"] += 1
		_add_points(_pts("wolf"))
	if voss != null and not has_meta("voss_counted") and not _alive(voss):
		set_meta("voss_counted", true)
		my_kills["voss"] += 1
		_add_points(_pts("voss"))
		_say("COLONEL VOSS IS DOWN! +%d POINTS" % _pts("voss"))

func bombs_armed() -> int:
	var n := 0
	for b in bombs:
		if b["state"] == "armed":
			n += 1
	return n

func bomb_guarded(i: int) -> bool:
	for s in wolves:
		if int(s["bomb"]) == i and _alive(s["node"]):
			return true
	return false

func jet_guarded() -> bool:
	if _alive(voss):
		return true
	for s in wolves:
		if int(s["bomb"]) == -2 and _alive(s["node"]):
			return true
	return false

func _tick_bombs(delta: float) -> void:
	for i in bombs.size():
		var b: Dictionary = bombs[i]
		if b["state"] != "armed":
			continue
		b["t_left"] = float(b["t_left"]) - delta
		var t := maxf(0.0, float(b["t_left"]))
		(b["label"] as Label3D).text = "✱ A%d  %d:%02d" % [i + 1, int(t) / 60, int(t) % 60]
		var l := b["light"] as OmniLight3D
		var rate := 1.0 if t > 60.0 else 4.0
		l.light_energy = 2.5 if fmod(Time.get_ticks_msec() / 1000.0 * rate, 1.0) < 0.3 else 0.2
		if t <= 0.0:
			explode(i)

func explode(i: int) -> void:
	var b: Dictionary = bombs[i]
	if b["state"] != "armed":
		return
	b["state"] = "exploded"
	(b["node"] as Node).remove_from_group("map_markers")
	(b["label"] as Label3D).text = "A%d DESTROYED" % (i + 1)
	(b["light"] as OmniLight3D).light_energy = 0.0
	if defuse_target == i:
		defuse_target = -1
		defuse_t = 0.0
	if player != null and player.global_position.distance_to(b["pos"]) < BLAST_RANGE and player.has_method("take_damage"):
		player.take_damage(int(_cfg("blast_damage", 60)))
	_boom(b["pos"])
	_say("BOMB AT GATE A%d EXPLODED!" % (i + 1))

func _boom(at: Vector3) -> void:
	var path := "res://assets/audio/sfx/explosion_0.ogg"
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	var a := AudioStreamPlayer3D.new()
	a.stream = load(path)
	a.unit_size = 25.0
	zone.add_child(a)
	a.global_position = at
	a.play()
	a.finished.connect(a.queue_free)
	var fl := OmniLight3D.new()
	fl.light_color = Color(1.0, 0.55, 0.2)
	fl.omni_range = 18.0
	fl.light_energy = 8.0
	zone.add_child(fl)
	fl.global_position = at + Vector3.UP * 2.0
	var tw := fl.create_tween()
	tw.tween_property(fl, "light_energy", 0.0, 0.8)
	tw.tween_callback(fl.queue_free)

func can_defuse(i: int) -> bool:
	return i >= 0 and i < bombs.size() and bombs[i]["state"] == "armed" and not bomb_guarded(i)

## Stand by a bomb whose guards are down. Any damage to my hero restarts the countdown (rivals interrupt).
func _tick_defuse(delta: float) -> void:
	if player == null or player.get("defeated_state") == true:
		defuse_target = -1
		defuse_t = 0.0
		return
	var hp := int(player.get("health")) if player.get("health") != null else -1
	var hurt := _last_hp >= 0 and hp >= 0 and hp < _last_hp
	_last_hp = hp
	var best := -1
	for i in bombs.size():
		if can_defuse(i) and player.global_position.distance_to(bombs[i]["pos"]) < DEFUSE_RANGE:
			best = i
			break
	if best != defuse_target:
		defuse_target = best
		defuse_t = 0.0
		if best >= 0:
			_send("b_start", {"bomb": best, "team": my_team()})
	if best < 0:
		return
	if hurt:
		defuse_t = 0.0
		_say("HIT! DEFUSING RESTARTED")
		return
	defuse_t += delta
	if defuse_t >= float(_cfg("defuse_seconds", 8.0)):
		defuse(best)

func defuse(i: int) -> void:
	if not can_defuse(i):
		return
	var b: Dictionary = bombs[i]
	b["state"] = "defused"
	b["team"] = my_team()
	(b["node"] as Node).remove_from_group("map_markers")
	(b["label"] as Label3D).text = "A%d SAFE — TEAM %d" % [i + 1, my_team() + 1]
	(b["label"] as Label3D).modulate = Color(0.4, 1.0, 0.55)
	(b["light"] as OmniLight3D).light_color = Color(0.3, 1.0, 0.4)
	(b["light"] as OmniLight3D).light_energy = 1.2
	team_bombs[my_team()] = int(team_bombs.get(my_team(), 0)) + 1
	_add_points(_pts("defuse"))
	defuse_target = -1
	defuse_t = 0.0
	_send("b_done", {"bomb": i, "team": my_team()})
	_chime(1)
	_say("BOMB AT GATE A%d DEFUSED! +%d POINTS" % [i + 1, _pts("defuse")])

func _tick_jet(delta: float) -> void:
	if jet_state in ["taken", "escaped"]:
		return
	jet_t -= delta
	if jet_t <= 0.0:
		jet_escape()
		return
	if jet_state == "waiting" and not jet_guarded():
		jet_state = "open"
		_say("THE JET'S DOOR IS OPEN — TAKE THE COCKPIT!")
	if jet_state != "open" or player == null or player.get("defeated_state") == true:
		cockpit_t = 0.0
		return
	if player.global_position.distance_to(jet_door()) < DOOR_RANGE:
		cockpit_t += delta
		if cockpit_t >= float(_cfg("cockpit_seconds", 5.0)):
			take_cockpit()
	else:
		cockpit_t = 0.0

func take_cockpit() -> void:
	if jet_state != "open":
		return
	jet_state = "taken"
	jet_team = my_team()
	_add_points(_pts("cockpit"))
	jet.remove_from_group("map_markers")
	_send("j_take", {"team": my_team()})
	_chime(2)
	_say("COCKPIT TAKEN — THE JET IS GROUNDED! +%d POINTS" % _pts("cockpit"))

func jet_escape() -> void:
	if jet_state in ["taken", "escaped"]:
		return
	jet_state = "escaped"
	jet.remove_from_group("map_markers")
	_say("THE HIJACKED JET TOOK OFF — IT GOT AWAY.")
	if DisplayServer.get_name() != "headless":
		var tw := jet.create_tween()
		tw.tween_property(jet, "global_position", jet.global_position + Vector3(0, 0, 170), 6.0).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(jet, "global_position", jet.global_position + Vector3(0, 120, 420), 8.0)
		tw.tween_callback(func(): jet.visible = false)
	else:
		jet.visible = false

func _chime(k: int) -> void:
	var path := "res://assets/audio/sfx/coins_%d.ogg" % clampi(k, 0, 2)
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	var a := AudioStreamPlayer.new()
	a.stream = load(path)
	a.volume_db = -4.0
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)

# ------------------------------------------------------------------ online
func _on_event(kind: String, d: Dictionary) -> void:
	if online != null and String(d.get("id", "")) == BQStr.of(online.get("player_id")):
		return
	var i := int(d.get("bomb", -1))
	var valid: bool = i >= 0 and i < bombs.size() and bombs[i]["state"] == "armed"
	var tm := int(d.get("team", -1))
	match kind:
		"b_start":
			if valid:
				_say("TEAM %d IS DEFUSING GATE A%d — STOP THEM OR GET THERE FIRST" % [tm + 1, i + 1])
		"b_done":
			if valid:
				bombs[i]["state"] = "defused"
				bombs[i]["team"] = tm
				(bombs[i]["node"] as Node).remove_from_group("map_markers")
				(bombs[i]["label"] as Label3D).text = "A%d SAFE — TEAM %d" % [i + 1, tm + 1]
				(bombs[i]["light"] as OmniLight3D).light_energy = 0.0
				if defuse_target == i:
					defuse_target = -1
					defuse_t = 0.0
				team_bombs[tm] = int(team_bombs.get(tm, 0)) + 1
				team_points[tm] = int(team_points.get(tm, 0)) + _pts("defuse")
		"j_take":
			if jet_state in ["waiting", "open"]:
				jet_state = "taken"
				jet_team = tm
				jet.remove_from_group("map_markers")
				team_points[tm] = int(team_points.get(tm, 0)) + _pts("cockpit")
				_say("TEAM %d TOOK THE COCKPIT." % (tm + 1))
		"b_pts":
			team_points[tm] = int(team_points.get(tm, 0)) + int(d.get("pts", 0))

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
	state = "done"
	finish_place = place_of(my_team())
	var gs := get_node_or_null("/root/BQGameState")
	var scored := int(team_points.get(my_team(), 0)) > 0
	var result := BQLadder.result_for(46, finish_place, teams_present(), scored, true)
	ladder_result = BQLadder.apply(gs, 46, result)
	promoted_to_tier45 = String(ladder_result["result"]) == "promoted"
	if gs != null and gs.has_method("add_stat"):
		for k in my_kills:
			if int(my_kills[k]) > 0:
				gs.add_stat("t46_kills_" + String(k), int(my_kills[k]))
		if int(team_bombs.get(my_team(), 0)) > 0:
			gs.add_stat("t46_bombs_defused", int(team_bombs.get(my_team(), 0)))
	_say("AIRPORT LOCKDOWN OVER — TEAM %d: %d POINTS, %d BOMBS.  %s" % [my_team() + 1, int(team_points.get(my_team(), 0)), int(team_bombs.get(my_team(), 0)), BQLadder.describe(46, finish_place, ladder_result)])
	BQTierResults.for_tier(self, 46, "AIRPORT LOCKDOWN", "PLACE %d" % finish_place, promoted_to_tier45 or finish_place == 1, ladder_result,
		[["Bombs defused", int(team_bombs.get(my_team(), 0))]])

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
	objective_label.custom_minimum_size = Vector2(340, 0)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 14)
	objective_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.3))
	objective_label.add_theme_color_override("font_outline_color", Color.BLACK)
	objective_label.add_theme_constant_override("outline_size", 4)
	ui.add_child(objective_label)

func _nearest_bomb() -> int:
	var best := -1
	var bd := INF
	for i in bombs.size():
		if bombs[i]["state"] == "armed":
			var d := player.global_position.distance_to(bombs[i]["pos"])
			if d < bd:
				bd = d
				best = i
	return best

func _update_ui() -> void:
	if objective_label == null:
		return
	var goal := ""
	if defuse_target >= 0:
		goal = "DEFUSING A%d… %d%%  (don't get hit)" % [defuse_target + 1, int(100.0 * defuse_t / float(_cfg("defuse_seconds", 8.0)))]
	elif jet_state == "open" and cockpit_t > 0.0:
		goal = "TAKING THE COCKPIT… %d%%" % int(100.0 * cockpit_t / float(_cfg("cockpit_seconds", 5.0)))
	else:
		var nb := _nearest_bomb()
		goal = "NEAREST BOMB A%d  %d m" % [nb + 1, int(player.global_position.distance_to(bombs[nb]["pos"]))] if nb >= 0 else "STORM THE JET"
	var jt := "JET: TAKES OFF IN %d:%02d" % [int(maxf(0.0, jet_t)) / 60, int(maxf(0.0, jet_t)) % 60] if jet_state in ["waiting", "open"] else ("JET: GROUNDED BY TEAM %d" % (jet_team + 1) if jet_state == "taken" else "JET: ESCAPED")
	objective_label.text = "✈ TIER 46 — AIRPORT LOCKDOWN  •  TEAM %d  •  %d:%02d\nBOMBS %d armed  •  YOUR TEAM %d pts / %d defused  •  PLACE #%d\n%s  •  %s" % [my_team() + 1, int(time_left) / 60, int(time_left) % 60, bombs_armed(), int(team_points.get(my_team(), 0)), int(team_bombs.get(my_team(), 0)), place_of(my_team()), jt, goal]

func _say(text: String) -> void:
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		gs.notification_requested.emit("TIER 46", text)
	print("[T46] ", text)

## Team start for any of the 15 teams, pulled back onto land if the spot is past the city wall.
func team_start(team: int) -> Vector3:
	var ex: Array[RID] = []
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	return BQTierParts.on_land(player.get_world_3d().direct_space_state, staging_spot(team), CENTRE, ex)
