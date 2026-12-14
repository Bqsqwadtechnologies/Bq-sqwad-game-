extends RefCounted
class_name BQArsenalModels
## 3D models of the 100 hero weapons, built from shapes in each hero's catalogue-photo colours
## (BQArsenalCatalog.PALETTES). Every model is built standing up: grip at the origin, blade / barrel
## along +Y, flat side facing +Z. scripts/hero_arsenal.gd puts it in the hero's hand; the store spins it
## in the preview window.

static func build(item: Dictionary) -> Node3D:
	var pal := BQArsenalCatalog.palette(item)
	var root := Node3D.new()
	root.name = "Weapon_" + String(item.get("id", "x"))
	var m := {
		"metal": _mat(pal["metal"], 0.85, 0.28),
		"edge": _mat((pal["metal"] as Color).lightened(0.35), 0.95, 0.15),
		"dark": _mat(pal["dark"], 0.3, 0.6),
		"trim": _mat(pal["trim"], 0.9, 0.25),
		"glow": _glow(pal["glow"], 3.2),
		"soft": _glow(pal["glow"], 1.2, 0.55),
		"wood": _mat(Color(0.32, 0.2, 0.12), 0.0, 0.8),
	}
	var model := String(item.get("model", "sword"))
	var grade := BQArsenalCatalog.grade_rank(item)
	match model:
		"sword", "sword_glow", "sword_recon", "sword_thin", "sword_short", "sword_scales", "sword_rune", "sword_data", "sword_sonic":
			_sword(root, m, {"len": (0.62 if model == "sword_short" else (0.95 if model == "sword_thin" else 0.82)),
				"w": (0.03 if model == "sword_thin" else 0.075), "glow_line": grade >= 2 or model in ["sword_glow", "sword_data", "sword_sonic"],
				"guard": 0.22, "pommel": true, "scales": model == "sword_scales", "runes": model in ["sword_rune", "sword_data"]})
		"sword_flame":
			_sword(root, m, {"len": 0.85, "w": 0.075, "glow_line": true, "guard": 0.22, "pommel": true})
			_flames(root, m, 0.85)
		"sword_gold":
			m["metal"] = _mat(Color(0.92, 0.88, 0.8), 0.9, 0.2)
			_sword(root, m, {"len": 0.9, "w": 0.085, "glow_line": true, "guard": 0.3, "pommel": true, "wings": true})
			_halo(root, m, 0.55)
		"sword_crystal", "sword_holo":
			m["metal"] = _glow(m["glow"].albedo_color, 1.4, 0.55)
			_sword(root, m, {"len": 0.88, "w": 0.09, "glow_line": true, "guard": 0.18, "pommel": true, "crystal": true})
		"sword_shadow":
			m["metal"] = _mat(Color(0.05, 0.05, 0.06), 0.6, 0.4)
			_sword(root, m, {"len": 0.95, "w": 0.08, "glow_line": true, "guard": 0.26, "pommel": true, "spikes": true})
		"sword_curved":
			_curved(root, m, 0.8, false)
		"katana":
			_katana(root, m)
		"saber":
			_saber(root, m)
		"greatsword", "greatsword_gold", "greatsword_galaxy":
			if model == "greatsword_gold":
				m["metal"] = _mat(Color(0.82, 0.8, 0.76), 0.9, 0.25)
			if model == "greatsword_galaxy":
				m["metal"] = _glow(Color(0.25, 0.15, 0.55), 1.0, 1.0)
			_sword(root, m, {"len": 1.25, "w": 0.16, "glow_line": true, "guard": 0.36, "pommel": true, "runes": true, "grip": 0.32})
		"twin", "twin_fire":
			for side in [-1.0, 1.0]:
				var h := Node3D.new()
				h.position = Vector3(0.12 * side, 0, 0)
				h.rotation = Vector3(0, 0, -0.18 * side)
				root.add_child(h)
				_curved(h, m, 0.62, true)
			if model == "twin_fire":
				_flames(root, m, 0.6)
		"dagger", "dagger_shadow", "dagger_sun":
			_sword(root, m, {"len": 0.36, "w": 0.06, "glow_line": true, "guard": 0.14, "pommel": true, "gem": true})
			if model == "dagger_sun":
				_halo(root, m, 0.18)
		"dagger_pair":
			for side in [-1.0, 1.0]:
				var h := Node3D.new()
				h.position = Vector3(0.09 * side, 0, 0)
				h.rotation = Vector3(0, 0, -0.25 * side)
				root.add_child(h)
				_sword(h, m, {"len": 0.32, "w": 0.055, "glow_line": true, "guard": 0.1, "pommel": false})
				h.add_child(_part(_prism(Vector3(0.05, 0.16, 0.01)), m["soft"], Vector3(0, -0.2, 0), Vector3(0, 0, PI)))
		"axe":
			_axe(root, m)
		"hammer", "hammer_stone":
			_hammer(root, m, model == "hammer_stone")
		"mace":
			_mace(root, m)
		"spear":
			_spear(root, m)
		"staff_rock", "staff_orb":
			_staff(root, m, model == "staff_rock")
		"bow":
			_bow(root, m)
		"whip":
			_whip(root, m)
		"shield_round", "shield_kite", "shield_tech":
			_shield(root, m, model)
		"gauntlets", "gauntlet", "gauntlet_blades", "claws":
			_gauntlet(root, m, model)
		"pistol", "pistol_ghost":
			if model == "pistol_ghost":
				m["metal"] = _glow(Color(0.85, 0.9, 1.0), 0.6, 0.45)
			_gun(root, m, 0.26, 0.05, false)
		"blaster", "blaster_portal":
			_gun(root, m, 0.55, 0.085, true)
			if model == "blaster_portal":
				root.add_child(_part(_torus(0.07, 0.1), m["glow"], Vector3(0, 0.3, 0.02), Vector3(0, 0, 0)))
		"rifle":
			_gun(root, m, 0.78, 0.06, false, true)
		"cannon":
			_gun(root, m, 0.7, 0.14, true)
			root.add_child(_part(_cyl(0.1, 0.1, 0.2), m["glow"], Vector3(0, 0.62, 0.0)))
		"grenade":
			root.add_child(_part(_sphere(0.075), _mat(Color(0.33, 0.36, 0.22), 0.2, 0.7), Vector3(0, 0.08, 0)))
			root.add_child(_part(_cyl(0.025, 0.025, 0.05), m["metal"], Vector3(0, 0.17, 0)))
			root.add_child(_part(_torus(0.015, 0.025), m["metal"], Vector3(0.03, 0.2, 0), Vector3(0, 0, PI / 2)))
			root.add_child(_part(_torus(0.07, 0.079), m["glow"], Vector3(0, 0.08, 0)))
		"shuriken":
			for i in 4:
				var a := i * PI / 2.0
				root.add_child(_part(_prism(Vector3(0.07, 0.16, 0.012)), m["metal"], Vector3(sin(a) * 0.08, cos(a) * 0.08, 0), Vector3(0, 0, -a)))
			root.add_child(_part(_cyl(0.04, 0.04, 0.016), m["dark"], Vector3.ZERO, Vector3(PI / 2, 0, 0)))
			root.add_child(_part(_torus(0.045, 0.055), m["glow"], Vector3.ZERO, Vector3(PI / 2, 0, 0)))
		"drone_blade":
			_sword(root, m, {"len": 0.55, "w": 0.07, "glow_line": true, "guard": 0.12, "pommel": false})
			for side in [-1.0, 1.0]:
				root.add_child(_part(_cyl(0.012, 0.012, 0.22), m["dark"], Vector3(0.15 * side, 0.2, 0), Vector3(0, 0, PI / 2)))
				root.add_child(_part(_cyl(0.09, 0.09, 0.006), m["soft"], Vector3(0.26 * side, 0.22, 0)))
		_:
			_sword(root, m, {"len": 0.8, "w": 0.075, "glow_line": true, "guard": 0.2, "pommel": true})
	if grade >= 4:
		var light := OmniLight3D.new()
		light.light_color = m["glow"].albedo_color
		light.light_energy = 0.6
		light.omni_range = 1.4
		light.position = Vector3(0, 0.5, 0)
		root.add_child(light)
	return root

## Long weapons are held lower so the blade, not the grip, sticks out of the fist.
static func hold_offset(item: Dictionary) -> Vector3:
	var model := String(item.get("model", "sword"))
	if model.begins_with("shield"):
		return Vector3(0, -0.15, 0.06)
	if model in ["spear", "staff_rock", "staff_orb"]:
		return Vector3(0, -0.55, 0)
	if model.begins_with("gauntlet") or model == "claws" or model == "gauntlets":
		return Vector3(0, -0.12, 0)
	return Vector3.ZERO

# ------------------------------------------------------------------ weapon shapes
static func _grip(root: Node3D, m: Dictionary, length := 0.2) -> void:
	root.add_child(_part(_cyl(0.022, 0.024, length), m["dark"], Vector3(0, -length * 0.4, 0)))
	for i in 4:
		root.add_child(_part(_torus(0.02, 0.027), m["trim"], Vector3(0, -length * 0.8 + i * length / 4.0 + 0.02, 0)))

static func _sword(root: Node3D, m: Dictionary, o: Dictionary) -> void:
	var L: float = o.get("len", 0.8)
	var W: float = o.get("w", 0.075)
	var gl: float = o.get("grip", 0.2)
	_grip(root, m, gl)
	if o.get("pommel", true):
		root.add_child(_part(_sphere(0.035), m["trim"], Vector3(0, -gl * 0.85, 0)))
	if o.get("gem", false):
		root.add_child(_part(_sphere(0.022), _glow(Color(0.9, 0.1, 0.15), 2.0), Vector3(0, 0.03, 0.02)))
	var guard: float = o.get("guard", 0.2)
	root.add_child(_part(_box(Vector3(guard, 0.035, 0.05)), m["trim"], Vector3(0, 0.02, 0)))
	for side in [-1.0, 1.0]:
		root.add_child(_part(_sphere(0.022), m["trim"], Vector3(guard * 0.5 * side, 0.03, 0)))
		if o.get("wings", false):
			root.add_child(_part(_prism(Vector3(0.12, 0.16, 0.02)), m["trim"], Vector3(0.14 * side, 0.09, 0), Vector3(0, 0, -0.9 * side)))
	var body := L * 0.84
	var mat: Material = m["metal"]
	root.add_child(_part(_box(Vector3(W, body, 0.016)), mat, Vector3(0, 0.04 + body * 0.5, 0)))
	root.add_child(_part(_prism(Vector3(W, L - body, 0.016)), mat, Vector3(0, 0.04 + body + (L - body) * 0.5, 0)))
	for side in [-1.0, 1.0]:
		root.add_child(_part(_box(Vector3(0.008, body, 0.01)), m["edge"], Vector3((W * 0.5) * side, 0.04 + body * 0.5, 0)))
	if o.get("glow_line", false):
		root.add_child(_part(_box(Vector3(W * 0.22, body * 0.9, 0.019)), m["glow"], Vector3(0, 0.06 + body * 0.45, 0)))
	if o.get("runes", false):
		for i in 5:
			root.add_child(_part(_box(Vector3(W * 0.35, 0.03, 0.021)), m["trim"], Vector3(0, 0.14 + i * body * 0.16, 0)))
	if o.get("scales", false):
		root.add_child(_part(_cyl(0.004, 0.004, 0.2), m["trim"], Vector3(0, 0.12, 0.03), Vector3(0, 0, PI / 2)))
		for side in [-1.0, 1.0]:
			root.add_child(_part(_cyl(0.035, 0.035, 0.006), m["trim"], Vector3(0.1 * side, 0.06, 0.03)))
	if o.get("crystal", false):
		for i in 4:
			root.add_child(_part(_prism(Vector3(W * 0.7, 0.12, 0.03)), m["glow"], Vector3(W * 0.45 * (1 if i % 2 == 0 else -1), 0.18 + i * 0.16, 0), Vector3(0, 0, 0.5 * (1 if i % 2 == 0 else -1))))
	if o.get("spikes", false):
		for i in 3:
			root.add_child(_part(_prism(Vector3(0.04, 0.09, 0.014)), mat, Vector3(-W * 0.6, 0.25 + i * 0.2, 0), Vector3(0, 0, 0.9)))

static func _curved(root: Node3D, m: Dictionary, L: float, short_grip: bool) -> void:
	_grip(root, m, 0.12 if short_grip else 0.18)
	root.add_child(_part(_box(Vector3(0.12, 0.03, 0.045)), m["trim"], Vector3(0, 0.02, 0)))
	var segs := 6
	var prev := Vector3(0, 0.035, 0)
	for i in segs:
		var t := float(i + 1) / segs
		var p := Vector3(-0.16 * t * t, 0.035 + L * t, 0)
		var mid := (prev + p) * 0.5
		var d := p - prev
		var w := 0.07 * (1.0 - t * 0.55)
		var mi := _part(_box(Vector3(w, d.length() + 0.01, 0.015)) if i < segs - 1 else _prism(Vector3(w, d.length() + 0.02, 0.015)), m["metal"], mid, Vector3(0, 0, atan2(-d.x, d.y)))
		root.add_child(mi)
		root.add_child(_part(_box(Vector3(0.012, d.length(), 0.018)), m["glow"], mid + Vector3(w * 0.3, 0, 0), Vector3(0, 0, atan2(-d.x, d.y))))
		prev = p

static func _katana(root: Node3D, m: Dictionary) -> void:
	root.add_child(_part(_cyl(0.02, 0.02, 0.28), m["dark"], Vector3(0, -0.12, 0)))
	for i in 7:
		root.add_child(_part(_box(Vector3(0.045, 0.012, 0.045)), m["trim"], Vector3(0, -0.24 + i * 0.04, 0), Vector3(0, PI / 4, 0)))
	root.add_child(_part(_cyl(0.05, 0.05, 0.012), m["trim"], Vector3(0, 0.03, 0)))
	var prev := Vector3(0, 0.04, 0)
	for i in 8:
		var t := float(i + 1) / 8.0
		var p := Vector3(0.07 * t * t, 0.04 + 0.92 * t, 0)
		var mid := (prev + p) * 0.5
		var d := p - prev
		root.add_child(_part(_box(Vector3(0.04, d.length() + 0.008, 0.012)) if i < 7 else _prism(Vector3(0.04, d.length() + 0.02, 0.012)), m["metal"], mid, Vector3(0, 0, atan2(-d.x, d.y))))
		root.add_child(_part(_box(Vector3(0.008, d.length(), 0.015)), m["glow"], mid + Vector3(-0.016, 0, 0), Vector3(0, 0, atan2(-d.x, d.y))))
		prev = p

static func _saber(root: Node3D, m: Dictionary) -> void:
	root.add_child(_part(_cyl(0.026, 0.028, 0.26), m["metal"], Vector3(0, -0.08, 0)))
	for i in 3:
		root.add_child(_part(_torus(0.026, 0.034), m["dark"], Vector3(0, -0.16 + i * 0.07, 0)))
	root.add_child(_part(_cyl(0.034, 0.03, 0.04), m["dark"], Vector3(0, 0.06, 0)))
	root.add_child(_part(_cyl(0.018, 0.022, 0.9), m["glow"], Vector3(0, 0.53, 0)))
	root.add_child(_part(_cyl(0.035, 0.04, 0.92), m["soft"], Vector3(0, 0.53, 0)))

static func _flames(root: Node3D, m: Dictionary, L: float) -> void:
	for i in 6:
		var y := 0.15 + i * L * 0.14
		root.add_child(_part(_prism(Vector3(0.07, 0.18, 0.02)), m["soft"], Vector3(0.06 + 0.02 * (i % 2), y, 0), Vector3(0, 0, -0.5)))

static func _halo(root: Node3D, m: Dictionary, y: float) -> void:
	root.add_child(_part(_torus(0.11, 0.125), m["glow"], Vector3(0, y, 0), Vector3(PI / 2, 0, 0)))

static func _axe(root: Node3D, m: Dictionary) -> void:
	root.add_child(_part(_cyl(0.022, 0.028, 0.75), m["wood"] if m["dark"].albedo_color.v > 0.09 else m["dark"], Vector3(0, 0.2, 0)))
	root.add_child(_part(_box(Vector3(0.07, 0.12, 0.06)), m["dark"], Vector3(0, 0.52, 0)))
	var head := Node3D.new()
	head.position = Vector3(0.1, 0.5, 0)
	root.add_child(head)
	head.add_child(_part(_box(Vector3(0.16, 0.12, 0.022)), m["metal"], Vector3(0.0, 0, 0)))
	head.add_child(_part(_cyl(0.15, 0.15, 0.02), m["metal"], Vector3(0.1, 0, 0), Vector3(PI / 2, 0, 0)))
	head.add_child(_part(_box(Vector3(0.02, 0.28, 0.024)), m["edge"], Vector3(0.24, 0, 0)))
	head.add_child(_part(_box(Vector3(0.012, 0.22, 0.026)), m["glow"], Vector3(0.12, 0, 0)))
	root.add_child(_part(_prism(Vector3(0.06, 0.1, 0.02)), m["metal"], Vector3(-0.06, 0.52, 0), Vector3(0, 0, PI / 2)))

static func _hammer(root: Node3D, m: Dictionary, stone: bool) -> void:
	root.add_child(_part(_cyl(0.025, 0.03, 0.62), m["wood"] if stone else m["dark"], Vector3(0, 0.15, 0)))
	for i in 3:
		root.add_child(_part(_torus(0.026, 0.036), m["glow"] if not stone else m["trim"], Vector3(0, -0.05 + i * 0.12, 0)))
	var head_mat: Material = _mat(Color(0.42, 0.42, 0.42), 0.0, 0.95) if stone else m["metal"]
	root.add_child(_part(_box(Vector3(0.34, 0.18, 0.18)), head_mat, Vector3(0, 0.55, 0)))
	for side in [-1.0, 1.0]:
		root.add_child(_part(_box(Vector3(0.03, 0.2, 0.2)), m["dark"], Vector3(0.16 * side, 0.55, 0)))
	if not stone:
		root.add_child(_part(_box(Vector3(0.22, 0.03, 0.185)), m["glow"], Vector3(0, 0.55, 0)))
	else:
		root.add_child(_part(_box(Vector3(0.012, 0.16, 0.186)), _mat(Color(0.15, 0.15, 0.15), 0, 1), Vector3(0.05, 0.55, 0), Vector3(0, 0, 0.4)))

static func _mace(root: Node3D, m: Dictionary) -> void:
	root.add_child(_part(_cyl(0.022, 0.026, 0.55), m["dark"], Vector3(0, 0.12, 0)))
	root.add_child(_part(_sphere(0.1), m["metal"], Vector3(0, 0.5, 0)))
	for i in 10:
		var a := i * TAU / 10.0
		var up := 0.06 if i % 2 == 0 else -0.06
		var dir := Vector3(cos(a), up / 0.1, sin(a)).normalized()
		root.add_child(_part(_cyl(0.0, 0.025, 0.08), m["metal"], Vector3(0, 0.5, 0) + dir * 0.12, Vector3.ZERO, dir))
	root.add_child(_part(_sphere(0.13), m["soft"], Vector3(0, 0.5, 0)))

static func _spear(root: Node3D, m: Dictionary) -> void:
	root.add_child(_part(_cyl(0.018, 0.02, 1.5), m["dark"], Vector3(0, 0.55, 0)))
	for y in [0.2, 0.7, 1.1]:
		root.add_child(_part(_torus(0.019, 0.028), m["trim"], Vector3(0, y, 0)))
	root.add_child(_part(_prism(Vector3(0.09, 0.32, 0.02)), m["metal"], Vector3(0, 1.45, 0)))
	root.add_child(_part(_box(Vector3(0.016, 0.24, 0.024)), m["glow"], Vector3(0, 1.42, 0)))
	for side in [-1.0, 1.0]:
		root.add_child(_part(_prism(Vector3(0.05, 0.1, 0.016)), m["trim"], Vector3(0.05 * side, 1.29, 0), Vector3(0, 0, 0.7 * side)))
	root.add_child(_part(_cyl(0.0, 0.025, 0.08), m["metal"], Vector3(0, -0.24, 0), Vector3(PI, 0, 0)))

static func _staff(root: Node3D, m: Dictionary, rock: bool) -> void:
	root.add_child(_part(_cyl(0.02, 0.026, 1.4), m["wood"] if rock else m["dark"], Vector3(0, 0.5, 0)))
	if rock:
		for i in 5:
			root.add_child(_part(_box(Vector3(0.1, 0.09, 0.09)), _mat(Color(0.55, 0.5, 0.42), 0, 0.95), Vector3(randf_range(-0.04, 0.04), 1.22 + i * 0.05, randf_range(-0.03, 0.03)), Vector3(randf(), randf(), randf())))
	else:
		root.add_child(_part(_torus(0.08, 0.1), m["trim"], Vector3(0, 1.28, 0), Vector3(PI / 2, 0, 0)))
		root.add_child(_part(_sphere(0.07), m["glow"], Vector3(0, 1.28, 0)))
		root.add_child(_part(_sphere(0.12), m["soft"], Vector3(0, 1.28, 0)))
	for y in [0.1, 0.6]:
		root.add_child(_part(_torus(0.022, 0.032), m["glow"], Vector3(0, y, 0)))

static func _bow(root: Node3D, m: Dictionary) -> void:
	root.add_child(_part(_cyl(0.025, 0.025, 0.14), m["dark"], Vector3(0, 0, 0)))
	var prev := Vector3(0, 0.07, 0)
	for side in [1.0, -1.0]:
		prev = Vector3(0, 0.07 * side, 0)
		for i in 6:
			var t := float(i + 1) / 6.0
			var p := Vector3(-0.2 * t * t, (0.07 + 0.55 * t) * side, 0)
			var mid := (prev + p) * 0.5
			var d := p - prev
			root.add_child(_part(_box(Vector3(0.03 * (1.0 - t * 0.5), d.length() + 0.01, 0.025)), m["metal"] if i % 2 == 0 else m["trim"], mid, Vector3(0, 0, atan2(-d.x, d.y))))
			prev = p
	root.add_child(_part(_cyl(0.003, 0.003, 1.24), m["glow"], Vector3(-0.2, 0, 0)))

static func _whip(root: Node3D, m: Dictionary) -> void:
	_grip(root, m, 0.2)
	var p := Vector3(0, 0.02, 0)
	for i in 14:
		var a := i * 0.55
		var q := p + Vector3(sin(a) * 0.06, 0.06, cos(a) * 0.03)
		root.add_child(_part(_cyl(0.012 - i * 0.0006, 0.013 - i * 0.0006, 0.07), m["glow"] if i % 2 == 0 else m["dark"], (p + q) * 0.5, Vector3.ZERO, (q - p).normalized()))
		p = q

static func _shield(root: Node3D, m: Dictionary, model: String) -> void:
	var face := Node3D.new()
	face.position = Vector3(0, 0.15, 0.05)
	root.add_child(face)
	match model:
		"shield_round":
			face.add_child(_part(_cyl(0.32, 0.32, 0.04), m["metal"], Vector3.ZERO, Vector3(PI / 2, 0, 0)))
			face.add_child(_part(_torus(0.3, 0.33), m["dark"], Vector3(0, 0, 0.012), Vector3(PI / 2, 0, 0)))
			face.add_child(_part(_cyl(0.12, 0.12, 0.05), m["dark"], Vector3(0, 0, 0.01), Vector3(PI / 2, 0, 0)))
			face.add_child(_part(_box(Vector3(0.12, 0.1, 0.06)), m["glow"], Vector3(0, 0, 0.012)))
			for i in 8:
				var a := i * TAU / 8.0
				face.add_child(_part(_sphere(0.018), m["trim"], Vector3(cos(a) * 0.26, sin(a) * 0.26, 0.025)))
		"shield_kite":
			face.add_child(_part(_box(Vector3(0.5, 0.42, 0.04)), m["metal"], Vector3(0, 0.1, 0)))
			face.add_child(_part(_prism(Vector3(0.5, 0.36, 0.04)), m["metal"], Vector3(0, -0.29, 0), Vector3(0, 0, PI)))
			face.add_child(_part(_box(Vector3(0.36, 0.32, 0.045)), _mat(Color(0.12, 0.25, 0.6), 0.5, 0.4), Vector3(0, 0.08, 0.004)))
			face.add_child(_part(_box(Vector3(0.14, 0.08, 0.06)), m["trim"], Vector3(0, 0.12, 0.012)))
			for i in 3:
				face.add_child(_part(_prism(Vector3(0.04, 0.06, 0.06)), m["trim"], Vector3(-0.04 + i * 0.04, 0.19, 0.012)))
		_:
			face.add_child(_part(_box(Vector3(0.48, 0.5, 0.04)), m["dark"], Vector3(0, 0.05, 0)))
			face.add_child(_part(_prism(Vector3(0.48, 0.25, 0.04)), m["dark"], Vector3(0, -0.32, 0), Vector3(0, 0, PI)))
			face.add_child(_part(_box(Vector3(0.52, 0.03, 0.05)), m["glow"], Vector3(0, 0.3, 0)))
			for i in 3:
				face.add_child(_part(_box(Vector3(0.24, 0.035, 0.05)), m["glow"], Vector3(0, 0.1 - i * 0.08, 0.006)))
			face.add_child(_part(_box(Vector3(0.62, 0.72, 0.01)), m["soft"], Vector3(0, -0.02, 0.04)))

static func _gauntlet(root: Node3D, m: Dictionary, model: String) -> void:
	root.add_child(_part(_cyl(0.06, 0.055, 0.2), m["metal"], Vector3(0, -0.02, 0)))
	for i in 3:
		root.add_child(_part(_torus(0.058, 0.07), m["dark"] if model != "gauntlet" else m["glow"], Vector3(0, -0.08 + i * 0.06, 0)))
	root.add_child(_part(_box(Vector3(0.11, 0.1, 0.06)), m["metal"], Vector3(0, 0.12, 0)))
	for i in 4:
		var x := -0.04 + i * 0.027
		root.add_child(_part(_box(Vector3(0.022, 0.07, 0.03)), m["dark"], Vector3(x, 0.2, 0.01)))
		if model in ["claws", "gauntlet_blades"]:
			root.add_child(_part(_prism(Vector3(0.018, 0.16 if model == "claws" else 0.22, 0.01)), m["glow"] if model == "claws" else m["edge"], Vector3(x, 0.32, 0.02)))
	root.add_child(_part(_sphere(0.03), m["glow"], Vector3(0, 0.12, 0.035)))
	if model == "gauntlets":
		var other := Node3D.new()
		for c in root.get_children():
			other.add_child(c.duplicate())
		other.position = Vector3(0.16, 0, 0)
		root.add_child(other)

static func _gun(root: Node3D, m: Dictionary, L: float, thick: float, bulky: bool, scope := false) -> void:
	# grip at the origin, barrel pointing up (+Y)
	root.add_child(_part(_box(Vector3(0.04, 0.05, 0.11)), m["dark"], Vector3(0, -0.02, -0.04), Vector3(-0.3, 0, 0)))
	root.add_child(_part(_box(Vector3(thick, L, thick * 1.5)), m["metal"], Vector3(0, L * 0.38, 0.05)))
	root.add_child(_part(_box(Vector3(thick * 1.05, L * 0.6, 0.015)), m["glow"], Vector3(0, L * 0.4, 0.05 + thick * 0.76)))
	root.add_child(_part(_cyl(thick * 0.28, thick * 0.32, L * 0.35), m["dark"], Vector3(0, L * 0.88, 0.07)))
	root.add_child(_part(_torus(thick * 0.28, thick * 0.38), m["glow"], Vector3(0, L * 1.05, 0.07)))
	if bulky:
		root.add_child(_part(_cyl(thick * 0.9, thick * 0.9, L * 0.3), m["dark"], Vector3(0, L * 0.3, 0.06)))
		root.add_child(_part(_torus(thick * 0.85, thick), m["glow"], Vector3(0, L * 0.3, 0.06)))
	if L > 0.5:
		root.add_child(_part(_box(Vector3(thick * 0.7, L * 0.28, thick * 1.2)), m["dark"], Vector3(0, -0.06, 0.06)))  # stock
	if scope:
		root.add_child(_part(_cyl(0.022, 0.022, 0.2), m["dark"], Vector3(0, L * 0.45, 0.05 + thick + 0.03)))
		root.add_child(_part(_cyl(0.026, 0.026, 0.01), m["glow"], Vector3(0, L * 0.55, 0.05 + thick + 0.03)))

# ------------------------------------------------------------------ helpers
static func _mat(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

static func _glow(c: Color, energy: float, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if alpha < 1.0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func _part(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, up := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if up != Vector3.ZERO:
		var y := up.normalized()
		var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
		mi.basis = Basis(x, y, x.cross(y))
	else:
		mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

static func _prism(s: Vector3) -> PrismMesh:
	var p := PrismMesh.new()
	p.size = s
	return p

static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 12
	c.rings = 1
	return c

static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s

static func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 16
	t.ring_segments = 6
	return t
