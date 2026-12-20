extends Node
class_name BQStarKit
## Star's kit in Landly City:
##   AURA   — always on: pulsing rings at her feet, a glowing outline, rising sparkles, orbiting stars
##            and a light that beats like club lights. The look comes from the equipped STAR STORE aura.
##   LASER  — LASER button / L key: two straight beams shoot from Star's left and right eyes and lock onto the
##            closest opponent(s). Hit opponents catch fire and keep burning for a moment after.
##            While she dives down from the sky (flying + DOWN) the laser fires by itself at whoever is
##            below or ahead, and she lands with a STARFALL burst.
##   SWORD  — swords bought in STAR STORE join her weapon wheel. FIRE swings (cut, cut, star spin),
##            SKILL (G / SKILL button) uses the sword's own power.

signal laser_changed(active: bool)
signal laser_cooldown_changed(remaining: float, duration: float)
signal skill_cooldown_changed(remaining: float, duration: float)
signal aura_changed(aura_id: String)

const STORE_SCRIPT := preload("res://scripts/star_store.gd")
const FLOOR_SHADER := preload("res://shaders/star_aura_floor.gdshader")
const SHELL_SHADER := preload("res://shaders/star_aura_shell.gdshader")
const LASER_SHADER := preload("res://shaders/star_laser.gdshader")
const AURA_NODE := "StarAura"
const SWORD_NODE := "StarSwordGear"
const DIVE_SPEED := -1.5          # vertical speed that counts as diving down
const TICK := 0.1                 # laser damage every 0.1 s
const EYE_UP := 0.075             # eyes sit this far above the head bone
const EYE_FWD := 0.10             # ... and this far in front of it
const EYE_SPREAD := 0.032         # half the distance between her eyes
const BURN_SECONDS := 2.5         # a burnt opponent keeps burning this long after the beam leaves
const BURN_SHARE := 0.35          # afterburn damage per second, as a share of the laser's dps
const LANDING_DAMAGE := 55
const LANDING_RADIUS := 5.5

var player: CharacterBody3D
var abilities: Node
var store: Node
var hud: CanvasLayer
var store_button: Button

# aura
var aura_root: Node3D
var _floor_mat: ShaderMaterial
var _shell_mat: ShaderMaterial
var _light: OmniLight3D
var _orbit: Node3D
var _sparkles: CPUParticles3D
var _aura_boost := 0.0
var _storm_t := 0.0
var _aura_built_for := ""

# laser
var laser_active := false
var laser_from_dive := false
var laser_targets: Array = []
var _laser_left := 0.0
var _laser_ready_at := 0
var _laser_cooldown := 2.5
var _tick_t := 0.0
var _sound_t := 0.0
var _beams: Array = []          # [{outer, core, glow, light}]
var _was_diving := false

# sword skill
var _skill_ready_at := 0
var _skill_duration := 1.0

func _ready() -> void:
	player = get_parent() as CharacterBody3D
	abilities = player.get_node_or_null("AbilitySystem") if player != null else null
	_ensure_input("star_laser", [KEY_L])
	_ensure_input("ziking_skill", [KEY_G])
	call_deferred("_setup")

static func _ensure_input(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)

func _setup() -> void:
	if player == null:
		return
	store = STORE_SCRIPT.new()
	store.name = "StarStore"
	add_child(store)
	_build_hud()
	var s := _state()
	if s != null and s.has_signal("st_inventory_changed"):
		s.st_inventory_changed.connect(_on_inventory_changed)
	var cs := player.get_node_or_null("CharacterSystem")
	if cs != null:
		cs.character_changed.connect(func(_c): call_deferred("_on_hero_changed"))
	var pres := player.get_node_or_null("CharacterPresentation")
	if abilities != null and abilities.has_signal("weapon_changed"):
		abilities.weapon_changed.connect(func(_w): _update_sword_visibility())
	if abilities != null and abilities.has_signal("ability_used"):
		abilities.ability_used.connect(_on_ability_used)
	_on_hero_changed()

func _state() -> Node:
	return get_node_or_null("/root/BQGameState")

func is_active() -> bool:
	var cs := player.get_node_or_null("CharacterSystem") if player != null else null
	return cs != null and String(cs.get_active_character().get("id", "")) == BQStarCatalog.HERO_ID

func _on_hero_changed() -> void:
	if store_button != null:
		store_button.visible = is_active()
	if not is_active():
		stop_laser()
		BQStarFX.clear_all(player)
		if store != null and store.has_method("close"):
			store.close()
	apply_gear()

func _on_inventory_changed() -> void:
	if abilities != null and abilities.has_signal("weapon_changed"):
		abilities.weapon_changed.emit(abilities.current_weapon())
	apply_gear()

# ------------------------------------------------------------------ equipped items
func equipped(slot: String) -> Dictionary:
	var s := _state()
	var id := String(BQStarCatalog.STARTER_EQUIPPED.get(slot, ""))
	if s != null and s.has_method("st_equipped_id"):
		id = s.st_equipped_id(slot)
	return BQStarCatalog.find(id)

func equipped_aura() -> Dictionary:
	var a := equipped("aura")
	return a if not a.is_empty() else BQStarCatalog.AURAS[0]

func equipped_laser() -> Dictionary:
	var l := equipped("laser")
	return l if not l.is_empty() else BQStarCatalog.LASERS[0]

func equipped_sword() -> Dictionary:
	return equipped("sword")

func has_sword() -> bool:
	return not equipped_sword().is_empty()

func _bonus(kind: String) -> float:
	if not is_active():
		return 0.0
	var a := equipped_aura()
	return float(a.get("amount", 0.0)) if String(a.get("bonus", "none")) == kind else 0.0

## player.gd multiplies incoming damage by this.
func damage_taken_multiplier() -> float:
	return 1.0 - _bonus("armor")

## player.gd multiplies Star's speed by this.
func speed_multiplier() -> float:
	return 1.0 + _bonus("speed")

## BQAbilitySystem multiplies Star's sword damage by this.
func sword_damage_multiplier() -> float:
	return 1.0 + _bonus("sword")

func laser_damage_multiplier() -> float:
	return 1.0 + _bonus("laser")

func laser_seconds_left() -> float:
	return maxf(0.0, (_laser_ready_at - Time.get_ticks_msec()) / 1000.0)

func skill_seconds_left() -> float:
	return maxf(0.0, (_skill_ready_at - Time.get_ticks_msec()) / 1000.0)

func open_store(tab := "", item_id := "") -> void:
	if store != null:
		store.open(tab, item_id)

# ------------------------------------------------------------------ burning
## Opponents the eye laser has set alight: id -> {node, until, fire, acc}
var _burning: Dictionary = {}

func is_burning(t: Node) -> bool:
	return is_instance_valid(t) and _burning.has(t.get_instance_id())

func _ignite(t: Node3D) -> void:
	var id := t.get_instance_id()
	var until := Time.get_ticks_msec() + int(BURN_SECONDS * 1000.0)
	if _burning.has(id):
		_burning[id]["until"] = until
		return
	var fire := _make_fire(equipped_laser()["color"])
	t.add_child(fire)
	fire.position = Vector3.UP * 1.0
	_burning[id] = {"node": t, "until": until, "fire": fire, "acc": 0.0}

func _make_fire(color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "StarBurn"
	p.amount = 14
	p.lifetime = 0.55
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.22, 0.55, 0.22)
	p.direction = Vector3.UP
	p.spread = 18.0
	p.gravity = Vector3(0, 2.2, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.scale_amount_min = 0.12
	p.scale_amount_max = 0.22
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.72, 0.25, 0.95))
	g.set_color(1, Color(color.r, color.g * 0.4, color.b * 0.5, 0.0))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _update_burning(delta: float) -> void:
	if _burning.is_empty():
		return
	var now := Time.get_ticks_msec()
	var dps := float(equipped_laser()["dps"]) * BURN_SHARE * laser_damage_multiplier()
	for id in _burning.keys():
		var b: Dictionary = _burning[id]
		var t = b["node"]
		var gone: bool = not is_instance_valid(t) or not (t as Node).is_inside_tree() or _is_down(t)
		if gone or now > int(b["until"]):
			if is_instance_valid(b["fire"]):
				(b["fire"] as Node).queue_free()
			_burning.erase(id)
			continue
		b["acc"] = float(b["acc"]) + delta
		if float(b["acc"]) >= 0.5:
			b["acc"] = float(b["acc"]) - 0.5
			var dmg := maxi(1, int(round(dps * 0.5 * BQHeroPower.ratio("star"))))
			if t.has_method("take_damage_typed"):
				t.take_damage_typed(dmg, "fire")
			elif t.has_method("take_damage"):
				t.take_damage(dmg)

# ------------------------------------------------------------------ input + per-frame
func _unhandled_input(event: InputEvent) -> void:
	if not is_active() or event.is_echo():
		return
	if event.is_action_pressed("star_laser"):
		fire_laser()
	elif event.is_action_pressed("ziking_skill"):
		use_skill()

func _physics_process(delta: float) -> void:
	if player == null:
		return
	# on-screen buttons are read here too (the GUI consumes their events)
	if is_active():
		if Input.is_action_just_pressed("star_laser") and not laser_active:
			fire_laser()
		_dive_laser()
	if laser_active:
		_update_laser(delta)
	_update_burning(delta)
	_update_aura(delta)
	laser_cooldown_changed.emit(laser_seconds_left(), _laser_cooldown)
	skill_cooldown_changed.emit(skill_seconds_left(), _skill_duration)

func _busy() -> bool:
	if player == null or not is_active():
		return true
	if "defeated_state" in player and player.defeated_state:
		return true
	if "in_vehicle" in player and player.in_vehicle:
		return true
	return false

func is_diving() -> bool:
	return abilities != null and bool(abilities.get("flying")) and player.velocity.y < DIVE_SPEED

# ------------------------------------------------------------------ laser
## Opponents Star can point her laser at, closest first. Enemies in front are preferred.
func find_laser_targets(count: int, reach: float) -> Array:
	if abilities == null or not abilities.has_method("_targets_in_radius"):
		return []
	var pos := player.global_position
	var fwd := player.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var list: Array = abilities._targets_in_radius(player, reach)
	list = list.filter(func(t): return is_instance_valid(t) and not _is_down(t))
	list.sort_custom(func(a, b): return _score(a, pos, fwd) < _score(b, pos, fwd))
	return list.slice(0, count)

func _score(t: Node3D, pos: Vector3, fwd: Vector3) -> float:
	var off := t.global_position - pos
	var flat := Vector3(off.x, 0, off.z)
	var facing := fwd.dot(flat.normalized()) if flat.length() > 0.1 else 1.0
	return off.length() * (1.0 if facing > 0.3 else 1.6)

func _is_down(t: Node) -> bool:
	for prop in ["defeated_state", "is_defeated", "dead"]:
		if prop in t:
			var v = t.get(prop)
			if typeof(v) == TYPE_BOOL and v:
				return true
	if "health" in t and typeof(t.get("health")) in [TYPE_INT, TYPE_FLOAT] and float(t.get("health")) <= 0.0:
		return true
	return false

## LASER: Star points at the closest opponent and a beam locks on. Returns the targets (for tests).
func fire_laser() -> Array:
	if _busy() or laser_active or laser_seconds_left() > 0.0:
		return []
	var l := equipped_laser()
	var targets := find_laser_targets(int(l["split"]), float(l["range"]))
	_start_laser(targets, float(l["duration"]), false)
	_laser_cooldown = float(l["cooldown"])
	_laser_ready_at = Time.get_ticks_msec() + int((float(l["duration"]) + _laser_cooldown) * 1000.0)
	return targets

func _dive_laser() -> void:
	var diving := is_diving()
	if diving:
		var l := equipped_laser()
		var targets := find_laser_targets(int(l["split"]), float(l["range"]))
		if not targets.is_empty():
			if not laser_active:
				_start_laser(targets, 9999.0, true)
			elif laser_from_dive:
				laser_targets = targets
	elif laser_active and laser_from_dive:
		stop_laser()
	# STARFALL: touching down after a dive
	if _was_diving and not diving and player.is_on_floor():
		starfall_landing()
	_was_diving = diving or (_was_diving and not player.is_on_floor() and abilities != null and not bool(abilities.get("flying")))

func _start_laser(targets: Array, duration: float, from_dive: bool) -> void:
	laser_active = true
	laser_from_dive = from_dive
	laser_targets = targets
	_laser_left = duration
	_tick_t = 0.0
	_sound_t = 0.0
	_aura_boost = 1.0
	_face(targets)
	_sfx_play("laser", _eye_positions()[0])
	_sfx_play("hero_star_attack", null)
	_announce("Star Laser" if not targets.is_empty() else "Star Laser — miss")
	laser_changed.emit(true)

func stop_laser() -> void:
	if not laser_active and _beams.is_empty():
		return
	laser_active = false
	laser_from_dive = false
	laser_targets = []
	for b in _beams:
		for k in b:
			if is_instance_valid(b[k]):
				(b[k] as Node).queue_free()
	_beams.clear()
	laser_changed.emit(false)

func _face(targets: Array) -> void:
	if targets.is_empty() or not is_instance_valid(targets[0]):
		return
	var off: Vector3 = (targets[0] as Node3D).global_position - player.global_position
	off.y = 0.0
	if off.length() > 0.1:
		player.rotation.y = atan2(off.x, off.z)

func _hand_pos() -> Vector3:
	var sk := _skeleton()
	if sk != null:
		var idx := sk.find_bone("hand.R")
		if idx >= 0:
			return sk.global_transform * sk.get_bone_global_pose(idx).origin
	return player.global_position + Vector3.UP * 1.35 + player.global_transform.basis.z * 0.45

## Star's two eyes (left, right) in world space: the laser comes out of both, straight.
func _eye_positions() -> Array:
	var fwd := player.global_transform.basis.z.normalized()
	var right := player.global_transform.basis.x.normalized()
	var head := player.global_position + Vector3.UP * 1.62
	var sk := _skeleton()
	if sk != null:
		var idx := sk.find_bone("head")
		if idx >= 0:
			head = sk.global_transform * sk.get_bone_global_pose(idx).origin
	var c := head + Vector3.UP * EYE_UP + fwd * EYE_FWD
	return [c + right * EYE_SPREAD, c - right * EYE_SPREAD]

func _update_laser(delta: float) -> void:
	_laser_left -= delta
	laser_targets = laser_targets.filter(func(t): return is_instance_valid(t) and t.is_inside_tree() and not _is_down(t))
	if _laser_left <= 0.0 or _busy() or (laser_from_dive and laser_targets.is_empty()):
		stop_laser()
		return
	var l := equipped_laser()
	_face(laser_targets)
	var eyes := _eye_positions()
	var from: Vector3 = (eyes[0] + eyes[1]) * 0.5
	var color: Color = l["color"]
	var core: Color = l["core"]
	var width := float(l["width"]) * 0.55 * (1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.03))
	# two straight beams, one from each eye. Constellation still hops target to target after the first.
	var segments: Array = []
	if laser_targets.is_empty():
		var fwd := player.global_transform.basis.z.normalized()
		for e in eyes:
			segments.append([e, e + fwd * float(l["range"]) * 0.6])
	else:
		var first := true
		var prev: Vector3 = from
		for t in laser_targets:
			var b: Vector3 = (t as Node3D).global_position + Vector3.UP * 1.25
			if first or String(l["id"]) != "star_laser_constellation":
				for e in eyes:
					segments.append([e, b + (e - from) * 0.6])
			else:
				segments.append([prev, b])
			prev = b
			first = false
	while _beams.size() < segments.size():
		_beams.append(_make_beam(color, core))
		if _beams.size() % 2 == 0:   # one light per pair of eye beams keeps phones smooth
			(_beams[-1]["light"] as Light3D).visible = false
	while _beams.size() > segments.size():
		var b: Dictionary = _beams.pop_back()
		for k in b:
			if is_instance_valid(b[k]):
				(b[k] as Node).queue_free()
	for i in segments.size():
		_place_beam(_beams[i], segments[i][0], segments[i][1], width)
	# damage
	_tick_t += delta
	_sound_t -= delta
	while _tick_t >= TICK:
		_tick_t -= TICK
		var dmg := maxi(1, int(round(float(l["dps"]) * TICK * laser_damage_multiplier())))
		for t in laser_targets:
			_burn(t, dmg, _sound_t <= 0.0)
		if _sound_t <= 0.0:
			_sound_t = 0.35
			_sfx_play("laser", from)

func _burn(t: Node, dmg: int, with_sound: bool) -> void:
	if not is_instance_valid(t):
		return
	dmg = int(round(dmg * BQHeroPower.ratio("star")))   # Star = 12 x Ziking
	if t.has_method("take_damage_typed"):
		t.take_damage_typed(dmg, "energy")
	elif t.has_method("take_damage"):
		t.take_damage(dmg)
	var s := _state()
	if s != null and s.has_method("register_damage"):
		s.register_damage(dmg)
	if t is Node3D and laser_active:
		_ignite(t as Node3D)
	if with_sound and t is Node3D:
		_sfx_play("hit_metal", (t as Node3D).global_position + Vector3.UP)

func _beam_mat(color: Color, strength: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LASER_SHADER
	m.set_shader_parameter("beam_color", color)
	m.set_shader_parameter("strength", strength)
	return m

func _make_beam(color: Color, core: Color) -> Dictionary:
	var scene := _scene()
	var outer := MeshInstance3D.new()
	var om := CylinderMesh.new()
	om.top_radius = 1.0; om.bottom_radius = 1.0; om.height = 1.0; om.radial_segments = 12; om.rings = 1
	outer.mesh = om
	outer.material_override = _beam_mat(color, 0.9)
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var inner := MeshInstance3D.new()
	inner.mesh = om
	inner.material_override = _beam_mat(core, 1.4)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 0.35; gm.height = 0.7; gm.radial_segments = 12; gm.rings = 6
	glow.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gmat.albedo_color = Color(color.r, color.g, color.b, 0.8)
	glow.material_override = gmat
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 3.5
	light.omni_range = 6.0
	var hand := MeshInstance3D.new()
	hand.mesh = gm
	hand.material_override = gmat
	hand.scale = Vector3.ONE * 0.45
	for n in [outer, inner, glow, light, hand]:
		scene.add_child(n)
	return {"outer": outer, "core": inner, "glow": glow, "light": light, "hand": hand}

func _place_beam(b: Dictionary, from: Vector3, to: Vector3, width: float) -> void:
	var dir := to - from
	var length := maxf(0.05, dir.length())
	var y := dir / length
	var x := y.cross(Vector3.UP)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	var mid := (from + to) * 0.5
	(b["outer"] as Node3D).global_transform = Transform3D(Basis(x * width * 2.2, y * length, z * width * 2.2), mid)
	(b["core"] as Node3D).global_transform = Transform3D(Basis(x * width * 0.8, y * length, z * width * 0.8), mid)
	((b["outer"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("length_m", length)
	((b["core"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("length_m", length)
	var pulse := 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.04)
	(b["glow"] as Node3D).global_position = to
	(b["glow"] as Node3D).scale = Vector3.ONE * pulse
	(b["light"] as Node3D).global_position = to + Vector3.UP * 0.3
	(b["hand"] as Node3D).global_position = from
	(b["hand"] as Node3D).scale = Vector3.ONE * 0.12

## STARFALL: Star lands from a dive and a ring of starlight hits everyone close by.
func starfall_landing() -> Array:
	var hit: Array = []
	if abilities == null or not abilities.has_method("_targets_in_radius"):
		return hit
	for t in abilities._targets_in_radius(player, LANDING_RADIUS):
		_burn(t, LANDING_DAMAGE, false)
		hit.append(t)
	var a := equipped_aura()
	if abilities.has_method("_spawn_power_fx"):
		abilities._spawn_power_fx(player, a["main"], 1.8)
		abilities._spawn_power_fx(player, a["accent"], 1.0)
	_aura_boost = 1.0
	_sfx_play("sci_explosion", player.global_position)
	_announce("Starfall Landing")
	return hit

# ------------------------------------------------------------------ sword
## Uses the equipped sword's own power (needs a STAR STORE sword). Returns the enemies hit.
func use_skill() -> Array:
	if _busy() or skill_seconds_left() > 0.0:
		return []
	var sw := equipped_sword()
	if sw.is_empty():
		open_store("SWORDS")
		return []
	if abilities != null and abilities.has_method("is_sword_drawn") and not abilities.is_sword_drawn():
		var list: Array = abilities.get_weapons()
		for i in list.size():
			if String(list[i]) == String(sw["name"]):
				abilities.select_weapon(i)
				break
	var zk := player.get_node_or_null("ZikingKit")
	var hit: Array = []
	var dmg := int(round(int(sw["skill_damage"]) * sword_damage_multiplier()))
	if zk != null and zk.has_method("run_effect"):
		hit = zk.run_effect(String(sw["skill_kind"]), dmg, float(sw["skill_radius"]), float(sw["stun"]), sw["glow"])
	_skill_duration = float(sw["skill_cooldown"])
	_skill_ready_at = Time.get_ticks_msec() + int(_skill_duration * 1000.0)
	_aura_boost = 1.0
	_sfx_play("sword_slice", player.global_position + Vector3.UP)
	_announce("Sword Heavy" if not hit.is_empty() else "Sword Heavy — miss")
	return hit

func _skeleton() -> Skeleton3D:
	var pres := player.get_node_or_null("CharacterPresentation") if player != null else null
	if pres == null:
		return null
	var m = pres.get("imported_model")
	if not (m is Node3D and is_instance_valid(m)):
		return null
	var list := (m as Node3D).find_children("*", "Skeleton3D", true, false)
	return list[0] as Skeleton3D if not list.is_empty() else null

func apply_gear() -> void:
	_build_aura()
	_build_sword()
	aura_changed.emit(String(equipped_aura()["id"]) if is_active() else "")

func _build_sword() -> void:
	var sk := _skeleton()
	if sk == null:
		return
	var old := sk.get_node_or_null(SWORD_NODE)
	if old != null:
		old.free()
	if not is_active() or not has_sword():
		return
	var idx := sk.find_bone("hand.R")
	if idx < 0:
		return
	var att := BoneAttachment3D.new()
	att.name = SWORD_NODE
	att.bone_name = "hand.R"
	sk.add_child(att)
	var sword := _sword_model(equipped_sword())
	att.add_child(sword)
	# built pointing forward (+Z) at the hand's rest position, then moved into the bone's space
	sword.transform = BQGrip.local_grip(sk, idx)   # in the palm, not on the wrist
	_update_sword_visibility()

func _update_sword_visibility() -> void:
	var sk := _skeleton()
	var gear := sk.get_node_or_null(SWORD_NODE) if sk != null else null
	if gear != null:
		var drawn: bool = abilities != null and abilities.has_method("current_weapon") and String(abilities.current_weapon()) == String(equipped_sword().get("name", "?"))
		(gear as Node3D).visible = drawn

func sword_visible() -> bool:
	var sk := _skeleton()
	var gear := sk.get_node_or_null(SWORD_NODE) if sk != null else null
	return gear != null and (gear as Node3D).visible

## A sword built from simple shapes in the sword's own colours. Blade runs along +Y from the grip.
func _sword_model(sw: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "StarSword"
	var metal := _solid(sw["metal"], 0.85)
	var edge := _solid(sw["edge"], 0.9)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = sw["glow"]
	glow.emission_enabled = true
	glow.emission = sw["glow"]
	glow.emission_energy_multiplier = 3.0
	var grip := _solid(Color(0.12, 0.08, 0.12), 0.1)
	var gold := _solid(Color(1.0, 0.8, 0.4), 0.9)
	root.add_child(_box(Vector3(0.035, 0.16, 0.035), Vector3(0, -0.02, 0), grip))
	root.add_child(_box(Vector3(0.05, 0.04, 0.05), Vector3(0, -0.11, 0), gold))
	root.add_child(_box(Vector3(0.2, 0.03, 0.045), Vector3(0, 0.07, 0), gold))
	root.add_child(_box(Vector3(0.05, 0.78, 0.012), Vector3(0, 0.48, 0), metal))
	root.add_child(_box(Vector3(0.012, 0.78, 0.014), Vector3(0.027, 0.48, 0), edge))
	root.add_child(_box(Vector3(0.012, 0.78, 0.014), Vector3(-0.027, 0.48, 0), edge))
	root.add_child(_box(Vector3(0.014, 0.66, 0.016), Vector3(0, 0.45, 0), glow))
	var tip := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.066, 0.14, 0.012)
	tip.mesh = pm
	tip.material_override = edge
	tip.position = Vector3(0, 0.94, 0)
	root.add_child(tip)
	var gem := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.022; sm.height = 0.044
	gem.mesh = sm
	gem.material_override = glow
	gem.position = Vector3(0, 0.07, 0.026)
	root.add_child(gem)
	return root

func _solid(color: Color, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = 0.3
	return m

func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	return mi

# ------------------------------------------------------------------ aura
func _build_aura() -> void:
	if player == null:
		return
	var a := equipped_aura()
	var want := String(a["id"]) if is_active() else ""
	if want == _aura_built_for and (aura_root != null) == (want != ""):
		return
	if aura_root != null and is_instance_valid(aura_root):
		aura_root.free()
	aura_root = null
	_aura_built_for = want
	if want == "":
		return
	var main: Color = a["main"]
	var acc: Color = a["accent"]
	var style := String(a["style"])
	aura_root = Node3D.new()
	aura_root.name = AURA_NODE
	player.add_child(aura_root)

	# 1. rings of light pulsing out from her feet
	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "AuraFloor"
	var pm := PlaneMesh.new()
	pm.size = Vector2(4.2, 4.2)
	floor_mi.mesh = pm
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = FLOOR_SHADER
	_floor_mat.set_shader_parameter("main_color", main)
	_floor_mat.set_shader_parameter("accent_color", acc)
	_floor_mat.set_shader_parameter("hue_cycle", 1.0 if style == "prism" else 0.0)
	_floor_mat.set_shader_parameter("swirl", 1.0 if style == "galaxy" else 0.0)
	floor_mi.material_override = _floor_mat
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_mi.position = Vector3(0, 0.04, 0)
	aura_root.add_child(floor_mi)

	# 2. glowing outline around her body
	var shell := MeshInstance3D.new()
	shell.name = "AuraShell"
	var cm := CapsuleMesh.new()
	cm.radius = 0.55
	cm.height = 2.0
	cm.radial_segments = 24
	cm.rings = 8
	shell.mesh = cm
	_shell_mat = ShaderMaterial.new()
	_shell_mat.shader = SHELL_SHADER
	_shell_mat.set_shader_parameter("main_color", main)
	_shell_mat.set_shader_parameter("accent_color", acc)
	_shell_mat.set_shader_parameter("hue_cycle", 1.0 if style == "prism" else 0.0)
	shell.material_override = _shell_mat
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.position = Vector3(0, 0.95, 0)
	aura_root.add_child(shell)

	# 3. sparkles rising around her
	_sparkles = CPUParticles3D.new()
	_sparkles.name = "AuraSparkles"
	_sparkles.amount = 48 if style in ["flame", "storm"] else 32
	_sparkles.lifetime = 1.4 if style != "flame" else 0.9
	_sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_sparkles.emission_ring_axis = Vector3.UP
	_sparkles.emission_ring_radius = 0.75
	_sparkles.emission_ring_inner_radius = 0.35
	_sparkles.emission_ring_height = 0.1
	_sparkles.direction = Vector3.UP
	_sparkles.spread = 12.0 if style != "storm" else 60.0
	_sparkles.gravity = Vector3(0, 1.2 if style == "flame" else 0.4, 0)
	_sparkles.initial_velocity_min = 0.6
	_sparkles.initial_velocity_max = 2.2 if style == "flame" else 1.4
	_sparkles.angular_velocity_min = -180.0
	_sparkles.angular_velocity_max = 180.0
	_sparkles.scale_amount_min = 0.5
	_sparkles.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(acc.r, acc.g, acc.b, 1.0))
	ramp.set_color(1, Color(main.r, main.g, main.b, 0.0))
	ramp.add_point(0.4, Color(main.r, main.g, main.b, 0.9))
	_sparkles.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.11, 0.11)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.vertex_color_use_as_albedo = true
	smat.albedo_texture = _star_texture()
	q.material = smat
	_sparkles.mesh = q
	_sparkles.position = Vector3(0, 0.1, 0)
	aura_root.add_child(_sparkles)

	# 4. little stars orbiting her
	_orbit = Node3D.new()
	_orbit.name = "AuraOrbit"
	_orbit.position = Vector3(0, 1.0, 0)
	aura_root.add_child(_orbit)
	var motes := 10 if style == "galaxy" else 6
	for i in motes:
		var mote := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.045 if i % 2 == 0 else 0.03
		sm.height = sm.radius * 2.0
		sm.radial_segments = 8; sm.rings = 4
		mote.mesh = sm
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.albedo_color = acc if i % 2 == 0 else main.lightened(0.3)
		mote.material_override = mm
		var ang := TAU * i / motes
		var rad := 0.85 + 0.12 * (i % 3)
		mote.position = Vector3(cos(ang) * rad, sin(ang * 2.0) * 0.5, sin(ang) * rad)
		_orbit.add_child(mote)

	# 5. a light that beats like club lights
	_light = OmniLight3D.new()
	_light.name = "AuraLight"
	_light.light_color = main
	_light.light_energy = 1.2
	_light.omni_range = 4.5
	_light.position = Vector3(0, 1.0, 0)
	aura_root.add_child(_light)

func _star_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 32
	tex.height = 32
	return tex

func aura_visible() -> bool:
	return aura_root != null and is_instance_valid(aura_root) and aura_root.visible

func _update_aura(delta: float) -> void:
	if aura_root == null or not is_instance_valid(aura_root):
		return
	var hidden := false
	if "in_vehicle" in player and player.in_vehicle:
		hidden = true
	aura_root.visible = not hidden
	var t := Time.get_ticks_msec() / 1000.0
	var beat := exp(-fmod(t * 118.0 / 60.0, 1.0) * 5.0)
	_aura_boost = maxf(0.0, _aura_boost - delta * 1.2)
	var flying := abilities != null and bool(abilities.get("flying"))
	var power := 1.0 + _aura_boost * 1.5 + (0.5 if flying else 0.0) + (0.6 if laser_active else 0.0)
	if _floor_mat != null:
		_floor_mat.set_shader_parameter("intensity", power)
	if _shell_mat != null:
		_shell_mat.set_shader_parameter("intensity", 0.6 + 0.35 * beat + _aura_boost)
	if _light != null:
		_light.light_energy = 0.9 + 1.4 * beat * power
		if String(equipped_aura()["style"]) == "prism":
			_light.light_color = Color.from_hsv(fmod(t * 0.2, 1.0), 0.7, 1.0)
	if _orbit != null:
		_orbit.rotate_y(delta * (1.6 + _aura_boost * 4.0))
		_orbit.scale = Vector3.ONE * (1.0 + 0.08 * beat)
	# the floor rings stay on the ground under her while she flies (fade with height)
	var floor_mi := aura_root.get_node_or_null("AuraFloor") as Node3D
	if floor_mi != null:
		floor_mi.visible = not flying or player.global_position.y < 40.0
	if String(equipped_aura()["style"]) == "storm":
		_storm_t -= delta
		if _storm_t <= 0.0 and abilities != null and abilities.has_method("_spawn_lightning"):
			_storm_t = randf_range(0.4, 1.1)
			var a := randf() * TAU
			var p := player.global_position + Vector3(0, 1.0, 0)
			abilities._spawn_lightning(p + Vector3(cos(a), 0.9, sin(a)) * 0.8, p + Vector3(cos(a + 1.2), -0.9, sin(a + 1.2)) * 0.8, BQHeroFX.pal("star", "hot"), 4)

func _on_ability_used(ability: String) -> void:
	if not is_active():
		return
	if ability in ["Star Nova", "Energy Burst", "Flight ON", "Enhanced Speed"] or ability.begins_with("Sword"):
		_aura_boost = 1.0

# ------------------------------------------------------------------ helpers
func _scene() -> Node:
	var s := get_tree().current_scene
	return s if s != null else get_tree().root

func _announce(text: String) -> void:
	if abilities != null and abilities.has_signal("ability_used"):
		abilities.ability_used.emit(text)

func _sfx_play(event: String, pos: Variant) -> void:
	var bank := get_node_or_null("/root/BQSfx")
	if bank != null and bank.has_method("play"):
		bank.play(event, pos)

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "StarKitHUD"
	hud.layer = 58
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	store_button = Button.new()
	store_button.name = "StarStoreButton"
	store_button.text = "STAR STORE"
	store_button.focus_mode = Control.FOCUS_NONE
	var accent := Color(1.0, 0.45, 0.78)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.02, 0.06, 0.9) if st != "pressed" else Color(0.45, 0.1, 0.3, 0.95)
		sb.border_color = accent
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		store_button.add_theme_stylebox_override(st, sb)
	store_button.add_theme_color_override("font_color", accent.lightened(0.3))
	store_button.add_theme_font_size_override("font_size", 14)
	store_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	store_button.position = Vector2(-128, 290)
	store_button.size = Vector2(114, 40)
	store_button.pressed.connect(func(): open_store())
	root.add_child(store_button)
