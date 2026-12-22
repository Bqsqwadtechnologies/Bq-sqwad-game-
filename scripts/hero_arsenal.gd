extends Node
class_name BQHeroArsenal
## Runs THE 100 HERO WEAPONS in Landly City (catalogue: scripts/hero_arsenal_catalog.gd).
## Every hero has two weapon buttons (W1 / W2 on the phone, keys 1 and 2 on a keyboard, LB / RB-click on
## a controller). Each button shows the weapon's picture from the owner's catalogue photo. Pressing it puts the
## weapon's 3D model in the hero's hand (W1 right hand, W2 left hand) and does exactly what the weapon's
## "job" says: combo, burn, freeze, stun, chain lightning, shield, team buff, comet, teleport, decoy ...
## Buying a weapon in the hero's store puts it on a free button straight away.

signal slots_changed
signal weapon_used(item_id: String, hits: int)

const ACTIONS := ["arsenal_a", "arsenal_b"]
const STORE_SCRIPT := preload("res://scripts/hero_arsenal_store.gd")
const HAND_NODE := ["ArsenalHandR", "ArsenalHandL"]

var player: CharacterBody3D
var abilities: Node
var store: Node
var _ready_at := [0, 0]
var _duration := [1.0, 1.0]
var _shield_until := 0
var _shield_block := 0.0
var _buff_until := 0
var _buff_mult := 1.0
var _invis_until := 0
var _phoenix_used := false
var _combo := [0, 0]
var _hide_hand_at := [0, 0]
var _goodshina_store_btn: Button

func _ready() -> void:
	add_to_group("bq_arsenal")
	player = get_parent() as CharacterBody3D
	abilities = player.get_node_or_null("AbilitySystem") if player != null else null
	_ensure_input("arsenal_a", [KEY_4, KEY_KP_4], JOY_BUTTON_DPAD_LEFT)
	_ensure_input("arsenal_b", [KEY_5, KEY_KP_5], JOY_BUTTON_DPAD_RIGHT)
	_ensure_input("arsenal_swap", [KEY_T, KEY_6])
	call_deferred("_setup")

static func _ensure_input(action: String, keys: Array, joy := -1) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
		for k in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		if joy >= 0:
			var jb := InputEventJoypadButton.new()
			jb.button_index = joy
			InputMap.action_add_event(action, jb)

func _setup() -> void:
	if player == null:
		return
	store = STORE_SCRIPT.new()
	store.name = "HeroArsenalStore"
	add_child(store)
	var s := _state()
	if s != null and s.has_signal("ar_inventory_changed"):
		s.ar_inventory_changed.connect(func(): slots_changed.emit())
	var cs := player.get_node_or_null("CharacterSystem")
	if cs != null and cs.has_signal("character_changed"):
		cs.character_changed.connect(func(_c): _on_hero_changed())
	_build_goodshina_store_button()
	slots_changed.connect(func(): _refresh_holster.call_deferred())
	_on_hero_changed()

func _state() -> Node:
	return get_node_or_null("/root/BQGameState")

func hero_id() -> String:
	var cs := player.get_node_or_null("CharacterSystem") if player != null else null
	return String(cs.get_active_character().get("id", "ziking")) if cs != null else "ziking"

func _on_hero_changed() -> void:
	for i in 2:
		_hide_hand(i)
	_shield_until = 0
	_buff_until = 0
	if _goodshina_store_btn != null:
		_goodshina_store_btn.visible = hero_id() == "goodshina"
	slots_changed.emit()

## How many of the 100 weapons the current hero owns (CHANGE WEAPON shows from 2).
func owned_count() -> int:
	var s := _state()
	if s == null:
		return 1
	var n := 0
	for id in s.ar_owned:
		var it := BQArsenalCatalog.find(String(id))
		if not it.is_empty() and String(it["hero"]) == hero_id():
			n += 1
	return n

## CHANGE WEAPON (HUD CHANGE button, T key, pause menu): the next owned weapon goes on W1 and
## the hero pulls it out.
func swap_weapon(from_menu := false) -> String:
	var s := _state()
	if s == null or not s.has_method("ar_cycle") or (not from_menu and _busy()):
		return ""
	var id := String(s.ar_cycle(hero_id()))
	var item := BQArsenalCatalog.find(id)
	if not item.is_empty():
		_show_in_hand(item, 0)
		if not from_menu and s.has_signal("notification_requested"):
			s.notification_requested.emit("WEAPON", String(item["name"]))
	return id

## Bought weapons "join" the hero (owner, 19 Dec): the weapon on W2 is carried across the hero's back,
## so a sniper bought for Ziking is visible on him. It is hidden while that weapon is in the hand.
const HOLSTER_NODE := "BQHolsteredWeapon"
func _refresh_holster() -> void:
	var sk := _skeleton()
	if sk == null:
		return
	var old := sk.get_node_or_null(HOLSTER_NODE)
	if old != null:
		old.free()
	var item := slot_item(1)
	if item.is_empty():
		return
	var idx := -1
	for n in ["spine.003", "spine.002", "mixamorig:Spine2", "Spine2", "chest", "Chest", "spine_03"]:
		idx = sk.find_bone(n)
		if idx >= 0:
			break
	if idx < 0:
		return
	var att := BoneAttachment3D.new()
	att.name = HOLSTER_NODE
	att.bone_name = sk.get_bone_name(idx)
	sk.add_child(att)
	var model := BQArsenalModels.build(item)
	att.add_child(model)
	var rest := sk.get_bone_global_rest(idx)
	# diagonal across the back, just behind the shoulder blades
	var t := Transform3D(Basis(Vector3.FORWARD, 0.7) * Basis(Vector3.RIGHT, 0.15), rest.origin + Vector3(0.0, 0.02, -0.17))
	model.transform = rest.affine_inverse() * t
	att.visible = hand_model(1) == null

func holster_model() -> Node:
	var sk := _skeleton()
	return sk.get_node_or_null(HOLSTER_NODE) if sk != null else null

## The weapon on button `slot` (0 = W1, 1 = W2), or {} when the button is empty.
func slot_item(slot: int) -> Dictionary:
	var s := _state()
	if s == null or not s.has_method("ar_slots"):
		return BQArsenalCatalog.find(BQArsenalCatalog.starter_id(hero_id())) if slot == 0 else {}
	var ids: Array = s.ar_slots(hero_id())
	return BQArsenalCatalog.find(String(ids[slot])) if slot < ids.size() else {}

func seconds_left(slot: int) -> float:
	return maxf(0.0, (_ready_at[slot] - Time.get_ticks_msec()) / 1000.0)

func cooldown_fraction(slot: int) -> float:
	return clampf(seconds_left(slot) / maxf(0.05, _duration[slot]), 0.0, 1.0)

func open_store(item_id := "") -> void:
	if store != null:
		store.open(hero_id(), item_id)

# ------------------------------------------------------------------ hooks used by player.gd / ability_system.gd
## player.gd multiplies incoming damage by this (shields block, Crown Shield / Firewall).
func damage_taken_multiplier() -> float:
	if Time.get_ticks_msec() < _shield_until:
		return maxf(0.0, 1.0 - _shield_block)
	return 1.0

func shield_active() -> bool:
	return Time.get_ticks_msec() < _shield_until

## Team / self damage buff (Command Blade, Overdrive Cannon).
func damage_multiplier() -> float:
	return _buff_mult if Time.get_ticks_msec() < _buff_until else 1.0

func is_invisible() -> bool:
	return Time.get_ticks_msec() < _invis_until

## Phoenix Blades: Star gets back up once with half health. Returns true when it saved her.
func try_phoenix_revive() -> bool:
	if _phoenix_used or hero_id() != "star":
		return false
	for i in 2:
		var it := slot_item(i)
		if not it.is_empty() and bool(it["params"].get("revive", false)):
			_phoenix_used = true
			return true
	return false

# ------------------------------------------------------------------ input
## Keyboard (4 / 5), controller (D-pad left / right) and the phone's W1 / W2 buttons all press the same
## two actions, so one check covers every device.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	for i in 2:
		if _hide_hand_at[i] > 0 and now >= _hide_hand_at[i]:
			_hide_hand(i)
		if Input.is_action_just_pressed(ACTIONS[i]):
			use_slot(i)
	if InputMap.has_action("arsenal_swap") and Input.is_action_just_pressed("arsenal_swap"):
		swap_weapon()

func _busy() -> bool:
	if player == null:
		return true
	if "defeated_state" in player and player.defeated_state:
		return true
	if "in_vehicle" in player and player.in_vehicle:
		return true
	for n in get_tree().get_nodes_in_group("bq_modal"):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			return true
	var ci := player.get_node_or_null("CityInteract")
	if ci != null and ci.get("in_car") != null:
		return true
	return false

## Uses the weapon on button `slot`. Returns the enemies it hit (tests use this).
func use_slot(slot: int) -> Array:
	var item := slot_item(slot)
	if item.is_empty() or _busy() or seconds_left(slot) > 0.0:
		return []
	var cd := float(item["cooldown"])
	_duration[slot] = cd
	_ready_at[slot] = Time.get_ticks_msec() + int(cd * 1000.0)
	_show_in_hand(item, slot)
	var hits := run_weapon(item, slot)
	_announce(String(item["name"]).to_upper())
	_sfx(item)
	weapon_used.emit(String(item["id"]), hits.size())
	return hits

# ------------------------------------------------------------------ what each weapon does
func run_weapon(item: Dictionary, slot := 0) -> Array:
	var p: Dictionary = item["params"]
	var col: Color = BQArsenalCatalog.palette(item)["glow"]
	var dmg := int(item["damage"])
	match String(item["kind"]):
		"melee":
			return _melee(item, p, dmg, col, slot)
		"shot":
			return _shot(item, p, dmg, col)
		"throw":
			return _throw(item, p, dmg, col)
		"area":
			return _area(item, p, dmg, col)
		"shield":
			_shield_until = Time.get_ticks_msec() + int(float(p.get("secs", 5)) * 1000.0)
			_shield_block = float(p.get("block", 1.0))
			if p.has("heal") and player.has_method("heal"):
				player.heal(int(p["heal"]))
			_bubble(col, float(p.get("secs", 5)))
			return []
		"buff":
			_start_buff(float(p.get("secs", 5)), float(p.get("mult", 1.3)), col)
			if bool(p.get("strike", false)):
				return _melee(item, {"range": 3.6}, dmg, col, slot)
			return []
		"whip":
			return _whip(p, dmg, col)
		"decoy":
			_decoy(float(p.get("secs", 6)), col)
			return _melee(item, {}, dmg, col, slot)
		"drone":
			_blade_drone(float(p.get("secs", 8)), dmg, col)
			return []
		"portal":
			_portal(float(p.get("dist", 12)), col)
			return []
	return []

func _forward() -> Vector3:
	var f := player.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD

func _targets(radius: float) -> Array:
	if abilities != null and abilities.has_method("_targets_in_radius"):
		return abilities._targets_in_radius(player, radius)
	return []

func _in_front(radius: float, arc_deg: float) -> Array:
	var out: Array = []
	var fwd := _forward()
	for t in _targets(radius):
		var off: Vector3 = (t as Node3D).global_position - player.global_position
		off.y = 0.0
		if arc_deg >= 359.0 or off.length() < 1.2 or rad_to_deg(fwd.angle_to(off.normalized())) <= arc_deg * 0.5:
			out.append(t)
	out.sort_custom(func(a, b): return player.global_position.distance_to(a.global_position) < player.global_position.distance_to(b.global_position))
	return out

func _aim_target(range_m: float) -> Node3D:
	var list := _in_front(range_m, 50.0)
	return list[0] as Node3D if not list.is_empty() else null

## enemy_type as text, "" when the target has none (citizens, remote heroes): String(null) is an error.
static func _etype(t: Node) -> String:
	var e = t.get("enemy_type") if t != null else null
	return str(e) if e != null else ""

func _is_boss(t: Node) -> bool:
	return _etype(t) in ["boss", "elite_guard"] or t.is_in_group("bosses")

func _is_tech(t: Node) -> bool:
	return _etype(t) in ["street_drone", "drone", "robot"]

func _night() -> bool:
	var dn := get_tree().get_first_node_in_group("bq_day_night")
	if dn != null and dn.has_method("is_night"):
		return dn.is_night()
	return false

## Deals the weapon's damage to one enemy with all its extras.
func _hit(t: Node, dmg: int, p: Dictionary, col: Color, kind := "blade") -> void:
	if not is_instance_valid(t):
		return
	var d := float(dmg)   # the team buff + hero ladder are applied in ability_system._deal
	d *= BQHeroPower.weapon_normalise(hero_id())
	if p.has("back"):
		var to_me: Vector3 = (player.global_position - (t as Node3D).global_position).normalized()
		var their_fwd: Vector3 = (t as Node3D).global_transform.basis.z
		if their_fwd.dot(to_me) < -0.2:
			d *= float(p["back"])
	if p.has("boss") and _is_boss(t):
		d *= float(p["boss"])
	if p.has("armor") and _is_boss(t):
		d *= float(p["armor"])
	if bool(p.get("robot", false)) and _is_tech(t):
		d *= 1.6
	if p.has("night") and _night():
		d *= float(p["night"])
	if p.has("air") and not player.is_on_floor():
		d *= float(p["air"])
	if is_invisible() or (abilities != null and abilities.get("hidden") == true):
		d *= float(p.get("ambush", 1.5))
		_invis_until = 0
	if abilities != null and abilities.has_method("_deal"):
		abilities._deal(t, int(d), kind)
	elif t.has_method("take_damage"):
		t.take_damage(int(d))
	if not is_instance_valid(t):
		return
	var n3 := t as Node3D
	if p.has("stun"):
		_control(t, float(p["stun"]))
	if p.has("freeze"):
		_control(t, float(p["freeze"]))
		_tint(n3, Color(0.6, 0.85, 1.0), float(p["freeze"]))
	if p.has("blind"):
		_control(t, float(p["blind"]))
		_flash(n3.global_position + Vector3.UP * 1.6, Color(1, 1, 0.9), 0.8)
	if p.has("hack"):
		_control(t, float(p["hack"]))
	if p.has("friendly"):
		_control(t, float(p["friendly"]))
		_tint(n3, Color(0.3, 1.0, 0.6), float(p["friendly"]))
	if p.has("disarm") and t.has_method("apply_suppression"):
		t.apply_suppression(float(p["disarm"]), player)
	if p.has("burn"):
		_burn(t, int(p["burn"]), col)
	if p.has("knock"):
		_knock(n3, float(p["knock"]))
	if bool(p.get("lift", false)):
		_lift(n3)
	if p.has("bolt"):
		_sky_bolt(n3.global_position, col)
		if abilities != null and abilities.has_method("_deal") and is_instance_valid(t):
			abilities._deal(t, int(p["bolt"]), "electric")
	if p.has("mark") or p.has("reveal"):
		n3.set_meta("bq_marked_until", Time.get_ticks_msec() + int(float(p.get("mark", p.get("reveal", 10))) * 1000.0))
		n3.add_to_group("bq_marked")
		_tint(n3, Color(1.0, 0.3, 0.3), float(p.get("mark", p.get("reveal", 10))))
	if p.has("heal") and player.has_method("heal") and String(p.get("heal_kind", "hit")) == "hit":
		player.heal(int(p["heal"]))

func _control(t: Node, secs: float) -> void:
	if secs > 0.0 and is_instance_valid(t) and t.has_method("apply_control"):
		t.apply_control(secs)

func _melee(item: Dictionary, p: Dictionary, dmg: int, col: Color, slot: int) -> Array:
	var reach := float(p.get("range", 3.4))
	var arc := float(p.get("arc", 120.0))
	if p.has("dash"):
		_dash(float(p["dash"]), col)
	if bool(p.get("tp", false)):
		var tgt := _aim_target(reach)
		if tgt != null:
			_teleport_to(tgt.global_position - _forward() * 1.6, col)
		reach = 3.4
	var hits_n := int(p.get("hits", 1))
	var victims := _in_front(reach, arc)
	if bool(p.get("wave", false)):
		victims = _in_front(reach + 6.0, 70.0)
		_wave(col, reach + 6.0)
	_slash_fx(col, arc, reach, hits_n)
	if victims.is_empty():
		return []
	var first: Node = victims[0]
	var hit_list: Array = [first] if arc < 150.0 else victims
	if p.has("chain"):
		hit_list = [first]
		var cur: Node3D = first
		for i in int(p["chain"]):
			var nxt: Node3D = null
			var best := 9.0
			for c in _targets(30.0):
				if hit_list.has(c):
					continue
				var dd := (c as Node3D).global_position.distance_to(cur.global_position)
				if dd < best:
					best = dd
					nxt = c
			if nxt == null:
				break
			_beam(cur.global_position + Vector3.UP, nxt.global_position + Vector3.UP, col)
			hit_list.append(nxt)
			cur = nxt
	if p.has("explode"):
		_burst(first.global_position, col, float(p["explode"]))
		for c in _targets(30.0):
			if (c as Node3D).global_position.distance_to(first.global_position) <= float(p["explode"]) and not hit_list.has(c):
				hit_list.append(c)
	for h in hits_n:
		var delay := h * (0.25 / maxf(1, hits_n) if bool(p.get("rapid", false)) else 0.12)
		for t in hit_list:
			if delay <= 0.0:
				_hit(t, dmg, p, col)
			else:
				get_tree().create_timer(delay).timeout.connect(_hit.bind(t, dmg, p, col))
	if p.has("invis"):
		_go_invisible(float(p["invis"]), col)
	if p.has("fire_ground"):
		_fire_ground(first.global_position, int(p["fire_ground"]), col)
	_combo[slot] = (_combo[slot] + 1) % 3
	return hit_list

func _shot(item: Dictionary, p: Dictionary, dmg: int, col: Color) -> Array:
	var range_m := float(p.get("range", 30.0))
	var count := int(p.get("count", 1))
	var out: Array = []
	var fwd := _forward()
	var from := _hand_pos()
	if bool(p.get("beam", false)):
		var tgts := _in_front(range_m, 24.0 if count == 1 else 60.0)
		for i in count:
			var dir := fwd.rotated(Vector3.UP, (i - (count - 1) * 0.5) * 0.25)
			_beam(from, from + dir * range_m, col, 0.25, 0.07)
		var hit_list: Array = tgts if bool(p.get("pierce", false)) else tgts.slice(0, 1)
		for t in hit_list:
			_hit(t, dmg, p, col, "energy")
		return hit_list
	var target := _aim_target(range_m)
	if target == null and abilities != null and abilities.has_method("_auto_aim_target") and bool(p.get("homing", false)):
		target = abilities._auto_aim_target(player, fwd)
	for i in count:
		var to: Vector3 = (target.global_position + Vector3.UP if target != null else from + fwd * range_m)
		_projectile(from, to, col, bool(p.get("arrow", false)), func():
			if target != null and is_instance_valid(target):
				_hit(target, dmg, p, col, "energy")
				if p.has("explode"):
					_burst(target.global_position, col, float(p["explode"]))
					for c in _targets(40.0):
						if c != target and is_instance_valid(c) and (c as Node3D).global_position.distance_to(target.global_position) <= float(p["explode"]):
							_hit(c, int(dmg * 0.6), {}, col, "energy")
				if p.has("chain"):
					for c in _targets(40.0):
						if c != target and (c as Node3D).global_position.distance_to(target.global_position) < 8.0:
							_beam(target.global_position + Vector3.UP, (c as Node3D).global_position + Vector3.UP, col)
							_hit(c, int(dmg * 0.7), {}, col, "electric")
							break
				if bool(p.get("tp", false)):
					_teleport_to(target.global_position - fwd * 1.8, col)
			elif p.has("explode"):
				_burst(to, col, float(p["explode"])))
		if target != null:
			out.append(target)
	if p.has("buff"):
		_start_buff(float(p["buff"].get("secs", 6)), float(p["buff"].get("mult", 1.3)), col)
	if p.has("team_fire") and target != null:
		for k in int(p["team_fire"]):
			get_tree().create_timer(0.35 + k * 0.3).timeout.connect(func():
				if is_instance_valid(target):
					_sky_bolt(target.global_position, Color(1, 0.6, 0.2))
					_hit(target, int(dmg * 0.4), {}, col, "energy"))
	return out

func _throw(item: Dictionary, p: Dictionary, dmg: int, col: Color) -> Array:
	var count := int(p.get("count", 1))
	var tgts := _in_front(26.0, 70.0)
	var out: Array = []
	var from := _hand_pos()
	for i in count:
		var t: Node3D = tgts[i % tgts.size()] if not tgts.is_empty() else null
		var to: Vector3 = t.global_position + Vector3.UP if t != null else from + _forward().rotated(Vector3.UP, (i - (count - 1) * 0.5) * 0.18) * 20.0
		var mesh := BQArsenalModels.build(item)
		mesh.scale = Vector3.ONE * 0.8
		get_tree().create_timer(i * 0.09).timeout.connect(func():
			_fly_object(mesh, from, to, bool(p.get("returns", false)), func():
				if t != null and is_instance_valid(t):
					_hit(t, dmg, p, col, "blade")
					if bool(p.get("lightning", false)):
						_sky_bolt(t.global_position, col)))
		if t != null and not out.has(t):
			out.append(t)
	return out

func _area(item: Dictionary, p: Dictionary, dmg: int, col: Color) -> Array:
	var radius := float(p.get("radius", 6.0))
	var centre := player.global_position
	if p.has("ahead"):
		centre += _forward() * float(p["ahead"])
	if bool(p.get("sky", false)):
		var t := _aim_target(30.0)
		centre = t.global_position if t != null else player.global_position + _forward() * 10.0
	var strikes := int(p.get("strikes", 0))
	var victims: Array = []
	for c in _targets(radius + absf((centre - player.global_position).length())):
		if (c as Node3D).global_position.distance_to(centre) <= radius:
			victims.append(c)
	var delay := float(p.get("charge", 0.0))
	if bool(p.get("sky", false)) and strikes == 0:
		_comet(centre, col)
		delay = 0.55
	if strikes > 0:
		for k in strikes:
			var spot := centre + Vector3(randf_range(-radius, radius) * 0.6, 0, randf_range(-radius, radius) * 0.6)
			if k < victims.size():
				spot = (victims[k] as Node3D).global_position
			get_tree().create_timer(k * 0.12).timeout.connect(_sky_bolt.bind(spot, col))
	if bool(p.get("quake", false)):
		_shake(0.6)
	get_tree().create_timer(delay).timeout.connect(func():
		_ring(centre, col, radius)
		for v in victims:
			_hit(v, dmg, p, col, "electric" if strikes > 0 else "energy"))
	return victims

func _whip(p: Dictionary, dmg: int, col: Color) -> Array:
	var t := _aim_target(14.0)
	var from := _hand_pos()
	if t == null:
		_beam(from, from + _forward() * 12.0, col, 0.25, 0.03)
		return []
	_beam(from, t.global_position + Vector3.UP, col, 0.3, 0.03)
	if bool(p.get("self", false)):
		_teleport_to(t.global_position - _forward() * 1.5, col, true)
	else:
		var dest := player.global_position + _forward() * 1.8
		dest.y = t.global_position.y
		var tw := t.create_tween()
		tw.tween_property(t, "global_position", dest, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_control(t, 1.2)
	_hit(t, dmg, p, col, "blade")
	return [t]

# ------------------------------------------------------------------ movement weapons
func _dash(dist: float, col: Color) -> void:
	if player.has_method("burst_forward"):
		player.burst_forward(dist / 0.22, 0.22)
	_trail(player.global_position + Vector3.UP, _forward(), dist, col)

func _safe_spot(to: Vector3) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP, to + Vector3.UP)
	# only walls and scenery stop a portal: people (enemies, citizens, team mates) are walked through
	var skip: Array[RID] = [player.get_rid()]
	var hit := {}
	for _i in 6:
		q.exclude = skip
		hit = space.intersect_ray(q)
		if hit.is_empty() or not (hit.get("collider") is CharacterBody3D or hit.get("collider") is RigidBody3D):
			break
		skip.append(hit["rid"])
		hit = {}
	if not hit.is_empty():
		to = (hit["position"] as Vector3) - (to - player.global_position).normalized() * 0.8 - Vector3.UP
	var down := PhysicsRayQueryParameters3D.create(to + Vector3.UP * 4.0, to + Vector3.DOWN * 6.0)
	down.exclude = [player.get_rid()]
	var g := space.intersect_ray(down)
	if not g.is_empty():
		to.y = (g["position"] as Vector3).y + 0.05
	else:
		to.y = player.global_position.y
	return to

func _teleport_to(to: Vector3, col: Color, slide := false) -> void:
	var dest := _safe_spot(to)
	_flash(player.global_position + Vector3.UP, col, 0.9)
	if slide:
		var tw := player.create_tween()
		tw.tween_property(player, "global_position", dest, 0.18)
	else:
		player.global_position = dest
	_flash(dest + Vector3.UP, col, 0.9)

func _portal(dist: float, col: Color) -> void:
	var a := player.global_position + _forward() * 1.4
	var b := _safe_spot(player.global_position + _forward() * dist)
	_portal_ring(a, col)
	_portal_ring(b, col)
	get_tree().create_timer(0.25).timeout.connect(func(): if is_instance_valid(player): player.global_position = b)

func _go_invisible(secs: float, col: Color) -> void:
	_invis_until = Time.get_ticks_msec() + int(secs * 1000.0)
	var pres := player.get_node_or_null("CharacterPresentation")
	if pres != null and pres.has_method("set_stealth"):
		pres.set_stealth(true)
		get_tree().create_timer(secs).timeout.connect(func():
			if is_instance_valid(pres) and not (abilities != null and abilities.get("hidden") == true):
				pres.set_stealth(false))
	_flash(player.global_position + Vector3.UP, col, 0.7)

func _start_buff(secs: float, mult: float, col: Color) -> void:
	_buff_until = Time.get_ticks_msec() + int(secs * 1000.0)
	_buff_mult = mult
	_ring(player.global_position, col, 8.0)
	_aura(col, secs)

# ------------------------------------------------------------------ the weapon in the hand
func _skeleton() -> Skeleton3D:
	var pres := player.get_node_or_null("CharacterPresentation")
	var m = pres.get("imported_model") if pres != null else null
	if not (m is Node3D and is_instance_valid(m)):
		return null
	var list := (m as Node3D).find_children("*", "Skeleton3D", true, false)
	return list[0] as Skeleton3D if not list.is_empty() else null

static func _hand_bone(sk: Skeleton3D, right: bool) -> int:
	var names := ["hand.R", "hand_r", "RightHand", "mixamorig:RightHand", "Hand.R", "hand_R"] if right else ["hand.L", "hand_l", "LeftHand", "mixamorig:LeftHand", "Hand.L", "hand_L"]
	for n in names:
		var i := sk.find_bone(n)
		if i >= 0:
			return i
	for i in sk.get_bone_count():
		var b := sk.get_bone_name(i).to_lower()
		if b.contains("hand") and (b.ends_with("r" if right else "l") or b.contains("right" if right else "left")):
			return i
	return -1

## OWNER FIX (19 Dec 2026): "his gun doesn't even show he's holding a gun" — the basic FIRE button now
## puts a real pistol in the hero's right hand (their own catalogue pistol, else Ella's Laser Pistol look).
func show_basic_gun() -> void:
	var pick: Dictionary = {}
	for it in BQArsenalCatalog.for_hero(hero_id()):
		if String(it.get("model", "")).begins_with("pistol"):
			pick = it
			break
	if pick.is_empty():
		pick = BQArsenalCatalog.find("ar_ella_10")
	if pick.is_empty():
		return
	var sk := _skeleton()
	if sk != null and sk.get_node_or_null(HAND_NODE[0]) != null:
		_hide_hand_at[0] = Time.get_ticks_msec() + 3500   # already holding one: keep it out longer
		return
	_show_in_hand(pick, 0)

func _show_in_hand(item: Dictionary, slot: int) -> void:
	_hide_hand(slot)
	var sk := _skeleton()
	if sk == null:
		return
	var idx := _hand_bone(sk, slot == 0)
	if idx < 0:
		return
	var att := BoneAttachment3D.new()
	att.name = HAND_NODE[slot]
	att.bone_name = sk.get_bone_name(idx)
	sk.add_child(att)
	var model := BQArsenalModels.build(item)
	att.add_child(model)
	var rest := sk.get_bone_global_rest(idx)
	var t: Transform3D = BQGrip.hand_grip(sk, idx)   # in the palm, not on the wrist
	t = t.translated_local(BQArsenalModels.hold_offset(item))
	model.transform = rest.affine_inverse() * t
	# hide the hero's own sword while an arsenal weapon is in that hand
	if slot == 0:
		for n in ["Ziking_Sword_Hand", "HeroBladeGear"]:
			var own := sk.get_parent().find_child(n, true, false) as Node3D
			if own != null:
				own.visible = false
	_hide_hand_at[slot] = Time.get_ticks_msec() + 3500
	var hol := sk.get_node_or_null(HOLSTER_NODE) as Node3D
	if hol != null and slot == 1:
		hol.visible = false

func _hide_hand(slot: int) -> void:
	_hide_hand_at[slot] = 0
	var sk := _skeleton()
	if sk == null:
		return
	var old := sk.get_node_or_null(HAND_NODE[slot])
	if old != null:
		old.queue_free()
	var hol := sk.get_node_or_null(HOLSTER_NODE) as Node3D
	if hol != null and slot == 1:
		hol.visible = true
	if slot == 0:
		var pres := player.get_node_or_null("CharacterPresentation")
		if pres != null and pres.has_method("_apply_sword_visibility"):
			pres._apply_sword_visibility()
		var blade := player.get_node_or_null("HeroBlade")
		if blade != null and blade.has_method("blade_visible"):
			var gear := sk.get_node_or_null("HeroBladeGear") as Node3D
			if gear != null:
				gear.visible = true

func hand_model(slot: int) -> Node:
	var sk := _skeleton()
	return sk.get_node_or_null(HAND_NODE[slot]) if sk != null else null

func _hand_pos() -> Vector3:
	return player.global_position + Vector3.UP * 1.3 + _forward() * 0.6

# ------------------------------------------------------------------ effects
func _scene() -> Node:
	return get_tree().current_scene if get_tree().current_scene != null else player.get_parent()

func _mat(c: Color, energy := 3.0, alpha := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _temp(mesh: Mesh, col: Color, at: Transform3D, life: float, grow := Vector3.ONE, energy := 3.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(col, energy)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scene().add_child(mi)
	mi.global_transform = at
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", grow, life)
	tw.tween_property(mi, "transparency", 1.0, life)
	tw.chain().tween_callback(mi.queue_free)
	return mi

func _slash_fx(col: Color, arc: float, reach: float, hits: int) -> void:
	for h in mini(hits, 4):
		get_tree().create_timer(h * 0.1).timeout.connect(func():
			if not is_instance_valid(player):
				return
			var t := TorusMesh.new()
			t.inner_radius = reach * 0.75
			t.outer_radius = reach * 0.82
			t.rings = 24
			t.ring_segments = 3
			var basis := Basis(Vector3.UP, player.rotation.y).rotated(_forward(), 0.4 * (1 if h % 2 == 0 else -1))
			var mi := _temp(t, col, Transform3D(basis.scaled(Vector3(1, 0.08, 1)), player.global_position + Vector3.UP * 1.1), 0.22, Vector3(1.15, 0.08, 1.15))
			mi.scale = Vector3(0.8, 0.08, 0.8))

func _ring(at: Vector3, col: Color, radius: float) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	t.rings = 32
	_temp(t, col, Transform3D(Basis.IDENTITY.scaled(Vector3(0.3, 0.2, 0.3)), at + Vector3.UP * 0.15), 0.45, Vector3(radius, 0.4, radius))

func _burst(at: Vector3, col: Color, radius: float) -> void:
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	_temp(s, col, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.3), at + Vector3.UP), 0.4, Vector3.ONE * radius * 2.0)

func _flash(at: Vector3, col: Color, size: float) -> void:
	_burst(at, col, size)

func _beam(a: Vector3, b: Vector3, col: Color, life := 0.18, width := 0.05) -> void:
	var len := a.distance_to(b)
	if len < 0.05:
		return
	var c := CylinderMesh.new()
	c.top_radius = width
	c.bottom_radius = width
	c.height = len
	c.radial_segments = 6
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	_temp(c, col, Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), life, Vector3(0.2, 1, 0.2), 4.0)

func _sky_bolt(at: Vector3, col: Color) -> void:
	var top := at + Vector3(randf_range(-1, 1), 16.0, randf_range(-1, 1))
	var prev := top
	for i in 5:
		var nxt := top.lerp(at, float(i + 1) / 5.0) + Vector3(randf_range(-0.7, 0.7), 0, randf_range(-0.7, 0.7)) * (0.0 if i == 4 else 1.0)
		_beam(prev, nxt, col.lightened(0.3), 0.25, 0.09)
		prev = nxt
	_burst(at, col, 1.6)

func _comet(at: Vector3, col: Color) -> void:
	var s := SphereMesh.new()
	s.radius = 0.6
	s.height = 1.2
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = _mat(col, 5.0, 1.0)
	_scene().add_child(mi)
	mi.global_position = at + Vector3(-6, 22, -6)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", at + Vector3.UP * 0.4, 0.55).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_burst(at, col, 5.0)
		_shake(0.35)
		mi.queue_free())

func _projectile(from: Vector3, to: Vector3, col: Color, arrow: bool, on_hit: Callable) -> void:
	var mi := MeshInstance3D.new()
	if arrow:
		var c := CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.05
		c.height = 0.9
		mi.mesh = c
	else:
		var s := SphereMesh.new()
		s.radius = 0.14
		s.height = 0.28
		mi.mesh = s
	mi.material_override = _mat(col, 5.0, 1.0)
	_scene().add_child(mi)
	mi.global_position = from
	var dir := (to - from).normalized()
	if arrow and dir.length() > 0.1:
		var x := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
		mi.global_basis = Basis(x, dir, x.cross(dir))
	var t := clampf(from.distance_to(to) / 45.0, 0.08, 1.2)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", to, t)
	tw.tween_callback(func():
		on_hit.call()
		_burst(to, col, 0.6)
		mi.queue_free())

func _fly_object(obj: Node3D, from: Vector3, to: Vector3, returns: bool, on_hit: Callable) -> void:
	if not is_instance_valid(player):
		return
	_scene().add_child(obj)
	obj.global_position = from
	var t := clampf(from.distance_to(to) / 30.0, 0.1, 1.0)
	var tw := obj.create_tween()
	tw.set_parallel(true)
	tw.tween_property(obj, "global_position", to, t)
	tw.tween_property(obj, "rotation:x", obj.rotation.x + TAU * 3.0, t)
	tw.chain().tween_callback(on_hit)
	if returns:
		tw.chain().tween_property(obj, "global_position", from, t)
	tw.chain().tween_callback(obj.queue_free)

func _wave(col: Color, length: float) -> void:
	var b := BoxMesh.new()
	b.size = Vector3(3.0, 1.2, 0.3)
	var fwd := _forward()
	var mi := _temp(b, col, Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), player.global_position + Vector3.UP + fwd), 0.45, Vector3(1.6, 1, 1))
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", mi.global_position + fwd * length, 0.45)

func _trail(from: Vector3, fwd: Vector3, length: float, col: Color) -> void:
	_beam(from, from + fwd * length, col, 0.35, 0.25)

func _bubble(col: Color, secs: float) -> void:
	var s := SphereMesh.new()
	s.radius = 1.2
	s.height = 2.4
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = _mat(col, 1.2, 0.22)
	mi.name = "ArsenalShield"
	player.add_child(mi)
	mi.position = Vector3.UP * 1.0
	get_tree().create_timer(secs).timeout.connect(func(): if is_instance_valid(mi): mi.queue_free())

func _aura(col: Color, secs: float) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.7
	t.outer_radius = 0.8
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = _mat(col, 3.0, 0.7)
	player.add_child(mi)
	mi.position = Vector3.UP * 0.1
	var tw := mi.create_tween().set_loops(int(secs / 0.6) + 1)
	tw.tween_property(mi, "position:y", 1.8, 0.6)
	tw.tween_property(mi, "position:y", 0.1, 0.0)
	get_tree().create_timer(secs).timeout.connect(func(): if is_instance_valid(mi): mi.queue_free())

func _portal_ring(at: Vector3, col: Color) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.1
	var fwd := _forward()
	_temp(t, col, Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)).rotated(Vector3.UP, 0) * Basis(Vector3.RIGHT, PI / 2), at + Vector3.UP * 1.1), 1.0, Vector3.ONE * 1.2)

func _fire_ground(at: Vector3, secs: int, col: Color) -> void:
	var c := CylinderMesh.new()
	c.top_radius = 1.6
	c.bottom_radius = 1.6
	c.height = 0.08
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = _mat(col, 3.0, 0.6)
	_scene().add_child(mi)
	mi.global_position = at + Vector3.UP * 0.05
	for k in secs:
		get_tree().create_timer(k + 0.5).timeout.connect(func():
			if not is_instance_valid(mi):
				return
			for c2 in _targets(40.0):
				if (c2 as Node3D).global_position.distance_to(at) < 1.9 and abilities != null:
					abilities._deal(c2, 8, "fire"))
	get_tree().create_timer(float(secs)).timeout.connect(func(): if is_instance_valid(mi): mi.queue_free())

func _burn(t: Node, per_tick: int, col: Color) -> void:
	for k in 3:
		get_tree().create_timer(0.6 * (k + 1)).timeout.connect(func():
			if is_instance_valid(t) and abilities != null and abilities.has_method("_deal") and not ("is_defeated" in t and t.is_defeated):
				abilities._deal(t, per_tick, "fire")
				_flash((t as Node3D).global_position + Vector3.UP, col, 0.35))

func _knock(t: Node3D, dist: float) -> void:
	var away := t.global_position - player.global_position
	away.y = 0.0
	if away.length() < 0.01:
		away = _forward()
	var dest := t.global_position + away.normalized() * dist
	var tw := t.create_tween()
	tw.tween_property(t, "global_position", dest, 0.25).set_ease(Tween.EASE_OUT)
	_control(t, 0.8)

func _lift(t: Node3D) -> void:
	var y := t.global_position.y
	var tw := t.create_tween()
	tw.tween_property(t, "global_position:y", y + 2.6, 0.3).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "global_position:y", y, 0.35).set_ease(Tween.EASE_IN)
	_control(t, 1.2)

func _tint(t: Node3D, col: Color, secs: float) -> void:
	var halo := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.8
	s.height = 2.2
	halo.mesh = s
	halo.material_override = _mat(col, 1.0, 0.25)
	t.add_child(halo)
	halo.position = Vector3.UP * 1.0
	get_tree().create_timer(minf(secs, 20.0)).timeout.connect(func(): if is_instance_valid(halo): halo.queue_free())

func _shake(amount: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var base := cam.h_offset
	var tw := cam.create_tween()
	for i in 6:
		tw.tween_property(cam, "h_offset", base + randf_range(-amount, amount) * 0.3, 0.04)
	tw.tween_property(cam, "h_offset", base, 0.04)

func _decoy(secs: float, col: Color) -> void:
	var pres := player.get_node_or_null("CharacterPresentation")
	var m = pres.get("imported_model") if pres != null else null
	if not (m is Node3D):
		return
	var copy := (m as Node3D).duplicate() as Node3D
	_scene().add_child(copy)
	copy.global_transform = (m as Node3D).global_transform
	copy.global_position += _forward().rotated(Vector3.UP, PI / 2) * 2.0
	copy.add_to_group("bq_decoy")
	for mi in copy.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).transparency = 0.35
	_flash(copy.global_position + Vector3.UP, col, 0.8)
	for t in _targets(18.0):
		_control(t, minf(secs, 3.0))
	get_tree().create_timer(secs).timeout.connect(func():
		if is_instance_valid(copy):
			_flash(copy.global_position + Vector3.UP, col, 0.6)
			copy.queue_free())

func _blade_drone(secs: float, dmg: int, col: Color) -> void:
	var item := {"id": "drone", "hero": hero_id(), "model": "drone_blade", "grade": "A"}
	var d := BQArsenalModels.build(item)
	d.name = "ArsenalBladeDrone"
	_scene().add_child(d)
	d.rotation = Vector3(PI / 2, 0, 0)
	var ticks := int(secs / 0.8)
	for k in ticks:
		get_tree().create_timer(k * 0.8).timeout.connect(func():
			if not (is_instance_valid(d) and is_instance_valid(player)):
				return
			var target := _aim_target(10.0)
			var spot := player.global_position + Vector3(1.3, 2.0, 0).rotated(Vector3.UP, k * 0.9)
			if target != null:
				spot = target.global_position + Vector3.UP * 1.2
				_hit(target, dmg, {}, col, "blade")
			var tw := d.create_tween()
			tw.tween_property(d, "global_position", spot, 0.3))
	d.global_position = player.global_position + Vector3(1.2, 2.0, 0)
	get_tree().create_timer(secs).timeout.connect(func(): if is_instance_valid(d): d.queue_free())

func _announce(text: String) -> void:
	if abilities != null and abilities.has_signal("ability_used"):
		abilities.ability_used.emit(text)

func _sfx(item: Dictionary) -> void:
	var sfx := get_node_or_null("/root/BQSfx")
	var p: Dictionary = item["params"]
	if sfx == null or not sfx.has_method("play") or bool(p.get("silent", false)):
		return
	var model := String(item["model"])
	var ev := "sword_slice"
	match String(item["kind"]):
		"shot":
			ev = "gun_rifle" if model == "rifle" else ("gun_pistol" if model.begins_with("pistol") else ("gun_heavy" if model == "cannon" else "laser"))
			if model == "bow":
				ev = "whoosh"
		"throw":
			ev = "whoosh"
		"area":
			ev = "thunder" if p.has("strikes") else ("electric_zap" if p.has("emp") else "explosion")
		"shield":
			ev = "force_field"
		"buff":
			ev = "force_field"
		"portal", "decoy":
			ev = "teleport"
		"drone":
			ev = "computer"
		"whip":
			ev = "whoosh"
		_:
			if model.begins_with("gauntlet") or model == "claws":
				ev = "punch_hit"
			elif p.has("chain") or p.has("bolt") or p.has("stun"):
				ev = "electric_zap"
	sfx.play(ev, player.global_position + Vector3.UP)

# ------------------------------------------------------------------ GOODSHINA STORE (power upgrades + her weapons)
var goodshina_store: BQGoodshinaStore

func open_goodshina_store() -> void:
	if goodshina_store != null:
		goodshina_store.open()

func _build_goodshina_store_button() -> void:
	goodshina_store = BQGoodshinaStore.new()
	goodshina_store.name = "GoodshinaStore"
	add_child(goodshina_store)
	goodshina_store.open_weapons.connect(func(): open_store())
	var layer := CanvasLayer.new()
	layer.name = "ArsenalHUD"
	layer.layer = 58
	add_child(layer)
	var b := Button.new()
	b.name = "GoodshinaStoreButton"
	b.text = "GOODSHINA STORE"
	b.focus_mode = Control.FOCUS_NONE
	var accent := Color(1.0, 0.88, 0.2)
	for st in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.06, 0.02, 0.9) if st != "pressed" else Color(0.4, 0.35, 0.05, 0.95)
		sb.border_color = accent
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", accent)
	b.add_theme_font_size_override("font_size", 13)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.position = Vector2(-150, 290)
	b.size = Vector2(136, 40)
	b.pressed.connect(open_goodshina_store)
	b.visible = false
	layer.add_child(b)
	_goodshina_store_btn = b
