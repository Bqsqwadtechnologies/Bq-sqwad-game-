extends Node3D
class_name BQHQHeroDisplay
## BQ SQWAD HQ plaza: a safe place where the heroes show off. Four lit training pads, each with a real
## hero model looping that hero's moves from BQHeroShowcase.MOVES (sword combos, lasers, lightning,
## sniper shots, novas) at a holographic target, with the move's name floating above.
## The hero you are playing is not on a pad (you are already here). No enemies come here (BQSafeZone).

const PADS := [Vector3(-5.6, 0, 31.0), Vector3(5.6, 0, 31.0), Vector3(-5.6, 0, 37.0), Vector3(5.6, 0, 37.0)]
const TARGET_REACH := 2.6

var stations: Array = []   # Dictionary per pad
var _player_hero := ""

func _ready() -> void:
	name = "HQHeroDisplay"
	_build.call_deferred()

func _hero_now() -> String:
	var p := get_tree().get_first_node_in_group("player")
	var cs := p.get_node_or_null("CharacterSystem") if p != null else null
	return String(cs.get_active_character().get("id", "ziking")) if cs != null else "ziking"

func _ground_y(at: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 12.0, at + Vector3.DOWN * 4.0)
	var hit := space.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else at.y + 0.1

var _recheck := 2.0

func _build() -> void:
	for st in stations:
		(st["root"] as Node).queue_free()
	stations.clear()
	_player_hero = _hero_now()
	var heroes: Array = []
	for id in ["ziking", "goodshina", "ep", "star", "ella"]:
		if id != _player_hero:
			heroes.append(id)
	for i in mini(PADS.size(), heroes.size()):
		_make_station(PADS[i], String(heroes[i]), i)

func _mat(c: Color, energy := 3.0, alpha := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _make_station(pos: Vector3, id: String, idx: int) -> void:
	var root := Node3D.new()
	root.name = "Pad_%s" % id
	add_child(root)
	root.global_position = Vector3(pos.x, _ground_y(pos) + 0.02, pos.z)
	# heroes face the middle of the plaza; targets stand between them and the walkway
	root.rotation.y = atan2(-signf(pos.x), 0.0)
	var style: Dictionary = BQCharacterPresentation.CHARACTER_STYLES.get(id, BQCharacterPresentation.CHARACTER_STYLES["ziking"])
	var accent: Color = style["accent"]
	var pad := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.25; cyl.bottom_radius = 1.32; cyl.height = 0.08
	pad.mesh = cyl
	pad.position.y = 0.04
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.05, 0.06, 0.09)
	pm.metallic = 0.6; pm.roughness = 0.3
	pm.emission_enabled = true; pm.emission = accent * 0.4
	pad.material_override = pm
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pad)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.28; tor.outer_radius = 1.36
	ring.mesh = tor
	ring.position.y = 0.09
	ring.material_override = _mat(accent, 3.0)
	root.add_child(ring)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.8, 0.6)
	light.light_color = accent.lerp(Color.WHITE, 0.5)
	light.light_energy = 1.4
	light.omni_range = 5.0
	root.add_child(light)
	# holographic practice target
	var target := Node3D.new()
	target.position = Vector3(0, 0, TARGET_REACH)
	root.add_child(target)
	var post := MeshInstance3D.new()
	var pc := CylinderMesh.new(); pc.top_radius = 0.05; pc.bottom_radius = 0.07; pc.height = 1.1
	post.mesh = pc; post.position.y = 0.55
	var postm := StandardMaterial3D.new(); postm.albedo_color = Color(0.2, 0.22, 0.26); postm.metallic = 0.8
	post.material_override = postm
	target.add_child(post)
	var holo := MeshInstance3D.new()
	var disc := CylinderMesh.new(); disc.top_radius = 0.42; disc.bottom_radius = 0.42; disc.height = 0.03
	holo.mesh = disc
	holo.rotation_degrees.x = 90.0
	holo.position.y = 1.35
	holo.material_override = _mat(Color(0.3, 0.9, 1.0), 2.0, 0.55)
	target.add_child(holo)
	# hero
	var hero: Node3D = null
	var anim: AnimationPlayer = null
	var path := String(BQCharacterPresentation.MODEL_PATHS.get(id, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			hero = packed.instantiate() as Node3D
	if hero == null:
		return
	hero.name = "Hero_%s" % id
	root.add_child(hero)
	anim = _find_anim(hero)
	if anim != null:
		for n in anim.get_animation_list():
			if String(n).to_lower() in ["idle", "fly", "fly_forward"]:
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 2.75, 0)
	label.font_size = 54
	label.pixel_size = 0.006
	label.outline_size = 10
	label.modulate = accent.lerp(Color.WHITE, 0.35)
	label.no_depth_test = false
	root.add_child(label)
	var st := {"id": id, "root": root, "hero": hero, "anim": anim, "label": label, "target": target,
		"holo": holo, "accent": accent, "move": -1, "left": 0.4 + idx * 0.55, "fx": []}
	stations.append(st)

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_anim(c)
		if f != null:
			return f
	return null

func _clip(anim: AnimationPlayer, candidates: Array) -> String:
	var names := anim.get_animation_list()
	for c in candidates:
		for n in names:
			if String(n).to_lower() == c:
				return n
	for c in candidates:
		for n in names:
			if String(n).to_lower().contains(c):
				return n
	return ""

func _next_move(st: Dictionary) -> void:
	var list: Array = BQHeroShowcase.MOVES.get(st["id"], BQHeroShowcase.MOVES["ziking"])
	st["move"] = (int(st["move"]) + 1) % list.size()
	var mv: Dictionary = list[st["move"]]
	st["left"] = float(mv["time"]) + 0.5
	(st["label"] as Label3D).text = "%s\n%s" % [String(st["id"]).to_upper(), String(mv["name"])]
	var anim: AnimationPlayer = st["anim"]
	if anim != null:
		var clip := _clip(anim, mv["clips"])
		if not clip.is_empty():
			anim.play(clip, 0.15)
	_fx(st, String(mv["fx"]))

func _fx(st: Dictionary, kind: String) -> void:
	if kind.is_empty():
		return
	var root: Node3D = st["root"]
	var accent: Color = st["accent"]
	var hand := Vector3(0.25, 1.3, 0.35)
	var tgt := Vector3(0, 1.35, TARGET_REACH)
	var node := MeshInstance3D.new()
	var life := 0.6
	match kind:
		"slash", "spin":
			var t := TorusMesh.new()
			t.inner_radius = 0.95 if kind == "slash" else 1.5
			t.outer_radius = 1.05 if kind == "slash" else 1.62
			node.mesh = t
			node.material_override = _mat(accent.lerp(Color.WHITE, 0.4))
			node.position = Vector3(0, 1.1, 0.6 if kind == "slash" else 0.0)
			node.scale = Vector3(1, 0.15, 1)
		"laser", "tracer", "sniper":
			var cy := CylinderMesh.new()
			var w := 0.07 if kind == "laser" else (0.025 if kind == "tracer" else 0.04)
			cy.top_radius = w; cy.bottom_radius = w
			var from := hand + (Vector3.UP * 0.9 if kind == "laser" else Vector3.ZERO)
			cy.height = from.distance_to(tgt)
			node.mesh = cy
			var col := Color(1.0, 0.3, 0.75) if kind == "laser" else (Color(1, 0.85, 0.4) if kind == "tracer" else Color(0.85, 0.95, 1.0))
			node.material_override = _mat(col, 5.0)
			node.position = (from + tgt) * 0.5
			root.add_child(node)
			node.look_at(root.to_global(tgt), Vector3.UP)
			node.rotate_object_local(Vector3.RIGHT, PI / 2.0)
			life = 1.2 if kind == "laser" else 0.3
			(st["fx"] as Array).append([node, life, life, kind])
			st["shake"] = 0.4
			return
		"bolt":
			var sp := SphereMesh.new(); sp.radius = 0.18; sp.height = 0.36
			node.mesh = sp
			node.material_override = _mat(accent.lerp(Color.WHITE, 0.2), 6.0)
			node.position = hand
			node.set_meta("from", hand); node.set_meta("to", tgt)
			life = 0.5
		_:
			var tr := TorusMesh.new(); tr.inner_radius = 0.4; tr.outer_radius = 0.5
			node.mesh = tr
			node.material_override = _mat(accent, 4.0)
			node.position.y = 0.12 if kind != "storm" else 2.6
			life = 1.0
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	(st["fx"] as Array).append([node, life, life, kind])
	if kind != "aura":
		st["shake"] = 0.4

func _process(delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	# only animate when someone is near enough to see it (keeps the game light)
	if p != null and Vector2(p.global_position.x, p.global_position.z).distance_to(Vector2(BQSafeZone.CENTER.x, BQSafeZone.CENTER.z)) > 70.0:
		return
	_recheck -= delta
	if _recheck <= 0.0:
		_recheck = 2.0
		if _hero_now() != _player_hero:
			_build()   # you switched hero: whoever you were joins the display
			return
	for st in stations:
		st["left"] = float(st["left"]) - delta
		if float(st["left"]) <= 0.0:
			_next_move(st)
		var holo: Node3D = st["holo"]
		var sh := float(st.get("shake", 0.0))
		if sh > 0.0:
			sh = maxf(0.0, sh - delta)
			st["shake"] = sh
			holo.scale = Vector3.ONE * (1.0 + sin(sh * 40.0) * sh * 0.6)
		else:
			holo.scale = Vector3.ONE
		var fx: Array = st["fx"]
		for i in range(fx.size() - 1, -1, -1):
			var f: Array = fx[i]
			var n: Node3D = f[0]
			f[1] = float(f[1]) - delta
			var k := 1.0 - float(f[1]) / float(f[2])
			match String(f[3]):
				"slash": n.rotation_degrees.y = lerpf(-80.0, 80.0, k)
				"spin": n.rotation_degrees.y = k * 540.0
				"bolt": n.position = (n.get_meta("from") as Vector3).lerp(n.get_meta("to"), k)
				"nova", "storm": n.scale = Vector3.ONE * (1.0 + k * 3.0)
				"aura": n.scale = Vector3.ONE * (1.0 + k * 1.6)
			var mat := (n as MeshInstance3D).material_override as StandardMaterial3D
			if mat != null:
				mat.albedo_color.a = 0.9 * (1.0 - k)
			if float(f[1]) <= 0.0:
				n.queue_free()
				fx.remove_at(i)
