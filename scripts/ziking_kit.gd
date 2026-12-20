extends Node
class_name BQZikingKit
## Ziking's kit in Landly City: the ZIKING STORE button, his equipped sword's own SKILL, the bought
## POWER, and what he wears (sword colours, cape / coat / sash, glasses).
## SKILL = G key or the sword-skill button. POWER = H key or the power button.

signal skill_cooldown_changed(remaining: float, duration: float)
signal power_cooldown_changed(remaining: float, duration: float)
signal gear_changed

const STORE_SCRIPT := preload("res://scripts/ziking_store.gd")
const GEAR_NODE := "ZikingGear"

var player: CharacterBody3D
var abilities: Node
var store: Node
var hud: CanvasLayer
var store_button: Button
var _skill_ready_at := 0
var _power_ready_at := 0
var _skill_duration := 1.0
var _power_duration := 1.0

func _ready() -> void:
	player = get_parent() as CharacterBody3D
	abilities = player.get_node_or_null("AbilitySystem") if player != null else null
	_ensure_input("ziking_skill", [KEY_G])
	_ensure_input("ziking_power", [KEY_H])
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
	store.name = "ZikingStore"
	add_child(store)
	_build_hud()
	var s := _state()
	if s != null and s.has_signal("zk_inventory_changed"):
		s.zk_inventory_changed.connect(_on_inventory_changed)
	var cs := player.get_node_or_null("CharacterSystem")
	if cs != null:
		cs.character_changed.connect(func(_c): call_deferred("_on_hero_changed"))
	_on_hero_changed()

func _state() -> Node:
	return get_node_or_null("/root/BQGameState")

func is_active() -> bool:
	var cs := player.get_node_or_null("CharacterSystem") if player != null else null
	return cs != null and String(cs.get_active_character().get("id", "")) == BQZikingCatalog.HERO_ID

func _on_hero_changed() -> void:
	if store_button != null:
		store_button.visible = is_active()
	if not is_active() and store != null and store.has_method("close"):
		store.close()
	apply_gear()

func _on_inventory_changed() -> void:
	if abilities != null and abilities.has_signal("weapon_changed"):
		abilities.weapon_changed.emit(abilities.current_weapon())
	apply_gear()

# ------------------------------------------------------------------ equipped items
func equipped(slot: String) -> Dictionary:
	var s := _state()
	if s == null or not s.has_method("zk_equipped_id"):
		return BQZikingCatalog.find(String(BQZikingCatalog.STARTER_EQUIPPED.get(slot, "")))
	return BQZikingCatalog.find(s.zk_equipped_id(slot))

func equipped_sword() -> Dictionary:
	var sw := equipped("sword")
	return sw if not sw.is_empty() else BQZikingCatalog.SWORDS[0]

func has_aura() -> bool:
	var s := _state()
	return is_active() and s != null and s.has_method("zk_owns") and s.zk_owns("power_commanders_aura")

## player.gd multiplies incoming damage by this.
func damage_taken_multiplier() -> float:
	return BQZikingCatalog.AURA_DAMAGE_TAKEN if has_aura() else 1.0

func skill_name() -> String:
	return String(equipped_sword().get("skill", "SKILL"))

func power_name() -> String:
	return String(equipped("power").get("name", ""))

func skill_seconds_left() -> float:
	return maxf(0.0, (_skill_ready_at - Time.get_ticks_msec()) / 1000.0)

func power_seconds_left() -> float:
	return maxf(0.0, (_power_ready_at - Time.get_ticks_msec()) / 1000.0)

# ------------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if not is_active() or event.is_echo():
		return
	if event.is_action_pressed("ziking_skill"):
		use_skill()
	elif event.is_action_pressed("ziking_power"):
		use_power()

func _process(_delta: float) -> void:
	if not is_active():
		return
	var sl := skill_seconds_left()
	skill_cooldown_changed.emit(sl, _skill_duration)
	power_cooldown_changed.emit(power_seconds_left(), _power_duration)

func _busy() -> bool:
	if player == null or not is_active():
		return true
	if "defeated_state" in player and player.defeated_state:
		return true
	if "in_vehicle" in player and player.in_vehicle:
		return true
	return false

func _forward() -> Vector3:
	var f := player.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD

func _targets(radius: float) -> Array:
	if abilities != null and abilities.has_method("_targets_in_radius"):
		return abilities._targets_in_radius(player, radius)
	return []

func _deal(t: Node, dmg: int, kind := "blade") -> void:
	if not is_instance_valid(t):
		return
	if abilities != null and abilities.has_method("_deal"):
		abilities._deal(t, dmg, kind)
	elif t.has_method("take_damage"):
		t.take_damage(dmg)

func _stun(t: Node, seconds: float) -> void:
	if seconds > 0.0 and is_instance_valid(t) and t.has_method("apply_control"):
		t.apply_control(seconds)

func _announce(text: String) -> void:
	if abilities != null and abilities.has_signal("ability_used"):
		abilities.ability_used.emit(text)

## Uses the equipped sword's own power. Returns the list of enemies hit (for tests).
func use_skill() -> Array:
	if _busy() or skill_seconds_left() > 0.0:
		return []
	var sw := equipped_sword()
	# draw the sword if a gun is in hand so the move reads clearly
	if abilities != null and abilities.has_method("is_sword_drawn") and not abilities.is_sword_drawn():
		var list: Array = abilities.get_weapons()
		for i in list.size():
			if BQAbilitySystem.is_ziking_sword(String(list[i])):
				abilities.select_weapon(i)
				break
	var dmg := int(sw["skill_damage"])
	if has_aura():
		dmg = int(round(dmg * BQZikingCatalog.AURA_SWORD_BONUS))
	var hit := run_effect(String(sw["skill_kind"]), dmg, float(sw["skill_radius"]), float(sw["stun"]), sw["glow"])
	_skill_duration = float(sw["skill_cooldown"])
	_skill_ready_at = Time.get_ticks_msec() + int(_skill_duration * 1000.0)
	_announce("Sword Heavy" if not hit.is_empty() else "Sword Heavy — miss")

	return hit

## Uses the equipped bought power. Opens the store on POWERS when none is equipped.
func use_power() -> Array:
	if _busy():
		return []
	var p := equipped("power")
	if p.is_empty():
		open_store("POWERS")
		return []
	if power_seconds_left() > 0.0:
		return []
	var hit: Array = []
	match String(p["kind"]):
		"mind_lock":
			var ts := _targets(float(p["radius"]))
			ts.sort_custom(func(a, b): return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
			for t in ts.slice(0, 4):
				_stun(t, float(p["stun"]))
				_beam(player.global_position + Vector3.UP * 1.7, t.global_position + Vector3.UP * 1.6, BQHeroFX.pal("ziking"))
				BQStarFX.ring(t, t.global_position, BQHeroFX.pal("ziking"), 1.2, 0.3)   # mind-lock halo on each locked enemy
				hit.append(t)
			_fx(BQHeroFX.pal("ziking"), 1.0)
		"gravity":
			hit = run_effect("pull", int(p["damage"]), float(p["radius"]), float(p["stun"]), BQHeroFX.pal("ziking", "deep"))
		"leap":
			hit = await _royal_leap(p)
		"freeze":
			for t in _targets(float(p["radius"])):
				_stun(t, float(p["stun"]))
				hit.append(t)
			_fx(BQHeroFX.pal("ziking", "hot"), 3.5)
		_:
			pass
	_power_duration = float(p.get("cooldown", 5.0))
	_power_ready_at = Time.get_ticks_msec() + int(_power_duration * 1000.0)
	_announce("Command Shockwave" if String(p["kind"]) != "leap" else "Sword Heavy")

	return hit

func _royal_leap(p: Dictionary) -> Array:
	player.velocity.y = 15.0
	_fx(BQHeroFX.pal("ziking", "accent"), 0.8)
	var t := 0.0
	await get_tree().create_timer(0.25).timeout
	while is_instance_valid(player) and not player.is_on_floor() and t < 2.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	if not is_instance_valid(player):
		return []
	return run_effect("ring", int(p["damage"]), float(p["radius"]), float(p["stun"]), BQHeroFX.pal("ziking", "accent"))

## Shared effect engine for sword skills and powers.
func run_effect(kind: String, dmg: int, radius: float, stun: float, color: Color) -> Array:
	var hit: Array = []
	var pos := player.global_position
	var fwd := _forward()
	match kind:
		"ring":
			for t in _targets(radius):
				_deal(t, dmg); _stun(t, stun); hit.append(t)
			_fx(color, radius / 2.4)
			_slash()
		"cone":
			for t in _targets(radius):
				var off: Vector3 = t.global_position - pos
				off.y = 0.0
				if off.length() < 1.0 or fwd.dot(off.normalized()) > 0.45:
					_deal(t, dmg); _stun(t, stun); hit.append(t)
			_wave(pos, fwd, radius, color, 2.6)
			_slash()
		"line":
			for t in _targets(radius + 1.0):
				var off: Vector3 = t.global_position - pos
				off.y = 0.0
				var along := off.dot(fwd)
				var side := (off - fwd * along).length()
				if along > -0.5 and along <= radius and side < 2.0:
					_deal(t, dmg); _stun(t, stun); hit.append(t)
			_spikes(pos, fwd, radius, color)
		"chain":
			var from := pos + Vector3.UP * 1.3
			var pool := _targets(radius)
			pool.sort_custom(func(a, b): return a.global_position.distance_to(pos) < b.global_position.distance_to(pos))
			var cur: Node3D = null
			for i in 5:
				var best: Node3D = null
				var bd := INF
				for t in pool:
					if hit.has(t):
						continue
					var d: float = (t.global_position - (cur.global_position if cur != null else pos)).length()
					if (cur == null or d <= 8.0) and d < bd:
						bd = d; best = t
				if best == null:
					break
				_beam(from, best.global_position + Vector3.UP * 1.2, color)
				_deal(best, dmg, "electric"); _stun(best, stun); hit.append(best)
				from = best.global_position + Vector3.UP * 1.2
				cur = best
			if hit.is_empty():
				_beam(from, from + fwd * 10.0, color)
		"dash":
			var dist := radius
			var space := player.get_world_3d().direct_space_state
			var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP, pos + Vector3.UP + fwd * radius)
			q.exclude = [player.get_rid()]
			q.collision_mask = 1
			var r := space.intersect_ray(q)
			if not r.is_empty() and not (r.collider as Node).has_method("take_damage"):
				dist = maxf(0.0, pos.distance_to(Vector3(r.position.x, pos.y, r.position.z)) - 0.8)
			for t in _targets(radius + 1.5):
				var off: Vector3 = t.global_position - pos
				off.y = 0.0
				var along := off.dot(fwd)
				if along > -0.5 and along <= dist + 1.5 and (off - fwd * along).length() < 2.0:
					_deal(t, dmg); _stun(t, stun); hit.append(t)
			_trail(pos, fwd, dist, color)
			player.global_position = pos + fwd * dist
			_slash()
		"pull":
			for t in _targets(radius):
				var t3 := t as Node3D
				var dir := (pos - t3.global_position)
				dir.y = 0.0
				if dir.length() > 2.0:
					var dest := pos - dir.normalized() * 1.8 + Vector3(0, t3.global_position.y - pos.y, 0)
					var tw := t3.create_tween()
					tw.tween_property(t3, "global_position", dest, 0.3)
				_deal(t, dmg); _stun(t, stun); hit.append(t)
			_fx(color, radius / 3.0)
			_fx(color.lightened(0.4), 0.8)
		"rain":
			var ts := _targets(radius)
			for wave in 3:
				for t in ts:
					if is_instance_valid(t):
						_falling_blade((t as Node3D).global_position, color)
				_rain_hit(ts, dmg, stun, wave * 0.35)
			hit = ts
			_fx(color, radius / 3.0)
	return hit

func _rain_hit(ts: Array, dmg: int, stun: float, delay: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
	for t in ts:
		if is_instance_valid(t):
			_deal(t, dmg); _stun(t, stun)

# ------------------------------------------------------------------ visuals
## Additive glow with capped energy: keeps the colour instead of blowing out to white.
func _mat(color: Color, energy := 1.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(color.r, color.g, color.b, 0.75)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

func _scene() -> Node:
	return get_tree().current_scene if get_tree() != null else null

func _fx(color: Color, scale_amount: float) -> void:
	if abilities != null and abilities.has_method("_spawn_power_fx"):
		abilities._spawn_power_fx(player, color, scale_amount)

func _slash() -> void:
	if abilities != null and abilities.has_method("_spawn_slash"):
		abilities._spawn_slash(player, equipped_sword()["glow"])

func _beam(a: Vector3, b: Vector3, color: Color) -> void:
	if abilities != null and abilities.has_method("_spawn_tracer"):
		BQHeroFX.beam(abilities, a, b, color, 0.16, 0.14)

func _spawn_temp(mesh: Mesh, color: Color, at: Transform3D, life: float, grow := Vector3.ONE) -> MeshInstance3D:
	var sc := _scene()
	if sc == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sc.add_child(mi)
	mi.global_transform = at
	var tw := mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", grow, life)
	tw.tween_property(mi, "transparency", 1.0, life)
	tw.chain().tween_callback(mi.queue_free)
	return mi

func _wave(from: Vector3, fwd: Vector3, length: float, color: Color, width: float) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(width, 1.2, 0.3)
	var basis := Basis.looking_at(-fwd, Vector3.UP)
	var mi := _spawn_temp(box, color, Transform3D(basis, from + Vector3.UP * 0.8 + fwd), 0.3, Vector3(2.0, 1.0, 1.0))
	if mi != null:
		var tw := mi.create_tween()
		tw.tween_property(mi, "global_position", from + Vector3.UP * 0.8 + fwd * length, 0.3)
	BQStarFX.sparks(abilities, from + Vector3.UP * 0.8 + fwd, color, 30, 14.0, 0.3, 0.09, -3.0, 25.0, fwd)

func _spikes(from: Vector3, fwd: Vector3, length: float, color: Color) -> void:
	var n := int(length / 1.5)
	for i in n:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.45
		cone.height = 1.4
		var p := from + fwd * (1.5 + i * 1.5) + Vector3.UP * 0.4
		_spawn_temp(cone, color, Transform3D(Basis.IDENTITY, p), 0.34 + i * 0.02, Vector3(1.0, 1.6, 1.0))
		if i % 2 == 0:
			BQHeroFX.burst(abilities, p, color, 0.5)

func _trail(from: Vector3, fwd: Vector3, length: float, color: Color) -> void:
	if length < 0.5:
		return
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 1.6, length)
	var basis := Basis.looking_at(-fwd, Vector3.UP)
	_spawn_temp(box, color, Transform3D(basis, from + fwd * (length * 0.5) + Vector3.UP), 0.35, Vector3(0.1, 1.0, 1.0))

func _falling_blade(at: Vector3, color: Color) -> void:
	var sc := _scene()
	if sc == null:
		return
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 1.4, 0.04)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = _mat(color, 5.0)
	sc.add_child(mi)
	mi.global_position = at + Vector3(randf_range(-0.6, 0.6), 7.0, randf_range(-0.6, 0.6))
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position:y", at.y + 0.6, 0.3)
	tw.tween_property(mi, "transparency", 1.0, 0.25)
	tw.tween_callback(mi.queue_free)

# ------------------------------------------------------------------ gear on the model
func _model() -> Node3D:
	var pres := player.get_node_or_null("CharacterPresentation") if player != null else null
	if pres == null:
		return null
	var m = pres.get("imported_model")
	return m if m is Node3D and is_instance_valid(m) else null

func _skeleton() -> Skeleton3D:
	var m := _model()
	if m == null:
		return null
	var list := m.find_children("*", "Skeleton3D", true, false)
	return list[0] as Skeleton3D if not list.is_empty() else null

## Recolours the sword model and puts on clothes and glasses. Safe to call any time.
func apply_gear() -> void:
	var sk := _skeleton()
	if sk == null:
		gear_changed.emit()
		return
	var old := sk.get_node_or_null(GEAR_NODE)
	if old != null:
		old.free()
	if not is_active():
		gear_changed.emit()
		return
	_paint_sword(sk)
	var root := Node3D.new()
	root.name = GEAR_NODE
	sk.add_child(root)
	var cloth := equipped("cloth")
	if not cloth.is_empty() and String(cloth["kind"]) != "none":
		_attach(sk, root, "chest", _build_cloth(cloth), "Cloth")
	var gl := equipped("glasses")
	if not gl.is_empty() and String(gl["kind"]) != "none":
		_attach(sk, root, "head", _build_glasses(gl), "Glasses")
	gear_changed.emit()

func _paint_sword(sk: Skeleton3D) -> void:
	var sw := equipped_sword()
	for node_name in ["Ziking_Sword_Hand", "Ziking_Sword_Back"]:
		var mi := sk.get_parent().find_child(node_name, true, false) as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var colors := {0: sw["metal"], 1: sw["edge"], 2: sw["glow"], 5: (sw["metal"] as Color).darkened(0.2)}
		for i in colors:
			if i >= mi.mesh.get_surface_count():
				continue
			var base := mi.mesh.surface_get_material(i)
			var m: StandardMaterial3D = (base.duplicate() if base is StandardMaterial3D else StandardMaterial3D.new())
			m.albedo_color = colors[i]
			if i == 2 or String(sw["grade"]) in ["S", "SS", "SSS"]:
				m.emission_enabled = true
				m.emission = colors[i]
				m.emission_energy_multiplier = 2.5 if i == 2 else 0.6
			mi.set_surface_override_material(i, m)

## Places `item` (built in model space at rest) so it follows `bone`.
func _attach(sk: Skeleton3D, root: Node3D, bone: String, item: Node3D, label: String) -> void:
	var idx := sk.find_bone(bone)
	if idx < 0:
		root.add_child(item)
		return
	var att := BoneAttachment3D.new()
	att.name = label + "_" + bone
	att.bone_name = bone
	root.add_child(att)
	att.add_child(item)
	item.transform = sk.get_bone_global_rest(idx).affine_inverse() * item.transform

func _solid(color: Color, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metal
	m.roughness = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	return mi

## Built in model space: Ziking faces +Z, shoulders at y 1.52, back at z -0.2.
func _build_cloth(c: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = String(c["id"])
	var main := _solid(c["color"])
	var trim := _solid(c["trim"], 0.6)
	match String(c["kind"]):
		"cape":
			n.add_child(_box(Vector3(0.52, 1.0, 0.03), Vector3(0, 1.02, -0.27), main, Vector3(deg_to_rad(-8), 0, 0)))
			n.add_child(_box(Vector3(0.54, 0.05, 0.035), Vector3(0, 0.53, -0.34), trim, Vector3(deg_to_rad(-8), 0, 0)))
			n.add_child(_box(Vector3(0.5, 0.07, 0.18), Vector3(0, 1.53, -0.15), main))     # over the shoulders
			n.add_child(_box(Vector3(0.06, 0.06, 0.04), Vector3(0.15, 1.5, 0.1), trim))      # clasps
			n.add_child(_box(Vector3(0.06, 0.06, 0.04), Vector3(-0.15, 1.5, 0.1), trim))
		"coat":
			for side in [-1.0, 1.0]:
				n.add_child(_box(Vector3(0.2, 0.62, 0.03), Vector3(0.13 * side, 0.6, -0.17), main, Vector3(deg_to_rad(-6), 0, 0)))
				n.add_child(_box(Vector3(0.03, 0.62, 0.032), Vector3(0.23 * side, 0.6, -0.17), trim, Vector3(deg_to_rad(-6), 0, 0)))
				n.add_child(_box(Vector3(0.03, 0.55, 0.2), Vector3(0.2 * side, 0.62, -0.03), main))
			n.add_child(_box(Vector3(0.44, 0.1, 0.36), Vector3(0, 1.5, -0.02), main))        # collar / shoulders
		"sash":
			n.add_child(_box(Vector3(0.1, 0.72, 0.03), Vector3(0, 1.22, 0.15), main, Vector3(0, 0, deg_to_rad(38))))
			n.add_child(_box(Vector3(0.1, 0.72, 0.03), Vector3(0, 1.22, -0.2), main, Vector3(0, 0, deg_to_rad(-38))))
			n.add_child(_box(Vector3(0.07, 0.07, 0.04), Vector3(-0.12, 1.08, 0.17), trim))
	return n

func _build_glasses(g: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = String(g["id"])
	var lens := _solid(g["lens"], 0.3)
	lens.roughness = 0.1
	if String(g["kind"]) in ["visor", "wrap"]:
		lens.emission_enabled = true
		lens.emission = g["lens"]
		lens.emission_energy_multiplier = 1.2
	var frame := _solid(g["frame"], 0.8)
	var y := 1.765
	var z := 0.128
	match String(g["kind"]):
		"aviator":
			for side in [-1.0, 1.0]:
				n.add_child(_box(Vector3(0.062, 0.048, 0.008), Vector3(0.042 * side, y, z), lens))
				n.add_child(_box(Vector3(0.008, 0.008, 0.11), Vector3(0.078 * side, y + 0.012, z - 0.055), frame))
			n.add_child(_box(Vector3(0.15, 0.007, 0.01), Vector3(0, y + 0.026, z), frame))
		"round":
			for side in [-1.0, 1.0]:
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.026; cyl.bottom_radius = 0.026; cyl.height = 0.008
				var mi := MeshInstance3D.new()
				mi.mesh = cyl; mi.material_override = lens
				mi.position = Vector3(0.04 * side, y, z); mi.rotation = Vector3(PI / 2, 0, 0)
				n.add_child(mi)
				n.add_child(_box(Vector3(0.007, 0.007, 0.11), Vector3(0.07 * side, y, z - 0.055), frame))
			n.add_child(_box(Vector3(0.03, 0.006, 0.008), Vector3(0, y + 0.006, z + 0.002), frame))
		"visor":
			n.add_child(_box(Vector3(0.17, 0.04, 0.01), Vector3(0, y, z + 0.004), lens))
			for side in [-1.0, 1.0]:
				n.add_child(_box(Vector3(0.01, 0.03, 0.11), Vector3(0.088 * side, y, z - 0.05), frame))
		"wrap":
			n.add_child(_box(Vector3(0.12, 0.036, 0.008), Vector3(0, y, z + 0.004), lens))
			for side in [-1.0, 1.0]:
				n.add_child(_box(Vector3(0.05, 0.034, 0.008), Vector3(0.075 * side, y, z - 0.02), lens, Vector3(0, deg_to_rad(35) * side, 0)))
				n.add_child(_box(Vector3(0.008, 0.01, 0.09), Vector3(0.09 * side, y + 0.01, z - 0.07), frame))
	return n

# ------------------------------------------------------------------ store + HUD
func open_store(tab := "", item_id := "") -> void:
	if store != null:
		store.open(tab, item_id)

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "ZikingKitHUD"
	hud.layer = 58
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	store_button = Button.new()
	store_button.name = "ZikingStoreButton"
	store_button.text = "ZIKING STORE"
	store_button.focus_mode = Control.FOCUS_NONE
	var accent := Color(1.0, 0.8, 0.3)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.05, 0.02, 0.9) if st != "pressed" else Color(0.4, 0.3, 0.1, 0.95)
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
