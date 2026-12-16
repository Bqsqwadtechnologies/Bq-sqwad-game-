extends Node
class_name BQHeroAdvanced
## ADVANCED POWER — one unique signature ability per hero (ADV button on the phone, U on a keyboard,
## POWER next to SHOOT inside a car). Works on foot, in fights, on rooftops and from a car (driver or
## passenger). Every hit goes through the hero's AbilitySystem._deal, so the deadliness ladder
## (Ziking 1, Goodshina 1.5, EP 3, Star 12, Ella 24) and the team rules (never hurt a teammate) apply.
##   Ziking     GRAVITY COMMAND  lifts every enemy within 14 m into the air, holds them, slams them down.
##   Goodshina  CHAIN LIGHTNING  a bolt that jumps from enemy to enemy (up to 6) and stuns them.
##   EP         AFTERIMAGE RUSH  dashes through up to 5 enemies at super speed and is back before they fall
##                               (from a car his afterimage does the run while he stays at the wheel).
##   Star       STARFALL         marks up to 5 enemies, then pink star beams strike them from the sky.
##   Ella       NANO DOME        a 5 s nano-shield dome around her: she can't be hurt and enemies inside burn.

signal advanced_used(power_name: String)

const COOLDOWN := 12.0
const NAMES := {"ziking": "Gravity Command", "goodshina": "Chain Lightning", "ep": "Afterimage Rush", "star": "Starfall", "ella": "Nano Dome"}
const SHORT := {"ziking": "GRAVITY", "goodshina": "CHAIN", "ep": "RUSH", "star": "STARFALL", "ella": "DOME"}
const DOME_RADIUS := 7.0
const DOME_TIME := 5.0

var cooldown := 0.0
var uses := 0
var last_hits: Array = []     # enemies hit by the last use (tests / HUD)
var dome_time := 0.0
var _dome: MeshInstance3D
var _dome_tick := 0.0

@onready var player: CharacterBody3D = get_parent() as CharacterBody3D

static func name_for(id: String) -> String:
	return String(NAMES.get(id, "Advanced Power"))

static func short_for(id: String) -> String:
	return String(SHORT.get(id, "ADV"))

func _ready() -> void:
	BQAbilitySystem._ensure_input("hero_advanced", [KEY_U])

func abilities() -> BQAbilitySystem:
	return player.get_node_or_null("AbilitySystem") as BQAbilitySystem if player != null else null

func hero_id() -> String:
	var a := abilities()
	return a._active_id() if a != null else "ziking"

func in_car() -> bool:
	var ci := player.get_node_or_null("CityInteract") if player != null else null
	return ci != null and ci.get("in_car") != null

func is_ready() -> bool:
	return cooldown <= 0.0

func button_text() -> String:
	return short_for(hero_id()) if cooldown <= 0.0 else "%s %d" % [short_for(hero_id()), int(ceil(cooldown))]

func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if Input.is_action_just_pressed("hero_advanced"):
		use_advanced()
	_tick_dome(delta)

func _origin() -> Vector3:
	return player.global_position + Vector3.UP * 1.2

func _alive(t) -> bool:
	return t != null and is_instance_valid(t) and t.is_inside_tree() and t.get("defeated_state") != true and t.get("dead") != true \
		and BQTeams.can_hurt(player, t)

func _targets(radius: float, max_n: int) -> Array:
	var a := abilities()
	var found: Array = []
	for t in a._targets_in_radius(player, radius):
		if _alive(t) and t is Node3D and t != player:
			found.append([player.global_position.distance_to((t as Node3D).global_position), t])
	found.sort_custom(func(x, y): return x[0] < y[0])
	var out: Array = []
	for f in found:
		if out.size() >= max_n:
			break
		out.append(f[1])
	return out

func _hit(t: Node, dmg: int, kind: String) -> void:
	if not _alive(t):
		return
	abilities()._deal(t, dmg, kind)
	if not last_hits.has(t):
		last_hits.append(t)

## Fire the hero's advanced power. Returns false while it is cooling down.
func use_advanced() -> bool:
	if cooldown > 0.0 or player == null:
		return false
	var a := abilities()
	if a == null:
		return false
	var id := hero_id()
	last_hits = []
	match id:
		"ziking": _gravity_command()
		"goodshina": _chain_lightning()
		"ep": _afterimage_rush()
		"star": _starfall()
		"ella": _nano_dome()
		_: _chain_lightning()
	cooldown = COOLDOWN
	uses += 1
	a._sfx("hero_power", [id, 2, _origin()])
	a.ability_used.emit(name_for(id))
	advanced_used.emit(name_for(id))
	return true

# ------------------------------------------------------------------ Ziking
func _gravity_command() -> void:
	var a := abilities()
	a._spawn_power_fx(player, Color(0.45, 0.55, 1.0), 2.6)
	if a.has_method("_spawn_ring_wave"):
		a._spawn_ring_wave(player.global_position, 14.0)
	for t in _targets(14.0, 8):
		_hit(t, 30, "kinetic")
		if t.has_method("apply_control"):
			t.apply_control(3.0)
		var n := t as Node3D
		var had_physics := n.is_physics_processing()
		n.set_physics_process(false)
		var base := n.global_position
		var tw := n.create_tween()
		tw.tween_property(n, "global_position", base + Vector3.UP * 3.2, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.6)
		tw.tween_property(n, "global_position", base, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			if is_instance_valid(n):
				n.set_physics_process(had_physics)
				if is_instance_valid(self) and abilities() != null:
					abilities()._spawn_fx_at(n.global_position, Color(0.5, 0.6, 1.0), 1.4)
					_hit(n, 50, "kinetic"))

# ------------------------------------------------------------------ Goodshina
func _chain_lightning() -> void:
	var a := abilities()
	var left := _targets(22.0, 6)
	var from := _origin()
	var i := 0
	while not left.is_empty():
		# jump to the enemy closest to where the bolt is now
		var best: Node3D = left[0]
		for t in left:
			if (t as Node3D).global_position.distance_to(from) < best.global_position.distance_to(from):
				best = t
		left.erase(best)
		var to := best.global_position + Vector3.UP * 1.1
		a._spawn_lightning(from, to, Color(1.0, 0.85, 0.2), 8)
		_hit(best, 40 + i * 4, "electric")
		if best.has_method("apply_suppression"):
			best.apply_suppression(2.0, player)
		if best.has_method("apply_control"):
			best.apply_control(1.2)
		from = to
		i += 1
	a._spawn_power_fx(player, Color(1.0, 0.85, 0.2), 1.6)

# ------------------------------------------------------------------ EP
func _afterimage_rush() -> void:
	var a := abilities()
	var tgts := _targets(20.0, 5)
	var start := player.global_position
	var seated := in_car() or bool(a.get("flying"))
	var prev := _origin()
	var step := 0
	for t in tgts:
		var n := t as Node3D
		var hit_at := n.global_position + Vector3.UP * 1.1
		_hit(n, 45, "blade")
		var when := 0.1 + step * 0.12
		var p0 := prev
		get_tree().create_timer(when).timeout.connect(func():
			if not is_instance_valid(self) or not is_instance_valid(player):
				return
			a._spawn_tracer(p0, hit_at, Color(0.3, 0.8, 1.0))
			a._spawn_fx_at(hit_at, Color(0.3, 0.8, 1.0), 0.9)
			if not seated:
				# EP really runs: he appears beside each enemy in turn
				var dir := (hit_at - p0)
				dir.y = 0
				player.global_position = Vector3(hit_at.x, start.y, hit_at.z) - dir.normalized() * 1.1)
		prev = hit_at
		step += 1
	if not seated and step > 0:
		var back_at := 0.1 + step * 0.12 + 0.05
		var p_last := prev
		get_tree().create_timer(back_at).timeout.connect(func():
			if is_instance_valid(player):
				a._spawn_tracer(p_last, start + Vector3.UP * 1.1, Color(0.3, 0.8, 1.0))
				player.global_position = start
				player.velocity = Vector3.ZERO)
	a._spawn_power_fx(player, Color(0.3, 0.8, 1.0), 1.4)

# ------------------------------------------------------------------ Star
func _starfall() -> void:
	var a := abilities()
	var tgts := _targets(30.0, 5)
	for t in tgts:
		var n := t as Node3D
		a._spawn_fx_at(n.global_position + Vector3.UP * 0.1, Color(1.0, 0.3, 0.75), 0.8)
		if not last_hits.has(n):
			last_hits.append(n)
		get_tree().create_timer(0.5).timeout.connect(func():
			if not is_instance_valid(self) or not is_instance_valid(n) or not n.is_inside_tree():
				return
			var ground := n.global_position
			a._spawn_tracer(ground + Vector3.UP * 26.0, ground, Color(1.0, 0.35, 0.8))
			a._spawn_tracer(ground + Vector3.UP * 26.0 + Vector3(0.15, 0, 0), ground, Color(1.0, 0.9, 0.97))
			a._spawn_fx_at(ground + Vector3.UP * 0.3, Color(1.0, 0.3, 0.75), 1.6)
			a._deal(n, 70, "energy")
			for o in get_tree().get_nodes_in_group("enemies"):
				if o != n and o is Node3D and _alive(o) and (o as Node3D).global_position.distance_to(ground) < 2.5:
					a._deal(o, 35, "energy"))
	a._spawn_power_fx(player, Color(1.0, 0.3, 0.75), 1.8)

# ------------------------------------------------------------------ Ella
func _nano_dome() -> void:
	var a := abilities()
	dome_time = DOME_TIME
	_dome_tick = 0.0
	a.invulnerable = true
	if _dome == null or not is_instance_valid(_dome):
		_dome = MeshInstance3D.new()
		_dome.name = "NanoDome"
		var m := SphereMesh.new()
		m.radius = DOME_RADIUS
		m.height = DOME_RADIUS * 2.0
		_dome.mesh = m
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.25, 0.9, 1.0, 0.16)
		mat.emission_enabled = true
		mat.emission = Color(0.2, 0.85, 1.0)
		mat.emission_energy_multiplier = 0.6
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dome.material_override = mat
		get_tree().current_scene.add_child(_dome)
	_dome.global_position = player.global_position
	if a.has_method("_spawn_tech_hex"):
		a._spawn_tech_hex(player.global_position, DOME_RADIUS, DOME_TIME)

func dome_active() -> bool:
	return dome_time > 0.0

func _tick_dome(delta: float) -> void:
	if dome_time <= 0.0:
		return
	dome_time -= delta
	if is_instance_valid(_dome):
		_dome.global_position = player.global_position
		_dome.scale = Vector3.ONE * (1.0 + 0.03 * sin(Time.get_ticks_msec() * 0.008))
	var a := abilities()
	if a != null:
		a.invulnerable = true
	_dome_tick -= delta
	if _dome_tick <= 0.0:
		_dome_tick = 0.5
		for t in _targets(DOME_RADIUS, 12):
			_hit(t, 18, "energy")
			if t.has_method("apply_suppression"):
				t.apply_suppression(1.0, player)
	if dome_time <= 0.0:
		if a != null:
			a.invulnerable = false
		if is_instance_valid(_dome):
			_dome.queue_free()
		_dome = null

func _exit_tree() -> void:
	if is_instance_valid(_dome):
		_dome.queue_free()
