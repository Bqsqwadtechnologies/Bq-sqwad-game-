extends BQTierMission
class_name BQTier37Mission
## TIER 37 LIVE — "MIRROR SQWAD" (owner brief 24 Dec 2026: every tier stronger, more diverse, addictive).
## STORY: the Vulture Queen's flagship carried a cloning vat. The Syndicate grew evil copies of the heroes — the
## MIRROR SQWAD — led by the PRIME MIRROR, a clone of all five at once.
##  FIVE MIRRORS (each a mini-boss x2.6) with the copied power of a hero:
##    Mirror ZIKING — SHIELD: every 12 s his skin hardens for 4 s.     Mirror EP — SPEED: moves x2.
##    Mirror GOODSHINA — STORM: every 9 s, 3 lightning rings around you.  Mirror STAR — BLINK: every 8 s he appears
##    right behind you.   Mirror ELLA — GUARDS: every 20 s two bodyguards join her.
##  THEY ADAPT: every 2 minutes a mirror lives, it hits 15 % harder.
##  MIRROR SHARDS: a broken mirror drops a shard. Hold 2 s on it = +120. Shards are yours.
##  PRIME MIRROR: minute 5 or 3 mirrors broken. His armour = x(1 + 0.6 per shard you DON'T hold) — collect them all to
##    fight him bare. 4 phases; each phase he STEALS the power of a broken mirror and uses it till he dies.
##  MIRROR TAX: at minute 11, each mirror still standing steals 4 % from every team.
## Points: reflection 26, sniper 40, guard 30, mirror 400, shard 120, prime 1800.
## Top 4 promoted (Tier 36 when it ships), bottom 3 -> Tier 38.

const MIRRORS := [["MIRROR ZIKING", "shield", Vector3(153, 0, -80)], ["MIRROR EP", "speed", Vector3(80, 0, 153)], ["MIRROR GOODSHINA", "storm", Vector3(-153, 0, 80)], ["MIRROR STAR", "blink", Vector3(-80, 0, -153)], ["MIRROR ELLA", "guards", Vector3(153, 0, 153)]]
const PRIME_AT := Vector3(-153.0, 0.0, -153.0)
const POINTS := {"reflection": 26, "sniper": 40, "guard": 30, "mirror": 400, "shard": 120, "prime": 1800}

var mirrors: Array = []           # [{boss: Dictionary, power, t, shard: {pos,node}|{} , shard_taken}]
var shards := 0
var prime: Dictionary = {}
var prime_state := "waiting"      # waiting | out | dead
var prime_powers: Array = []
var prime_t := {}
var taxed := false
var adapt_t := 120.0
var adapt_level := 0

func tier() -> int: return 37
func title() -> String: return "MIRROR SQWAD"
func points_table() -> Dictionary: return POINTS
func seat_default() -> Dictionary: return BQTier37.seat(1, 0)
func briefing() -> String: return BQTier37.briefing(seat)
func hud_color() -> Color: return Color(0.85, 0.85, 1.0)

func staging(team: int) -> Vector3:
	if team < 0:
		return Vector3(0, 0, 157)
	return Vector3(-130.0 + 18.0 * float(team % 15), 0.0, 157.0 if team % 2 == 0 else -157.0)

func _build() -> void:
	for i in MIRRORS.size():
		var at := _ground(MIRRORS[i][2], 30.0)
		var b := boss(MIRRORS[i][0], at, float(_cfg("mirror_life", 2.6)), [], 0, "mirror")
		(b["node"] as Node).set_meta("mirror", true)
		_tint(b["node"])
		mirrors.append({"boss": b, "power": MIRRORS[i][1], "t": 6.0 + i, "shard": {}, "shard_taken": false})
		_apply_static(b, MIRRORS[i][1])
		squad(at, int(_cfg("reflections", 5)), "Reflections_%d" % (i + 1), "reflection", 3, "reflection")
	for k in int(_cfg("rooftop_snipers", 9)):
		var a := TAU * float(k) / 9.0
		sniper(_ground(Vector3(cos(a) * 120.0, 0.0, sin(a) * 120.0), 90.0), "MirrorSniper_%d" % (k + 1), "sniper", "sniper")

## Chrome look for clones (no core edits; just a material overlay on every mesh).
func _tint(n: Node) -> void:
	var m := _mat(Color(0.78, 0.82, 0.95), 0.08, 1.0, 0.25)
	for c in n.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_overlay = m

func _apply_static(b: Dictionary, power: String) -> void:
	if power == "speed":
		var n: Node = b["node"]
		n.set("move_speed", float(n.get("move_speed")) * float(_cfg("ep_speed", 2.0)))

func mirrors_up() -> int:
	var n := 0
	for m in mirrors:
		if _alive(m["boss"]["node"]):
			n += 1
	return n

func mirrors_broken() -> int:
	return mirrors.size() - mirrors_up()

## Run one copied power for a living clone (mirror or Prime).
func use_power(b: Dictionary, power: String) -> void:
	var n: Node3D = b["node"]
	if player == null or not _alive(n):
		return
	var d := n.global_position.distance_to(player.global_position)
	match power:
		"shield":
			n.set_meta("tier_health", float(_cfg("tier_health", 3.5)) * float(_cfg("skin_mult", 3.0)))
			b["skin_t"] = float(_cfg("shield_seconds", 4.0))
			_say("%s RAISES HIS SHIELD!" % b["name"])
		"storm":
			if d < 45.0:
				for k in 3:
					var a := TAU * float(k) / 3.0 + elapsed()
					shell_at(player.global_position + Vector3(cos(a), 0, sin(a)) * 3.0, 1.8)
				_say("%s CALLS THE STORM ON YOU!" % b["name"])
		"blink":
			if d < 45.0:
				var back := player.global_transform.basis.z.normalized()
				n.global_position = player.global_position + back * 3.0
				_say("%s BLINKS BEHIND YOU!" % b["name"])
		"guards":
			squad(n.global_position, 2, "%sGuards_%d" % [String(b["name"]).replace(" ", ""), int(elapsed())], "boss_guard", 2, "guard")
			_say("%s CALLS HER BODYGUARDS!" % b["name"])

func power_period(power: String) -> float:
	return {"shield": 12.0, "storm": 9.0, "blink": 8.0, "guards": 20.0}.get(power, 9999.0)

func _tick(delta: float) -> void:
	for m in mirrors:
		var b: Dictionary = m["boss"]
		if not _alive(b["node"]):
			if m["shard"].is_empty() and not m["shard_taken"]:
				drop_shard(m)
			continue
		m["t"] = float(m["t"]) - delta
		if float(m["t"]) <= 0.0:
			m["t"] = power_period(m["power"])
			use_power(b, m["power"])
	# mirrors adapt
	adapt_t -= delta
	if adapt_t <= 0.0:
		adapt_t = float(_cfg("adapt_seconds", 120))
		adapt_level += 1
		for m in mirrors:
			if _alive(m["boss"]["node"]):
				(m["boss"]["node"] as Node).set_meta("tier_damage", float(_cfg("tier_damage", 2.3)) * 1.15 * (1.0 + float(_cfg("adapt_step", 0.15)) * adapt_level))
		if mirrors_up() > 0:
			_say("THE MIRRORS ADAPT — %d%% DEADLIER!" % int(100.0 * float(_cfg("adapt_step", 0.15)) * adapt_level))
	if prime_state == "waiting" and (mirrors_broken() >= 3 or elapsed() >= float(_cfg("prime_seconds", 300))):
		release_prime()
	if prime_state == "out":
		_prime_armour()
		for p in prime_powers:
			prime_t[p] = float(prime_t.get(p, 3.0)) - delta
			if float(prime_t[p]) <= 0.0:
				prime_t[p] = power_period(p) * 0.8
				use_power(prime, p)
	if not taxed and elapsed() >= float(_cfg("tax_seconds", 660)):
		mirror_tax()

func drop_shard(m: Dictionary) -> void:
	var at := _ground((m["boss"]["node"] as Node3D).global_position, 6.0)
	var root := Node3D.new()
	root.name = "Shard_" + String(m["boss"]["name"]).replace(" ", "")
	zone.add_child(root)
	_box(root, at + Vector3(0, 1.0, 0), Vector3(0.6, 1.6, 0.6), _mat(Color(0.8, 0.9, 1.0), 0.05, 1.0, 1.5), false)
	_sign(root, at + Vector3.UP * 3.0, "💎 MIRROR SHARD — HOLD 2 s", Color(0.8, 0.9, 1.0), 56)
	_mark(root, Color(0.8, 0.9, 1.0), "💎")
	m["shard"] = {"pos": at, "node": root}

func _prime_armour() -> void:
	if prime_state != "out" or float(prime.get("skin_t", 0.0)) > 0.0:
		return
	var missing := maxi(0, mirrors.size() - shards)
	(prime["node"] as Node).set_meta("tier_health", float(_cfg("tier_health", 3.5)) * (1.0 + float(_cfg("shard_armour", 0.6)) * missing))

func release_prime() -> void:
	if prime_state != "waiting":
		return
	prime_state = "out"
	prime = boss("THE PRIME MIRROR", _ground(PRIME_AT, 30.0), float(_cfg("prime_life", 9.2)), [0.75, 0.5, 0.25], int(_cfg("boss_summon", 6)), "prime")
	_tint(prime["node"])
	_prime_armour()
	_say("THE PRIME MIRROR HAS ARRIVED! EVERY SHARD YOU HOLD CRACKS HIS ARMOUR (%d/5)." % shards)

func _on_boss_phase(b: Dictionary, _phase: int) -> void:
	if b != prime:
		return
	for m in mirrors:
		if not _alive(m["boss"]["node"]) and not prime_powers.has(m["power"]):
			prime_powers.append(m["power"])
			if m["power"] == "speed":
				_apply_static(prime, "speed")
			_say("THE PRIME MIRROR STEALS %s'S POWER — %s!" % [m["boss"]["name"], String(m["power"]).to_upper()])
			return

func _on_boss_down(b: Dictionary) -> void:
	if b == prime:
		prime_state = "dead"
		_say("THE PRIME MIRROR SHATTERS!")

func mirror_tax() -> void:
	taxed = true
	var n := mirrors_up()
	if n <= 0:
		_say("NO MIRRORS LEFT TO STEAL FROM YOU!")
		return
	var cut := float(_cfg("tax_cut", 0.04)) * n
	for t in team_points.keys():
		team_points[t] = float(team_points[t]) * (1.0 - cut)
	_say("MIRROR TAX! %d MIRRORS STILL STANDING STEAL %d%% FROM EVERY TEAM." % [n, int(round(cut * 100.0))])

func _channel_spots() -> Array:
	var out := []
	for i in mirrors.size():
		var m: Dictionary = mirrors[i]
		if not m["shard"].is_empty() and not m["shard_taken"]:
			out.append(["take shard %d" % (i + 1), m["shard"]["pos"], 3.0, float(_cfg("shard_seconds", 2.0))])
	return out

func _on_channel_done(id: String) -> void:
	var i := int(id.get_slice(" ", 2)) - 1
	if i < 0 or i >= mirrors.size() or mirrors[i]["shard_taken"]:
		return
	var m: Dictionary = mirrors[i]
	m["shard_taken"] = true
	(m["shard"]["node"] as Node).queue_free()
	shards += 1
	_add_points(_pts("shard"))
	_chime(1)
	_say("MIRROR SHARD %d/5! +%d%s" % [shards, _pts("shard"), " — THE PRIME'S ARMOUR CRACKS" if prime_state == "out" else ""])

func _outcome() -> String:
	return ("THE PRIME SHATTERED — PLACE %d" % finish_place) if prime_state == "dead" else ("THE MIRRORS LIVE ON — PLACE %d" % finish_place)

func _status_text() -> String:
	var p := "PRIME: COMING"
	if prime_state == "out":
		p = "PRIME %d%% (ARMOUR x%.1f)" % [int(100.0 * boss_ratio(prime)), 1.0 + float(_cfg("shard_armour", 0.6)) * maxi(0, 5 - shards)]
	elif prime_state == "dead":
		p = "PRIME: SHATTERED"
	return "MIRRORS %d/5  •  SHARDS %d/5  •  %s" % [mirrors_up(), shards, p]

func _goal_text() -> String:
	for i in mirrors.size():
		if not mirrors[i]["shard"].is_empty() and not mirrors[i]["shard_taken"]:
			return "MIRROR SHARD — %d m — HOLD 2 s" % int(player.global_position.distance_to(mirrors[i]["shard"]["pos"]))
	var best: Dictionary = {}
	for m in mirrors:
		if _alive(m["boss"]["node"]) and (best.is_empty() or player.global_position.distance_to(m["boss"]["node"].global_position) < player.global_position.distance_to(best["node"].global_position)):
			best = m["boss"]
	if not best.is_empty():
		return "BREAK %s — %d m" % [best["name"], int(player.global_position.distance_to(best["node"].global_position))]
	if prime_state == "out":
		return "SHATTER THE PRIME MIRROR — %d m" % int(player.global_position.distance_to(prime["node"].global_position))
	return "CLEAR THE REFLECTIONS"

func _result_rows() -> Array:
	return [["Mirrors broken", int(kills.get("mirror", 0))], ["Shards", shards], ["Prime Mirror", "SHATTERED" if prime_state == "dead" else "ESCAPED"]]
