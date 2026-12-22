extends Node
class_name BQTier49Mission
## TIER 49 LIVE MISSION — "TAKE DOWN THE COMMANDER" (owner brief 21 Dec 2026; seats: scripts/live_tier49.gd).
##  • General Kade, THE COMMANDER, has seized Landly harbour. He holds the CONTAINER FORT (built here, on
##    the container yard by the cranes): sandbag walls, two watchtowers with searchlights, a command post
##    with his flag. His SP — Special Protection unit — guards it: rifle soldiers on the ground, snipers on
##    the container stacks. Fallen SP are replaced after a while (an arena holds 60 heroes).
##  • All 15 teams of the arena race for the same kill. Rival teams can hurt each other (BQTeams: t50_team
##    meta = your team number), so teams fight their way in.
##  • The Commander's life is SHARED by the whole arena: every phone sends the damage it deals ("c_hit"),
##    everyone applies the others' hits. The team that lands the final blow sends "c_down" = WIN.
##    Places 2-3 go to the teams that dealt the most damage. The top places are PROMOTED TO TIER 48.
##  • Numbers come from the live config "tier49" block — the live server page can change them.
## Also runs offline as TIER 49 PRACTICE (no online seat): same fort, you are team 1.

const FORT := Vector3(-128.0, 0.0, -330.0)    # old spot: harbour container yard (used if the base can't be built)
const FORT_RADIUS := 34.0
## Plan item 4: the fight now happens in the new KADE MILITARY BASE south of the city (tier49_district.gd),
## 300 x 214 m of extra room. The Container Fort stands on its parade ground.
var use_base := true
var base: BQTier49District
var fort_centre := FORT
const COMMANDER_MODEL_TYPE := "boss"
const HIT_SEND_INTERVAL := 0.5

var player: Node3D
var online: Node
var seat := {}
var state := "fight"            # fight | won | lost
var commander: Node
var sp: Array = []              # [{node, kind, spot, dead_t}]
var fort: Node3D
var team_damage := {}           # team -> % of the Commander's life dealt
var my_pending := 0.0           # % dealt by this phone not yet sent
var _send_t := 0.0
var _last_hp := -1
var _remote_applying := false
var winner_team := -1
var finish_place := 0
var promoted_to_tier48 := false
## Ladder (scripts/bq_ladder.gd): 4 up / 7 stay / 3 down. Time limit from tier49.match_minutes.
var time_left := 900.0
var ladder_result := {}
## HARD MODE (owner 22 Dec "make Tier 49 harder, many many men"): reinforcement waves through the base gate,
## the Commander calls his guard when hurt (40 % and 15 %), far SP sleep on phones.
var waves := 0
var _wave_t := 0.0
var enraged := 0
var _sleep_t := 0.0
var ui: CanvasLayer
var objective_label: Label
var hp_bar: ProgressBar

func _cfg(key: String, fallback):
	var c := get_node_or_null("/root/BQLiveConfig")
	return c.tier49_value(key, fallback) if c != null and c.has_method("tier49_value") else fallback

func my_team() -> int:
	return int(seat.get("team", 0))

func setup(p: Node3D, o: Node) -> void:
	player = p
	online = o
	if o != null and "tier50_seat" in o:
		seat = o.tier50_seat.duplicate()
	if seat.is_empty():
		seat = BQTier49.seat(1, 0)
	player.set_meta("t50_team", my_team())   # rival teams can hurt you, your team can't
	if use_base:
		base = BQTier49District.new()
		base.build_base(get_tree().current_scene)
		fort_centre = BQTier49District.CENTRE
		# teams gather outside the base gate, inside the city, then race in
		if online != null and not seat.is_empty():
			player.global_position = base.staging_spot(my_team()) + Vector3.UP * 0.5
	if o != null and o.has_signal("tier50_event"):
		o.tier50_event.connect(_on_event)
	time_left = float(_cfg("match_minutes", 15)) * 60.0
	build_fort()
	_spawn_commander()
	_spawn_sp()
	_wave_t = float(_cfg("wave_first_seconds", 60))
	if DisplayServer.get_name() != "headless":
		_build_ui()
	_say(BQTier49.briefing(seat))

# ------------------------------------------------------------------ the fort
func _ground(at: Vector3, from_h := 40.0) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * from_h, at + Vector3.DOWN * 30.0)
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(q)
	return hit["position"] if not hit.is_empty() else Vector3(at.x, 0.0, at.z)

## A free 5 x 5 m patch on the ground near `near` (nothing standing there).
func _free_spot(near: Vector3, max_r := 30.0) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(5, 2.5, 5)
	for r in [0.0, 8.0, 14.0, 20.0, 26.0, max_r]:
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

func _mat(c: Color, rough := 0.85, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	return m

func _block(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, solid := true, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		body.add_child(cs)
		mi.add_child(body)
	parent.add_child(mi)
	mi.global_position = pos
	mi.rotation.y = rot_y
	return mi

func build_fort() -> void:
	var scene := get_tree().current_scene
	fort = Node3D.new()
	fort.name = "CommanderFort"
	scene.add_child(fort)
	var sand := _mat(Color(0.62, 0.55, 0.4), 0.95)
	var steel := _mat(Color(0.22, 0.24, 0.22), 0.5, 0.6)
	var olive := _mat(Color(0.28, 0.32, 0.2), 0.8)
	# sandbag walls on free ground around the yard (cover for the teams breaking in)
	for k in 16:
		var a := TAU * float(k) / 16.0
		var p := fort_centre + Vector3(cos(a), 0, sin(a)) * FORT_RADIUS
		var g := _free_spot(p, 6.0)
		if g.distance_to(Vector3(p.x, g.y, p.z)) < 7.0:
			_block(fort, g + Vector3.UP * 0.5, Vector3(4.0, 1.0, 0.9), sand, true, -a + PI * 0.5)
	# two watchtowers with searchlights
	for side in [-1.0, 1.0]:
		var tb := _free_spot(fort_centre + Vector3(side * 24.0, 0, -18.0), 12.0)
		for lx in [-1.4, 1.4]:
			for lz in [-1.4, 1.4]:
				_block(fort, tb + Vector3(lx, 3.5, lz), Vector3(0.25, 7.0, 0.25), steel, true)
		_block(fort, tb + Vector3(0, 7.1, 0), Vector3(3.6, 0.25, 3.6), olive, true)
		_block(fort, tb + Vector3(0, 7.8, 1.75), Vector3(3.6, 1.1, 0.12), olive, true)
		var light := SpotLight3D.new()
		light.light_color = Color(1.0, 0.95, 0.8)
		light.light_energy = 6.0
		light.spot_range = 45.0
		light.spot_angle = 18.0
		fort.add_child(light)
		light.global_position = tb + Vector3(0, 8.2, 0)
		light.rotation = Vector3(-0.5, side * 0.6, 0)
		var tw := light.create_tween().set_loops()
		tw.tween_property(light, "rotation:y", side * 0.6 + 1.2, 4.0)
		tw.tween_property(light, "rotation:y", side * 0.6 - 1.2, 4.0)
	# command post: bunker, radio mast, the Commander's red flag
	var post := _free_spot(fort_centre + Vector3(12.0, 0, 0), 20.0)
	set_meta("command_post", post)
	_block(fort, post + Vector3(0, 1.4, -3.2), Vector3(7.0, 2.8, 0.4), olive, true)
	_block(fort, post + Vector3(-3.3, 1.4, -1.5), Vector3(0.4, 2.8, 3.6), olive, true)
	_block(fort, post + Vector3(3.3, 1.4, -1.5), Vector3(0.4, 2.8, 3.6), olive, true)
	_block(fort, post + Vector3(0, 2.95, -1.5), Vector3(7.2, 0.3, 4.0), steel, true)
	_block(fort, post + Vector3(2.6, 6.0, -2.8), Vector3(0.12, 9.0, 0.12), steel, false)
	_block(fort, post + Vector3(2.6, 9.6, -2.1), Vector3(0.05, 1.0, 1.5), _mat(Color(0.75, 0.08, 0.06), 0.9), false)
	var red := OmniLight3D.new()
	red.light_color = Color(1, 0.15, 0.1)
	red.omni_range = 4.0
	red.light_energy = 1.5
	fort.add_child(red)
	red.global_position = post + Vector3(2.6, 10.6, -2.8)

# ------------------------------------------------------------------ the Commander + SP
func _enemy(kind: String, pos: Vector3, nm: String) -> Node:
	var e := (load("res://scenes/enemy_prototype.tscn") as PackedScene).instantiate()
	e.set("enemy_type", kind)
	e.set_meta("tier_health", float(_cfg("enemy_health", 2.2)))
	e.set_meta("tier_damage", float(_cfg("enemy_damage", 1.6)))
	e.name = nm
	e.add_to_group("t49_enemies")
	get_tree().current_scene.add_child(e)
	(e as Node3D).global_position = pos + Vector3.UP * 0.9
	return e

func _spawn_commander() -> void:
	var post: Vector3 = get_meta("command_post", fort_centre)
	commander = _enemy(COMMANDER_MODEL_TYPE, post + Vector3(0, 0, -1.0), "TheCommander")
	commander.add_to_group("boss")
	commander.set("patrol_radius", 6.0)
	var mult := float(_cfg("commander_life", 6.0))
	commander.set("max_health", int(round(int(commander.get("max_health")) * mult)))
	commander.set("health", int(commander.get("max_health")))
	_last_hp = int(commander.get("health"))

func _spawn_sp() -> void:
	var n := int(_cfg("sp_soldiers", 10))
	var post: Vector3 = get_meta("command_post", fort_centre)
	for i in n:
		var a := TAU * float(i) / float(maxi(1, n))
		var spot := _free_spot(post + Vector3(cos(a) * 9.0, 0, sin(a) * 9.0), 8.0)
		sp.append({"node": _enemy("elite_guard", spot, "SP_Soldier_%d" % (i + 1)), "kind": "elite_guard", "spot": spot, "dead_t": 0.0})
	# snipers on top of the container stacks
	var snipers := int(_cfg("sp_snipers", 2))
	var perches: Array[Vector3] = base.sniper_perches() if base != null else []
	for i in snipers:
		var top := _ground(fort_centre + Vector3(-8.0 + 16.0 * i, 0, -10.0 + 20.0 * i), 30.0)
		if perches.size() > 0:
			top = perches[(i * 2 + 1) % perches.size()]   # guard-tower platforms overlooking the gate
		var e := _enemy("street_drone", top, "SP_Sniper_%d" % (i + 1))
		e.set("detection_range", 45.0)
		e.set("attack_range", 40.0)
		sp.append({"node": e, "kind": "street_drone", "spot": top, "dead_t": 0.0})

func sp_alive() -> int:
	var n := 0
	for s in sp:
		if is_instance_valid(s["node"]) and s["node"].get("defeated_state") != true:
			n += 1
	return n

func commander_hp_pct() -> float:
	if not is_instance_valid(commander):
		return 0.0
	return 100.0 * float(commander.get("health")) / maxf(1.0, float(commander.get("max_health")))

# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if state != "fight":
		return
	_track_my_damage()
	_send_t -= delta
	if _send_t <= 0.0 and my_pending > 0.0:
		_send_t = HIT_SEND_INTERVAL
		_send("c_hit", {"team": my_team(), "pct": my_pending})
		my_pending = 0.0
	_respawn_sp(delta)
	_hard_mode(delta)
	time_left -= delta
	if time_left <= 0.0 and winner_team < 0:
		_on_time_up()
		return
	_update_ui()
	if is_instance_valid(commander) and commander.get("defeated_state") == true and winner_team < 0:
		_on_commander_down(my_team(), true)

func _hard_mode(delta: float) -> void:
	_wave_t -= delta
	if _wave_t <= 0.0:
		_wave_t = float(_cfg("wave_seconds", 75))
		if sp.size() < int(_cfg("sp_max", 60)):
			spawn_wave()
	var pct := commander_hp_pct()
	if enraged == 0 and pct <= 40.0 and pct > 0.0:
		enrage(1)
	elif enraged == 1 and pct <= 15.0 and pct > 0.0:
		enrage(2)
	_sleep_t -= delta
	if _sleep_t <= 0.0 and player != null and is_instance_valid(player):
		_sleep_t = 0.5
		for s in sp:
			var n = s["node"]
			if is_instance_valid(n):
				var near: bool = (n as Node3D).global_position.distance_to(player.global_position) < 100.0
				n.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
				(n as Node3D).visible = near

## A truck of SP reinforcements arrives through the base gate (north wall) and heads for the fort.
func spawn_wave() -> void:
	waves += 1
	var gate := Vector3(fort_centre.x, 0.0, (BQTier49District.Z_NORTH - 14.0) if use_base else fort_centre.z + 30.0)
	for k in int(_cfg("wave_size", 6)):
		var kind := "elite_guard" if k % 3 != 2 else "city_guard"
		var spot := _free_spot(gate + Vector3(-6.0 + 2.4 * k, 0, -4.0), 10.0)
		var e := _enemy(kind, spot, "SP_Wave%d_%d" % [waves, k + 1])
		e.set("detection_range", 50.0)
		sp.append({"node": e, "kind": kind, "spot": spot, "dead_t": 0.0})
	_say("⚠ SP REINFORCEMENTS #%d THROUGH THE GATE — %d SOLDIERS" % [waves, int(_cfg("wave_size", 6))])

## The Commander is hurt: he calls his personal guard and hits harder.
func enrage(level: int) -> void:
	enraged = level
	if not is_instance_valid(commander):
		return
	var post := (commander as Node3D).global_position
	for k in int(_cfg("enrage_guards", 6)):
		var a := TAU * float(k) / 6.0
		var spot := _free_spot(post + Vector3(cos(a) * 5.0, 0, sin(a) * 5.0), 6.0)
		var e := _enemy("elite_guard", spot, "Commander_Guard%d_%d" % [level, k + 1])
		e.set("detection_range", 45.0)
		sp.append({"node": e, "kind": "elite_guard", "spot": spot, "dead_t": 0.0})
	commander.set("damage", int(round(int(commander.get("damage")) * float(_cfg("enrage_damage_mult", 1.4)))))
	_say("☠ THE COMMANDER IS FURIOUS — HIS PERSONAL GUARD IS OUT!" if level == 1 else "☠ LAST STAND — KADE CALLS EVERY MAN HE HAS!")

## The Commander's health went down this frame and it was not a remote hit = my hero / guards / agents.
func _track_my_damage() -> void:
	if not is_instance_valid(commander):
		return
	var hp := int(commander.get("health"))
	if _last_hp >= 0 and hp < _last_hp and not _remote_applying:
		var pct := 100.0 * float(_last_hp - hp) / maxf(1.0, float(commander.get("max_health")))
		my_pending += pct
		team_damage[my_team()] = float(team_damage.get(my_team(), 0.0)) + pct
	_last_hp = hp

func _respawn_sp(delta: float) -> void:
	var wait := float(_cfg("sp_respawn_seconds", 45))
	for i in sp.size():
		var s: Dictionary = sp[i]
		var dead: bool = not is_instance_valid(s["node"]) or s["node"].get("defeated_state") == true
		if not dead:
			s["dead_t"] = 0.0
			continue
		s["dead_t"] = float(s["dead_t"]) + delta
		if float(s["dead_t"]) >= wait:
			if is_instance_valid(s["node"]):
				s["node"].queue_free()
			s["node"] = _enemy(String(s["kind"]), s["spot"], "SP_Reinforcement_%d" % (i + 1))
			s["dead_t"] = 0.0

func apply_remote_hit(team: int, pct: float) -> void:
	team_damage[team] = float(team_damage.get(team, 0.0)) + pct
	if not is_instance_valid(commander) or commander.get("defeated_state") == true:
		return
	var amount := int(round(pct / 100.0 * float(commander.get("max_health"))))
	var hp := maxi(1, int(commander.get("health")) - amount)   # the final blow is always landed on a phone
	commander.set("health", hp)
	_last_hp = hp

func _on_event(kind: String, d: Dictionary) -> void:
	if online != null and String(d.get("id", "")) == BQStr.of(online.get("player_id")):
		return
	match kind:
		"c_hit":
			apply_remote_hit(int(d.get("team", -1)), float(d.get("pct", 0.0)))
		"c_down":
			_on_commander_down(int(d.get("team", -1)), false)

func _on_commander_down(team: int, mine: bool) -> void:
	if winner_team >= 0:
		return
	winner_team = team
	if mine:
		_send("c_down", {"team": team})
	elif is_instance_valid(commander) and commander.get("defeated_state") != true:
		_remote_applying = true
		commander.set("health", 1)
		commander.take_damage(999999)
		_remote_applying = false
	finish_place = place_of(my_team())
	_reward()

## TIME UP and nobody took him down: places by damage only, nobody is promoted, the bottom still relegate.
func _on_time_up() -> void:
	if state != "fight":
		return
	finish_place = place_of(my_team())
	_reward(false)

## How many teams really fought (dealt damage or won). An arena that is not full relegates fewer teams.
func teams_present() -> int:
	var seen := {}
	for t in team_damage:
		seen[int(t)] = true
	if winner_team >= 0:
		seen[winner_team] = true
	seen[my_team()] = true
	return maxi(seen.size(), 1)

## 1 = the team that took him down; then by damage dealt (time up: everyone by damage).
func place_of(team: int) -> int:
	if winner_team >= 0 and team == winner_team:
		return 1
	var first := 2 if winner_team >= 0 else 1
	var ranked := []
	for t in team_damage:
		if int(t) != winner_team:
			ranked.append([float(team_damage[t]), int(t)])
	ranked.sort_custom(func(a, b): return a[0] > b[0])
	for i in ranked.size():
		if int(ranked[i][1]) == team:
			return i + first
	return ranked.size() + first

func _reward(objective_done := true) -> void:
	var gs := get_node_or_null("/root/BQGameState")
	state = "won" if finish_place == 1 and objective_done else "lost"
	var scored := float(team_damage.get(my_team(), 0.0)) > 0.0 or my_team() == winner_team
	var result := BQLadder.result_for(49, finish_place, teams_present(), scored, objective_done)
	ladder_result = BQLadder.apply(gs, 49, result)
	promoted_to_tier48 = String(ladder_result["result"]) == "promoted"
	var who := ""
	if not objective_done:
		who = "TIME UP — THE COMMANDER ESCAPED."
	elif finish_place == 1:
		who = "YOUR TEAM TOOK HIM DOWN!"
	else:
		who = "TEAM %d TOOK THE COMMANDER DOWN." % (winner_team + 1)
	_say("%s  %s" % [who, BQLadder.describe(49, finish_place, ladder_result)])
	BQTierResults.for_tier(self, 49, "TAKE DOWN THE COMMANDER", who, state == "won", ladder_result,
		[["SP waves", waves], ["Commander life left", "%d%%" % int(commander_hp_pct())]])

func _send(kind: String, payload: Dictionary) -> void:
	if online != null and online.has_method("t50_send") and online.get("in_room") == true:
		online.t50_send(kind, payload)

# ------------------------------------------------------------------ HUD
func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 40
	add_child(ui)
	var box := VBoxContainer.new()
	box.position = Vector2(16, 120)
	box.custom_minimum_size = Vector2(300, 0)
	ui.add_child(box)
	objective_label = Label.new()
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	objective_label.add_theme_font_size_override("font_size", 14)
	objective_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	objective_label.add_theme_color_override("font_outline_color", Color.BLACK)
	objective_label.add_theme_constant_override("outline_size", 4)
	box.add_child(objective_label)
	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(300, 14)
	hp_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.12, 0.1)
	fill.set_corner_radius_all(7)
	hp_bar.add_theme_stylebox_override("fill", fill)
	box.add_child(hp_bar)

func _update_ui() -> void:
	if objective_label == null:
		return
	var d := player.global_position.distance_to(get_meta("command_post", fort_centre)) if player != null else 0.0
	objective_label.text = "★ TIER 49 — TAKE DOWN THE COMMANDER  •  TEAM %d  •  %d:%02d\nCommander %d%%  •  SP guards %d  •  fort %d m  •  TOP 4 GO UP, BOTTOM 3 GO DOWN" % [my_team() + 1, int(time_left) / 60, int(time_left) % 60, int(commander_hp_pct()), sp_alive(), int(d)]
	hp_bar.value = commander_hp_pct()

func _say(text: String) -> void:
	var gs := get_node_or_null("/root/BQGameState")
	if gs != null:
		gs.notification_requested.emit("TIER 49", text)
	print("[T49] ", text)
