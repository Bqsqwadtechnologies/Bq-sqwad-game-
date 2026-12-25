extends BQTierMission
class_name BQTier36Mission
## TIER 36 LIVE — "JUDGMENT NIGHT" (owner brief 24 Dec 2026: every tier stronger, more diverse, addictive).
## STORY: the Mirror Sqwad is shattered and the Syndicate has run out of tricks — so it throws ALL of them at once.
## Judgment Night: a city-wide purge led by THE HIGH JUDGE. Nobody knows what the next two minutes bring.
##  THE NIGHT'S EVENTS — one every 2 min (first at 1:00), in an order fixed by the arena code so every phone in the
##  arena gets the same night:
##    BLACKOUT (all maps dark 60 s)  •  CASH DROP (a crate somewhere: hold 4 s, +250, first team only, told to all)
##    PLAGUE (2 growing poison clouds near you)  •  DROP-PODS (2 trooper pods on you)  •  MIRROR (a chrome clone
##    mini-boss next to you, +400)  •  OLD BOSS (Rook, Silt, Venn, then the Vulture Queen return — weaker, +600).
##  BOUNTY: the team in first place wears it — HUNTERS (6+) come for it every 75 s. Every other team gets +25 %
##    points on each kill.
##  THE HIGH JUDGE: minute 9. x9.8, 4 phases; each phase passes a SENTENCE = fires the next night event at once.
##  THE PURGE: if the Judge stands at minute 13, every team -12 %.
## Points: purger 26, hunter 34, sniper 40, guard 30, trooper 26, cash 250, mirror 400, oldboss 600, judge 2000.
## Top 4 promoted (Tier 35 when it ships), bottom 3 -> Tier 37.

const EVENTS := ["blackout", "cash", "plague", "pods", "mirror", "oldboss"]
const CASH_SPOTS := [Vector3(153, 0, 40), Vector3(-40, 0, 153), Vector3(-153, 0, -40), Vector3(40, 0, -153)]
const OLD_BOSSES := ["ROOK THE ROAD KING", "CAPTAIN MARA SILT", "DR. VENN", "THE VULTURE QUEEN"]
const JUDGE_AT := Vector3(0.0, 0.0, 157.0)
const POINTS := {"purger": 26, "hunter": 34, "sniper": 40, "guard": 30, "trooper": 26, "cash": 250, "mirror": 400, "oldboss": 600, "judge": 2000}

var night: Array = []             # event order for this arena
var event_i := 0
var event_t := 60.0
var last_event := ""
var blackout_t := 0.0
var cash: Dictionary = {}         # {n, pos, node} while a crate is out
var cash_n := 0
var clouds: Array = []            # [{pos, r, node}]
var poison_acc := 0.0
var old_i := 0
var hunt_t := 75.0
var judge: Dictionary = {}
var judge_state := "waiting"      # waiting | out | dead
var purged := false

func tier() -> int: return 36
func title() -> String: return "JUDGMENT NIGHT"
func points_table() -> Dictionary: return POINTS
func seat_default() -> Dictionary: return BQTier36.seat(1, 0)
func briefing() -> String: return BQTier36.briefing(seat)
func hud_color() -> Color: return Color(1.0, 0.35, 0.55)

func staging(team: int) -> Vector3:
	if team < 0:
		return Vector3(0, 0, -157)
	return Vector3(-130.0 + 18.0 * float(team % 15), 0.0, 157.0 if team % 2 == 0 else -157.0)

## The night's running order: the six events shuffled by the arena code, then repeated.
static func night_plan(code: String, count := 12) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("judgment:" + code)
	var out: Array = []
	while out.size() < count:
		var deck: Array = EVENTS.duplicate()
		for k in range(deck.size() - 1, 0, -1):
			var j := rng.randi_range(0, k)
			var tmp = deck[k]; deck[k] = deck[j]; deck[j] = tmp
		out.append_array(deck)
	return out.slice(0, count)

func _build() -> void:
	night = night_plan(String(seat.get("code", "T36-1")))
	for k in int(_cfg("purge_squads", 4)):
		var a := TAU * float(k) / 4.0 + 0.4
		squad(_ground(Vector3(cos(a) * 153.0, 0.0, sin(a) * 153.0), 30.0), int(_cfg("purge_size", 7)), "Purgers_%d" % (k + 1), "purger", 3, "purger")
	for k in int(_cfg("rooftop_snipers", 10)):
		var a := TAU * float(k) / 10.0
		sniper(_ground(Vector3(cos(a) * 120.0, 0.0, sin(a) * 120.0), 90.0), "PurgeSniper_%d" % (k + 1), "sniper", "sniper")

func leader() -> int:
	var best := -1
	var bp := -1.0
	for t in team_points.keys():
		if float(team_points[t]) > bp:
			bp = float(team_points[t])
			best = int(t)
	return best

func i_have_bounty() -> bool:
	return leader() == my_team() and float(team_points.get(my_team(), 0)) > 0.0

## Bounty bonus: teams chasing the leader score +25 % per kill.
func _on_foe_down(f: Dictionary) -> void:
	if not i_have_bounty():
		var extra := int(round(_pts(f["pts"]) * float(_cfg("bounty_bonus", 0.25))))
		if extra > 0:
			_add_points(extra)

func _tick(delta: float) -> void:
	event_t -= delta
	if event_t <= 0.0:
		event_t = float(_cfg("event_seconds", 120))
		fire_event()
	if blackout_t > 0.0:
		blackout_t -= delta
		if blackout_t <= 0.0:
			_set_maps(true)
			_say("THE LIGHTS ARE BACK — MAPS ONLINE.")
	var rmax := float(_cfg("cloud_max_r", 22.0))
	for c in clouds:
		c["r"] = minf(rmax, float(c["r"]) + float(_cfg("cloud_grow", 0.4)) * delta)
		(c["node"] as Node3D).scale = Vector3(float(c["r"]), 1.0, float(c["r"]))
	if player != null and in_poison(player.global_position):
		poison_acc += float(_cfg("poison_dps", 16.0)) * delta
		if poison_acc >= 1.0 and player.has_method("take_damage"):
			player.take_damage(int(poison_acc))
			poison_acc -= float(int(poison_acc))
	hunt_t -= delta
	if hunt_t <= 0.0:
		hunt_t = float(_cfg("hunt_seconds", 75))
		if i_have_bounty() and player != null:
			var n := mini(6 + int(elapsed() / 150.0), int(_cfg("hunt_cap", 12)))
			squad(player.global_position + Vector3(18, 0, 0), n, "Hunters_%d" % int(elapsed()), "hunter", 2, "hunter")
			_say("YOU WEAR THE BOUNTY — %d HUNTERS ARE COMING FOR YOU!" % n)
	if judge_state == "waiting" and elapsed() >= float(_cfg("judge_seconds", 540)):
		release_judge()
	if not purged and elapsed() >= float(_cfg("purge_seconds", 780)):
		purge()

func fire_event() -> void:
	if night.is_empty():
		return
	var ev: String = night[event_i % night.size()]
	event_i += 1
	last_event = ev
	match ev:
		"blackout":
			blackout_t = float(_cfg("blackout_seconds", 60.0))
			_set_maps(false)
			_say("JUDGMENT: BLACKOUT! ALL MAPS DARK FOR %d s." % int(blackout_t))
		"cash":
			spawn_cash()
		"plague":
			if player != null:
				add_cloud(player.global_position + Vector3(12, 0, 0))
				add_cloud(player.global_position + Vector3(-12, 0, 6))
			_say("JUDGMENT: PLAGUE! POISON CLOUDS ARE GROWING AROUND YOU.")
		"pods":
			if player != null:
				for k in 2:
					var at := player.global_position + Vector3(10.0 - 20.0 * k, 0, 8)
					shell_at(at, 2.5)
					squad(_ground(at, 30.0), mini(5 + event_i / 3, 9), "NightPod_%d_%d" % [event_i, k], "trooper", 3, "trooper")
			_say("JUDGMENT: DROP-PODS ON YOUR POSITION!")
		"mirror":
			if player != null:
				var b := boss("NIGHT MIRROR", _ground(player.global_position + Vector3(0, 0, 14), 20.0), float(_cfg("mirror_life", 2.8)), [], 0, "mirror")
				var m := _mat(Color(0.78, 0.82, 0.95), 0.08, 1.0, 0.25)
				for c in (b["node"] as Node).find_children("*", "MeshInstance3D", true, false):
					(c as MeshInstance3D).material_overlay = m
			_say("JUDGMENT: A MIRROR CLONE STEPS OUT OF THE DARK!")
		"oldboss":
			var nm: String = OLD_BOSSES[old_i % OLD_BOSSES.size()]
			old_i += 1
			var at := (player.global_position + Vector3(0, 0, -20)) if player != null else JUDGE_AT
			boss(nm + " (RETURNED)", _ground(at, 20.0), float(_cfg("oldboss_life", 4.2)), [0.5], 4, "oldboss")
			_say("JUDGMENT: %s IS BACK FROM THE GRAVE!" % nm)

func spawn_cash() -> void:
	if not cash.is_empty():
		(cash["node"] as Node).queue_free()
	var at := _ground(CASH_SPOTS[cash_n % CASH_SPOTS.size()], 30.0)
	var root := Node3D.new()
	root.name = "CashDrop_%d" % (cash_n + 1)
	zone.add_child(root)
	_box(root, at + Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 1.2), _mat(Color(0.2, 0.55, 0.2), 0.5, 0.2, 0.5), false)
	_sign(root, at + Vector3.UP * 3.2, "💰 CASH DROP — HOLD 4 s (FIRST TEAM ONLY)", Color(0.6, 1.0, 0.5), 60)
	_mark(root, Color(0.4, 1.0, 0.4), "💰")
	cash = {"n": cash_n, "pos": at, "node": root}
	cash_n += 1
	_say("JUDGMENT: CASH DROP! FIRST TEAM TO HOLD IT 4 s TAKES +%d." % _pts("cash"))

func _take_cash(team: int) -> void:
	if cash.is_empty():
		return
	(cash["node"] as Node).queue_free()
	cash = {}
	if team != my_team():
		team_points[team] = float(team_points.get(team, 0)) + _pts("cash")
		_say("TEAM %d GRABBED THE CASH DROP." % (team + 1))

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
	var r := float(_cfg("cloud_start_r", 6.0))
	mi.scale = Vector3(r, 1, r)
	clouds.append({"pos": Vector3(at.x, 0, at.z), "r": r, "node": mi})

func in_poison(p: Vector3) -> bool:
	for c in clouds:
		if Vector2(p.x - c["pos"].x, p.z - c["pos"].z).length() < float(c["r"]):
			return true
	return false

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

func release_judge() -> void:
	if judge_state != "waiting":
		return
	judge_state = "out"
	judge = boss("THE HIGH JUDGE", _ground(JUDGE_AT, 30.0), float(_cfg("judge_life", 9.8)), [0.75, 0.5, 0.25], int(_cfg("boss_summon", 7)), "judge")
	_say("THE HIGH JUDGE HAS TAKEN THE FIELD — EVERY WOUND PASSES A NEW SENTENCE!")

func _on_boss_phase(b: Dictionary, _phase: int) -> void:
	if b == judge:
		_say("THE JUDGE PASSES SENTENCE!")
		fire_event()

func _on_boss_down(b: Dictionary) -> void:
	if b == judge:
		judge_state = "dead"
		_say("THE HIGH JUDGE HAS FALLEN — JUDGMENT NIGHT IS OVER!")

func purge() -> void:
	purged = true
	if judge_state != "out":
		_say("THE JUDGE IS GONE — THERE IS NO PURGE.")
		return
	var cut := float(_cfg("purge_cut", 0.12))
	for t in team_points.keys():
		team_points[t] = float(team_points[t]) * (1.0 - cut)
	_say("THE PURGE! THE JUDGE STILL STANDS — EVERY TEAM -%d%%." % int(cut * 100.0))

func _on_finish() -> void:
	_set_maps(true)

func _exit_tree() -> void:
	_set_maps(true)

func _channel_spots() -> Array:
	if cash.is_empty():
		return []
	return [["take cash %d" % int(cash["n"]), cash["pos"], 3.0, float(_cfg("cash_seconds", 4.0))]]

func _on_channel_done(id: String) -> void:
	var n := int(id.get_slice(" ", 2))
	if cash.is_empty() or int(cash["n"]) != n:
		return
	(cash["node"] as Node).queue_free()
	cash = {}
	_add_points(_pts("cash"))
	_send("j_cash", {"n": n, "team": my_team()})
	_chime(2)
	_say("CASH DROP TAKEN! +%d" % _pts("cash"))

func _on_tier_event(kind: String, d: Dictionary) -> void:
	if kind == "j_cash" and not cash.is_empty() and int(d.get("n", -1)) == int(cash["n"]):
		_take_cash(int(d.get("team", 0)))
		if channel_id.begins_with("take cash"):
			channel_id = ""
			channel_t = 0.0

func _outcome() -> String:
	return ("JUDGE FALLEN — PLACE %d" % finish_place) if judge_state == "dead" else ("THE PURGE WON — PLACE %d" % finish_place)

func _status_text() -> String:
	var nxt := String(night[event_i % night.size()]).to_upper() if not night.is_empty() else "?"
	var j := "JUDGE AT 9:00"
	if judge_state == "out":
		j = "JUDGE %d%%" % int(100.0 * boss_ratio(judge))
	elif judge_state == "dead":
		j = "JUDGE: DOWN"
	return "NEXT: %s IN %ds  •  %s  •  %s%s" % [nxt, int(event_t), j, "YOU WEAR THE BOUNTY" if i_have_bounty() else "CHASE THE BOUNTY (+25%)", "  •  BLACKOUT %ds" % int(blackout_t) if blackout_t > 0.0 else ""]

func _goal_text() -> String:
	if not cash.is_empty():
		return "CASH DROP — %d m — HOLD 4 s" % int(player.global_position.distance_to(cash["pos"]))
	if judge_state == "out":
		return "BRING DOWN THE HIGH JUDGE — %d m" % int(player.global_position.distance_to(judge["node"].global_position))
	return "SURVIVE THE NIGHT — CLEAR THE PURGERS"

func _result_rows() -> Array:
	return [["Night events", event_i], ["Old bosses beaten", int(kills.get("oldboss", 0))], ["High Judge", "DOWN" if judge_state == "dead" else "STANDING"]]
