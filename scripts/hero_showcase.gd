extends SubViewportContainer
class_name BQHeroShowcase
## HERO SHOWCASE: on the character screen each hero fights on a lit stage instead of standing in a photo.
## The real hero model plays its moves one after another (sword combos, laser, powers, sniper shot) against
## two training dummies, with glowing effects, a slow orbiting camera and the name of each move.

signal move_shown(hero_id: String, move: String)

## Each move: clip candidates, the effect drawn with it, the caption and how long it lasts.
const MOVES := {
	"ziking": [
		{"clips": ["sword_draw", "sword_attack", "attack"], "fx": "slash", "name": "SWORD DRAW", "time": 1.3},
		{"clips": ["sword_attack", "attack"], "fx": "slash", "name": "CUT, CUT", "time": 1.4},
		{"clips": ["sword_heavy", "sword_attack", "attack"], "fx": "spin", "name": "SPIN SLASH", "time": 1.6},
		{"clips": ["command_wave", "power", "attack"], "fx": "aura", "name": "COMMANDER'S AURA", "time": 1.8},
		{"clips": ["shoot", "fire", "attack"], "fx": "sniper", "name": "BQ SNIPER", "time": 1.4},
		{"clips": ["victory", "salute", "idle"], "fx": "", "name": "ZIKING", "time": 1.6}],
	"star": [
		{"clips": ["takeoff", "jump"], "fx": "aura", "name": "TAKE OFF", "time": 1.2},
		{"clips": ["fly_forward", "fly"], "fx": "laser", "name": "STAR LASER", "time": 1.8},
		{"clips": ["energy_burst", "attack"], "fx": "bolt", "name": "HAND ENERGY", "time": 1.3},
		{"clips": ["attack", "rapid_strike"], "fx": "slash", "name": "STAR SWORD", "time": 1.3},
		{"clips": ["star_nova", "power", "attack"], "fx": "nova", "name": "STAR NOVA", "time": 1.9},
		{"clips": ["victory", "idle"], "fx": "aura", "name": "STAR", "time": 1.6}],
	"ella": [
		{"clips": ["attack", "kick"], "fx": "slash", "name": "TECH SABER", "time": 1.3},
		{"clips": ["shoot", "fire", "attack"], "fx": "tracer", "name": "RAIL CARBINE", "time": 1.3},
		{"clips": ["vanish", "power", "attack"], "fx": "nova", "name": "VANISH", "time": 1.6},
		{"clips": ["shoot", "fire", "attack"], "fx": "sniper", "name": "BQ SNIPER", "time": 1.4},
		{"clips": ["victory", "idle"], "fx": "", "name": "ELLA", "time": 1.5}],
	"ep": [
		{"clips": ["electric_strike", "attack"], "fx": "bolt", "name": "ELECTRIC STRIKE", "time": 1.3},
		{"clips": ["blade_shot", "attack"], "fx": "slash", "name": "ELECTRIC BLADES", "time": 1.3},
		{"clips": ["teleport", "dodge"], "fx": "nova", "name": "TELEPORT", "time": 1.2},
		{"clips": ["thunder_storm", "star_nova", "power"], "fx": "storm", "name": "THUNDER STORM", "time": 2.0},
		{"clips": ["victory", "idle"], "fx": "", "name": "EP", "time": 1.5}],
	"goodshina": [
		{"clips": ["tech_construct", "power", "attack"], "fx": "aura", "name": "TECH CONSTRUCT", "time": 1.6},
		{"clips": ["drone_command", "point_command", "power"], "fx": "bolt", "name": "DRONE COMMAND", "time": 1.4},
		{"clips": ["attack", "kick"], "fx": "slash", "name": "VOLT KATANA", "time": 1.3},
		{"clips": ["ring_teleport", "teleport", "dodge"], "fx": "nova", "name": "RING TELEPORT", "time": 1.4},
		{"clips": ["tech_overdrive", "power", "attack"], "fx": "storm", "name": "TECH OVERDRIVE", "time": 1.9},
		{"clips": ["victory", "idle"], "fx": "", "name": "GOODSHINA", "time": 1.5}]
}

var viewport: SubViewport
var stage: Node3D
var camera: Camera3D
var hero: Node3D
var anim: AnimationPlayer
var dummies: Array[Node3D] = []
var caption: Label
var hero_id := ""
var accent := Color(0.1, 0.55, 1.0)
var move_index := -1
var _move_left := 0.0
var _orbit := 0.0
var _fx: Array = []        # [node, life, max_life, kind]
var _floor_mat: StandardMaterial3D
var _key_light: OmniLight3D

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(viewport)
	_build_stage()
	caption = Label.new()
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -46
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 22)
	caption.add_theme_color_override("font_outline_color", Color.BLACK)
	caption.add_theme_constant_override("outline_size", 6)
	add_child(caption)

func _build_stage() -> void:
	stage = Node3D.new()
	viewport.add_child(stage)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.025, 0.05)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.5, 0.6)
	e.ambient_light_energy = 0.6
	e.glow_enabled = true
	e.glow_intensity = 1.1
	e.glow_bloom = 0.25
	env.environment = e
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.9
	stage.add_child(sun)
	_key_light = OmniLight3D.new()
	_key_light.position = Vector3(0, 2.6, 1.5)
	_key_light.omni_range = 7.0
	_key_light.light_energy = 2.0
	stage.add_child(_key_light)
	# glowing stage disc
	var disc := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.2; cyl.bottom_radius = 3.3; cyl.height = 0.12
	disc.mesh = cyl
	disc.position.y = -0.06
	_floor_mat = StandardMaterial3D.new()
	_floor_mat.albedo_color = Color(0.06, 0.07, 0.1)
	_floor_mat.emission_enabled = true
	_floor_mat.metallic = 0.6
	_floor_mat.roughness = 0.3
	disc.material_override = _floor_mat
	stage.add_child(disc)
	# two training dummies
	for i in 2:
		var d := Node3D.new()
		d.position = Vector3(-1.1 + 2.2 * i, 0, 2.6)
		# sparring partners: real gang models (no more capsule dummies)
		var spar_path := "res://assets/world/landly_city/models/enemies/thug_brawler_0%d.glb" % (2 + i)
		var spar := load(spar_path) as PackedScene if ResourceLoader.exists(spar_path) else null
		if spar != null:
			var body := spar.instantiate() as Node3D
			body.rotation.y = PI
			d.add_child(body)
			var aps := body.find_children("*", "AnimationPlayer", true, false)
			if not aps.is_empty() and (aps[0] as AnimationPlayer).has_animation("fight_idle"):
				var ap := aps[0] as AnimationPlayer
				ap.get_animation("fight_idle").loop_mode = Animation.LOOP_LINEAR
				ap.play("fight_idle")
		stage.add_child(d)
		dummies.append(d)
	camera = Camera3D.new()
	camera.fov = 42.0
	stage.add_child(camera)

## Put this hero on the stage and start their moves from the first.
func show_hero(id: String) -> void:
	if id == hero_id and hero != null:
		return
	hero_id = id
	if hero != null and is_instance_valid(hero):
		hero.queue_free()
	hero = null
	anim = null
	var style: Dictionary = BQCharacterPresentation.CHARACTER_STYLES.get(id, BQCharacterPresentation.CHARACTER_STYLES["ziking"])
	accent = style["accent"]
	_floor_mat.emission = accent * 0.35
	_key_light.light_color = accent.lerp(Color.WHITE, 0.5)
	var path := String(BQCharacterPresentation.MODEL_PATHS.get(id, ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var packed := load(path) as PackedScene
		if packed != null:
			hero = packed.instantiate() as Node3D
	if hero == null:
		hero = Node3D.new()
		var mi := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.3; cap.height = 1.8
		mi.mesh = cap
		mi.position.y = 0.9
		hero.add_child(mi)
	hero.name = "ShowcaseHero"
	stage.add_child(hero)
	anim = _find_anim(hero)
	if anim != null:
		for n in anim.get_animation_list():
			var a := anim.get_animation(n)
			if String(n).to_lower() in ["idle", "fly", "fly_forward", "run", "walk"]:
				a.loop_mode = Animation.LOOP_LINEAR
	move_index = -1
	_next_move()

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var f := _find_anim(c)
		if f != null:
			return f
	return null

func moves_for(id: String) -> Array:
	return MOVES.get(id, MOVES["ziking"])

func current_move() -> Dictionary:
	var list := moves_for(hero_id)
	return list[move_index] if move_index >= 0 and move_index < list.size() else {}

func _next_move() -> void:
	var list := moves_for(hero_id)
	move_index = (move_index + 1) % list.size()
	var mv: Dictionary = list[move_index]
	_move_left = float(mv["time"])
	caption.text = String(mv["name"])
	caption.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.35))
	if anim != null:
		var clip := _clip(mv["clips"])
		if not clip.is_empty():
			anim.play(clip, 0.15)
	_spawn_fx(String(mv["fx"]))
	move_shown.emit(hero_id, String(mv["name"]))

func _clip(candidates: Array) -> String:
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

func _add_fx(node: Node3D, life: float, kind: String) -> void:
	stage.add_child(node)
	_fx.append([node, life, life, kind])

func _hand() -> Vector3:
	return Vector3(0.25, 1.3, 0.35)

func _spawn_fx(kind: String) -> void:
	var target: Vector3 = dummies[randi() % dummies.size()].position + Vector3.UP * 1.1
	match kind:
		"slash", "spin":
			var t := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.95 if kind == "slash" else 1.6
			tor.outer_radius = 1.05 if kind == "slash" else 1.75
			t.mesh = tor
			t.material_override = _mat(accent.lerp(Color.WHITE, 0.4))
			t.position = Vector3(0, 1.1, 0.6 if kind == "slash" else 0.0)
			t.rotation_degrees = Vector3(0, 0, 25 if kind == "slash" else 0)
			t.scale = Vector3(1, 0.15, 1)
			_add_fx(t, 0.6, kind)
			_hit_all()
		"laser", "tracer", "sniper":
			var b := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			var w := 0.07 if kind == "laser" else (0.025 if kind == "tracer" else 0.04)
			cy.top_radius = w; cy.bottom_radius = w
			var from := _hand() + (Vector3.UP * 0.9 if kind == "laser" else Vector3.ZERO)
			var len := from.distance_to(target)
			cy.height = len
			b.mesh = cy
			var col := Color(1.0, 0.3, 0.75) if kind == "laser" else (Color(1, 0.85, 0.4) if kind == "tracer" else Color(0.85, 0.95, 1.0))
			b.material_override = _mat(col, 5.0)
			b.position = (from + target) * 0.5
			b.look_at_from_position(b.position, target, Vector3.UP)
			b.rotate_object_local(Vector3.RIGHT, PI / 2.0)
			_add_fx(b, 1.2 if kind == "laser" else 0.25, kind)
			_hit_dummy(target)
		"bolt":
			var s := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.18; sp.height = 0.36
			s.mesh = sp
			s.material_override = _mat(accent.lerp(Color.WHITE, 0.2), 6.0)
			s.position = _hand()
			s.set_meta("to", target)
			_add_fx(s, 0.5, "bolt")
		"nova", "aura", "storm":
			var r := MeshInstance3D.new()
			var tr := TorusMesh.new()
			tr.inner_radius = 0.4; tr.outer_radius = 0.5
			r.mesh = tr
			r.material_override = _mat(accent, 4.0)
			r.position.y = 0.1 if kind != "storm" else 2.6
			_add_fx(r, 1.0, kind)
			if kind != "aura":
				_hit_all()

func _hit_all() -> void:
	for d in dummies:
		_hit_dummy(d.position)

func _hit_dummy(at: Vector3) -> void:
	for d in dummies:
		if Vector2(d.position.x, d.position.z).distance_to(Vector2(at.x, at.z)) < 0.8:
			d.set_meta("shake", 0.4)

func _process(delta: float) -> void:
	if hero_id.is_empty() or not is_visible_in_tree():
		return
	_orbit += delta * 0.25
	var cam_pos := Vector3(sin(_orbit) * 2.0, 1.6, -4.6 + cos(_orbit) * 0.6)
	camera.look_at_from_position(cam_pos, Vector3(0, 1.0, 0.8), Vector3.UP)
	_floor_mat.emission_energy_multiplier = 0.8 + 0.6 * sin(Time.get_ticks_msec() * 0.006)
	_move_left -= delta
	if _move_left <= 0.0:
		_next_move()
	for d in dummies:
		var sh: float = d.get_meta("shake", 0.0)
		if sh > 0.0:
			sh = maxf(0.0, sh - delta)
			d.set_meta("shake", sh)
			d.rotation.x = sin(sh * 40.0) * sh * 0.5
		else:
			d.rotation.x = 0.0
	for i in range(_fx.size() - 1, -1, -1):
		var f: Array = _fx[i]
		var n: Node3D = f[0]
		f[1] -= delta
		var k := 1.0 - float(f[1]) / float(f[2])
		match String(f[3]):
			"slash":
				n.rotation_degrees.y = lerpf(-80.0, 80.0, k)
			"spin":
				n.rotation_degrees.y = k * 540.0
			"bolt":
				n.position = _hand().lerp(n.get_meta("to"), k)
				if f[1] <= 0.0:
					_hit_dummy(n.get_meta("to"))
			"nova", "storm":
				n.scale = Vector3.ONE * (1.0 + k * 6.0)
			"aura":
				n.scale = Vector3.ONE * (1.0 + 2.0 * sin(k * PI))
		var m := (n as MeshInstance3D).material_override as StandardMaterial3D
		if m != null:
			m.albedo_color.a = 0.9 * (1.0 - k * k)
		if f[1] <= 0.0:
			n.queue_free()
			_fx.remove_at(i)
