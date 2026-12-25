extends Node
class_name BQTier45Mission
## TIER 45 LIVE — "KING OF LANDLY" (docs/TIERS_45_TO_49_PLAN.md §3, owner brief 22 Dec 2026).
## Five capture zones across Landly City: HARBOUR, CASINO SQUARE, HOSPITAL, STADIUM and the LANDLY TOWER ROOF.
## - Every zone starts NEUTRAL, held by 3 Landly Mob fighters. Clear them, then stand inside with no rival team
##   for capture_seconds (5) to CAPTURE it (+capture bonus). It stays yours until a rival captures it.
## - Each zone you own pays zone_pps points every second (the Tower roof roof_pps). In the last 2 minutes the
##   roof pays double. Two teams inside = CONTESTED: nobody captures.
## - Zone points are worked out the same way on every phone from the shared ownership (z_own events), so they
##   are never counted twice. Kill points are sent as z_pts.
## - The zones are far apart: rent a helicopter for BQ Coins at your start pad (a vehicle — coins are OK).
## Points: zone 2/s, roof 3/s (x2 at the end), capture +50, Mob fighter 10. 15 minutes, ranked by points:
## top 4 -> promoted (Tier 44 when it ships; today they are crowned KING OF LANDLY), bottom 3 -> Tier 46.

const CENTRE := Vector3(60.0, 0.0, -40.0)
const STAGING_RADIUS := 70.0
const ZONES := [
	["HARBOUR", Vector3(-150, 0, -340), 12.0, false],
	["CASINO SQUARE", Vector3(210, 0, 109), 12.0, false],
	["HOSPITAL", Vector3(186, 0, -62), 12.0, false],
	["STADIUM", Vector3(362, 0, 205), 12.0, false],
	["TOWER ROOF", Vector3(-110, 0, 24), 8.0, true],
]
const POINTS := {"capture": 50, "mob": 10}
const PRESENCE_TTL := 2.0
const PTS_SEND_INTERVAL := 1.0
const TEAM_COLORS := [Color(1, 0.3, 0.3), Color(0.3, 0.6, 1), Color(0.3, 1, 0.45), Color(1, 0.85, 0.2), Color(0.85, 0.35, 1),
	Color(1, 0.55, 0.15), Color(0.2, 0.95, 0.95), Color(1, 0.45, 0.75), Color(0.6, 0.85, 0.3), Color(0.55, 0.55, 1),
	Color(0.95, 0.95, 0.95), Color(0.75, 0.5, 0.3), Color(0.4, 0.75, 0.6), Color(1, 0.7, 0.55), Color(0.65, 0.4, 0.8)]

var player: Node3D
var online: Node
var seat := {}
var state := "fight"
var zone: Node3D
var zones: Array = []             # [{name, pos, radius, roof, owner, cap_team, cap_t, ring_mat, label, node}]
var presence := {}                # zone -> {team: seconds since seen}
var mob: Array = []               # [{node, zone, counted}]
var start_spot := Vector3.ZERO
var team_points := {}
var team_caps := {}
var my_kills := {"mob": 0}
var my_pending_pts := 0
var _pts_t := 0.0
var _in_t := 0.0
var time_left := 900.0
var final_called := false
var finish_place := 0
var ladder_result := {}
var promoted_to_tier44 := false
var crowned := false
var rented_heli: BQFlyableHeli
var heli_rentals := 0
var rent_button: Button
var ui: CanvasLayer
var objective_label: Label

func _cfg(key: String, fallback):
	var c := get_node_or_null("/root/BQLiveConfig")
	return c.tier45_value(key, fallback) if c != null and c.has_method("tier45_value") else fallback

func _pts(k: String) -> int:
	var p = _cfg("points", {})
	return int(p.get(k, POINTS[k])) if p is Dictionary else int(POINTS[k])

func my_team() -> int:
	return int(seat.get("team", 0))

static func staging_spot(team: int) -> Vector3:
	var a := TAU * float(team) / float(BQTier45.TEAMS)
	return CENTRE + Vector3(cos(a), 0.0, sin(a)) * STAGING_RADIUS

func setup(p: Node3D, o: Node) -> void:
	player = p
	online = o
	if o != null and "tier50_seat" in o:
		seat = o.tier50_seat.duplicate()
	if seat.is_empty():
		seat = BQTier45.seat(1, 0)
	player.set_meta("t50_team", my_team())
	start_spot = _free_spot(team_start(my_team()), 20.0)
	player.global_position = start_spot + Vector3(3.0, 0.6, 0.0)
	if o != null and o.has_signal("tier50_event"):
		o.tier50_event.connect(_on_event)
	time_left = float(_cfg("match_minutes", 15)) * 60.0
	zone = Node3D.new()
	zone.name = "KingOfLandlyZones"
	get_tree().current_scene.add_child(zone)
	_build_zones()
	_spawn_mob()
	if DisplayServer.get_name() != "headless":
		_build_ui()
	_say(BQTier45.briefing(seat))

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
func team_color(t: int) -> Color:
	return TEAM_COLORS[t % TEAM_COLORS.size()] if t >= 0 else Color(0.85, 0.85, 0.9)

func _build_zones() -> void:
	for i in ZONES.size():
		var z: Array = ZONES[i]
		var roof: bool = z[3]
		var pos := _ground(z[1], 400.0 if roof else 3.0)   # the roof: drop a ray from high up onto the tower top
		var r: float = z[2]
		var holder := Node3D.new()
		holder.name = "Zone_%s" % String(z[0]).replace(" ", "")
		zone.add_child(holder)
		holder.global_position = pos
		var ring := MeshInstance3D.new()
		var tor := TorusMesh.new(); tor.inner_radius = r - 0.4; tor.outer_radius = r; tor.rings = 48
		ring.mesh = tor
		var rm := _mat(team_color(-1), 0.3, 0.0, 1.6)
		ring.material_override = rm
		holder.add_child(ring)
		ring.position = Vector3(0, 0.08, 0)
		ring.scale = Vector3(1, 0.1, 1)
		var pole := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.12; cm.bottom_radius = 0.12; cm.height = 9.0
		pole.mesh = cm
		pole.material_override = _mat(Color(0.75, 0.75, 0.8), 0.3, 0.9)
		holder.add_child(pole)
		pole.position = Vector3(0, 4.5, 0)
		var flag := MeshInstance3D.new()
		var fm := BoxMesh.new(); fm.size = Vector3(2.2, 1.3, 0.05)
		flag.mesh = fm
		flag.material_override = rm
		holder.add_child(flag)
		flag.position = Vector3(1.15, 8.2, 0)
		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new(); bm.top_radius = 0.5; bm.bottom_radius = 0.5; bm.height = 60.0
		beam.mesh = bm
		var beam_m := _mat(Color(team_color(-1), 0.2), 1.0, 0.0, 2.0)
		beam_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam.material_override = beam_m
		holder.add_child(beam)
		beam.position = Vector3(0, 30.0, 0)
		var label := _sign(holder, pos + Vector3.UP * 10.5, "♛ %s\nNEUTRAL" % z[0], Color(1, 0.9, 0.5), 90)
		_mark(holder, team_color(-1), "♛")
		zones.append({"name": z[0], "pos": pos, "radius": r, "roof": roof, "owner": -1, "cap_team": -1, "cap_t": 0.0,
			"mat": rm, "beam_mat": beam_m, "label": label, "node": holder})
		presence[i] = {}

func _enemy(kind: String, pos: Vector3, nm: String, model := "") -> Node:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.set("enemy_type", kind)
	if model != "":
		e.set_meta("model_path", model)
	e.set_meta("tier_health", float(_cfg("tier_health", 3.3)))
	e.set_meta("tier_damage", float(_cfg("tier_damage", 2.2)))
	e.name = nm
	e.add_to_group("t45_mob")
	get_tree().current_scene.add_child(e)
	(e as Node3D).global_position = pos + Vector3.UP * 0.9
	return e

func _spawn_mob() -> void:
	var per := int(_cfg("mob_per_zone", 3))
	for zi in zones.size():
		for k in per:
			var a := TAU * float(k) / float(maxi(1, per))
			var r: float = zones[zi]["radius"] * 0.5
			var spot: Vector3 = zones[zi]["pos"] + Vector3(cos(a) * r, 0, sin(a) * r)
			var kind := "elite_guard" if k == 0 else "city_guard"
			var e := _enemy(kind, spot, "LandlyMob_%s_%d" % [String(zones[zi]["name"]).replace(" ", ""), k + 1])
			e.set("patrol_radius", 3.0)
			mob.append({"node": e, "zone": zi, "counted": false})

# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if state != "fight":
		return
	_count_kills()
	_tick_presence(delta)
	_tick_capture(delta)
	_tick_income(delta)
	_pts_t -= delta
	if _pts_t <= 0.0 and my_pending_pts != 0:
		_pts_t = PTS_SEND_INTERVAL
		_send("z_pts", {"team": my_team(), "pts": my_pending_pts})
		my_pending_pts = 0
	time_left -= delta
	if not final_called and time_left <= float(_cfg("final_seconds", 120)):
		final_called = true
		_say("FINAL 2 MINUTES — THE TOWER ROOF NOW PAYS DOUBLE!")
	_update_ui()
	if time_left <= 0.0:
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
	team_points[my_team()] = float(team_points.get(my_team(), 0)) + pts
	my_pending_pts += pts

func _count_kills() -> void:
	for s in mob:
		if s["counted"] or _alive(s["node"]):
			continue
		s["counted"] = true
		my_kills["mob"] += 1
		_add_points(_pts("mob"))

func zone_guarded(i: int) -> bool:
	if int(zones[i]["owner"]) >= 0:
		return false
	for s in mob:
		if int(s["zone"]) == i and _alive(s["node"]):
			return true
	return false

func in_zone(i: int, at: Vector3) -> bool:
	var z: Dictionary = zones[i]
	var p: Vector3 = z["pos"]
	return Vector2(at.x - p.x, at.z - p.z).length() < float(z["radius"]) and absf(at.y - p.y) < 6.0

## Who is inside each zone: me (live) + other teams (z_in heartbeats, fade after PRESENCE_TTL).
func _tick_presence(delta: float) -> void:
	for i in presence:
		for t in presence[i].keys():
			presence[i][t] = float(presence[i][t]) + delta
			if float(presence[i][t]) > PRESENCE_TTL:
				presence[i].erase(t)
	var here := my_zone()
	if here >= 0:
		presence[here][my_team()] = 0.0
		_in_t -= delta
		if _in_t <= 0.0:
			_in_t = 1.0
			_send("z_in", {"zone": here, "team": my_team()})

func my_zone() -> int:
	if player == null or player.get("defeated_state") == true:
		return -1
	for i in zones.size():
		if in_zone(i, player.global_position):
			return i
	return -1

func teams_in(i: int) -> Array:
	return presence[i].keys()

func contested(i: int) -> bool:
	return teams_in(i).size() > 1

## Only MY phone captures for MY team (and tells the arena): alone in a zone you don't own for capture_seconds.
func _tick_capture(delta: float) -> void:
	for i in zones.size():
		var z: Dictionary = zones[i]
		var t := teams_in(i)
		if t.size() == 1 and int(t[0]) == my_team() and int(z["owner"]) != my_team() and my_zone() == i and not zone_guarded(i):
			z["cap_t"] = float(z["cap_t"]) + delta
			if float(z["cap_t"]) >= float(_cfg("capture_seconds", 5.0)):
				capture(i, my_team(), true)
		else:
			z["cap_t"] = 0.0

func capture(i: int, team: int, mine: bool) -> void:
	var z: Dictionary = zones[i]
	if int(z["owner"]) == team:
		return
	z["owner"] = team
	z["cap_t"] = 0.0
	var c := team_color(team)
	(z["mat"] as StandardMaterial3D).albedo_color = c
	(z["mat"] as StandardMaterial3D).emission = c
	(z["beam_mat"] as StandardMaterial3D).albedo_color = Color(c, 0.22)
	(z["beam_mat"] as StandardMaterial3D).emission = c
	(z["label"] as Label3D).text = "♛ %s\nTEAM %d" % [z["name"], team + 1]
	(z["label"] as Label3D).modulate = c
	(z["node"] as Node).set_meta("map_color", c)
	team_caps[team] = int(team_caps.get(team, 0)) + 1
	if mine:
		_add_points(_pts("capture"))
		_send("z_own", {"zone": i, "team": team})
		_chime(1)
		_say("%s CAPTURED! +%d — it pays every second while you hold it." % [z["name"], _pts("capture")])
	elif int(z.get("prev_mine", 0)) == 1:
		_say("TEAM %d TOOK %s FROM YOU!" % [team + 1, z["name"]])
	z["prev_mine"] = 1 if team == my_team() else 0

func zone_pps(i: int) -> float:
	if zones[i]["roof"]:
		var r := float(_cfg("roof_pps", 3.0))
		return r * 2.0 if time_left <= float(_cfg("final_seconds", 120)) else r
	return float(_cfg("zone_pps", 2.0))

## Ownership income, worked out the same on every phone for every team (never sent, never doubled).
func _tick_income(delta: float) -> void:
	for i in zones.size():
		var o := int(zones[i]["owner"])
		if o >= 0 and not contested(i):
			team_points[o] = float(team_points.get(o, 0)) + zone_pps(i) * delta

func zones_owned(team: int) -> int:
	var n := 0
	for z in zones:
		if int(z["owner"]) == team:
			n += 1
	return n

# ------------------------------------------------------------------ coin helicopter rental
func heli_rent_price() -> int:
	return int(_cfg("heli_rent_coins", 600))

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
		_say("You need %d BQ Coins to rent a helicopter." % price)
		return {"ok": false, "reason": "not_enough_coins"}
	var pad := _free_spot(start_spot + (start_spot - CENTRE).normalized() * 12.0, 10.0)
	rented_heli = BQFlyableHeli.spawn(zone, pad, 0.0)
	rented_heli.name = "RentedHeli_Team%d" % (my_team() + 1)
	_mark(rented_heli, Color(0.35, 0.85, 1.0), "H")
	heli_rentals += 1
	if gs.has_method("save_profile"):
		gs.save_profile()
	_say("HELICOPTER RENTED — -%d BQ Coins. Fly to the Tower roof!" % price)
	return {"ok": true, "reason": "", "heli": rented_heli}

func _update_rent_button() -> void:
	if rent_button == null or player == null:
		return
	rent_button.visible = player.global_position.distance_to(start_spot) < 35.0 and can_rent_heli() == ""
	rent_button.text = "🚁 RENT HELICOPTER  •  ◎ %d BQ COINS" % heli_rent_price()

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
	var i := int(d.get("zone", -1))
	var tm := int(d.get("team", -1))
	var valid := i >= 0 and i < zones.size() and tm >= 0
	match kind:
		"z_in":
			if valid:
				presence[i][tm] = 0.0
		"z_own":
			if valid:
				capture(i, tm, false)
		"z_pts":
			if tm >= 0:
				team_points[tm] = float(team_points.get(tm, 0)) + int(d.get("pts", 0))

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
	var scored := float(team_points.get(my_team(), 0)) > 0.0
	var result := BQLadder.result_for(45, finish_place, teams_present(), scored, true)
	ladder_result = BQLadder.apply(gs, 45, result)
	promoted_to_tier44 = String(ladder_result["result"]) == "promoted"
	crowned = finish_place == 1 and scored
	if gs != null and gs.has_method("add_stat"):
		if int(my_kills["mob"]) > 0:
			gs.add_stat("t45_kills_mob", int(my_kills["mob"]))
		if crowned:
			gs.add_stat("t45_crowns", 1)
	var crown := "  ♛ KING OF LANDLY!" if crowned else ""
	_say("KING OF LANDLY OVER — TEAM %d: %d POINTS.%s  %s" % [my_team() + 1, int(team_points.get(my_team(), 0)), crown, BQLadder.describe(45, finish_place, ladder_result)])
	BQTierResults.for_tier(self, 45, "KING OF LANDLY", "♛ KING OF LANDLY!" if crowned else "PLACE %d" % finish_place, crowned or promoted_to_tier44, ladder_result)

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
	objective_label.custom_minimum_size = Vector2(360, 0)
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 14)
	objective_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	objective_label.add_theme_color_override("font_outline_color", Color.BLACK)
	objective_label.add_theme_constant_override("outline_size", 4)
	ui.add_child(objective_label)
	rent_button = Button.new()
	rent_button.name = "RentHeliButton"
	rent_button.position = Vector2(16, 250)
	rent_button.custom_minimum_size = Vector2(300, 48)
	rent_button.add_theme_font_size_override("font_size", 16)
	rent_button.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	rent_button.pressed.connect(func(): rent_heli())
	ui.add_child(rent_button)

func _update_ui() -> void:
	_update_rent_button()
	if objective_label == null:
		return
	var lines := []
	for i in zones.size():
		var z: Dictionary = zones[i]
		var o := int(z["owner"])
		var tag := "NEUTRAL" if o < 0 else ("YOURS" if o == my_team() else "TEAM %d" % (o + 1))
		if contested(i):
			tag += " ⚔"
		var d := int(Vector2(player.global_position.x - z["pos"].x, player.global_position.z - z["pos"].z).length())
		lines.append("%s %s — %s  %d m" % ["▶" if my_zone() == i else "•", z["name"], tag, d])
	var here := my_zone()
	var goal := ""
	if here >= 0 and int(zones[here]["owner"]) != my_team():
		goal = "GUARDS FIRST" if zone_guarded(here) else ("CONTESTED — CLEAR THE RIVALS" if contested(here) else "CAPTURING… %d%%" % int(100.0 * float(zones[here]["cap_t"]) / float(_cfg("capture_seconds", 5.0))))
	objective_label.text = "♛ TIER 45 — KING OF LANDLY  •  TEAM %d  •  %d:%02d\nYOUR TEAM %d pts  •  %d zones  •  PLACE #%d  %s\n%s" % [my_team() + 1, int(time_left) / 60, int(time_left) % 60, int(team_points.get(my_team(), 0)), zones_owned(my_team()), place_of(my_team()), goal, "\n".join(lines)]

func _say(text: String) -> void:
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		gs.notification_requested.emit("TIER 45", text)
	print("[T45] ", text)

## Team start for any of the 15 teams, pulled back onto land if the spot is past the city wall.
func team_start(team: int) -> Vector3:
	var ex: Array[RID] = []
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	return BQTierParts.on_land(player.get_world_3d().direct_space_state, staging_spot(team), CENTRE, ex)
