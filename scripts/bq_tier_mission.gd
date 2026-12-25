extends Node
class_name BQTierMission
## SHARED BASE FOR THE HARD TIERS (44 and up) — owner brief 23 Dec 2026: "make the stories thicker, higher,
## tougher, stronger — the higher the tier, the tougher". Tiers 50-45 each carry their own copy of these helpers;
## from Tier 44 every tier extends this class and only writes its story (build / tick / events / HUD goal).
## What every hard tier gets from here:
##  - foes registry with kill points + per-kind counters (foe(), _count_kills, _on_foe_down)
##  - WAR BOSSES with PHASES (boss()): at each health threshold the boss roars, calls a squad of reinforcements,
##    puts on IRON SKIN (takes far less damage for a few seconds) and blasts heroes close to it
##  - CHANNELLED ACTIONS (plant / repair / reboot): stand still at a spot; ANY hit on your hero restarts it
##  - incoming SHELLS (warning ring, then a blast) for artillery/air strikes
##  - coin HELICOPTER RENTAL (a vehicle: BQ Coins are allowed — never agents or weapons)
##  - team points (kills sent as x_pts once a second; objectives sent by each tier), ranking, ladder, results screen

const PTS_SEND_INTERVAL := 1.0

var player: Node3D
var online: Node
var seat := {}
var state := "fight"              # fight | done
var zone: Node3D
var start_spot := Vector3.ZERO
var foes: Array = []              # [{node, kind, tag, pts, counted}]
var bosses: Array = []            # [{node, name, thresholds, done, skin_t, summon, pts, counted}]
var shells: Array = []            # [{pos, t, ring}]
var kills := {}                   # kind -> count (mine)
var team_points := {}
var my_pending_pts := 0
var _pts_t := 0.0
var time_left := 900.0
var match_seconds := 900.0
var finish_place := 0
var ladder_result := {}
var promoted := false
var channel_id := ""
var channel_t := 0.0
var _last_hp := -1
var rented_heli: BQFlyableHeli
var heli_rentals := 0
var rent_button: Button
var ui: CanvasLayer
var objective_label: Label

# ------------------------------------------------------------------ per-tier overrides
func tier() -> int: return 44
func title() -> String: return "TIER"
func points_table() -> Dictionary: return {}
func seat_default() -> Dictionary: return {"arena": 1, "team": 0, "code": "T%d-1" % tier()}
func briefing() -> String: return title()
func staging(team: int) -> Vector3: return Vector3(float(team) * 6.0, 0.0, 0.0)
func hud_color() -> Color: return Color(1.0, 0.5, 0.3)
## Middle of the 15 team starts: where an off-map start is pulled back to.
func staging_centre() -> Vector3:
	var c := Vector3.ZERO
	for t in 15:
		c += staging(t)
	return c / 15.0

## Team start for any of the 15 teams, pulled back onto land if the spot is past the city wall.
func team_start(team: int) -> Vector3:
	var ex: Array[RID] = []
	if player is CollisionObject3D:
		ex.append((player as CollisionObject3D).get_rid())
	return BQTierParts.on_land(player.get_world_3d().direct_space_state, staging(team), staging_centre(), ex)
func _build() -> void: pass
func _tick(_delta: float) -> void: pass
func _on_foe_down(_f: Dictionary) -> void: pass
func _on_boss_down(_b: Dictionary) -> void: pass
func _on_boss_phase(_b: Dictionary, _phase: int) -> void: pass
func _channel_spots() -> Array: return []      # [[id, pos, range, seconds], ...] that can be channelled NOW
func _on_channel_start(_id: String) -> void: pass
func _on_channel_done(_id: String) -> void: pass
func _on_tier_event(_kind: String, _d: Dictionary) -> void: pass
func _goal_text() -> String: return ""
func _status_text() -> String: return ""
func _result_rows() -> Array: return []
func _outcome() -> String: return "PLACE %d" % finish_place
func _on_finish() -> void: pass

# ------------------------------------------------------------------ setup
func _cfg(key: String, fallback):
	var c := get_node_or_null("/root/BQLiveConfig")
	return c.tier_value(tier(), key, fallback) if c != null and c.has_method("tier_value") else fallback

func _pts(k: String) -> int:
	var p = _cfg("points", {})
	var d := points_table()
	return int(p.get(k, d.get(k, 0))) if p is Dictionary else int(d.get(k, 0))

func my_team() -> int:
	return int(seat.get("team", 0))

func setup(p: Node3D, o: Node) -> void:
	player = p
	online = o
	if o != null and "tier50_seat" in o:
		seat = o.tier50_seat.duplicate()
	if seat.is_empty():
		seat = seat_default()
	player.set_meta("t50_team", my_team())
	if o != null and o.has_signal("tier50_event"):
		o.tier50_event.connect(_on_event)
	match_seconds = float(_cfg("match_minutes", 15)) * 60.0
	time_left = match_seconds
	zone = Node3D.new()
	zone.name = "Tier%dZone" % tier()
	get_tree().current_scene.add_child(zone)
	start_spot = _free_spot(team_start(my_team()), 20.0)
	player.global_position = start_spot + Vector3(3.0, 0.6, 0.0)
	_build()
	if DisplayServer.get_name() != "headless":
		_build_ui()
	_say(briefing())

func elapsed() -> float:
	return match_seconds - time_left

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


# ------------------------------------------------------------------ foes
func foe(kind: String, pos: Vector3, nm: String, tag := "", pts_key := "", model := "") -> Node:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.set("enemy_type", kind)
	if model != "":
		e.set_meta("model_path", model)
	e.set_meta("tier_health", float(_cfg("tier_health", 3.5)))
	e.set_meta("tier_damage", float(_cfg("tier_damage", 2.3)))
	e.name = nm
	e.add_to_group("t%d_foes" % tier())
	get_tree().current_scene.add_child(e)
	(e as Node3D).global_position = pos + Vector3.UP * 0.9
	var sharp := float(_cfg("foe_sight", 1.25))   # hard tiers see further and react sooner
	e.set("detection_range", float(e.get("detection_range")) * sharp)
	foes.append({"node": e, "kind": kind, "tag": tag, "pts": pts_key if pts_key != "" else kind, "counted": false})
	return e

func sniper(pos: Vector3, nm: String, tag := "", pts_key := "") -> Node:
	var e := foe("street_drone", pos, nm, tag, pts_key)
	e.set("detection_range", 60.0)
	e.set("attack_range", 55.0)
	e.set("patrol_radius", 1.5)
	BQTeamMarker.attach(e as Node3D, false, "sniper")
	return e

## PHONE-HANG GUARD (25 Dec, tools/ai/profile_tier.gd): waves kept stacking when nobody cleared them (T42 reached
## 162 live enemies, T40 145, T39 116 in a 7-minute run). A wave now only fills up to max_alive() live foes on
## this phone (config "max_foes", default 64; 44 when BQPerfGuard has cut quality). Boss guards always get 2.
const MAX_FOES := 64
const MAX_FOES_LOW := 44
var squads_trimmed := 0

func max_alive() -> int:
	var cap := int(_cfg("max_foes", MAX_FOES))
	var guard := get_node_or_null("/root/BQPerfGuard")
	if guard != null and "scale" in guard and float(guard.scale) < 0.6:
		cap = mini(cap, MAX_FOES_LOW)
	return cap

func squad(at: Vector3, n: int, nm: String, tag := "", elite_every := 3, pts_key := "") -> Array:
	var out := []
	var room := max_alive() - alive_tag("")
	var want := n
	n = clampi(room, 0, n)
	if tag == "boss_guard":
		n = maxi(n, mini(2, want))
	if n < want:
		squads_trimmed += 1
	for k in n:
		var a := TAU * float(k) / float(maxi(1, n))
		var spot := _free_spot(at + Vector3(cos(a), 0, sin(a)) * (3.0 + 0.4 * n), 6.0)
		var kind := "elite_guard" if k % elite_every == 0 else ("street_drone" if k % 2 == 1 else "city_guard")
		out.append(foe(kind, spot, "%s_%d" % [nm, k + 1], tag, pts_key))
	return out

func _alive(n) -> bool:
	return n != null and is_instance_valid(n) and n.get("defeated_state") != true

func alive_tag(tag: String) -> int:
	var c := 0
	for f in foes:
		if (tag == "" or f["tag"] == tag) and _alive(f["node"]):
			c += 1
	return c

func _add_points(pts: int) -> void:
	team_points[my_team()] = float(team_points.get(my_team(), 0)) + pts
	my_pending_pts += pts

func _count_kills() -> void:
	for f in foes:
		if f["counted"] or _alive(f["node"]):
			continue
		f["counted"] = true
		kills[f["pts"]] = int(kills.get(f["pts"], 0)) + 1
		_add_points(_pts(f["pts"]))
		_on_foe_down(f)
	for b in bosses:
		if b["counted"] or _alive(b["node"]):
			continue
		b["counted"] = true
		kills[b["pts"]] = int(kills.get(b["pts"], 0)) + 1
		_add_points(_pts(b["pts"]))
		_send("x_boss", {"boss": b["name"], "team": my_team()})
		_chime(2)
		_say("%s IS DOWN! +%d POINTS" % [b["name"], _pts(b["pts"])])
		_on_boss_down(b)

# ------------------------------------------------------------------ war bosses
func boss(nm: String, pos: Vector3, life: float, thresholds: Array, summon: int, pts_key: String) -> Dictionary:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.set("enemy_type", "boss")
	e.set_meta("tier_health", float(_cfg("tier_health", 3.5)))
	e.set_meta("tier_damage", float(_cfg("tier_damage", 2.3)) * 1.15)
	e.name = nm.replace(" ", "")
	e.add_to_group("boss")
	get_tree().current_scene.add_child(e)
	(e as Node3D).global_position = pos + Vector3.UP * 0.9
	e.set("patrol_radius", 6.0)
	e.set("detection_range", 40.0)
	e.set("max_health", int(round(int(e.get("max_health")) * life)))
	e.set("health", int(e.get("max_health")))
	_mark(e, Color(1.0, 0.15, 0.1), "☠")
	var b := {"node": e, "name": nm, "thresholds": thresholds, "done": 0, "skin_t": 0.0, "summon": summon, "pts": pts_key, "counted": false}
	bosses.append(b)
	return b

func boss_ratio(b: Dictionary) -> float:
	var n = b["node"]
	if not _alive(n):
		return 0.0
	return float(n.get("health")) / maxf(1.0, float(n.get("max_health")))

func _tick_bosses(delta: float) -> void:
	for b in bosses:
		if not _alive(b["node"]):
			continue
		var n: Node = b["node"]
		if float(b["skin_t"]) > 0.0:
			b["skin_t"] = float(b["skin_t"]) - delta
			if float(b["skin_t"]) <= 0.0:
				n.set_meta("tier_health", float(_cfg("tier_health", 3.5)))
				_say("%s'S IRON SKIN IS OFF — HIT HIM NOW!" % b["name"])
		var th: Array = b["thresholds"]
		if int(b["done"]) < th.size() and boss_ratio(b) <= float(th[int(b["done"])]):
			b["done"] = int(b["done"]) + 1
			boss_phase(b)

## A boss phase: roar, IRON SKIN (x skin_mult toughness for skin_seconds), a shock blast around him,
## and a reinforcement squad that grows with every phase.
func boss_phase(b: Dictionary) -> void:
	var n: Node3D = b["node"]
	var ph := int(b["done"])
	n.set_meta("tier_health", float(_cfg("tier_health", 3.5)) * float(_cfg("skin_mult", 3.0)))
	b["skin_t"] = float(_cfg("skin_seconds", 6.0))
	if player != null and player.global_position.distance_to(n.global_position) < 10.0 and player.has_method("take_damage"):
		player.take_damage(int(_cfg("boss_blast", 40)))
	_boom(n.global_position)
	squad(n.global_position, int(b["summon"]) + 2 * (ph - 1), "%s_Guard_P%d" % [String(b["name"]).replace(" ", ""), ph], "boss_guard", 2, "guard")
	_say("%s — PHASE %d! IRON SKIN AND %d MORE GUARDS!" % [b["name"], ph + 1, int(b["summon"]) + 2 * (ph - 1)])
	_on_boss_phase(b, ph)

# ------------------------------------------------------------------ channelled actions (plant / repair / reboot)
func _tick_channel(delta: float) -> void:
	if player == null or player.get("defeated_state") == true:
		channel_id = ""
		channel_t = 0.0
		return
	var hp := int(player.get("health")) if player.get("health") != null else -1
	var hurt := _last_hp >= 0 and hp >= 0 and hp < _last_hp
	_last_hp = hp
	var best := ""
	var secs := 0.0
	for s in _channel_spots():
		if player.global_position.distance_to(s[1]) < float(s[2]):
			best = String(s[0])
			secs = float(s[3])
			break
	if best != channel_id:
		channel_id = best
		channel_t = 0.0
		if best != "":
			_on_channel_start(best)
	if best == "":
		return
	if hurt:
		channel_t = 0.0
		_say("HIT! START AGAIN")
		return
	channel_t += delta
	if channel_t >= secs:
		var done := channel_id
		channel_id = ""
		channel_t = 0.0
		_on_channel_done(done)

func channel_progress() -> int:
	for s in _channel_spots():
		if String(s[0]) == channel_id:
			return int(100.0 * channel_t / maxf(0.1, float(s[3])))
	return 0

# ------------------------------------------------------------------ incoming shells (artillery / air strikes)
func shell_at(pos: Vector3, warn := 3.0) -> void:
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new(); tor.inner_radius = 3.6; tor.outer_radius = 4.0
	ring.mesh = tor
	ring.material_override = _mat(Color(1.0, 0.2, 0.1), 0.5, 0.0, 2.0)
	zone.add_child(ring)
	ring.global_position = _ground(pos, 3.0) + Vector3.UP * 0.1
	ring.scale = Vector3(1, 0.1, 1)
	shells.append({"pos": ring.global_position, "t": warn, "ring": ring})

func _tick_shells(delta: float) -> void:
	for s in shells.duplicate():
		s["t"] = float(s["t"]) - delta
		if float(s["t"]) > 0.0:
			continue
		shells.erase(s)
		(s["ring"] as Node).queue_free()
		_boom(s["pos"])
		if player != null and player.global_position.distance_to(s["pos"]) < 4.5 and player.has_method("take_damage"):
			player.take_damage(int(_cfg("shell_damage", 45)))

# ------------------------------------------------------------------ coin helicopter rental (vehicle = coins OK)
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
	var away := (start_spot - staging(-1)).normalized() if start_spot.distance_to(staging(-1)) > 1.0 else Vector3.RIGHT
	rented_heli = BQFlyableHeli.spawn(zone, _free_spot(start_spot + away * 12.0, 10.0), 0.0)
	rented_heli.name = "RentedHeli_Team%d" % (my_team() + 1)
	_mark(rented_heli, Color(0.35, 0.85, 1.0), "H")
	heli_rentals += 1
	if gs.has_method("save_profile"):
		gs.save_profile()
	_say("HELICOPTER RENTED — -%d BQ Coins." % price)
	return {"ok": true, "reason": "", "heli": rented_heli}

# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if state != "fight":
		return
	_count_kills()
	_tick_bosses(delta)
	_tick_channel(delta)
	_tick_shells(delta)
	_tick(delta)
	_pts_t -= delta
	if _pts_t <= 0.0 and my_pending_pts != 0:
		_pts_t = PTS_SEND_INTERVAL
		_send("x_pts", {"team": my_team(), "pts": my_pending_pts})
		my_pending_pts = 0
	time_left -= delta
	_update_ui()
	if time_left <= 0.0:
		_finish()

# ------------------------------------------------------------------ online
func _on_event(kind: String, d: Dictionary) -> void:
	if online != null and String(d.get("id", "")) == BQStr.of(online.get("player_id")):
		return
	var tm := int(d.get("team", -1))
	match kind:
		"x_pts":
			if tm >= 0:
				team_points[tm] = float(team_points.get(tm, 0)) + int(d.get("pts", 0))
		"x_boss":
			_say("TEAM %d BROUGHT DOWN %s." % [tm + 1, String(d.get("boss", "THE BOSS"))])
		_:
			_on_tier_event(kind, d)

func _send(kind: String, payload: Dictionary) -> void:
	if online != null and online.has_method("t50_send") and online.get("in_room") == true:
		online.t50_send(kind, payload)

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
	_on_finish()
	state = "done"
	finish_place = place_of(my_team())
	var gs := get_node_or_null("/root/BQGameState")
	var scored := float(team_points.get(my_team(), 0)) > 0.0
	var result := BQLadder.result_for(tier(), finish_place, teams_present(), scored, true)
	ladder_result = BQLadder.apply(gs, tier(), result)
	promoted = String(ladder_result["result"]) == "promoted"
	if gs != null and gs.has_method("add_stat"):
		for k in kills:
			gs.add_stat("t%d_kills_%s" % [tier(), k], int(kills[k]))
	_say("%s OVER — TEAM %d: %d POINTS.  %s" % [title(), my_team() + 1, int(team_points.get(my_team(), 0)), BQLadder.describe(tier(), finish_place, ladder_result)])
	BQTierResults.for_tier(self, tier(), title(), _outcome(), promoted or finish_place == 1, ladder_result, _result_rows())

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
	objective_label.add_theme_color_override("font_color", hud_color())
	objective_label.add_theme_color_override("font_outline_color", Color.BLACK)
	objective_label.add_theme_constant_override("outline_size", 4)
	ui.add_child(objective_label)
	rent_button = Button.new()
	rent_button.name = "RentHeliButton"
	rent_button.position = Vector2(16, 260)
	rent_button.custom_minimum_size = Vector2(300, 48)
	rent_button.add_theme_font_size_override("font_size", 16)
	rent_button.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	rent_button.pressed.connect(func(): rent_heli())
	ui.add_child(rent_button)

func _update_ui() -> void:
	if rent_button != null and player != null:
		rent_button.visible = player.global_position.distance_to(start_spot) < 35.0 and can_rent_heli() == ""
		rent_button.text = "🚁 RENT HELICOPTER  •  ◎ %d BQ COINS" % heli_rent_price()
	if objective_label == null:
		return
	var goal := _goal_text()
	if channel_id != "":
		goal = "%s… %d%%  (don't get hit)" % [channel_id.to_upper(), channel_progress()]
	objective_label.text = "%s  •  TEAM %d  •  %d:%02d\nYOUR TEAM %d pts  •  PLACE #%d\n%s\n%s" % [title(), my_team() + 1, int(maxf(0.0, time_left)) / 60, int(maxf(0.0, time_left)) % 60, int(team_points.get(my_team(), 0)), place_of(my_team()), _status_text(), goal]

func _say(text: String) -> void:
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		gs.notification_requested.emit("TIER %d" % tier(), text)
	print("[T%d] " % tier(), text)
