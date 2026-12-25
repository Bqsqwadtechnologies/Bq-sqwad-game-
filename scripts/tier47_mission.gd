extends Node
class_name BQTier47Mission
## TIER 47 LIVE — "CASINO HOSTAGES" (docs/TIERS_45_TO_49_PLAN.md §3, owner brief 22 Dec 2026).
## The Black Ace gang stormed the STARLIGHT CASINO on the Neon Strip and holds 20 hostages in 5 rooms
## (Cash Cage, Poker Room, VIP Lounge, Slots Hall, High-Roller Bar), 4 hostages each, 3 gunmen per room,
## 4 roof snipers on the strip and the boss THE DEALER in the High-Roller Bar. SWAT holds the cordon (neutral).
## - FREE: a room's hostages can be freed once its gunmen are down. Stand by a hostage for FREE_TIME seconds.
## - ESCORT: freed hostages follow you (max ESCORT_MAX at once). Walk them to YOUR team's ambulance = SAVED.
## - If you go down, your hostages stop where they are and anyone can lead them on.
## - Anyone who hits a hostage loses points (HIT_PENALTY). A hostage hit 3 times is lost.
## - Fallen gunmen come back after gunman_respawn_seconds, but only to rooms that still hold hostages.
## Points: 120 per hostage saved, 15 per gunman, 90 for The Dealer, -50 per hostage hit.
## 15 minutes or until every hostage is saved / lost. Ranked by points: top 4 -> Tier 46, bottom 3 -> Tier 48.

const CENTRE := Vector3(355.0, 0.0, -100.0)      # Neon Strip, in front of the Starlight Casino
const STAGING_RADIUS := 92.0
const ROOMS := [
	["CASH CAGE", Vector3(305, 0, -100), Color(1.0, 0.8, 0.25)],
	["POKER ROOM", Vector3(330, 0, -100), Color(0.2, 0.85, 0.4)],
	["VIP LOUNGE", Vector3(355, 0, -100), Color(0.85, 0.3, 1.0)],
	["SLOTS HALL", Vector3(380, 0, -100), Color(1.0, 0.3, 0.6)],
	["HIGH-ROLLER BAR", Vector3(405, 0, -100), Color(1.0, 0.25, 0.2)],
]
const AMBULANCE_MODEL := "res://assets/world/landly_city/models/vehicles/ambulance.glb"
const SWAT_MODEL := "res://assets/world/landly_city/models/vehicles/police_suv.glb"
const PEOPLE := "res://assets/world/landly_city/models/people/"
const POINTS := {"saved": 120, "gunman": 15, "dealer": 90, "hit": -50}
const FREE_RANGE := 2.4
const FREE_TIME := 2.0
const SAVE_RANGE := 6.0
const ESCORT_MAX := 2
const HOSTAGE_LIFE := 3
const PTS_SEND_INTERVAL := 1.0

## A hostage: a real person model with a body that bullets and powers can hit (take_damage). Never in
## "enemies", and in "no_aim" so auto-aim never picks a hostage.
class Hostage extends StaticBody3D:
	var mission: Node
	var index := 0
	var hits := 0
	func take_damage(_amount: int) -> void:
		if mission != null:
			mission.hostage_hit(index)

var player: Node3D
var online: Node
var seat := {}
var state := "fight"              # fight | done
var zone: Node3D
var rooms: Array = []             # [{name, pos, color}]
var hostages: Array = []          # [{node, room, state: held|free|following|saved|lost|taken, team, home}]
var gunmen: Array = []            # [{node, kind, spot, dead_t, respawn, counted, room}]
var dealer: Node
var ambulance: Node3D
var amb_spot := Vector3.ZERO
var following: Array = []        # hostage indexes walking behind me
var free_target := -1
var free_t := 0.0
var team_points := {}
var team_saved := {}
var my_kills := {"gunman": 0, "dealer": 0}
var my_hits := 0
var my_pending_pts := 0
var _pts_t := 0.0
var time_left := 900.0
var finish_place := 0
var ladder_result := {}
var promoted_to_tier46 := false
var ui: CanvasLayer
var objective_label: Label

func _cfg(key: String, fallback):
	var c := get_node_or_null("/root/BQLiveConfig")
	return c.tier47_value(key, fallback) if c != null and c.has_method("tier47_value") else fallback

func _pts(k: String) -> int:
	var p = _cfg("points", {})
	return int(p.get(k, POINTS[k])) if p is Dictionary else int(POINTS[k])

func my_team() -> int:
	return int(seat.get("team", 0))

static func staging_spot(team: int) -> Vector3:
	var a := TAU * float(team) / float(BQTier47.TEAMS)
	return CENTRE + Vector3(cos(a) * STAGING_RADIUS, 0.0, sin(a) * STAGING_RADIUS * 0.6)

func setup(p: Node3D, o: Node) -> void:
	player = p
	online = o
	if o != null and "tier50_seat" in o:
		seat = o.tier50_seat.duplicate()
	if seat.is_empty():
		seat = BQTier47.seat(1, 0)
	player.set_meta("t50_team", my_team())
	amb_spot = _free_spot(_on_land(staging_spot(my_team())), 20.0)
	player.global_position = amb_spot + Vector3(3.0, 0.6, 0.0)
	if o != null and o.has_signal("tier50_event"):
		o.tier50_event.connect(_on_event)
	time_left = float(_cfg("match_minutes", 15)) * 60.0
	zone = Node3D.new()
	zone.name = "CasinoHostagesZone"
	get_tree().current_scene.add_child(zone)
	_build_ambulance()
	_build_rooms()
	_build_cordon()
	_spawn_hostages()
	_spawn_gunmen()
	if DisplayServer.get_name() != "headless":
		_build_ui()
	_say(BQTier47.briefing(seat))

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

## A staging spot past the city wall has no ground: pull it back onto land (BQTierParts.on_land).
func _on_land(at: Vector3) -> Vector3:
	var ex: Array[RID] = []
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	return BQTierParts.on_land(player.get_world_3d().direct_space_state, at, CENTRE, ex)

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
func _build_ambulance() -> void:
	ambulance = _model(AMBULANCE_MODEL)
	if ambulance == null:
		ambulance = MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(2.4, 2.6, 6.0)
		(ambulance as MeshInstance3D).mesh = bm
	ambulance.name = "Ambulance_Team%d" % (my_team() + 1)
	zone.add_child(ambulance)
	ambulance.global_position = amb_spot
	_mark(ambulance, Color(0.3, 1.0, 0.5), "+")
	ambulance.look_at(Vector3(CENTRE.x, amb_spot.y, CENTRE.z), Vector3.UP)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.6; cm.bottom_radius = 0.6; cm.height = 30.0
	beam.mesh = cm
	var bmat := _mat(Color(0.3, 1.0, 0.5, 0.25), 1.0, 0.0, 2.0)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = bmat
	zone.add_child(beam)
	beam.global_position = amb_spot + Vector3.UP * 15.0
	_sign(zone, amb_spot + Vector3.UP * 4.2, "✚ TEAM %d AMBULANCE" % (my_team() + 1), Color(0.4, 1.0, 0.55), 72)

## Five casino rooms: carpet, low walls with a door gap, gaming tables, a neon name sign and one light each.
func _build_rooms() -> void:
	var wall := _mat(Color(0.16, 0.12, 0.16), 0.5, 0.2)
	var felt := _mat(Color(0.05, 0.35, 0.18), 0.9)
	var wood := _mat(Color(0.35, 0.18, 0.08), 0.5)
	for i in ROOMS.size():
		var r: Array = ROOMS[i]
		var c: Color = r[2]
		var p := _ground(r[1], 3.0)
		rooms.append({"name": r[0], "pos": p, "color": c})
		_box(zone, p + Vector3(0, 0.02, 0), Vector3(10, 0.04, 8), _mat(c.darkened(0.75), 0.95), false)   # carpet
		_box(zone, p + Vector3(0, 0.7, -4.0), Vector3(10, 1.4, 0.3), wall)          # back wall
		_box(zone, p + Vector3(-5.0, 0.7, 0), Vector3(0.3, 1.4, 8), wall)           # side walls
		_box(zone, p + Vector3(5.0, 0.7, 0), Vector3(0.3, 1.4, 8), wall)
		_box(zone, p + Vector3(-3.3, 0.7, 4.0), Vector3(3.4, 1.4, 0.3), wall)       # front wall, 3.2 m door gap
		_box(zone, p + Vector3(3.3, 0.7, 4.0), Vector3(3.4, 1.4, 0.3), wall)
		_box(zone, p + Vector3(0, 1.45, 4.0), Vector3(10, 0.1, 0.35), _mat(c, 0.3, 0.0, 2.2), false)   # neon trim
		_box(zone, p + Vector3(-2.2, 0.45, -1.5), Vector3(2.4, 0.9, 1.3), felt)     # tables
		_box(zone, p + Vector3(2.2, 0.45, -1.5), Vector3(2.4, 0.9, 1.3), felt if i != 4 else wood)
		_sign(zone, p + Vector3(0, 3.2, 4.0), "♠ " + String(r[0]), c, 70)
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = 1.6
		l.omni_range = 9.0
		zone.add_child(l)
		l.global_position = p + Vector3(0, 3.0, 0)

## SWAT cordon at both ends of the strip: police SUVs with flashing lights (neutral — scenery and cover).
func _build_cordon() -> void:
	for x in [CENTRE.x - 70.0, CENTRE.x + 70.0]:
		for k in 2:
			var suv := _model(SWAT_MODEL)
			if suv == null:
				continue
			zone.add_child(suv)
			suv.global_position = _ground(Vector3(x, 0, CENTRE.z - 3.0 + k * 6.0), 3.0)
			suv.rotation.y = PI * 0.5
			var l := OmniLight3D.new()
			l.light_color = Color(0.2, 0.4, 1.0) if k == 0 else Color(1.0, 0.15, 0.15)
			l.omni_range = 7.0
			suv.add_child(l)
			l.position = Vector3(0, 2.2, 0)
			var tw := l.create_tween().set_loops()
			tw.tween_property(l, "light_energy", 3.0, 0.12)
			tw.tween_property(l, "light_energy", 0.0, 0.3)
		_sign(zone, _ground(Vector3(x, 0, CENTRE.z), 3.0) + Vector3.UP * 3.5, "SWAT CORDON", Color(0.4, 0.6, 1.0), 64)

func _spawn_hostages() -> void:
	var per := int(_cfg("hostages_per_room", 4))
	var models := ["citizen_01", "citizen_02", "citizen_03", "citizen_04", "citizen_05", "citizen_06", "citizen_07", "citizen_08", "business_01"]
	for ri in rooms.size():
		var rp: Vector3 = rooms[ri]["pos"]
		for k in per:
			var h := Hostage.new()
			h.mission = self
			h.index = hostages.size()
			h.name = "Hostage_%d" % (h.index + 1)
			h.add_to_group("hostages")
			h.add_to_group("no_aim")
			var cs := CollisionShape3D.new()
			var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.7
			cs.shape = cap
			cs.position = Vector3(0, 0.85, 0)
			h.add_child(cs)
			var m := _model(PEOPLE + String(models[(ri * per + k) % models.size()]) + ".glb")
			if m != null:
				h.add_child(m)
				m.rotation.y = PI
			var tag := Label3D.new()
			tag.name = "Tag"
			tag.text = "HOSTAGE"
			tag.font_size = 40
			tag.pixel_size = 0.01
			tag.modulate = Color(1.0, 0.85, 0.3)
			tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			tag.position = Vector3(0, 2.15, 0)
			h.add_child(tag)
			zone.add_child(h)
			var home := rp + Vector3(-3.0 + 2.0 * k, 0.0, 1.2 if k % 2 == 0 else 0.2)
			h.global_position = home
			_mark(h, Color(1.0, 0.85, 0.3), "☺")
			hostages.append({"node": h, "room": ri, "state": "held", "team": -1, "home": home})

func _enemy(kind: String, pos: Vector3, nm: String, model := "") -> Node:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.set("enemy_type", kind)
	if model != "":
		e.set_meta("model_path", model)
	e.set_meta("tier_health", float(_cfg("tier_health", 2.9)))
	e.set_meta("tier_damage", float(_cfg("tier_damage", 2.0)))
	e.name = nm
	e.add_to_group("t47_gunmen")
	get_tree().current_scene.add_child(e)
	(e as Node3D).global_position = pos + Vector3.UP * 0.9
	return e

func _spawn_gunmen() -> void:
	var per := int(_cfg("gunmen_per_room", 3))
	for ri in rooms.size():
		var rp: Vector3 = rooms[ri]["pos"]
		for k in per:
			var spot := rp + Vector3(-3.0 + 3.0 * (k % 3), 0.0, 2.6 - 2.2 * float(k / 3))   # rows of 3
			var kind := "elite_guard" if k == 1 else "city_guard"
			var e := _enemy(kind, spot, "BlackAce_%s_%d" % [String(rooms[ri]["name"]).replace(" ", "").replace("-", ""), k + 1])
			e.set("patrol_radius", 3.0)
			gunmen.append({"node": e, "kind": kind, "spot": spot, "dead_t": 0.0, "respawn": true, "counted": false, "room": ri})
	for k in int(_cfg("roof_snipers", 4)):
		var top := _ground(CENTRE + Vector3(-45.0 + 30.0 * k, 0, 18.0 if k % 2 == 0 else -18.0), 80.0)
		var e := _enemy("street_drone", top, "BlackAce_Sniper_%d" % (k + 1))
		e.set("detection_range", 55.0)
		e.set("attack_range", 50.0)
		gunmen.append({"node": e, "kind": "street_drone", "spot": top, "dead_t": 0.0, "respawn": true, "counted": false, "room": -1})
	dealer = _enemy("boss", rooms[rooms.size() - 1]["pos"] + Vector3(0, 0, -2.4), "TheDealer")
	dealer.add_to_group("boss")
	dealer.set("patrol_radius", 3.0)
	var mult := float(_cfg("dealer_life", 3.2))
	dealer.set("max_health", int(round(int(dealer.get("max_health")) * mult)))
	dealer.set("health", int(dealer.get("max_health")))

# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if state != "fight":
		return
	_count_kills()
	_respawn(float(_cfg("gunman_respawn_seconds", 75)), delta)
	_tick_hostages(delta)
	_pts_t -= delta
	if _pts_t <= 0.0 and my_pending_pts != 0:
		_pts_t = PTS_SEND_INTERVAL
		_send("h_pts", {"team": my_team(), "pts": my_pending_pts})
		my_pending_pts = 0
	time_left -= delta
	_update_ui()
	if time_left <= 0.0 or hostages_left() == 0:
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
	for s in gunmen:
		if s["counted"] or _alive(s["node"]):
			continue
		s["counted"] = true
		my_kills["gunman"] += 1
		_add_points(_pts("gunman"))
	if dealer != null and not has_meta("dealer_counted") and not _alive(dealer):
		set_meta("dealer_counted", true)
		my_kills["dealer"] += 1
		_add_points(_pts("dealer"))
		_say("THE DEALER IS DOWN! +%d POINTS — the High-Roller Bar is open." % _pts("dealer"))

## Fallen gunmen come back after a while, but only to rooms that still hold hostages.
func _respawn(wait: float, delta: float) -> void:
	for i in gunmen.size():
		var s: Dictionary = gunmen[i]
		if not s["respawn"] or _alive(s["node"]) or not s["counted"]:
			continue
		if int(s["room"]) >= 0 and held_in_room(int(s["room"])) == 0:
			continue
		s["dead_t"] = float(s["dead_t"]) + delta
		if float(s["dead_t"]) >= wait:
			if is_instance_valid(s["node"]):
				s["node"].queue_free()
			s["node"] = _enemy(String(s["kind"]), s["spot"], "BlackAce_Reinforcement_%d" % (i + 1))
			s["dead_t"] = 0.0
			s["counted"] = false

func room_guarded(ri: int) -> bool:
	for s in gunmen:
		if int(s["room"]) == ri and _alive(s["node"]):
			return true
	if ri == rooms.size() - 1 and _alive(dealer):
		return true
	return false

func held_in_room(ri: int) -> int:
	var n := 0
	for h in hostages:
		if int(h["room"]) == ri and h["state"] == "held":
			n += 1
	return n

func hostages_left() -> int:
	var n := 0
	for h in hostages:
		if h["state"] in ["held", "free", "following"]:
			n += 1
	return n

func can_free(i: int) -> bool:
	if i < 0 or i >= hostages.size():
		return false
	var h: Dictionary = hostages[i]
	if h["state"] == "free":
		return true
	return h["state"] == "held" and not room_guarded(int(h["room"]))

func _tick_hostages(delta: float) -> void:
	if player == null:
		return
	var down: bool = player.get("defeated_state") == true
	if down and not following.is_empty():
		release_all()
	# followers walk in a short line behind me
	var behind := player.global_position
	for k in following.size():
		var n := hostages[following[k]]["node"] as Node3D
		var want := behind + (n.global_position - behind).normalized() * 1.4 if n.global_position.distance_to(behind) > 1.4 else n.global_position
		want.y = player.global_position.y - 0.6 if player.global_position.y > 0.6 else n.global_position.y
		n.global_position = n.global_position.lerp(Vector3(want.x, n.global_position.y, want.z), clampf(delta * 6.0, 0.0, 1.0))
		behind = n.global_position
	if not following.is_empty() and player.global_position.distance_to(amb_spot) < SAVE_RANGE:
		save_all()
	if down:
		return
	# FREE: stand next to a free-able hostage
	if following.size() >= int(_cfg("escort_max", ESCORT_MAX)):
		free_target = -1
		free_t = 0.0
		return
	var best := -1
	var best_d := FREE_RANGE
	for i in hostages.size():
		if not can_free(i):
			continue
		var d := (hostages[i]["node"] as Node3D).global_position.distance_to(player.global_position)
		if d < best_d:
			best = i
			best_d = d
	if best != free_target:
		free_target = best
		free_t = 0.0
	if best < 0:
		return
	free_t += delta
	if free_t >= float(_cfg("free_seconds", FREE_TIME)):
		free_hostage(best)

func free_hostage(i: int) -> void:
	if not can_free(i) or following.has(i):
		return
	hostages[i]["state"] = "following"
	hostages[i]["team"] = my_team()
	following.append(i)
	free_target = -1
	free_t = 0.0
	var tag := hostages[i]["node"].get_node_or_null("Tag") as Label3D
	if tag != null:
		tag.text = "FOLLOWING TEAM %d" % (my_team() + 1)
		tag.modulate = Color(0.4, 1.0, 0.55)
	_send("h_free", {"h": i, "team": my_team()})
	_say("HOSTAGE FREED — walk them to your ambulance (green beam). %d with you." % following.size())

func release_all() -> void:
	for i in following:
		var h: Dictionary = hostages[i]
		h["state"] = "free"
		h["team"] = -1
		var tag := h["node"].get_node_or_null("Tag") as Label3D
		if tag != null:
			tag.text = "FREE — LEAD ME OUT"
			tag.modulate = Color(1.0, 1.0, 0.6)
		var p := (h["node"] as Node3D).global_position
		_send("h_drop", {"h": i, "x": p.x, "y": p.y, "z": p.z})
	following.clear()

func save_all() -> void:
	for i in following:
		hostages[i]["state"] = "saved"
		team_saved[my_team()] = int(team_saved.get(my_team(), 0)) + 1
		_add_points(_pts("saved"))
		(hostages[i]["node"] as Node).remove_from_group("map_markers")
		(hostages[i]["node"] as Node3D).visible = false
		_send("h_save", {"h": i, "team": my_team()})
	var n := following.size()
	following.clear()
	if n > 0:
		_chime(n)
		var gs := get_node_or_null("/root/BQGameState")
		if gs != null and gs.has_method("add_stat"):
			gs.add_stat("t47_hostages_saved", n)
		_say("%d HOSTAGE%s SAVED! +%d POINTS" % [n, "" if n == 1 else "S", n * _pts("saved")])

## Any hit on a hostage from MY phone (my hero's bullets, blades, powers, car gun, agents) costs my team points.
func hostage_hit(i: int) -> void:
	if state != "fight" or i < 0 or i >= hostages.size():
		return
	var h: Dictionary = hostages[i]
	if not (h["state"] in ["held", "free", "following"]):
		return
	var node := h["node"] as Hostage
	node.hits += 1
	my_hits += 1
	_add_points(_pts("hit"))
	_say("YOU HIT A HOSTAGE! %d POINTS. Watch your fire." % _pts("hit"))
	if node.hits >= int(_cfg("hostage_life", HOSTAGE_LIFE)):
		following.erase(i)
		h["state"] = "lost"
		node.remove_from_group("map_markers")
		node.rotation.x = -PI * 0.5
		node.collision_layer = 0
		_send("h_lost", {"h": i})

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
	var i := int(d.get("h", -1))
	var valid := i >= 0 and i < hostages.size() and not following.has(i)
	match kind:
		"h_free":
			if valid:
				hostages[i]["state"] = "taken"
				hostages[i]["team"] = int(d.get("team", -1))
				(hostages[i]["node"] as Node).remove_from_group("map_markers")
				(hostages[i]["node"] as Node3D).visible = false
		"h_drop":
			if valid:
				hostages[i]["state"] = "free"
				hostages[i]["team"] = -1
				var n := hostages[i]["node"] as Node3D
				n.visible = true
				_mark(n, Color(1.0, 1.0, 0.6), "☺")
				n.global_position = Vector3(float(d.get("x", 0)), float(d.get("y", 0)), float(d.get("z", 0)))
		"h_save":
			if valid:
				hostages[i]["state"] = "saved"
				(hostages[i]["node"] as Node).remove_from_group("map_markers")
				(hostages[i]["node"] as Node3D).visible = false
			var tm := int(d.get("team", -1))
			team_saved[tm] = int(team_saved.get(tm, 0)) + 1
			team_points[tm] = int(team_points.get(tm, 0)) + _pts("saved")
		"h_lost":
			if valid:
				hostages[i]["state"] = "lost"
				(hostages[i]["node"] as Node).remove_from_group("map_markers")
				(hostages[i]["node"] as Node3D).visible = false
		"h_pts":
			var tm := int(d.get("team", -1))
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
	release_all()
	state = "done"
	finish_place = place_of(my_team())
	var gs := get_node_or_null("/root/BQGameState")
	var scored := int(team_points.get(my_team(), 0)) > 0
	var result := BQLadder.result_for(47, finish_place, teams_present(), scored, true)
	ladder_result = BQLadder.apply(gs, 47, result)
	promoted_to_tier46 = String(ladder_result["result"]) == "promoted"
	if gs != null and gs.has_method("add_stat"):
		for k in my_kills:
			if int(my_kills[k]) > 0:
				gs.add_stat("t47_kills_" + String(k), int(my_kills[k]))
	_say("CASINO HOSTAGES OVER — TEAM %d: %d POINTS, %d SAVED.  %s" % [my_team() + 1, int(team_points.get(my_team(), 0)), int(team_saved.get(my_team(), 0)), BQLadder.describe(47, finish_place, ladder_result)])
	BQTierResults.for_tier(self, 47, "CASINO HOSTAGES", "PLACE %d" % finish_place, promoted_to_tier46 or finish_place == 1, ladder_result,
		[["Hostages saved", int(team_saved.get(my_team(), 0))]])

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
	objective_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.8))
	objective_label.add_theme_color_override("font_outline_color", Color.BLACK)
	objective_label.add_theme_constant_override("outline_size", 4)
	ui.add_child(objective_label)

func _update_ui() -> void:
	if objective_label == null:
		return
	var goal := ""
	if not following.is_empty():
		goal = "LEAD %d HOSTAGE%s TO YOUR AMBULANCE %d m" % [following.size(), "" if following.size() == 1 else "S", int(player.global_position.distance_to(amb_spot))]
	elif free_target >= 0:
		goal = "FREEING… %d%%" % int(100.0 * free_t / float(_cfg("free_seconds", FREE_TIME)))
	else:
		goal = "CLEAR A ROOM, STAND BY A HOSTAGE TO FREE THEM"
	objective_label.text = "♠ TIER 47 — CASINO HOSTAGES  •  TEAM %d  •  %d:%02d\nHOSTAGES %d left  •  YOUR TEAM %d pts / %d saved  •  PLACE #%d\nGunmen %d  •  %s" % [my_team() + 1, int(time_left) / 60, int(time_left) % 60, hostages_left(), int(team_points.get(my_team(), 0)), int(team_saved.get(my_team(), 0)), place_of(my_team()), alive_of(gunmen) + (1 if _alive(dealer) else 0), goal]

func _say(text: String) -> void:
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		gs.notification_requested.emit("TIER 47", text)
	print("[T47] ", text)

## Team start for any of the 15 teams, pulled back onto land if the spot is past the city wall.
func team_start(team: int) -> Vector3:
	var ex: Array[RID] = []
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	return BQTierParts.on_land(player.get_world_3d().direct_space_state, staging_spot(team), CENTRE, ex)
