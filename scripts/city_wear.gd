extends Node3D
class_name BQCityWear
## Report step 8 — "lived-in" city: oil stains, tyre marks, cracks, dirt patches and puddles projected
## onto roads, pavements and plazas as Decals, so the ground is no longer perfectly clean.
## Generated textures (no image files), placed once by ray casts after the city has its collisions.
## MEDIUM: 90 decals, HIGH: 180, LOW / battery-saver renderer: none (Compatibility has no decals).

const AREA := 160.0
var _rng := RandomNumberGenerator.new()
var _tex := {}
var _placed := false
var _wait := 0.0
var placed_count := 0

func _ready() -> void:
	name = "CityWear"
	_rng.seed = 2727

func _physics_process(delta: float) -> void:
	if _placed:
		return
	_wait += delta
	if _wait < 0.6:
		return
	_placed = true
	set_physics_process(false)
	var gfx := get_node_or_null("/root/BQGraphics")
	var q: int = gfx.quality if gfx != null else 1
	if q == 0 or str(RenderingServer.get_current_rendering_method()) == "gl_compatibility":
		return
	_scatter(90 if q == 1 else 180)

func _scatter(count: int) -> void:
	var space := get_world_3d().direct_space_state
	var tries := 0
	while placed_count < count and tries < count * 6:
		tries += 1
		var p := Vector3(_rng.randf_range(-AREA, AREA), 40.0, _rng.randf_range(-AREA, AREA))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -60, 0)))
		if hit.is_empty():
			continue
		var at: Vector3 = hit["position"]
		var n: Vector3 = hit["normal"]
		if at.y > 1.2 or n.y < 0.9:
			continue                  # ground only: roads, pavements, plazas (not roofs or walls)
		_decal(at)

func _decal(at: Vector3) -> void:
	var d := Decal.new()
	var roll := _rng.randf()
	var kind := "oil" if roll < 0.35 else ("tyre" if roll < 0.55 else ("crack" if roll < 0.75 else ("dirt" if roll < 0.92 else "puddle")))
	d.texture_albedo = _texture(kind)
	var s := _rng.randf_range(1.2, 3.2)
	match kind:
		"tyre": d.size = Vector3(0.7, 1.0, _rng.randf_range(3.0, 7.0))
		"crack": d.size = Vector3(s * 1.3, 1.0, s * 1.3)
		"puddle":
			d.size = Vector3(s * 1.4, 1.0, s)
			d.texture_normal = _texture("puddle_n")
			d.normal_fade = 0.2
		_: d.size = Vector3(s, 1.0, s)
	d.albedo_mix = 1.0
	d.modulate = Color(1, 1, 1, _rng.randf_range(0.55, 0.9))
	d.upper_fade = 0.4
	d.lower_fade = 0.4
	d.distance_fade_enabled = true
	d.distance_fade_begin = 45.0
	d.distance_fade_length = 15.0
	d.cull_mask = 1
	add_child(d)
	d.global_position = at
	d.rotation.y = _rng.randf() * TAU
	placed_count += 1

func _texture(kind: String) -> Texture2D:
	if _tex.has(kind):
		return _tex[kind]
	var t: Texture2D
	if kind in ["oil", "dirt", "puddle"]:
		# soft irregular blob: noise masked by a radial falloff
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		var n := FastNoiseLite.new()
		n.seed = kind.hash()
		n.frequency = 0.045
		var col: Color = {"oil": Color(0.03, 0.03, 0.035), "dirt": Color(0.24, 0.2, 0.15), "puddle": Color(0.05, 0.07, 0.09)}[kind]
		for y in 128:
			for x in 128:
				var dx := (x - 64.0) / 64.0
				var dy := (y - 64.0) / 64.0
				var r := sqrt(dx * dx + dy * dy) + n.get_noise_2d(x, y) * 0.45
				var a := clampf(1.0 - smoothstep(0.45, 0.9, r), 0.0, 1.0)
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a * (0.75 if kind == "oil" else 0.6)))
		t = ImageTexture.create_from_image(img)
	elif kind == "puddle_n":
		var nt := NoiseTexture2D.new()
		var nn := FastNoiseLite.new()
		nn.frequency = 0.08
		nt.noise = nn
		nt.width = 128
		nt.height = 128
		nt.seamless = true
		nt.as_normal_map = true
		nt.bump_strength = 2.0
		t = nt
	elif kind == "tyre":
		var img := Image.create(32, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			var fade := sin(float(y) / 127.0 * PI)
			for x in 32:
				var on := (x > 3 and x < 11) or (x > 20 and x < 28)
				img.set_pixel(x, y, Color(0.02, 0.02, 0.02, (0.55 * fade) if on else 0.0))
		t = ImageTexture.create_from_image(img)
	else:   # crack: thin random branching lines
		var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 99
		for b in 5:
			var p := Vector2(64, 64)
			var dir := Vector2.from_angle(rng.randf() * TAU)
			for step in 70:
				dir = dir.rotated(rng.randf_range(-0.45, 0.45))
				p += dir
				if p.x < 1 or p.y < 1 or p.x > 126 or p.y > 126:
					break
				img.set_pixel(int(p.x), int(p.y), Color(0.05, 0.05, 0.05, 0.85))
				img.set_pixel(int(p.x) + 1, int(p.y), Color(0.08, 0.08, 0.08, 0.5))
		t = ImageTexture.create_from_image(img)
	_tex[kind] = t
	return t
