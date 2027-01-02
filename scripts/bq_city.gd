extends Node3D
class_name BQCity
## LANDLY CITY v3 (26 Dec 2026, owner: "these are not real 3D, I need real 3D design").
## v2 used cartoon Kenney blocks. v3 keeps the same street plan but every surface is now a REAL PHOTO:
##  * building facades, asphalt, pavements, lawns, roof tiles, bark and steel are photo-scanned CC0 PBR
##    materials from ambientCG (assets/city/real/, LICENSE.txt) with normal maps + night window glow;
##  * houses / shop windows / tree canopies are composed from those same photos (tools/ai/compose_city_textures.py);
##  * benches, roller-shutter doors and street utility boxes are CC0 photo-scanned models from Poly Haven;
##  * traffic uses the game's own real-proportion car models (assets/cast/vehicles).
## No Blender. All building geometry is generated here as true 3D volumes (setback towers, podiums,
## cornices, rooftop plant rooms, gable roofs, awnings, warehouses, containers, tanks).
##
## PHONE SAFETY: geometry is merged into ONE mesh per (120 m chunk x material), so a whole chunk costs ~20
## draw calls; chunk meshes have visibility ranges; collision is plain boxes; the only per-frame work is a
## once-a-second night-glow check. No lights except the day/night system's pooled lamp lights.
##
## LAYOUT (metres, y up, -Z north): square grid of 8 m roads at x/z = +-72, +-120, +-168, +-216, +-264.
##  * CENTRAL PARK (|x|,|z| < 68): lawns, paved cross paths, fountain plaza, pond, trees. Hero spawn,
##    mission points, helicopter pad and taxi / convoy destinations are here and kept clear.
##  * BOULEVARD: shop fronts + cafe terraces.  * DOWNTOWN: towers.  * MIDTOWN: offices / shops.
##  * SUBURBS (west): houses with gardens.  * INDUSTRIAL (east): warehouses, containers, tanks.

const TEX := "res://assets/city/real/"
const PROPS := "res://assets/city/props/"
const ROADS: Array[float] = [-264.0, -216.0, -168.0, -120.0, -72.0, 72.0, 120.0, 168.0, 216.0, 264.0]
const HALF_ROAD := 4.0
const EDGE := 264.0
const PARK := 68.0
const SIDEWALK := 3.0
const CURB := 0.07
const CHUNK := 120.0
## spots that must stay open (spawn, enemies of the main scene, helicopter, taxi / convoy destinations, cars)
const KEEP_CLEAR: Array[Vector3] = [
	Vector3(0, 0, -34), Vector3(30, 0, 32), Vector3(-30, 0, -28), Vector3(34, 0, -26), Vector3(-44, 0, -44),
	Vector3(-36, 0, -36), Vector3(26, 0, -26), Vector3(30, 0, -20), Vector3(0, 0, 42), Vector3(38, 0, 38),
	Vector3(-38, 0, 38), Vector3(-55, 0, 45), Vector3(-58, 0, -42), Vector3(55, 0, -48), Vector3(3.6, 0, -47),
	Vector3(7.6, 0, -27), Vector3(-7.6, 0, -44), Vector3(7.6, 0, -62), Vector3(26, 0, 7.6), Vector3(-7.6, 0, -18),
	Vector3(-26, 0, -7.6), Vector3(-20, 0, -60), Vector3(60, 0, 20), Vector3(20, 0, 60), Vector3(-60, 0, 20),
	Vector3(60, 0, -10)]
## MISSION PLAZAS (28 Dec 2026): Tier 35-50 sites were moved onto the city map; the city leaves these spots as
## open paved squares (no building) so mission gates, bosses, bombs and convoys stand in the open.
## [centre, radius] - keep in sync with the consts in scripts/tierNN_mission.gd (tests/mission_sites_test.gd checks).
const MISSION_SITES := [
	[Vector3(192, 0, 72), 52.0],                                                               # T35 hall + gates + lieutenants
	[Vector3(-120, 0, -140), 22.0], [Vector3(-176, 0, -85), 14.0], [Vector3(-176, 0, -145), 14.0], [Vector3(-176, 0, -205), 14.0],
	[Vector3(-160, 0, -245), 12.0], [Vector3(-225, 0, 90), 12.0], [Vector3(-140, 0, -65), 18.0],   # T40 yachts, lights, maze
	[Vector3(-40, 0, -50), 16.0], [Vector3(-150, 0, -180), 14.0], [Vector3(-165, 0, -65), 14.0], [Vector3(-215, 0, 80), 14.0],
	[Vector3(-150, 0, -195), 12.0],                                                            # T42 batteries + landing
	[Vector3(150, 0, -120), 16.0], [Vector3(232, 0, 60), 14.0], [Vector3(185, 0, 26), 14.0], [Vector3(215, 0, 8), 14.0],
	[Vector3(218, 0, -232), 14.0], [Vector3(80, 0, -213), 14.0], [Vector3(-150, 0, -210), 14.0], [Vector3(243, 0, 72), 10.0],  # T43
	[Vector3(60, 0, -40), 14.0], [Vector3(-150, 0, -190), 14.0], [Vector3(210, 0, 109), 14.0], [Vector3(186, 0, -62), 14.0],
	[Vector3(232, 0, 205), 14.0],                                                              # T45 zones (tower roof stays a tower)
	[Vector3(224, 0, -220), 56.0],                                                             # T46 + T50 airport apron and gates
	[Vector3(195, 0, -100), 58.0],                                                             # T47 casino strip
	[Vector3(-128, 0, -200), 30.0],                                                            # T49 fort fallback
	[Vector3(-153, 0, -153), 13.0], [Vector3(-153, 0, -40), 13.0], [Vector3(-153, 0, 0), 13.0], [Vector3(-153, 0, 153), 13.0], [Vector3(-153, 0, 80), 13.0], [Vector3(-40, 0, 153), 13.0], [Vector3(0, 0, -153), 13.0], [Vector3(0, 0, 155), 13.0],
	[Vector3(153, 0, -153), 13.0], [Vector3(153, 0, 0), 13.0], [Vector3(153, 0, 153), 13.0], [Vector3(157, 0, -157), 13.0], [Vector3(157, 0, 157), 13.0], [Vector3(40, 0, -153), 13.0], [Vector3(60, 0, -157), 13.0],   # T36-T41 squares
	[Vector3(-157, 0, -100), 13.0], [Vector3(-80, 0, -153), 13.0], [Vector3(80, 0, 153), 13.0], [Vector3(60, 0, 60), 13.0], [Vector3(153, 0, 40), 13.0],
]

func in_mission_site(p: Vector3, margin := 0.0) -> bool:
	for st in MISSION_SITES:
		var c: Vector3 = st[0]
		if Vector2(p.x - c.x, p.z - c.z).length() < float(st[1]) + margin:
			return true
	return false

const POND := Vector3(46, 0, 4)
const POND_R := Vector2(11.0, 7.0)

## material name -> [texture, tile size in metres (u, v), kind]. kind decides visibility range + shadows.
const MATS := {
	"brick_office": ["brick_office", Vector2(13, 13), "building"],
	"stone_office": ["stone_office", Vector2(13, 13), "building"],
	"brick_tower": ["brick_tower", Vector2(13, 13), "building"],
	"tower_a": ["tower_a", Vector2(24, 24), "building"],
	"tower_b": ["tower_b", Vector2(24, 24), "building"],
	"tower_c": ["tower_c", Vector2(24, 24), "building"],
	"tower_d": ["tower_d", Vector2(24, 24), "building"],
	"tower_e": ["tower_e", Vector2(24, 24), "building"],
	"glass_blue": ["glass_blue", Vector2(16, 16), "building"],
	"glass_grid": ["glass_grid", Vector2(12, 12), "building"],
	"shop_a": ["shop_a", Vector2(8, 4.5), "building"],
	"shop_b": ["shop_b", Vector2(8, 4.5), "building"],
	"shop_c": ["shop_c", Vector2(8, 4.5), "building"],
	"shop_d": ["shop_d", Vector2(8, 4.5), "building"],
	"house_plaster_front": ["house_plaster_front", Vector2(8, 6), "building"],
	"house_plaster_side": ["house_plaster_side", Vector2(8, 6), "building"],
	"house_brick_front": ["house_brick_front", Vector2(8, 6), "building"],
	"house_brick_side": ["house_brick_side", Vector2(8, 6), "building"],
	"roof_terracotta": ["roof_terracotta", Vector2(2.9, 2.9), "building"],
	"roof_slate": ["roof_slate", Vector2(2.9, 2.9), "building"],
	"concrete": ["concrete", Vector2(4, 4), "building"],
	"concrete_light": ["concrete_light", Vector2(3, 3), "building"],
	"steel": ["steel", Vector2(3, 3), "building"],
	"metal": ["metal", Vector2(2, 2), "prop"],
	"road": ["road", Vector2(8, 7.5), "road"],
	"asphalt": ["asphalt", Vector2(6, 6), "road"],
	"paint": ["", Vector2(1, 1), "road"],
	"sidewalk": ["sidewalk", Vector2(3.5, 3.5), "road"],
	"cobble": ["cobble", Vector2(1.8, 1.8), "road"],
	"grass": ["grass", Vector2(2.8, 2.8), "road"],
	"dirt": ["dirt", Vector2(3, 3), "road"],
	"bark": ["bark", Vector2(1.2, 2.4), "tree"],
	"leaves": ["tree_canopy", Vector2(1, 1), "tree"],
	"leaves_top": ["tree_canopy", Vector2(1, 1), "tree"],   # the flat card on top of a crown: one-sided, seen only from above
	"water": ["", Vector2(1, 1), "road"],
	"lamp": ["", Vector2(1, 1), "prop"],
	"awning": ["", Vector2(1, 1), "prop"],
	# walk-in interiors (ambientCG CC0 photos). kind "interior": small chunks, short visibility range, no shadows
	"int_plaster": ["wall_plaster", Vector2(3, 3), "interior"],
	"int_wood": ["floor_wood", Vector2(2.2, 2.2), "interior"],
	"int_tile": ["floor_tile", Vector2(1.6, 1.6), "interior"],
	"int_carpet": ["floor_carpet", Vector2(2, 2), "interior"],
	"int_marble": ["floor_marble", Vector2(3, 3), "interior"],
	"int_concrete": ["concrete", Vector2(4, 4), "interior"],
	"int_steel": ["steel", Vector2(3, 3), "interior"],
	"int_fabric": ["floor_carpet", Vector2(0.8, 0.8), "interior"],
	"int_furn": ["floor_wood", Vector2(1.2, 1.2), "interior"],
	"int_metal": ["metal", Vector2(1, 1), "interior"],
	"int_dark": ["", Vector2(1, 1), "interior"],
}
const TOWER_FACADES := ["tower_a", "tower_b", "tower_c", "tower_d", "tower_e", "glass_blue", "glass_grid", "brick_tower"]
const OFFICE_FACADES := ["brick_office", "stone_office", "brick_tower", "glass_grid", "tower_c"]
const SHOP_FRONTS := ["shop_a", "shop_b", "shop_c", "shop_d"]
## kind -> [visibility_range_end, casts shadow]
const VIS := {"building": [480.0, true], "road": [460.0, false], "tree": [240.0, true], "prop": [160.0, false], "interior": [95.0, false]}
const FINE := 60.0          # interiors are merged in 60 m chunks so they drop out quickly with distance
const WALL_T := 0.25        # wall thickness of walk-in buildings
## shop counters: kind -> [sign text, action label]
const STORES := {"weapons": ["BQ ARMS", "OPEN GUN STORE"], "agency": ["GUARD AGENCY", "HIRE AGENTS"],
	"cafe": ["CAFÉ LANDLY", "ORDER FOOD"], "outfits": ["BQ STYLE", "OPEN HERO STORE"]}
const PROP_MODELS := {"bench": "painted_wooden_bench/painted_wooden_bench.gltf",
	"shutter": "rollershutter_door/rollershutter_door.gltf", "utility": "utility_box_01/utility_box_01.gltf"}
const LAMP_MARKERS_MAX := 140

var skyline: Array = []  # [centre, yaw, w, d, top, colour] of every building block - BQHorizon draws them far away
var _mat := {}         # material name -> StandardMaterial3D
var _st := {}          # Vector2i chunk -> {material name: Acc}
var _parts := {}       # prop model -> Array of [Mesh, Transform3D]
var _aabbs := {}
var _batches := {}     # Vector2i chunk -> {model: Array[Transform3D]}
var _boxes := {}       # Vector2i chunk -> Array of [Transform3D, Vector3]
var _lamp_markers := 0
var _glow_mats: Array[StandardMaterial3D] = []
var _day_night: Node = null
var _glow_t := 0.0
var _glow_on := -1.0
var rng := RandomNumberGenerator.new()
var stats := {"buildings": 0, "trees": 0, "props": 0, "road_tiles": 0, "batches": 0, "instances": 0, "boxes": 0,
	"chunks": 0, "meshes": 0, "triangles": 0, "lamps": 0, "walk_in": 0, "stores": 0, "lifts": 0, "stairs": 0, "floors": 0, "balconies": 0}
var build_ms := 0
## walk-in interactions: Vector2i(16 m cell) -> Array of {pos, label, kind, ...}
var _spots := {}
var spots_total := 0
## every walk-in room: {c, yaw, hw, hd, y0, y1, kind, store, keeper}
var rooms: Array = []
var _labels: Array = []     # [pos, yaw, text] store signs, created in _flush
var _keeper: Node3D = null
var _keeper_room := -1
var _keeper_t := 0.0
var _hero: Node3D = null

# ======================================================================== public helpers
static func district_at(p: Vector3) -> String:
	var ax := absf(p.x)
	var az := absf(p.z)
	if maxf(ax, az) > EDGE + HALF_ROAD:
		return "outskirts"
	if ax < 72.0 and az < 72.0:
		return "park"
	if ax < 72.0 or az < 72.0:
		return "boulevard"
	if maxf(ax, az) <= 144.0:
		return "downtown"
	if p.x < -144.0:
		return "suburb"
	if p.x > 144.0:
		return "industrial"
	return "midtown"

## true when p is on the asphalt of a road (8 m wide lines)
static func on_road(p: Vector3) -> bool:
	if absf(p.x) > EDGE + HALF_ROAD or absf(p.z) > EDGE + HALF_ROAD:
		return false
	for r in ROADS:
		if absf(p.x - r) <= HALF_ROAD and absf(p.z) <= EDGE + HALF_ROAD:
			return true
		if absf(p.z - r) <= HALF_ROAD and absf(p.x) <= EDGE + HALF_ROAD:
			return true
	return false

# ======================================================================== build
func build() -> void:
	var t0 := Time.get_ticks_msec()
	name = "LandlyCity"
	add_to_group("bq_city")
	rng.seed = 26122026
	_preload_textures()      # photos stream in on worker threads while the geometry is generated
	_build_roads()
	for i in range(ROADS.size() - 1):
		for j in range(ROADS.size() - 1):
			_build_cell(ROADS[i] + HALF_ROAD, ROADS[i + 1] - HALF_ROAD, ROADS[j] + HALF_ROAD, ROADS[j + 1] - HALF_ROAD)
	_build_outskirts()
	_flush()
	build_ms = Time.get_ticks_msec() - t0
	print("[BQCity] built in %d ms: %s" % [build_ms, str(stats)])

## STREAMED BUILD (phone pass, Jan 2027): the same city, generated in the same order (identical layout), but
## spread over many frames with a small time budget per frame so the phone never freezes (no "app not
## responding" on cheap Android phones). Cells nearest the hero's spawn are turned into meshes first.
## main.gd uses it on phones (or when BQCity.force_stream is set); tests / PC keep the one-shot build().
signal built
static var force_stream := false
var streaming := false
var progress := 0.0
const STREAM_BUDGET_MS := 7
var max_step_ms := 0     # longest slice of city work done in one frame (tests read it)

static func wants_stream() -> bool:
	return force_stream or OS.has_feature("mobile") or OS.has_feature("web")

func build_async(focus := Vector3.ZERO) -> void:
	var t0 := Time.get_ticks_msec()
	streaming = true
	progress = 0.0
	name = "LandlyCity"
	add_to_group("bq_city")
	rng.seed = 26122026
	_preload_textures()
	await get_tree().process_frame
	if not is_inside_tree(): return
	_build_roads()
	await get_tree().process_frame
	if not is_inside_tree(): return
	var frame_t := Time.get_ticks_msec()
	var n := ROADS.size() - 1
	var done := 0
	for i in range(n):
		for j in range(n):
			_build_cell(ROADS[i] + HALF_ROAD, ROADS[i + 1] - HALF_ROAD, ROADS[j] + HALF_ROAD, ROADS[j + 1] - HALF_ROAD)
			done += 1
			progress = 0.6 * float(done) / float(n * n)
			if Time.get_ticks_msec() - frame_t > STREAM_BUDGET_MS:
				max_step_ms = maxi(max_step_ms, Time.get_ticks_msec() - frame_t)
				await get_tree().process_frame
				if not is_inside_tree(): return
				frame_t = Time.get_ticks_msec()
	_build_outskirts()
	# the facade photos load on worker threads: wait for them here (frames keep running) instead of
	# blocking the main thread inside _m() -> load_threaded_get
	var wait_t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - wait_t < 20000:
		var busy := false
		for path in _pending:
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				busy = true
				break
		if not busy:
			break
		await get_tree().process_frame
		if not is_inside_tree(): return
	frame_t = Time.get_ticks_msec()
	# meshes + collision: chunks nearest the hero first
	var keys: Array = []
	for k in _st:
		if not keys.has(k): keys.append(k)
	for k in _batches:
		if not keys.has(k): keys.append(k)
	for k in _boxes:
		if not keys.has(k): keys.append(k)
	keys.sort_custom(func(a, b): return _chunk_dist(a, focus) < _chunk_dist(b, focus))
	# the first time a material is drawn its shader is built, which froze one frame for 100-250 ms when a whole
	# chunk appeared at once: show each material on a tiny quad first, one per frame, so no frame builds many
	await _warm_materials(focus)
	if not is_inside_tree(): return
	frame_t = Time.get_ticks_msec()
	for idx in keys.size():
		var k: Vector2i = keys[idx]
		if _st.has(k): _flush_st(k)
		if _batches.has(k): _flush_batch(k)
		if _boxes.has(k): _flush_boxes(k)
		progress = 0.6 + 0.4 * float(idx + 1) / float(keys.size())
		if Time.get_ticks_msec() - frame_t > STREAM_BUDGET_MS:
			max_step_ms = maxi(max_step_ms, Time.get_ticks_msec() - frame_t)
			await get_tree().process_frame
			if not is_inside_tree(): return
			frame_t = Time.get_ticks_msec()
	await _flush_tail_async(focus)
	if not is_inside_tree(): return
	build_ms = Time.get_ticks_msec() - t0
	progress = 1.0
	streaming = false
	print("[BQCity] streamed in %d ms: %s" % [build_ms, str(stats)])
	built.emit()

const MATS_PER_FRAME := 2
func _warm_materials(focus: Vector3) -> void:
	var names: Array = []
	for k in _st:
		for n in _st[k]:
			if not names.has(n): names.append(n)
	var q := QuadMesh.new()
	q.size = Vector2(0.02, 0.02)
	var warm: Array = []
	for i in names.size():
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = _m(String(names[i]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = focus + Vector3(0, -0.5, 0)   # just under the ground: drawn, never seen
		warm.append(mi)
		if (i + 1) % MATS_PER_FRAME == 0:
			await get_tree().process_frame
			if not is_inside_tree(): return
	await get_tree().process_frame
	for mi in warm:
		if is_instance_valid(mi): mi.queue_free()

func _chunk_dist(k: Vector2i, p: Vector3) -> float:
	var c := Vector3((k.x + 0.5) * CHUNK - 300.0, 0, (k.y + 0.5) * CHUNK - 300.0)
	return Vector2(c.x - p.x, c.z - p.z).length()

## night: windows of the photo facades and the lamp heads glow (checked once a second, no per-frame cost)
func _process(delta: float) -> void:
	_lazy_t -= delta
	if _lazy_t <= 0.0 and not _jobs.is_empty():
		_lazy_t = 0.2
		if is_instance_valid(_hero):
			build_interiors_near(_hero.global_position, LAZY_RADIUS, 1)
	_keeper_t -= delta
	if _keeper_t <= 0.0:
		_keeper_t = 0.5
		_update_keeper()
	_glow_t -= delta
	if _glow_t > 0.0:
		return
	_glow_t = 1.0
	if _day_night == null or not is_instance_valid(_day_night):
		_day_night = get_tree().root.find_child("DayNight", true, false)
	var n := 0.0
	if _day_night != null and "night" in _day_night:
		n = clampf(float(_day_night.get("night")), 0.0, 1.0)
	n = snappedf(n, 0.1)
	if is_equal_approx(n, _glow_on):
		return
	_glow_on = n
	for m in _glow_mats:
		m.emission_energy_multiplier = n * float(m.get_meta("glow", 1.0))

# ------------------------------------------------------------------------ materials
var _pending: Array[String] = []
func _preload_textures() -> void:
	for n in MATS:
		var tex := String(MATS[n][0])
		if tex == "":
			continue
		for path in [TEX + tex + (".png" if n.begins_with("leaves") else ".jpg"), TEX + tex + "_n.jpg", TEX + tex + "_e.jpg"]:
			if ResourceLoader.exists(path) and not _pending.has(path):
				if ResourceLoader.load_threaded_request(path, "Texture2D", true) == OK:
					_pending.append(path)

func _tex(path: String) -> Texture2D:
	if _pending.has(path):
		_pending.erase(path)
		return ResourceLoader.load_threaded_get(path) as Texture2D
	return load(path) as Texture2D

static var _white_tex: Texture2D
static func _white() -> Texture2D:
	if _white_tex == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGB8)
		img.fill(Color.WHITE)
		_white_tex = ImageTexture.create_from_image(img)
	return _white_tex

func _m(n: String) -> StandardMaterial3D:
	if _mat.has(n):
		return _mat[n]
	var spec: Array = MATS[n]
	var m := StandardMaterial3D.new()
	m.resource_name = n
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85
	m.metallic_specular = 0.35
	var tex := String(spec[0])
	if tex != "":
		var path := TEX + tex + (".png" if n.begins_with("leaves") else ".jpg")
		if ResourceLoader.exists(path):
			m.albedo_texture = _tex(path)
		var np := TEX + tex + "_n.jpg"
		if ResourceLoader.exists(np):
			m.normal_enabled = true
			m.normal_texture = _tex(np)
			m.normal_scale = 0.8
		var ep := TEX + tex + "_e.jpg"
		if ResourceLoader.exists(ep):
			m.emission_enabled = true
			m.emission_texture = _tex(ep)
			m.emission = Color(1.0, 0.86, 0.62)
			m.emission_energy_multiplier = 0.0
			m.set_meta("glow", 1.6)
			_glow_mats.append(m)
	else:
		# a plain white photo: a material without a texture is a new shader the GPU must build on the spot
		# (100-250 ms frozen frame when the first painted kerb or lamp appears); with one it reuses the
		# shader every photo material already has
		m.albedo_texture = _white()
	match n:
		"leaves", "leaves_top":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.45
			# the top card is one-sided: from the street its edge used to show as a black smear across the crown
			m.cull_mode = BaseMaterial3D.CULL_DISABLED if n == "leaves" else BaseMaterial3D.CULL_BACK
			m.roughness = 0.9
		"glass_blue", "glass_grid", "tower_a", "tower_b", "tower_c", "tower_d", "tower_e":
			m.roughness = 0.35
			m.metallic_specular = 0.7
		"water":
			m.albedo_color = Color(0.16, 0.34, 0.46)
			m.roughness = 0.04
			m.metallic = 0.25
			m.metallic_specular = 1.0
		"paint":
			m.albedo_color = Color(0.92, 0.92, 0.90)
			m.roughness = 0.7
		"lamp":
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission = Color(1.0, 0.88, 0.66)
			m.emission_energy_multiplier = 0.0
			m.set_meta("glow", 3.0)
			_glow_mats.append(m)
		"shop_a", "shop_b", "shop_c", "shop_d":
			m.emission_enabled = true
			m.emission_texture = m.albedo_texture
			m.emission = Color(1, 1, 1)
			m.emission_energy_multiplier = 0.0
			m.set_meta("glow", 0.55)
			_glow_mats.append(m)
		"metal", "steel":
			m.metallic = 0.6
			m.roughness = 0.55
		"int_dark":
			m.albedo_color = Color(0.12, 0.12, 0.13)
			m.roughness = 0.4
	if String(spec[2]) == "interior":
		# rooms have no real lights (phone budget): a soft self-light so they are never black inside
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission = Color(1.0, 0.96, 0.9)
		m.emission_energy_multiplier = 0.32
		if n == "int_metal" or n == "int_steel":
			m.metallic = 0.5
	_mat[n] = m
	return m

## raw vertex arrays per (chunk, material): [verts, normals, tangents, colors, uvs]. Filling packed arrays
## directly and building ArrayMesh once is several times faster than SurfaceTool on phones.
class Acc:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	func add(p: Vector3, nrm: Vector3, tan: Vector3, col: Color, uv: Vector2) -> void:
		v.append(p)
		n.append(nrm)
		t.append(tan.x)
		t.append(tan.y)
		t.append(tan.z)
		t.append(1.0)
		c.append(col)
		u.append(uv)

func _tool(n: String, at: Vector3) -> Acc:
	var key := _chunk(at) if String(MATS[n][2]) != "interior" else Vector2i(1000 + floori((at.x + 300.0) / FINE), 1000 + floori((at.z + 300.0) / FINE))
	if not _st.has(key):
		_st[key] = {}
	var d: Dictionary = _st[key]
	if not d.has(n):
		d[n] = Acc.new()
	return d[n]

## one quad a-b-c-d (counter-clockwise seen from the side it faces), uv per corner
func _quad(n: String, key_at: Vector3, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, col := Color.WHITE) -> void:
	var st := _tool(n, key_at)
	var nrm := (b - a).cross(d - a).normalized()
	# Godot treats CLOCKWISE triangles as front faces, so a-b-c-d (counter-clockwise around nrm) is emitted reversed
	# tangent along +u (computed here: much cheaper than SurfaceTool.generate_tangents on a phone)
	var tan := (b - a).normalized() * (1.0 if ub.x >= ua.x else -1.0)
	if is_zero_approx(ub.x - ua.x):
		tan = (b - a).normalized()
	st.add(a, nrm, tan, col, ua)
	st.add(c, nrm, tan, col, uc)
	st.add(b, nrm, tan, col, ub)
	st.add(a, nrm, tan, col, ua)
	st.add(d, nrm, tan, col, ud)
	st.add(c, nrm, tan, col, uc)
	stats["triangles"] += 2

## one triangle facing `nrm` (winding fixed up automatically)
func _tri(n: String, key_at: Vector3, v0: Vector3, v1: Vector3, v2: Vector3, nrm: Vector3, col := Color.WHITE, tile := 0.0) -> void:
	var st := _tool(n, key_at)
	var vs := [v0, v1, v2]
	if (v1 - v0).cross(v2 - v0).dot(nrm) > 0.0:
		vs = [v0, v2, v1]
	var tg := (v1 - v0).normalized()
	for v: Vector3 in vs:
		st.add(v, nrm, tg, col, Vector2(v.x + v.z, -v.y) / tile if tile > 0.0 else Vector2(v.x, v.z) * 0.1)
	stats["triangles"] += 1

## a vertical wall from p0 to p1 (seen from the side its normal points to: right-hand of p0->p1 when looking down)
## u runs along the wall in metres / tile.x (+u0), v runs up so the BOTTOM of the photo sits on the ground.
func _wall(n: String, p0: Vector3, p1: Vector3, y0: float, y1: float, col := Color.WHITE, u0 := 0.0, fit_u := false, v_base := 0.0) -> void:
	var tile: Vector2 = MATS[n][1]
	var len := Vector2(p1.x - p0.x, p1.z - p0.z).length()
	var u1 := u0 + (1.0 if fit_u else len / tile.x)
	var va := 1.0 - (y0 - v_base) / tile.y
	var vb := 1.0 - (y1 - v_base) / tile.y
	_quad(n, (p0 + p1) * 0.5, Vector3(p0.x, y0, p0.z), Vector3(p1.x, y0, p1.z), Vector3(p1.x, y1, p1.z), Vector3(p0.x, y1, p0.z),
		Vector2(u0, va), Vector2(u1, va), Vector2(u1, vb), Vector2(u0, vb), col)

## horizontal rectangle facing up, world-space UVs
func _flat(n: String, x0: float, x1: float, z0: float, z1: float, y: float, col := Color.WHITE) -> void:
	var tile: Vector2 = MATS[n][1]
	var c := Vector3((x0 + x1) * 0.5, y, (z0 + z1) * 0.5)
	_quad(n, c, Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0),
		Vector2(x0 / tile.x, z1 / tile.y), Vector2(x1 / tile.x, z1 / tile.y), Vector2(x1 / tile.x, z0 / tile.y), Vector2(x0 / tile.x, z0 / tile.y), col)

## rotated rectangle facing up (centre, yaw, size) with world-ish UVs
func _flat_r(n: String, c: Vector3, yaw: float, w: float, d: float, col := Color.WHITE) -> void:
	var tile: Vector2 = MATS[n][1]
	var b := Basis(Vector3.UP, yaw)
	var hx := b * Vector3(w * 0.5, 0, 0)
	var hz := b * Vector3(0, 0, d * 0.5)
	_quad(n, c, c - hx + hz, c + hx + hz, c + hx - hz, c - hx - hz,
		Vector2(0, d / tile.y), Vector2(w / tile.x, d / tile.y), Vector2(w / tile.x, 0), Vector2(0, 0), col)

## the 4 corners (ground level) of a rotated footprint, counter-clockwise from above, front edge first
func _corners(c: Vector3, yaw: float, w: float, d: float) -> Array:
	var b := Basis(Vector3.UP, yaw)
	# model front is -Z (faces the street)
	return [c + b * Vector3(w * 0.5, 0, -d * 0.5), c + b * Vector3(-w * 0.5, 0, -d * 0.5),
		c + b * Vector3(-w * 0.5, 0, d * 0.5), c + b * Vector3(w * 0.5, 0, d * 0.5)]

## a solid block: 4 walls (front can use its own material) + roof
func _block(c: Vector3, yaw: float, w: float, d: float, y0: float, y1: float, side: String, top: String,
		front := "", col := Color.WHITE, v_base := 0.0, fit_front := false, collide := true) -> void:
	if y1 - y0 >= 2.5 and w >= 4.0 and d >= 4.0 and MATS.has(side) and String(MATS[side][2]) == "building":
		skyline.append([c, yaw, w, d, y1, _sky_col(side) * col])
	var k := _corners(c, yaw, w, d)
	for i in 4:
		var p0: Vector3 = k[i]
		var p1: Vector3 = k[(i + 1) % 4]
		var mat := front if (i == 0 and front != "") else side
		_wall(mat, p0, p1, y0, y1, col, rng.randf() if not fit_front else 0.0, fit_front and i == 0, v_base)
	if top != "":
		var tc := Vector3(c.x, y1, c.z)
		_flat_r(top, tc, yaw, w, d)
	if collide:
		_box(Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, (y0 + y1) * 0.5, c.z)), Vector3(w, y1 - y0, d))

## far-away colour of a facade photo, for the skyline LOD
static func _sky_col(side: String) -> Color:
	if side.begins_with("glass") or side == "tower_a" or side == "tower_e":
		return Color(0.42, 0.52, 0.62)
	if side.begins_with("tower"):
		return Color(0.62, 0.64, 0.66)
	if side.contains("brick"):
		return Color(0.58, 0.38, 0.3)
	if side.begins_with("stone") or side.contains("plaster"):
		return Color(0.8, 0.76, 0.68)
	if side.begins_with("roof_terracotta"):
		return Color(0.65, 0.3, 0.2)
	return Color(0.68, 0.68, 0.68)

## open cylinder (sides + top cap), `seg` sides
func _cyl(n: String, c: Vector3, r_bot: float, r_top: float, y0: float, y1: float, seg := 10, col := Color.WHITE, cap := true) -> void:
	var tile: Vector2 = MATS[n][1]
	c.y = 0.0
	var circ := TAU * r_bot
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		var u0 := circ * i / seg / tile.x
		var u1 := circ * (i + 1) / seg / tile.x
		var vb := (y1 - y0) / tile.y
		_quad(n, c, c + d1 * r_bot + Vector3(0, y0, 0), c + d0 * r_bot + Vector3(0, y0, 0), c + d0 * r_top + Vector3(0, y1, 0), c + d1 * r_top + Vector3(0, y1, 0),
			Vector2(u1, vb), Vector2(u0, vb), Vector2(u0, 0), Vector2(u1, 0), col)
		if cap and r_top > 0.01:
			_tri(n, c, c + Vector3(0, y1, 0), c + d1 * r_top + Vector3(0, y1, 0), c + d0 * r_top + Vector3(0, y1, 0), Vector3.UP, col)

# ------------------------------------------------------------------------ roads
func _build_roads() -> void:
	var n := ROADS.size()
	var lo := ROADS[0] - HALF_ROAD
	var hi := ROADS[n - 1] + HALF_ROAD
	for line in ROADS:
		for k in range(n - 1):
			var a := ROADS[k] + HALF_ROAD
			var b := ROADS[k + 1] - HALF_ROAD
			# split each stretch into ~24 m pieces so chunks cull properly
			var pieces := maxi(1, int((b - a) / 24.0))
			for s in pieces:
				var s0 := a + (b - a) * s / pieces
				var s1 := a + (b - a) * (s + 1) / pieces
				# east-west road along z = line (texture runs along v -> map v to x)
				var tz: Vector2 = MATS["road"][1]
				_quad("road", Vector3((s0 + s1) * 0.5, 0, line),
					Vector3(s0, 0.02, line + HALF_ROAD), Vector3(s1, 0.02, line + HALF_ROAD), Vector3(s1, 0.02, line - HALF_ROAD), Vector3(s0, 0.02, line - HALF_ROAD),
					Vector2(1, s0 / tz.y), Vector2(1, s1 / tz.y), Vector2(0, s1 / tz.y), Vector2(0, s0 / tz.y))
				_quad("road", Vector3(line, 0, (s0 + s1) * 0.5),
					Vector3(line - HALF_ROAD, 0.02, s1), Vector3(line + HALF_ROAD, 0.02, s1), Vector3(line + HALF_ROAD, 0.02, s0), Vector3(line - HALF_ROAD, 0.02, s0),
					Vector2(0, s1 / tz.y), Vector2(1, s1 / tz.y), Vector2(1, s0 / tz.y), Vector2(0, s0 / tz.y))
				stats["road_tiles"] += 2 * maxi(1, int((s1 - s0) / 8.0))
			# zebra crossings at both ends of each stretch + stop lines
			for e in [a + 1.6, b - 1.6]:
				_zebra(Vector3(e, 0, line), true)
				_zebra(Vector3(line, 0, e), false)
			# street lamps every 24 m, alternating sides
			var t := a + 10.0
			var side := 1.0
			while t < b - 6.0:
				_lamp(Vector3(t, 0, line + side * (HALF_ROAD + 0.7)), Vector3(0, 0, -side))
				_lamp(Vector3(line + side * (HALF_ROAD + 0.7), 0, t), Vector3(-side, 0, 0))
				side = -side
				t += 24.0
	# junctions: plain asphalt + a traffic signal on two corners
	for i in n:
		for j in n:
			var at := Vector3(ROADS[i], 0, ROADS[j])
			_flat("asphalt", at.x - HALF_ROAD, at.x + HALF_ROAD, at.z - HALF_ROAD, at.z + HALF_ROAD, 0.02)
			stats["road_tiles"] += 1
			if i > 0 and i < n - 1 and j > 0 and j < n - 1:
				_signal(at + Vector3(-5.0, 0, -5.0))
				_signal(at + Vector3(5.0, 0, 5.0))
	# grass beyond the ring road (under the outskirts tree belt)
	for gx in range(-300, 300, 60):
		for gz in range(-300, 300, 60):
			var x0 := float(gx)
			var z0 := float(gz)
			if x0 >= lo and x0 + 60.0 <= hi and z0 >= lo and z0 + 60.0 <= hi:
				continue
			# only the parts outside the outer road square
			_outer_grass(x0, x0 + 60.0, z0, z0 + 60.0, lo, hi)

func _outer_grass(x0: float, x1: float, z0: float, z1: float, lo: float, hi: float) -> void:
	# clip the 60 m tile against the city square: draw up to 4 strips outside it
	if x0 < lo: _flat("grass", x0, minf(x1, lo), z0, z1, 0.01, Color(0.85, 0.9, 0.8))
	if x1 > hi: _flat("grass", maxf(x0, hi), x1, z0, z1, 0.01, Color(0.85, 0.9, 0.8))
	var cx0 := maxf(x0, lo)
	var cx1 := minf(x1, hi)
	if cx1 > cx0:
		if z0 < lo: _flat("grass", cx0, cx1, z0, minf(z1, lo), 0.01, Color(0.85, 0.9, 0.8))
		if z1 > hi: _flat("grass", cx0, cx1, maxf(z0, hi), z1, 0.01, Color(0.85, 0.9, 0.8))

func _zebra(c: Vector3, across_x: bool) -> void:
	# stripes run along the road direction, laid across its width
	for k in 6:
		var off := -HALF_ROAD + 0.55 + k * 1.35
		if across_x:
			_flat("paint", c.x - 1.3, c.x + 1.3, c.z + off - 0.3, c.z + off + 0.3, 0.035)
		else:
			_flat("paint", c.x + off - 0.3, c.x + off + 0.3, c.z - 1.3, c.z + 1.3, 0.035)

func _lamp(p: Vector3, arm_dir: Vector3) -> void:
	var dark := Color(0.32, 0.33, 0.35)
	_cyl("metal", p, 0.11, 0.08, p.y, p.y + 7.2, 6, dark)
	var head := p + arm_dir * 1.6 + Vector3(0, 7.1, 0)
	_block(p + arm_dir * 0.8, atan2(arm_dir.x, arm_dir.z), 0.08, 1.6, p.y + 7.05, p.y + 7.15, "metal", "metal", "", dark, 0.0, false, false)
	_block(head, atan2(arm_dir.x, arm_dir.z), 0.35, 0.7, p.y + 6.95, p.y + 7.12, "metal", "metal", "", dark, 0.0, false, false)
	_lamp_glass(head + Vector3(0, -0.06, 0), atan2(arm_dir.x, arm_dir.z))
	_box(Transform3D(Basis(), p + Vector3(0, 1.5, 0)), Vector3(0.3, 3.0, 0.3))
	stats["lamps"] += 1
	if _lamp_markers < LAMP_MARKERS_MAX and absf(p.x) < 200.0 and absf(p.z) < 200.0:
		var mk := Node3D.new()
		mk.name = "Lamp%d" % _lamp_markers
		mk.position = head + Vector3(0, -0.4, 0)
		mk.add_to_group("bq_street_lamps")
		add_child(mk)
		_lamp_markers += 1

## downward-facing glowing lens under the lamp head
func _lamp_glass(c: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var hx := b * Vector3(0.15, 0, 0)
	var hz := b * Vector3(0, 0, 0.3)
	_quad("lamp", c, c - hx - hz, c + hx - hz, c + hx + hz, c - hx + hz, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO)

func _signal(p: Vector3) -> void:
	var dark := Color(0.2, 0.2, 0.22)
	_cyl("metal", p, 0.1, 0.1, p.y, p.y + 3.4, 6, dark)
	_block(p, 0.0, 0.38, 0.38, p.y + 3.4, p.y + 4.5, "metal", "metal", "", Color(0.12, 0.12, 0.12), 0.0, false, false)
	_box(Transform3D(Basis(), p + Vector3(0, 1.5, 0)), Vector3(0.3, 3.0, 0.3))
	stats["props"] += 1

# ------------------------------------------------------------------------ blocks
func _build_cell(x0: float, x1: float, z0: float, z1: float) -> void:
	var c := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
	var d := district_at(c)
	_sidewalk_ring(x0, x1, z0, z1)
	if d == "park":
		_build_park(x0 + SIDEWALK, x1 - SIDEWALK, z0 + SIDEWALK, z1 - SIDEWALK)
		return
	var lx0 := x0 + SIDEWALK
	var lx1 := x1 - SIDEWALK
	var lz0 := z0 + SIDEWALK
	var lz1 := z1 - SIDEWALK
	var lot: String = {"suburb": "grass", "industrial": "concrete", "downtown": "sidewalk", "midtown": "sidewalk", "boulevard": "cobble"}.get(d, "sidewalk")
	_flat(lot, lx0, lx1, lz0, lz1, CURB)
	var slot := {"suburb": 17.0, "industrial": 17.0}.get(d, 11.3) as float
	var nx := maxi(1, int((lx1 - lx0) / slot))
	var nz := maxi(1, int((lz1 - lz0) / slot))
	var sx := (lx1 - lx0) / nx
	var sz := (lz1 - lz0) / nz
	for ix in nx:
		for iz in nz:
			var p := Vector3(lx0 + (ix + 0.5) * sx, CURB, lz0 + (iz + 0.5) * sz)
			var inner := ix > 0 and ix < nx - 1 and iz > 0 and iz < nz - 1
			var dl := p.x - lx0
			var dr := lx1 - p.x
			var dt := p.z - lz0
			var db := lz1 - p.z
			var m := minf(minf(dl, dr), minf(dt, db))
			var face := Vector3.BACK
			if m == dl: face = Vector3.LEFT
			elif m == dr: face = Vector3.RIGHT
			elif m == dt: face = Vector3.FORWARD
			var yaw := atan2(-face.x, -face.z)   # front (-Z of the footprint) faces the street
			if in_mission_site(p, minf(sx, sz) * 0.35):
				stats["plaza_slots"] = int(stats.get("plaza_slots", 0)) + 1
				continue
			_fill_slot(d, p, Vector2(sx, sz), yaw, inner)
	if d in ["downtown", "boulevard", "midtown"]:
		var t := x0 + 7.0
		while t < x1 - 4.0:
			_tree(Vector3(t, CURB, z0 + 1.5), 0.75, false)
			_tree(Vector3(t, CURB, z1 - 1.5), 0.75, false)
			t += 14.0
	if d == "boulevard" or d == "midtown":
		_prop("utility", Vector3(x0 + 1.2, CURB, c.z + 3.0), PI * 0.5, 1.0)

## raised pavement with a concrete kerb face, round every block
func _sidewalk_ring(x0: float, x1: float, z0: float, z1: float) -> void:
	_flat("sidewalk", x0, x1, z0, z0 + SIDEWALK, CURB)
	_flat("sidewalk", x0, x1, z1 - SIDEWALK, z1, CURB)
	_flat("sidewalk", x0, x0 + SIDEWALK, z0 + SIDEWALK, z1 - SIDEWALK, CURB)
	_flat("sidewalk", x1 - SIDEWALK, x1, z0 + SIDEWALK, z1 - SIDEWALK, CURB)
	var kerb := Color(0.85, 0.85, 0.85)
	_wall("concrete_light", Vector3(x0, 0, z0), Vector3(x1, 0, z0), 0.0, CURB, kerb)
	_wall("concrete_light", Vector3(x1, 0, z1), Vector3(x0, 0, z1), 0.0, CURB, kerb)
	_wall("concrete_light", Vector3(x0, 0, z1), Vector3(x0, 0, z0), 0.0, CURB, kerb)
	_wall("concrete_light", Vector3(x1, 0, z0), Vector3(x1, 0, z1), 0.0, CURB, kerb)

func _fill_slot(d: String, p: Vector3, size: Vector2, yaw: float, inner: bool) -> void:
	var fit := minf(size.x, size.y) - 1.2
	match d:
		"downtown":
			if inner and rng.randf() < 0.35:
				_plaza(p, size)
			elif rng.randf() < 0.65:
				_tower(p, yaw, fit)
			else:
				_office(p, yaw, fit)
		"midtown":
			if inner:
				_plaza(p, size)
			elif rng.randf() < 0.35:
				_office(p, yaw, fit)
			else:
				_shop(p, yaw, fit)
		"boulevard":
			if inner:
				_cafe(p, size)
			elif rng.randf() < 0.8:
				_shop(p, yaw, fit)
			else:
				_office(p, yaw, fit)
		"suburb":
			_house(p, yaw, size)
		"industrial":
			var r := rng.randf()
			if r < 0.62:
				_warehouse(p, yaw, fit)
			elif r < 0.85:
				_container_yard(p, yaw)
			else:
				_tanks(p)

func _tint(spread := 0.12) -> Color:
	var v := 1.0 - rng.randf() * spread
	return Color(v, v * rng.randf_range(0.97, 1.0), v * rng.randf_range(0.95, 1.0))

## glass / office tower: WALK-IN lobby (shop-front podium or glass), main shaft, setback crown, cornice and a
## walled roof reached by the lobby lift
func _tower(p: Vector3, yaw: float, fit: float) -> void:
	var fac := String(TOWER_FACADES[rng.randi() % TOWER_FACADES.size()])
	var w := fit * rng.randf_range(0.82, 1.0)
	var dd := fit * rng.randf_range(0.82, 1.0)
	var h := rng.randf_range(34.0, 96.0)
	var col := _tint()
	var y := p.y
	var room: Dictionary
	if rng.randf() < 0.6:
		var shop := String(SHOP_FRONTS[rng.randi() % SHOP_FRONTS.size()])
		room = _hollow(p, yaw, w, dd, y, y + 4.5, shop, shop, Color.WHITE, y, false, 2.6, 3.0, "int_plaster", "int_marble", "lobby")
		_flat_r("concrete", Vector3(p.x, y + 4.5, p.z), yaw, w, dd)
		_block(p, yaw, w + 0.5, dd + 0.5, y + 4.5, y + 5.1, "concrete_light", "", "", Color.WHITE, y, false, false)
		y += 5.1
		w *= 0.92
		dd *= 0.92
	else:
		room = _hollow(p, yaw, w, dd, y, y + 4.5, fac, fac, col, p.y, false, 2.6, 3.0, "int_plaster", "int_marble", "lobby")
		y += 4.5
	var crown := h * rng.randf_range(0.12, 0.22) if rng.randf() < 0.55 else 0.0
	_block(p, yaw, w, dd, y, p.y + h - crown, fac, "concrete", "", col, p.y, false, false)
	_shaft(room, p, yaw, w, dd, y, p.y + h - crown)
	if crown > 0.0:
		_block(p, yaw, w * 0.78, dd * 0.78, p.y + h - crown, p.y + h, fac, "concrete", "", col, p.y)
	var top := p.y + h
	var rw := w * (0.78 if crown > 0.0 else 1.0) + 0.3
	var rd := dd * (0.78 if crown > 0.0 else 1.0) + 0.3
	_block(p, yaw, rw, rd, top, top + 0.9, "concrete_light", "concrete", "", Color.WHITE, 0.0, false, true)
	_lobby(room, top + 0.9, rw, rd)
	_rooftop(Vector3(p.x, top + 0.9, p.z), yaw, rw * 0.35, rd * 0.25, true)
	stats["buildings"] += 1

func _office(p: Vector3, yaw: float, fit: float) -> void:
	var fac := String(OFFICE_FACADES[rng.randi() % OFFICE_FACADES.size()])
	var shop := String(SHOP_FRONTS[rng.randi() % SHOP_FRONTS.size()])
	var w := fit * rng.randf_range(0.85, 1.0)
	var dd := fit * rng.randf_range(0.85, 1.0)
	var h := rng.randf_range(14.0, 30.0)
	var room := _hollow(p, yaw, w, dd, p.y, p.y + 4.5, shop, shop, Color.WHITE, p.y, false, 2.6, 3.0, "int_plaster", "int_tile", "lobby")
	_block(p, yaw, w, dd, p.y + 4.5, p.y + h, fac, "concrete", "", _tint(), p.y + 4.5, false, false)
	_shaft(room, p, yaw, w, dd, p.y + 4.5, p.y + h)
	_block(p, yaw, w + 0.4, dd + 0.4, p.y + h, p.y + h + 0.8, "concrete_light", "concrete", "", Color.WHITE, 0.0, false, true)
	_lobby(room, p.y + h + 0.8, w + 0.4, dd + 0.4)
	_rooftop(Vector3(p.x, p.y + h + 0.8, p.z), yaw, w * 0.35, dd * 0.25, true)
	stats["buildings"] += 1

## low-rise high-street building: shop front + awning + 1-3 upper floors
func _shop(p: Vector3, yaw: float, fit: float) -> void:
	var upper := String(["brick_office", "stone_office", "brick_tower"][rng.randi() % 3])
	var shop := String(SHOP_FRONTS[rng.randi() % SHOP_FRONTS.size()])
	var w := fit * rng.randf_range(0.9, 1.0)
	var dd := fit * rng.randf_range(0.85, 1.0)
	var h := 4.5 + 3.3 * (1 + rng.randi() % 3)
	var room := _hollow(p, yaw, w, dd, p.y, p.y + 4.5, shop, upper, Color.WHITE, p.y, true, 2.6, 3.0, "int_plaster", "int_wood", "shop")
	_store_room(room, _next_store())
	_block(p, yaw, w, dd, p.y + 4.5, p.y + h, upper, "concrete", "", _tint(), p.y + 4.5)
	_block(p, yaw, w + 0.3, dd + 0.3, p.y + h, p.y + h + 0.6, "concrete_light", "concrete", "", Color.WHITE, 0.0, false, false)
	# awning over the shop window (sloped plane out over the pavement)
	var b := Basis(Vector3.UP, yaw)
	var fwd := b * Vector3(0, 0, -1)
	var right := b * Vector3(1, 0, 0)
	var base := p + fwd * (dd * 0.5)
	var acol: Color = [Color(0.62, 0.12, 0.12), Color(0.12, 0.26, 0.45), Color(0.15, 0.35, 0.2), Color(0.25, 0.25, 0.25)][rng.randi() % 4]
	var hw := w * 0.42
	_quad("awning", base, base - right * hw + Vector3(0, 3.9, 0) + fwd * 1.6, base + right * hw + Vector3(0, 3.9, 0) + fwd * 1.6,
		base + right * hw + Vector3(0, 4.4, 0), base - right * hw + Vector3(0, 4.4, 0), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, acol)
	_quad("awning", base, base - right * hw + Vector3(0, 4.4, 0), base + right * hw + Vector3(0, 4.4, 0),
		base + right * hw + Vector3(0, 3.9, 0) + fwd * 1.6, base - right * hw + Vector3(0, 3.9, 0) + fwd * 1.6, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, acol * 0.7)
	stats["buildings"] += 1

var _store_i := 0
func _next_store() -> String:
	_store_i += 1
	return String(["cafe", "weapons", "outfits", "cafe", "agency", "weapons"][_store_i % 6])

## rooftop plant room + AC units (no plant room where the lift hut stands)
func _rooftop(c: Vector3, yaw: float, hw: float, hd: float, lift := false) -> void:
	var b := Basis(Vector3.UP, yaw)
	if not lift and rng.randf() < 0.7:
		_block(c + b * Vector3(rng.randf_range(-hw, hw) * 0.4, 0, rng.randf_range(-hd, hd) * 0.4), yaw, 4.5, 3.5, c.y, c.y + 3.0, "concrete", "concrete", "", Color(0.9, 0.9, 0.9), c.y, false, false)
	for k in 2 + rng.randi() % 3:
		var o := b * Vector3(rng.randf_range(-hw, hw) * 0.8, 0, rng.randf_range(-hd, hd) * 0.8)
		_block(c + o, yaw, 1.4, 1.0, c.y, c.y + 1.1, "steel", "metal", "", Color(0.75, 0.76, 0.78), c.y, false, false)

## two-storey house with a pitched roof, porch step, drive and garden trees
func _house(p: Vector3, yaw: float, size: Vector2) -> void:
	var brick := rng.randf() < 0.45
	var front := "house_brick_front" if brick else "house_plaster_front"
	var side := "house_brick_side" if brick else "house_plaster_side"
	var roof := "roof_slate" if rng.randf() < 0.4 else "roof_terracotta"
	var w := rng.randf_range(8.5, 10.5)
	var dd := rng.randf_range(7.5, 9.0)
	var b := Basis(Vector3.UP, yaw)
	var fwd := b * Vector3(0, 0, -1)
	var right := b * Vector3(1, 0, 0)
	var c := p + fwd * 1.0
	var col := Color.WHITE if brick else Color(1.0, rng.randf_range(0.93, 1.0), rng.randf_range(0.86, 1.0))
	_house_inside(c, yaw, w, dd, p.y, front, side, col)
	# gable roof, ridge along the width (front/back slopes)
	var y0 := p.y + 6.0
	var ridge := y0 + rng.randf_range(2.4, 3.2)
	var ov := 0.45
	var fl := c + fwd * (dd * 0.5 + ov) - right * (w * 0.5 + ov)
	var fr := c + fwd * (dd * 0.5 + ov) + right * (w * 0.5 + ov)
	var bl := c - fwd * (dd * 0.5 + ov) - right * (w * 0.5 + ov)
	var br := c - fwd * (dd * 0.5 + ov) + right * (w * 0.5 + ov)
	var rl := c - right * (w * 0.5 + ov)
	var rr := c + right * (w * 0.5 + ov)
	var tile: Vector2 = MATS[roof][1]
	var slope := Vector2(dd * 0.5 + ov, ridge - y0).length() / tile.y
	var ul := (w + ov * 2.0) / tile.x
	var e := y0 - 0.25
	_quad(roof, c, Vector3(fr.x, e, fr.z), Vector3(fl.x, e, fl.z), Vector3(rl.x, ridge, rl.z), Vector3(rr.x, ridge, rr.z),
		Vector2(ul, slope), Vector2(0, slope), Vector2(0, 0), Vector2(ul, 0))
	_quad(roof, c, Vector3(bl.x, e, bl.z), Vector3(br.x, e, br.z), Vector3(rr.x, ridge, rr.z), Vector3(rl.x, ridge, rl.z),
		Vector2(ul, slope), Vector2(0, slope), Vector2(0, 0), Vector2(ul, 0))
	# gable triangles (side walls up to the ridge)
	for sgn: float in [-1.0, 1.0]:
		var cf := c + fwd * (dd * 0.5) + right * (w * 0.5 * sgn)
		var cb := c - fwd * (dd * 0.5) + right * (w * 0.5 * sgn)
		var cr := c + right * (w * 0.5 * sgn)
		_tri(side, c, Vector3(cf.x, y0, cf.z), Vector3(cb.x, y0, cb.z), Vector3(cr.x, ridge - 0.2, cr.z), right * sgn, col, 8.0)
	_box(Transform3D(b, Vector3(c.x, y0 + 1.2, c.z)), Vector3(w * 0.9, 2.4, dd * 0.6))
	# front step + concrete drive to the pavement + garden trees and a bench
	_block(c + fwd * (dd * 0.5 + 0.6), yaw, 2.0, 1.2, p.y, p.y + 0.2, "concrete_light", "concrete_light", "", Color.WHITE, p.y, false, false)
	_flat_r("concrete", p + right * (w * 0.5 - 1.0) + fwd * (size.y * 0.5 - (size.y * 0.5 - dd * 0.5 - 1.0) * 0.5 - 0.0) + Vector3(0, 0.01, 0), yaw, 3.0, size.y * 0.5 - dd * 0.5 + 1.0)
	var back := -fwd
	_tree(p + back * (size.y * 0.5 - 2.2) + right * (size.x * 0.3), 1.0, true)
	_tree(p - right * (size.x * 0.5 - 1.6) - back * (size.y * 0.5 - 2.4), 0.85, true)
	if rng.randf() < 0.4:
		_prop("bench", p + back * (size.y * 0.5 - 1.5) - right * (size.x * 0.2), yaw, 1.5)
	stats["buildings"] += 1

## WALK-IN house: ground floor (living room + kitchen), stairs, upper floor (bedroom) with a bed you can rest in
func _house_inside(c: Vector3, yaw: float, w: float, dd: float, y: float, front: String, side: String, col: Color) -> void:
	var g := _hollow(c, yaw, w, dd, y, y + 3.0, front, side, col, y, true, 1.5, 2.4, "int_plaster", "int_wood", "house", false)
	_hollow(c, yaw, w, dd, y + 3.0, y + 6.0, front, side, col, y, true, 0.0, 0.0, "int_plaster", "", "house_up", true)
	var iw := w * 0.5 - WALL_T
	var id := dd * 0.5 - WALL_T
	var sx := iw - 0.55
	var z0 := -id + 1.0
	var run := 4.2
	var bed_c := Vector2(-iw + 1.1, id - 1.3)
	var fy := y + 3.0
	_later(c, func(): _house_furnish(c, yaw, iw, id, y, sx, z0, run, bed_c))
	_spot(_lp(c, yaw, -iw * 0.35, y + 0.05, id - 1.1), "EAT", "eat")
	_spot(_lp(c, yaw, bed_c.x + 1.2, fy + 0.05, bed_c.y), "REST", "rest")
	g["up"] = _lp(c, yaw, 0.0, fy + 0.1, 0.0)

func _house_furnish(c: Vector3, yaw: float, iw: float, id: float, y: float, sx: float, z0: float, run: float, bed_c: Vector2) -> void:
	_stairs(c, yaw, sx, z0, run, 1.0, y, 3.0)
	# upper floor slab with the stair opening: A (left of the stairs), B (in front of them), C (landing behind)
	var z1 := z0 + run
	var fy := y + 3.0
	for pc in [[-iw, iw - 1.1, -id, id], [iw - 1.1, iw, -id, z0], [iw - 1.1, iw, z1, id]]:
		var x0: float = pc[0]
		var x1: float = pc[1]
		var za: float = pc[2]
		var zb: float = pc[3]
		if x1 - x0 < 0.05 or zb - za < 0.05:
			continue
		var pc_c := _lp(c, yaw, (x0 + x1) * 0.5, 0, (za + zb) * 0.5)
		_flat_r("int_carpet", Vector3(pc_c.x, fy + 0.02, pc_c.z), yaw, x1 - x0, zb - za, Color(0.85, 0.82, 0.78))
		_ceil_r("int_plaster", Vector3(pc_c.x, fy - 0.2, pc_c.z), yaw, x1 - x0, zb - za, Color(0.95, 0.95, 0.95))
		_box(Transform3D(Basis(Vector3.UP, yaw), Vector3(pc_c.x, fy - 0.08, pc_c.z)), Vector3(x1 - x0, 0.2, zb - za))
	# banister along the stair opening (stops you walking into the hole upstairs)
	_furn(c, yaw, iw - 1.15, (z0 + z1) * 0.5 + 0.5, 0.06, run - 1.0, fy, 0.95, "int_furn", "int_furn", true, Color(0.6, 0.45, 0.3))
	# ground floor: sofa + coffee table + TV, kitchen along the back wall
	var sofa := Color(rng.randf_range(0.3, 0.6), rng.randf_range(0.3, 0.5), rng.randf_range(0.3, 0.55))
	_furn(c, yaw, -iw + 0.5, -id * 0.2, 0.9, 2.2, y, 0.45, "int_fabric", "int_fabric", true, sofa)
	_furn(c, yaw, -iw + 0.2, -id * 0.2, 0.3, 2.2, y, 0.85, "int_fabric", "int_fabric", true, sofa)
	_furn(c, yaw, -iw + 1.9, -id * 0.2, 0.7, 1.1, y, 0.42, "int_furn", "int_furn")
	_furn(c, yaw, iw - 2.0, -id * 0.2 - 0.2, 0.4, 1.6, y, 0.5, "int_furn", "int_furn", true, Color(0.5, 0.4, 0.35))
	_furn(c, yaw, iw - 2.0, -id * 0.2 - 0.2, 0.06, 1.3, y + 0.55, 0.75, "int_dark", "int_dark", false)
	_furn(c, yaw, -iw * 0.35, id - 0.35, iw * 1.1, 0.6, y, 0.9, "int_furn", "int_marble", true, Color(0.95, 0.95, 0.95))
	_furn(c, yaw, -iw * 0.35 - iw * 0.45, id - 0.33, 0.7, 0.62, y, 1.8, "int_metal", "int_metal", true, Color(0.85, 0.86, 0.88))   # fridge
	# upper floor: bed, wardrobe, rug
	_furn(c, yaw, bed_c.x, bed_c.y, 1.6, 2.1, fy, 0.5, "int_furn", "int_fabric", true, Color(0.92, 0.92, 0.95))
	_furn(c, yaw, bed_c.x, id - 0.12, 1.7, 0.1, fy, 1.1, "int_furn", "int_furn", false)
	_furn(c, yaw, -iw + 0.35, -id + 1.2, 0.6, 1.6, fy, 2.0, "int_furn", "int_furn", true, Color(0.7, 0.55, 0.42))
	_flat_r("int_fabric", _lp(c, yaw, 0.0, fy + 0.035, 0.0), yaw, 2.0, 1.4, Color(0.7, 0.3, 0.28))

func _warehouse_inside(p: Vector3, yaw: float, hw: float, hd: float, wseed: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = wseed
	for sx in [-1.0, 1.0]:
		_furn(p, yaw, sx * (hw - 0.6), hd * 0.1, 1.0, hd * 1.4, p.y, 3.2, "int_metal", "int_furn", true, Color(0.25, 0.4, 0.75))
	for k in 3 + r.randi() % 3:
		var cx := r.randf_range(-hw * 0.4, hw * 0.4)
		var cz := r.randf_range(0.0, hd * 0.7)
		var cs := r.randf_range(1.0, 1.4)
		_furn(p, yaw, cx, cz, cs, cs, p.y, cs, "int_furn", "int_furn", true, Color(0.8, 0.65, 0.45), r.randf() * 0.4)

func _warehouse(p: Vector3, yaw: float, fit: float) -> void:
	var w := fit * rng.randf_range(0.85, 1.0)
	var dd := fit * rng.randf_range(0.75, 0.95)
	var h := rng.randf_range(7.0, 12.0)
	var col: Color = [Color(0.85, 0.86, 0.88), Color(0.55, 0.62, 0.72), Color(0.72, 0.42, 0.34), Color(0.78, 0.74, 0.62)][rng.randi() % 4]
	# WALK-IN hall: big loading door, racks and crates inside
	var room := _hollow(p, yaw, w, dd, p.y, p.y + h, "steel", "steel", col, p.y, false, 4.4, 4.2, "int_steel", "int_concrete", "warehouse")
	_flat_r("steel", Vector3(p.x, p.y + h, p.z), yaw, w, dd, col)
	var hw: float = room["hw"]
	var hd: float = room["hd"]
	var wseed := rng.randi()
	_later(p, func(): _warehouse_inside(p, yaw, hw, hd, wseed))
	_block(p, yaw, w + 0.3, dd + 0.3, p.y + h, p.y + h + 0.5, "concrete", "concrete", "", Color(0.8, 0.8, 0.8), 0.0, false, false)
	var b := Basis(Vector3.UP, yaw)
	var fwd := b * Vector3(0, 0, -1)
	var right := b * Vector3(1, 0, 0)
	# roller shutter loading doors on the street front (Poly Haven scan)
	# rolled-up shutter box over the open loading door
	_block(p + fwd * (dd * 0.5 + 0.2), yaw, 4.8, 0.4, p.y + 4.2, p.y + 4.7, "int_metal", "int_metal", "", Color(0.6, 0.6, 0.62), p.y, false, false)
	_rooftop(Vector3(p.x, p.y + h + 0.5, p.z), yaw, w * 0.4, dd * 0.4)
	stats["buildings"] += 1

func _container_yard(p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	var cols := [Color(0.62, 0.16, 0.12), Color(0.12, 0.30, 0.55), Color(0.18, 0.42, 0.22), Color(0.85, 0.45, 0.10), Color(0.75, 0.75, 0.72)]
	for k in 4:
		var off := b * Vector3(-4.5 + k * 3.0, 0, 0)
		var layers := 1 + rng.randi() % 3
		for l in layers:
			var col: Color = cols[rng.randi() % cols.size()]
			_block(p + off, yaw + PI * 0.5, 6.1, 2.44, p.y + l * 2.6, p.y + l * 2.6 + 2.59, "steel", "steel", "", col, p.y + l * 2.6, false, l == 0)
		if layers > 1:
			_box(Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), p + off + Vector3(0, layers * 1.3, 0)), Vector3(6.1, layers * 2.6, 2.44))

func _tanks(p: Vector3) -> void:
	for k in 2:
		var c := p + Vector3(-3.5 + k * 7.0, 0, rng.randf_range(-2.0, 2.0))
		var r := rng.randf_range(2.6, 3.4)
		var h := rng.randf_range(7.0, 11.0)
		_cyl("steel", c, r, r, p.y, p.y + h, 14, Color(0.86, 0.87, 0.88))
		_cyl("metal", c, r, 0.4, p.y + h, p.y + h + 1.2, 14, Color(0.7, 0.7, 0.72))
		_box(Transform3D(Basis(), c + Vector3(0, h * 0.5, 0)), Vector3(r * 1.6, h, r * 1.6))
	if rng.randf() < 0.5:
		var ch := p + Vector3(0, 0, 5.0)
		_cyl("brick_tower", ch, 1.3, 0.9, p.y, p.y + 26.0, 10, Color(0.9, 0.8, 0.75))
		_box(Transform3D(Basis(), ch + Vector3(0, 13.0, 0)), Vector3(2.0, 26.0, 2.0))

func _plaza(p: Vector3, size: Vector2) -> void:
	_flat("cobble", p.x - size.x * 0.5 + 0.4, p.x + size.x * 0.5 - 0.4, p.z - size.y * 0.5 + 0.4, p.z + size.y * 0.5 - 0.4, p.y + 0.01)
	_tree(p + Vector3(-2.5, 0, -2.5), 1.0, true)
	_tree(p + Vector3(2.5, 0, 2.5), 1.0, true)
	_prop("bench", p + Vector3(2.5, 0, -2.5), 0.0, 1.5)
	_prop("bench", p + Vector3(-2.5, 0, 2.5), PI, 1.5)

func _cafe(p: Vector3, size: Vector2) -> void:
	_flat("cobble", p.x - size.x * 0.5 + 0.3, p.x + size.x * 0.5 - 0.3, p.z - size.y * 0.5 + 0.3, p.z + size.y * 0.5 - 0.3, p.y + 0.01, Color(1.0, 0.92, 0.85))
	for k: float in [-1.0, 1.0]:
		var c := p + Vector3(k * 2.4, 0, 0)
		var col: Color = [Color(0.85, 0.82, 0.74), Color(0.62, 0.14, 0.14), Color(0.15, 0.3, 0.45)][rng.randi() % 3]
		_cyl("metal", c, 0.05, 0.05, p.y, p.y + 2.3, 5, Color(0.3, 0.3, 0.3), false)
		_cyl("awning", c + Vector3(0, 0, 0), 1.6, 0.05, p.y + 2.0, p.y + 2.6, 8, col)
		_block(c, 0.0, 0.8, 0.8, p.y + 0.72, p.y + 0.76, "metal", "metal", "", Color(0.6, 0.6, 0.6), 0.0, false, false)
		_cyl("metal", c, 0.04, 0.04, p.y, p.y + 0.72, 5, Color(0.3, 0.3, 0.3), false)
	_tree(p + Vector3(0, 0, -size.y * 0.35), 0.9, true)

## tree: bark trunk + crossed photo-leaf cards (round broadleaf or conifer)
func _tree(p: Vector3, size_mul: float, solid: bool) -> void:
	var sc := size_mul * rng.randf_range(0.9, 1.3)
	var conifer := rng.randf() < 0.25
	var trunk_h := (2.2 if not conifer else 1.4) * sc
	_cyl("bark", p, 0.2 * sc, 0.13 * sc, p.y, p.y + trunk_h + 1.0 * sc, 6, Color(0.9, 0.85, 0.8), false)
	var cw := (5.5 if not conifer else 4.2) * sc
	var ch := (5.0 if not conifer else 7.0) * sc
	var u0 := 0.5 if conifer else 0.0
	var y0 := p.y + trunk_h - (0.6 if not conifer else 0.0) * sc
	var col := Color(rng.randf_range(0.8, 1.05), rng.randf_range(0.85, 1.05), rng.randf_range(0.75, 0.95))
	var a := rng.randf() * PI
	for k in 3:
		var dir := Vector3(cos(a + k * PI / 3.0), 0, sin(a + k * PI / 3.0)) * cw * 0.5
		_quad("leaves", p, p - dir + Vector3(0, y0 - p.y, 0), p + dir + Vector3(0, y0 - p.y, 0), p + dir + Vector3(0, y0 - p.y + ch, 0), p - dir + Vector3(0, y0 - p.y + ch, 0),
			Vector2(u0, 1), Vector2(u0 + 0.5, 1), Vector2(u0 + 0.5, 0), Vector2(u0, 0), col)
	if not conifer:
		# a horizontal card through the crown so it does not look flat from above
		var hy := y0 + ch * 0.55
		var r := cw * 0.42
		_quad("leaves_top", p, Vector3(p.x - r, hy, p.z + r), Vector3(p.x + r, hy, p.z + r), Vector3(p.x + r, hy, p.z - r), Vector3(p.x - r, hy, p.z - r),
			Vector2(0.03, 0.95), Vector2(0.47, 0.95), Vector2(0.47, 0.05), Vector2(0.03, 0.05), col * 0.85)
	if solid:
		_box(Transform3D(Basis(), p + Vector3(0, 1.2, 0)), Vector3(0.5, 2.4, 0.5))
	stats["trees"] += 1

# ------------------------------------------------------------------------ central park
func _build_park(x0: float, x1: float, z0: float, z1: float) -> void:
	_flat("grass", x0, x1, z0, z1, CURB)
	_flat("cobble", -4.0, 4.0, z0, z1, CURB + 0.01, Color(0.95, 0.92, 0.86))     # north-south promenade
	_flat("cobble", x0, -4.0, -4.0, 4.0, CURB + 0.01, Color(0.95, 0.92, 0.86))  # east-west promenade
	_flat("cobble", 4.0, x1, -4.0, 4.0, CURB + 0.01, Color(0.95, 0.92, 0.86))
	_flat("sidewalk", -14.0, 14.0, -14.0, 14.0, CURB + 0.02)                    # fountain plaza
	_fountain()
	_pond()
	var placed := 0
	var tries := 0
	while placed < 150 and tries < 2000:
		tries += 1
		var p := Vector3(rng.randf_range(x0 + 2.0, x1 - 2.0), CURB, rng.randf_range(z0 + 2.0, z1 - 2.0))
		if absf(p.x) < 6.0 or absf(p.z) < 6.0 or (absf(p.x) < 17.0 and absf(p.z) < 17.0):
			continue
		if _near_keep_clear(p, 8.0) or _in_pond(p, 3.0):
			continue
		_tree(p, 1.15, true)
		placed += 1
	var t := -60.0
	while t <= 60.0:
		if absf(t) > 16.0:
			_lamp(Vector3(4.8, CURB, t), Vector3(-1, 0, 0))
			_lamp(Vector3(t, CURB, 4.8), Vector3(0, 0, -1))
			_prop("bench", Vector3(-5.0, CURB, t + 4.0), -PI * 0.5, 1.5)
			_prop("bench", Vector3(t + 4.0, CURB, -5.0), 0.0, 1.5)
		t += 15.0

func _near_keep_clear(p: Vector3, r: float) -> bool:
	for k in KEEP_CLEAR:
		if Vector2(p.x - k.x, p.z - k.z).length() < r:
			return true
	return false

func _in_pond(p: Vector3, margin: float) -> bool:
	var q := Vector2((p.x - POND.x) / (POND_R.x + margin), (p.z - POND.z) / (POND_R.y + margin))
	return q.length() < 1.0

func _fountain() -> void:
	var c := Vector3(0, CURB, 0)
	var stone := Color(0.95, 0.93, 0.9)
	_cyl("concrete_light", c, 6.2, 6.0, CURB, CURB + 0.7, 24, stone)
	_cyl("water", c, 5.6, 5.6, CURB + 0.6, CURB + 0.62, 24)
	_cyl("concrete_light", c, 0.9, 0.5, CURB, CURB + 3.2, 12, stone)
	_cyl("concrete_light", c, 0.6, 1.9, CURB + 2.9, CURB + 3.4, 16, stone)
	_cyl("water", c, 1.75, 1.75, CURB + 3.3, CURB + 3.32, 16)
	_box(Transform3D(Basis(), Vector3(0, 0.35, 0)), Vector3(10.0, 0.7, 10.0))

func _pond() -> void:
	var seg := 32
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := POND + Vector3(cos(a0) * POND_R.x, 0, sin(a0) * POND_R.y)
		var p1 := POND + Vector3(cos(a1) * POND_R.x, 0, sin(a1) * POND_R.y)
		var q0 := POND + Vector3(cos(a0) * (POND_R.x + 1.0), 0, sin(a0) * (POND_R.y + 1.0))
		var q1 := POND + Vector3(cos(a1) * (POND_R.x + 1.0), 0, sin(a1) * (POND_R.y + 1.0))
		var lift := Vector3(0, CURB + 0.02, 0)
		_tri("water", POND, POND + lift, p1 + lift, p0 + lift, Vector3.UP)
		_quad("cobble", POND, q0 + Vector3(0, CURB + 0.05, 0), p0 + Vector3(0, CURB + 0.05, 0), p1 + Vector3(0, CURB + 0.05, 0), q1 + Vector3(0, CURB + 0.05, 0),
			Vector2(q0.x, q0.z) / 1.8, Vector2(p0.x, p0.z) / 1.8, Vector2(p1.x, p1.z) / 1.8, Vector2(q1.x, q1.z) / 1.8, Color(0.85, 0.8, 0.72))

# ------------------------------------------------------------------------ outskirts
func _build_outskirts() -> void:
	var placed := 0
	var tries := 0
	while placed < 110 and tries < 1500:
		tries += 1
		var a := rng.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(276.0, 292.0)
		p.x = clampf(p.x, -292.0, 292.0)
		p.z = clampf(p.z, -292.0, 292.0)
		if absf(p.x) < EDGE + 9.0 and absf(p.z) < EDGE + 9.0:
			continue
		_tree(p, 1.4, false)
		placed += 1

# ======================================================================== props (photo-scanned models, MultiMesh)
func _prop(model: String, at: Vector3, yaw: float, sc: float) -> void:
	if not _load(model):
		return
	var key := _chunk(at)
	if not _batches.has(key):
		_batches[key] = {}
	var b: Dictionary = _batches[key]
	if not b.has(model):
		b[model] = []
	(b[model] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), at))
	stats["props"] += 1

func _load(model: String) -> bool:
	if _parts.has(model):
		return not (_parts[model] as Array).is_empty()
	var list: Array = []
	var box := AABB()
	var packed := load(PROPS + String(PROP_MODELS[model])) as PackedScene
	if packed != null:
		var inst := packed.instantiate() as Node3D
		var first := true
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			var xf := Transform3D()
			var n: Node = m
			while n != null and n != inst:
				xf = (n as Node3D).transform * xf
				n = n.get_parent()
			list.append([m.mesh, xf])
			var bb := xf * m.mesh.get_aabb()
			box = bb if first else box.merge(bb)
			first = false
		inst.free()
	else:
		push_warning("BQCity: missing prop " + model)
	_parts[model] = list
	_aabbs[model] = box
	return not list.is_empty()

func _box(xf: Transform3D, size: Vector3) -> void:
	var key := _chunk(xf.origin)
	if not _boxes.has(key):
		_boxes[key] = []
	(_boxes[key] as Array).append([xf, size])

func _chunk(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x + 300.0) / CHUNK), floori((p.z + 300.0) / CHUNK))

func _chunk_node(key: Vector2i) -> Node3D:
	var nm := "Chunk_%d_%d" % [key.x, key.y]
	var n := get_node_or_null(nm) as Node3D
	if n == null:
		n = Node3D.new()
		n.name = nm
		add_child(n)
		stats["chunks"] += 1
	return n

## LOW graphics draws the city closer in (BQGraphics.view_scale, 0.65); 1.0 otherwise.
func _view_scale() -> float:
	var gfx := get_node_or_null("/root/BQGraphics")
	return float(gfx.view_scale()) if gfx != null and gfx.has_method("view_scale") else 1.0

func _flush() -> void:
	for key in _st:
		_flush_st(key)
	for key in _batches:
		_flush_batch(key)
	for key in _boxes:
		_flush_boxes(key)
	_flush_tail()

func _flush_st(key: Vector2i) -> void:
	var chunk := _chunk_node(key)
	var d: Dictionary = _st[key]
	for n in d:
		var acc := d[n] as Acc
		var m := _m(String(n))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = acc.v
		arrays[Mesh.ARRAY_NORMAL] = acc.n
		arrays[Mesh.ARRAY_TANGENT] = acc.t
		arrays[Mesh.ARRAY_COLOR] = acc.c
		arrays[Mesh.ARRAY_TEX_UV] = acc.u
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		am.surface_set_material(0, m)
		var mi := MeshInstance3D.new()
		mi.name = String(n)
		mi.mesh = am
		var v: Array = VIS[String(MATS[n][2])]
		mi.visibility_range_end = float(v[0]) * _view_scale()
		mi.visibility_range_end_margin = 20.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(v[1]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.add_child(mi)
		stats["meshes"] += 1
		stats["batches"] += 1

func _flush_batch(key: Vector2i) -> void:
	var chunk := _chunk_node(key)
	var b: Dictionary = _batches[key]
	for model in b:
		var xfs: Array = b[model]
		for part in _parts[model]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, (xfs[i] as Transform3D) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = String(model)
			mmi.multimesh = mm
			mmi.visibility_range_end = float(VIS["prop"][0]) * _view_scale()
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chunk.add_child(mmi)
			stats["batches"] += 1
			stats["instances"] += xfs.size()

func _flush_boxes(key: Vector2i) -> void:
	var chunk := _chunk_node(key)
	var body := StaticBody3D.new()
	body.name = "Solid"
	chunk.add_child(body)
	for bx in _boxes[key]:
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = bx[1]
		cs.shape = shape
		cs.transform = bx[0]
		body.add_child(cs)
		stats["boxes"] += 1

const SIGNS_PER_FRAME := 20
## streamed build: the ~330 store signs in one frame cost ~150 ms (text shaping), so nearest first, in budget
func _flush_tail_async(focus: Vector3) -> void:
	_st.clear()
	var list: Array = _labels.duplicate()
	list.sort_custom(func(a, b): return (a[0] as Vector3).distance_squared_to(focus) < (b[0] as Vector3).distance_squared_to(focus))
	var frame_t := Time.get_ticks_msec()
	var made := 0
	for lb in list:
		_make_sign(lb)
		made += 1
		# a Label3D shapes its text later in the frame, so the clock above misses it: cap the count too
		if made % SIGNS_PER_FRAME == 0 or Time.get_ticks_msec() - frame_t > STREAM_BUDGET_MS:
			await get_tree().process_frame
			if not is_inside_tree(): return
			frame_t = Time.get_ticks_msec()

func _flush_tail() -> void:
	_st.clear()
	# store signs (short visibility range so only nearby ones draw)
	for lb in _labels:
		_make_sign(lb)

func _make_sign(lb: Array) -> void:
	var l := Label3D.new()
	l.text = String(lb[2])
	l.font_size = 64
	l.pixel_size = 0.008
	l.outline_size = 10
	l.modulate = Color(1.0, 0.86, 0.35)
	l.visibility_range_end = 55.0
	l.double_sided = false
	var at: Vector3 = lb[0]
	add_child(l)
	l.global_transform = Transform3D(Basis(Vector3.UP, float(lb[1]) + PI), at)

# ======================================================================== WALK-IN BUILDINGS (27 Dec 2026)
## Owner: "make me able to walk into all of them ... make it workable before you move on". Every building's
## ground floor is a real hollow room: a door opening in the street front (with reveals), inner walls, floor,
## ceiling, furniture with collision; shops have a working counter (gun store / agents / cafe / hero store);
## towers and offices have a lift to a walled roof (sniper spots); houses have stairs to a furnished upper floor.

## local frame of a footprint: origin c, x = right, z = BACK (front of the building is -Z)
func _lp(c: Vector3, yaw: float, x: float, y: float, z: float) -> Vector3:
	return c + Basis(Vector3.UP, yaw) * Vector3(x, 0, z) + Vector3(0, y, 0)

## wall quad with explicit u range (v from the ground like _wall)
func _wall_uv(n: String, p0: Vector3, p1: Vector3, y0: float, y1: float, u0: float, u1: float, col: Color, v_base: float) -> void:
	var tile: Vector2 = MATS[n][1]
	var va := 1.0 - (y0 - v_base) / tile.y
	var vb := 1.0 - (y1 - v_base) / tile.y
	_quad(n, (p0 + p1) * 0.5, Vector3(p0.x, y0, p0.z), Vector3(p1.x, y0, p1.z), Vector3(p1.x, y1, p1.z), Vector3(p0.x, y1, p0.z),
		Vector2(u0, va), Vector2(u1, va), Vector2(u1, vb), Vector2(u0, vb), col)

## wall p0 -> p1 with a door gap (gap_w x gap_h) centred at `gap_at` metres from p0. fit: u 0..1 over the wall.
func _wall_gap(n: String, p0: Vector3, p1: Vector3, y0: float, y1: float, col: Color, fit: bool, v_base: float,
		gap_at: float, gap_w: float, gap_h: float, u_base := 0.0) -> void:
	var tile: Vector2 = MATS[n][1]
	var L := Vector2(p1.x - p0.x, p1.z - p0.z).length()
	var dir := (p1 - p0) / L
	var s0 := gap_at - gap_w * 0.5
	var s1 := gap_at + gap_w * 0.5
	var u := func(sv: float) -> float: return (sv / L) if fit else (u_base + sv / tile.x)
	_wall_uv(n, p0, p0 + dir * s0, y0, y1, u.call(0.0), u.call(s0), col, v_base)
	_wall_uv(n, p0 + dir * s1, p1, y0, y1, u.call(s1), u.call(L), col, v_base)
	if gap_w > 0.0 and y0 + gap_h < y1 - 0.01:
		_wall_uv(n, p0 + dir * s0, p0 + dir * s1, y0 + gap_h, y1, u.call(s0), u.call(s1), col, v_base)

## collision box for a wall segment (inside the footprint, WALL_T thick)
func _wall_box(c: Vector3, p0: Vector3, p1: Vector3, y0: float, y1: float) -> void:
	var dir := (p1 - p0)
	dir.y = 0.0
	var L := dir.length()
	if L < 0.05:
		return
	dir /= L
	var mid := (p0 + p1) * 0.5
	var perp := Vector3(-dir.z, 0, dir.x)
	if perp.dot(Vector3(c.x - mid.x, 0, c.z - mid.z)) < 0.0:
		perp = -perp
	var o := mid + perp * (WALL_T * 0.5)
	_box(Transform3D(Basis(Vector3.UP, atan2(-dir.z, dir.x)), Vector3(o.x, (y0 + y1) * 0.5, o.z)), Vector3(L, y1 - y0, WALL_T))

## horizontal rectangle facing DOWN (ceilings), local frame
func _ceil_r(n: String, c: Vector3, yaw: float, w: float, d: float, col := Color.WHITE) -> void:
	var tile: Vector2 = MATS[n][1]
	var b := Basis(Vector3.UP, yaw)
	var hx := b * Vector3(w * 0.5, 0, 0)
	var hz := b * Vector3(0, 0, d * 0.5)
	_quad(n, c, c - hx - hz, c + hx - hz, c + hx + hz, c - hx + hz,
		Vector2(0, 0), Vector2(w / tile.x, 0), Vector2(w / tile.x, d / tile.y), Vector2(0, d / tile.y), col)

## A hollow storey: outside walls (front with door), inner walls, door reveals, floor, ceiling, wall collision.
## Returns the room record (also stored in `rooms`).
func _hollow(c: Vector3, yaw: float, w: float, d: float, y0: float, y1: float, front: String, side: String,
		col: Color, v_base: float, fit_front: bool, door_w: float, door_h: float, int_wall: String, int_floor: String,
		kind: String, ceiling := true) -> Dictionary:
	var k := _corners(c, yaw, w, d)
	var T := WALL_T
	var ki := _corners(c, yaw, w - T * 2.0, d - T * 2.0)
	door_h = minf(door_h, y1 - y0 - 0.3)
	# outside
	_wall_gap(front, k[0], k[1], y0, y1, Color.WHITE if fit_front else col, fit_front, v_base, w * 0.5, door_w, door_h, rng.randf())
	for i in [1, 2, 3]:
		_wall(side, k[i], k[(i + 1) % 4], y0, y1, col, rng.randf(), false, v_base)
	# inside (walls face inwards: reversed) - built when the hero comes near (see _later)
	_later(c, func():
		_wall_gap(int_wall, ki[1], ki[0], y0, y1, Color.WHITE, false, y0, (w - T * 2.0) * 0.5, door_w, door_h)
		for i in [1, 2, 3]:
			_wall(int_wall, ki[(i + 1) % 4], ki[i], y0, y1, Color.WHITE, 0.0, false, y0)
		if int_floor != "":
			_flat_r(int_floor, Vector3(c.x, y0 + 0.02, c.z), yaw, w - T * 2.0, d - T * 2.0)
		if ceiling:
			_ceil_r("int_plaster", Vector3(c.x, y1 - 0.01, c.z), yaw, w - T * 2.0, d - T * 2.0, Color(0.95, 0.95, 0.95)))
	# door reveals (jambs + head) through the wall thickness
	var b := Basis(Vector3.UP, yaw)
	var right := b * Vector3(1, 0, 0)
	var fwd := b * Vector3(0, 0, -1)
	var fo := c + fwd * (d * 0.5)
	var fi := c + fwd * (d * 0.5 - T)
	var hw := door_w * 0.5
	if door_w > 0.0:
		_reveal(fo, fi, right, fwd, hw, y0, door_h, yaw, door_w)
	# collision: front either side of the door + lintel, three solid walls
	var dl := c + fwd * (d * 0.5) - right * hw
	var dr := c + fwd * (d * 0.5) + right * hw
	_wall_box(c, k[0], dr, y0, y1)
	_wall_box(c, dl, k[1], y0, y1)
	if door_w > 0.0 and y0 + door_h < y1 - 0.05:
		_wall_box(c, dr, dl, y0 + door_h, y1)
	for i in [1, 2, 3]:
		_wall_box(c, k[i], k[(i + 1) % 4], y0, y1)
	var room := {"c": c, "yaw": yaw, "hw": w * 0.5 - T, "hd": d * 0.5 - T, "y0": y0, "y1": y1, "kind": kind, "store": "",
		"door": c + fwd * (d * 0.5 + 0.8)}
	rooms.append(room)
	if door_w > 0.0:
		stats["walk_in"] += 1
	return room

func _reveal(fo: Vector3, fi: Vector3, right: Vector3, fwd: Vector3, hw: float, y0: float, door_h: float, yaw: float, door_w: float) -> void:
	_wall("concrete_light", fi - right * hw, fo - right * hw, y0, y0 + door_h, Color(0.8, 0.8, 0.8))
	_wall("concrete_light", fo + right * hw, fi + right * hw, y0, y0 + door_h, Color(0.8, 0.8, 0.8))
	var hy := y0 + door_h
	_quad("concrete_light", fo, Vector3(fo.x, hy, fo.z) - right * hw, Vector3(fo.x, hy, fo.z) + right * hw,
		Vector3(fi.x, hy, fi.z) + right * hw, Vector3(fi.x, hy, fi.z) - right * hw, Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.1), Vector2(0, 0.1), Color(0.75, 0.75, 0.75))
	# dark threshold strip so the doorway reads from the street
	_flat_r("int_dark", Vector3(fo.x, y0 + 0.012, fo.z) - fwd * (WALL_T * 0.5), yaw, door_w, WALL_T)

## furniture block in the room frame (x right, z back), optional collision
func _furn(c: Vector3, yaw: float, x: float, z: float, w: float, d: float, y0: float, h: float, side: String, top: String, collide := true, col := Color.WHITE, ryaw := 0.0) -> void:
	_block(_lp(c, yaw, x, 0, z), yaw + ryaw, w, d, y0, y0 + h, side, top, "", col, y0, false, collide)

func _spot(pos: Vector3, label: String, kind: String, extra := {}) -> Dictionary:
	var sp := {"pos": pos, "label": label, "kind": kind}
	sp.merge(extra)
	var key := Vector2i(floori(pos.x / 16.0), floori(pos.z / 16.0))
	if not _spots.has(key):
		_spots[key] = []
	(_spots[key] as Array).append(sp)
	spots_total += 1
	return sp

## lobby with reception desk, sofas and a lift on the back wall that goes to the roof (and back)
func _lobby(room: Dictionary, roof_y: float, roof_w: float, roof_d: float) -> void:
	var c: Vector3 = room["c"]
	var yaw: float = room["yaw"]
	var hw: float = room["hw"]
	var hd: float = room["hd"]
	var y0: float = room["y0"]
	_later(c, func(): _lobby_inside(c, yaw, hw, hd, y0))
	var b := Basis(Vector3.UP, yaw)
	var right := b * Vector3(1, 0, 0)
	var lobby_pt := _lp(c, yaw, 0, y0 + 0.05, hd - 1.3)
	# roof: walled parapet (sniper cover) + lift hut
	var rc := Vector3(c.x, 0.0, c.z)
	var rw := roof_w * 0.5
	var rd := roof_d * 0.5
	for e in [[0.0, -rd, roof_w, 0.3], [0.0, rd, roof_w, 0.3], [-rw, 0.0, 0.3, roof_d], [rw, 0.0, 0.3, roof_d]]:
		_furn(rc, yaw, e[0], e[1], e[2], e[3], roof_y, 1.1, "concrete_light", "concrete_light", true, Color(0.9, 0.9, 0.9))
	var hut_z := rd - 2.2
	_furn(rc, yaw, 0.0, hut_z, 3.2, 3.0, roof_y, 3.0, "concrete", "concrete", true, Color(0.85, 0.85, 0.85))
	var hut_front := _lp(rc, yaw, 0, 0, hut_z - 1.52)
	_wall("int_steel", hut_front - right * 0.8, hut_front + right * 0.8, roof_y, roof_y + 2.3, Color(0.85, 0.87, 0.9))
	var roof_pt := _lp(rc, yaw, 0, roof_y + 0.1, hut_z - 2.6)
	# one lift serves every floor: LOBBY, the office floors (see _shaft) and the ROOF
	var stops: Array = room.get("stops", [])
	stops.push_front(["LOBBY", lobby_pt + _lp(Vector3.ZERO, yaw, 0, 0, -1.2), yaw])
	stops.append(["ROOF", roof_pt, yaw + PI])
	_spot(lobby_pt, "TAKE LIFT", "lift", {"to": roof_pt, "face": yaw + PI, "stops": stops})
	_spot(roof_pt, "LIFT DOWN", "lift", {"to": lobby_pt + _lp(Vector3.ZERO, yaw, 0, 0, -1.2), "face": yaw, "stops": stops})
	for f in room.get("floors", []):
		_spot(f["lift"], "TAKE LIFT", "lift", {"to": lobby_pt + _lp(Vector3.ZERO, yaw, 0, 0, -1.2), "face": yaw, "stops": stops})
	room["stops"] = stops
	room["roof"] = roof_pt
	stats["lifts"] += 1

func _lobby_inside(c: Vector3, yaw: float, hw: float, hd: float, y0: float) -> void:
	_furn(c, yaw, -hw * 0.35, -hd * 0.1, 2.6, 0.8, y0, 1.05, "int_furn", "int_marble")       # reception desk
	_furn(c, yaw, -hw + 0.55, -hd * 0.45, 0.9, 2.2, y0, 0.45, "int_fabric", "int_fabric", true, Color(0.35, 0.38, 0.45))
	_furn(c, yaw, -hw + 0.25, -hd * 0.45, 0.3, 2.2, y0, 0.85, "int_fabric", "int_fabric", true, Color(0.35, 0.38, 0.45))
	_furn(c, yaw, hw * 0.45, -hd * 0.45, 1.0, 1.0, y0, 0.45, "int_furn", "int_furn")        # coffee table
	# lift doors (steel) on the back wall
	var back := _lp(c, yaw, 0, 0, hd - 0.02)
	var b := Basis(Vector3.UP, yaw)
	var right := b * Vector3(1, 0, 0)
	_wall("int_steel", back + right * 0.9, back - right * 0.9, y0, y0 + 2.5, Color(0.85, 0.87, 0.9))
	_wall("int_dark", back + right * 0.03 + b * Vector3(0, 0, -0.01), back - right * 0.03 + b * Vector3(0, 0, -0.01), y0, y0 + 2.5)

## Office / tower shaft above the lobby: hollow walls (collision) and up to 3 real office floors the lift stops
## at (first, middle, top). Each floor is a solid slab with a ceiling slab over it; furniture is built lazily.
## The middle floor (or the only one) gets a street balcony with a railing - a sniper perch.
const STOREY := 3.6
func _shaft(room: Dictionary, c: Vector3, yaw: float, w: float, d: float, y_lo: float, y_hi: float) -> void:
	var k := _corners(c, yaw, w, d)
	for i in 4:
		_wall_box(c, k[i], k[(i + 1) % 4], y_lo, y_hi)
	var n := floori((y_hi - y_lo - 0.6) / STOREY)
	var floors: Array = []
	var stops: Array = []
	room["floors"] = floors
	room["stops"] = stops
	if n < 1:
		_box(Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, (y_lo + y_hi) * 0.5, c.z)), Vector3(w - WALL_T * 2.0, y_hi - y_lo, d - WALL_T * 2.0))
		return
	var picks: Array = [0]
	if n >= 3: picks.append(n / 2)
	if n >= 5: picks.append(n - 1)
	var b := Basis(Vector3.UP, yaw)
	var iw := w - WALL_T * 2.0
	var idp := d - WALL_T * 2.0
	var hw := iw * 0.5
	var hd := idp * 0.5
	var balcony_i: int = picks[1] if picks.size() > 1 else picks[0]
	var prev_top := y_lo
	var lobby_i := rooms.size() - 1
	for i in picks:
		var fy: float = y_lo + i * STOREY + 0.3
		# solid filler from the previous ceiling up to this floor: nothing to fall into, nothing hidden
		if fy - 0.3 - prev_top > 0.05:
			_box(Transform3D(b, Vector3(c.x, (prev_top + fy - 0.3) * 0.5, c.z)), Vector3(iw, fy - 0.3 - prev_top, idp))
		_box(Transform3D(b, Vector3(c.x, fy - 0.15, c.z)), Vector3(iw, 0.3, idp))
		_box(Transform3D(b, Vector3(c.x, fy + 3.15, c.z)), Vector3(iw, 0.3, idp))
		prev_top = fy + 3.3
		var label := "FLOOR %d" % (i + 1)
		var f := {"y": fy, "label": label, "lift": _lp(c, yaw, 0, fy + 0.05, hd - 1.3)}
		_later(c, func(): _office_floor(c, yaw, hw, hd, fy))
		if i == balcony_i:
			f["balcony"] = _balcony(c, yaw, hw, hd, w, d, fy)
		floors.append(f)
		stops.append([label, _lp(c, yaw, 0, fy + 0.1, hd - 2.6), yaw + PI])
		rooms.append({"c": c, "yaw": yaw, "hw": hw, "hd": hd, "y0": fy, "y1": fy + 3.0, "kind": "office_floor", "store": "",
			"door": f["lift"], "lobby": lobby_i, "floor": f})
		stats["floors"] += 1
	if y_hi - prev_top > 0.05:
		_box(Transform3D(b, Vector3(c.x, (prev_top + y_hi) * 0.5, c.z)), Vector3(iw, y_hi - prev_top, idp))

## an open-plan office floor: plaster walls, carpet, ceiling, desk rows with chairs, lift doors, a water cooler
func _office_floor(c: Vector3, yaw: float, hw: float, hd: float, fy: float) -> void:
	var ki := _corners(c, yaw, hw * 2.0, hd * 2.0)
	for i in 4:
		_wall("int_plaster", ki[(i + 1) % 4], ki[i], fy, fy + 3.0, Color(0.96, 0.95, 0.92), 0.0, false, fy)
	_flat_r("int_carpet", Vector3(c.x, fy + 0.02, c.z), yaw, hw * 2.0, hd * 2.0, Color(0.55, 0.6, 0.7))
	_ceil_r("int_plaster", Vector3(c.x, fy + 2.99, c.z), yaw, hw * 2.0, hd * 2.0, Color(0.97, 0.97, 0.97))
	# desks: two rows either side of a central aisle (aisle kept clear from the front wall to the lift)
	var rows := clampi(int((hd * 2.0 - 5.0) / 2.6), 1, 6)
	for r in rows:
		var z := -hd + 1.8 + r * 2.6
		for sx in [-1.0, 1.0]:
			var x: float = sx * (1.6 + minf(hw - 2.2, 2.2) * 0.5)
			if absf(x) + 0.9 > hw:
				continue
			_furn(c, yaw, x, z, 1.6, 0.8, fy, 0.75, "int_furn", "int_furn")
			_furn(c, yaw, x, z + 0.75, 0.5, 0.5, fy, 0.48, "int_fabric", "int_fabric", false, Color(0.2, 0.22, 0.28))
			_furn(c, yaw, x, z - 0.15, 0.5, 0.05, fy + 0.75, 0.35, "int_dark", "int_dark", false)     # monitor
	_furn(c, yaw, hw - 0.4, hd - 0.4, 0.4, 0.4, fy, 1.1, "int_metal", "int_plaster", true, Color(0.8, 0.85, 0.9))
	var b := Basis(Vector3.UP, yaw)
	var right := b * Vector3(1, 0, 0)
	var back := _lp(c, yaw, 0, 0, hd - 0.02)
	_wall("int_steel", back + right * 0.9, back - right * 0.9, fy, fy + 2.5, Color(0.85, 0.87, 0.9))
	_wall("int_dark", back + right * 0.03 + b * Vector3(0, 0, -0.01), back - right * 0.03 + b * Vector3(0, 0, -0.01), fy, fy + 2.5)
	# glass door to the balcony / window strip on the street wall (inside face)
	var front := _lp(c, yaw, 0, 0, -hd + 0.02)
	_wall("int_dark", front - right * minf(hw - 0.3, 3.0), front + right * minf(hw - 0.3, 3.0), fy + 0.9, fy + 2.4)

## street balcony with a 1.1 m railing outside one office floor; STEP OUT / GO INSIDE move you through the glass door
func _balcony(c: Vector3, yaw: float, hw: float, hd: float, w: float, d: float, fy: float) -> Dictionary:
	var bw := minf(w * 0.6, 6.0)
	var z := -d * 0.5 - 0.8
	_furn(c, yaw, 0.0, z, bw, 1.6, fy - 0.3, 0.3, "concrete_light", "concrete_light", true, Color(0.9, 0.9, 0.88))
	_furn(c, yaw, 0.0, z - 0.75, bw, 0.1, fy, 1.1, "int_steel", "int_steel", true, Color(0.75, 0.78, 0.8))
	for sx in [-1.0, 1.0]:
		_furn(c, yaw, sx * (bw * 0.5 - 0.05), z, 0.1, 1.6, fy, 1.1, "int_steel", "int_steel", true, Color(0.75, 0.78, 0.8))
	# the glass door seen from the street
	var b := Basis(Vector3.UP, yaw)
	var right := b * Vector3(1, 0, 0)
	var face := c + b * Vector3(0, 0, -d * 0.5 - 0.02)
	_wall("int_dark", face + right * 1.0, face - right * 1.0, fy, fy + 2.4)
	var out_pt := _lp(c, yaw, 0, fy + 0.1, z + 0.1)
	var in_pt := _lp(c, yaw, 0, fy + 0.1, -hd + 1.0)
	_spot(in_pt, "STEP OUT ON BALCONY", "door", {"to": out_pt, "face": yaw})
	_spot(out_pt, "GO BACK INSIDE", "door", {"to": in_pt + b * Vector3(0, 0, 0.8), "face": yaw + PI})
	stats["balconies"] += 1
	return {"out": out_pt, "in": in_pt}

## shop interior: counter at the back, shelves on the side walls, a store you can really open at the counter
func _store_room(room: Dictionary, store: String) -> void:
	var c: Vector3 = room["c"]
	var yaw: float = room["yaw"]
	var hw: float = room["hw"]
	var hd: float = room["hd"]
	var y0: float = room["y0"]
	room["store"] = store
	var cz := hd - 1.6
	_later(c, func(): _store_inside(c, yaw, hw, hd, y0, store, cz))
	var pt := _lp(c, yaw, 0.0, y0 + 0.05, cz - 1.2)
	var info: Array = STORES[store]
	_spot(pt, String(info[1]), "store", {"store": store, "room": rooms.size() - 1})
	room["keeper_at"] = _lp(c, yaw, 0.0, y0, cz + 0.85)
	# sign over the door
	var b := Basis(Vector3.UP, yaw)
	_labels.append([c + b * Vector3(0, 0, -(hd + WALL_T) - 0.05) + Vector3(0, y0 + 3.45, 0), yaw, String(info[0])])
	stats["stores"] += 1

func _store_inside(c: Vector3, yaw: float, hw: float, hd: float, y0: float, store: String, cz: float) -> void:
	var top := "int_marble" if store != "weapons" else "int_dark"
	_furn(c, yaw, 0.0, cz, minf(hw * 1.3, 4.0), 0.7, y0, 1.0, "int_furn", top)                # counter
	match store:
		"cafe":
			for t in [[-hw * 0.5, -hd * 0.35], [hw * 0.5, -hd * 0.35], [-hw * 0.5, hd * 0.05], [hw * 0.5, hd * 0.05]]:
				_furn(c, yaw, t[0], t[1], 0.9, 0.9, y0 + 0.72, 0.05, "int_furn", "int_furn", false)
				_furn(c, yaw, t[0], t[1], 0.12, 0.12, y0, 0.72, "int_metal", "", false)
				_box(Transform3D(Basis(), _lp(c, yaw, t[0], y0 + 0.38, t[1])), Vector3(0.9, 0.76, 0.9))
				for sx in [-0.75, 0.75]:
					_furn(c, yaw, t[0] + sx, t[1], 0.45, 0.45, y0, 0.46, "int_fabric", "int_fabric", true, Color(0.55, 0.25, 0.2))
		"weapons":
			for sx in [-1.0, 1.0]:
				_furn(c, yaw, sx * (hw - 0.3), 0.0, 0.5, hd * 1.4, y0, 2.4, "int_dark", "int_dark")
				for r in 3:
					_furn(c, yaw, sx * (hw - 0.6), 0.0, 0.12, hd * 1.3, y0 + 0.9 + r * 0.55, 0.08, "int_metal", "int_metal", false, Color(0.6, 0.6, 0.62))
		"outfits":
			for sx in [-1.0, 1.0]:
				_furn(c, yaw, sx * (hw - 0.45), 0.0, 0.06, hd * 1.2, y0 + 1.7, 0.06, "int_metal", "", false)
				for r in 5:
					var fz := -hd * 0.55 + r * hd * 0.27
					_furn(c, yaw, sx * (hw - 0.45), fz, 0.5, 0.18, y0 + 0.75, 0.95, "int_fabric", "int_fabric", false,
						[Color(0.75, 0.2, 0.25), Color(0.2, 0.3, 0.7), Color(0.9, 0.85, 0.7), Color(0.15, 0.15, 0.15), Color(0.3, 0.6, 0.35)][r])
			_furn(c, yaw, -hw * 0.5, -hd * 0.2, 0.8, 0.8, y0, 0.3, "int_marble", "int_marble")   # display podium (off the aisle)
		"agency":
			_furn(c, yaw, -hw * 0.5, -hd * 0.2, 1.6, 0.8, y0, 0.76, "int_furn", "int_furn")
			_furn(c, yaw, hw * 0.5, -hd * 0.2, 1.6, 0.8, y0, 0.76, "int_furn", "int_furn")
			_furn(c, yaw, 0.0, hd - 0.35, hw * 1.4, 0.15, y0 + 1.2, 1.0, "int_dark", "int_dark", false)   # screen wall

## one flight of stairs inside a room frame: rises `rise` over `run` towards +z, width sw, at x = sx
func _stairs(c: Vector3, yaw: float, sx: float, z0: float, run: float, sw: float, y0: float, rise: float) -> void:
	var steps := 14
	var sr := rise / steps
	var sd := run / steps
	var b := Basis(Vector3.UP, yaw)
	var right := b * Vector3(1, 0, 0)
	var back := b * Vector3(0, 0, 1)
	for i in steps:
		var zf := z0 + sd * i
		var yt := y0 + sr * (i + 1)
		var f0 := _lp(c, yaw, sx - sw * 0.5, 0, zf)
		var f1 := _lp(c, yaw, sx + sw * 0.5, 0, zf)
		# riser (faces -z = towards the front) and tread
		_wall("int_furn", f1, f0, yt - sr, yt, Color(0.8, 0.75, 0.7))
		var tc := _lp(c, yaw, sx, yt, zf + sd * 0.5)
		_flat_r("int_wood", tc, yaw, sw, sd)
	# side stringer facing the room
	var s0 := _lp(c, yaw, sx - sw * 0.5, 0, z0)
	var s1 := _lp(c, yaw, sx - sw * 0.5, 0, z0 + run)
	_quad("int_plaster", (s0 + s1) * 0.5, Vector3(s0.x, y0, s0.z), Vector3(s1.x, y0, s1.z), Vector3(s1.x, y0 + rise, s1.z), Vector3(s0.x, y0 + sr, s0.z),
		Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0.9))
	# walkable ramp collision under the steps
	var L := Vector2(run, rise).length()
	var ang := atan2(rise, run)
	var mid := _lp(c, yaw, sx, y0 + rise * 0.5 - 0.12, z0 + run * 0.5)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -ang)
	_box(Transform3D(basis, mid), Vector3(sw, 0.2, L))
	stats["stairs"] += 1

# ======================================================================== interactions (used by city_interact.gd)
const CAFE_MENU := [["COFFEE", 15, 15], ["JOLLOF + CHICKEN", 40, 45], ["FRESH JUICE", 20, 25]]

## the walk-in action under the hero's feet: {"city": true, "label", "spot"} or {}
func context_at(p: Vector3) -> Dictionary:
	var key := Vector2i(floori(p.x / 16.0), floori(p.z / 16.0))
	var best := {}
	var bd := 1.9
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for sp in _spots.get(key + Vector2i(dx, dz), []):
				var q: Vector3 = sp["pos"]
				if absf(q.y - p.y) > 1.6:
					continue
				var d := Vector2(q.x - p.x, q.z - p.z).length()
				if d < bd:
					bd = d
					best = sp
	if best.is_empty():
		return {}
	return {"city": true, "label": String(best["label"]), "spot": best}

## index of the walk-in room the point is inside, or -1
func room_at(p: Vector3) -> int:
	for i in rooms.size():
		var r: Dictionary = rooms[i]
		var c: Vector3 = r["c"]
		if p.y < float(r["y0"]) - 0.5 or p.y > float(r["y1"]):
			continue
		if absf(p.x - c.x) > 40.0 or absf(p.z - c.z) > 40.0:
			continue
		var lp := Basis(Vector3.UP, float(r["yaw"])).inverse() * (p - c)
		if absf(lp.x) < float(r["hw"]) and absf(lp.z) < float(r["hd"]):
			return i
	return -1

func do_action(t: Dictionary, ci: Node) -> void:
	var sp: Dictionary = t.get("spot", {})
	var hero := ci.get("player") as Node3D
	match String(sp.get("kind", "")):
		"lift":
			_lift_menu(hero, ci, sp)
		"door":
			_move_hero(hero, ci, sp["to"], float(sp.get("face", 0.0)), sp["pos"], "", false)
		"store":
			_open_store(String(sp["store"]), hero, ci)
		"eat":
			if ci.has_method("consume"):
				ci.consume(25, "plate", true)
			if ci.has_method("say"):
				ci.say(null, "HOME", "A hot plate of food. +25 health.")
		"rest":
			if hero != null and hero.has_method("heal"):
				hero.heal(100)
			if ci.has_method("say"):
				ci.say(null, "HOME", "You lie down for a moment... fully rested.")

## the lift button lists every stop (LOBBY, FLOOR n, ROOF) except the one you are on
func _lift_menu(hero: Node3D, ci: Node, sp: Dictionary) -> void:
	var stops: Array = sp.get("stops", [])
	if hero == null:
		return
	if stops.size() < 2 or not ci.has_method("say"):
		_ride_lift(hero, ci, sp)
		return
	var here: Vector3 = sp["pos"]
	var opts: Array = []
	for st in stops:
		var to: Vector3 = st[1]
		if absf(to.y - here.y) < 1.5:
			continue
		var face: float = st[2]
		var up := to.y > here.y
		opts.append([String(st[0]), func(): _move_hero(hero, ci, to, face, here, "Going up..." if up else "Going down...", true)])
	opts.append(["STAY HERE", func(): pass])
	ci.say(null, "LIFT", "Which floor?", opts)

func _ride_lift(hero: Node3D, ci: Node, sp: Dictionary) -> void:
	var to: Vector3 = sp["to"]
	await _move_hero(hero, ci, to, float(sp.get("face", hero.rotation.y)), sp["pos"], "Going up..." if to.y > hero.global_position.y else "Going down...", true)

## lift ride / door: fade, move the hero (and the bodyguards near them) to `to`, fade back in
func _move_hero(hero: Node3D, ci: Node, to: Vector3, face: float, from: Vector3, line: String, fade: bool) -> void:
	if hero == null:
		return
	if line != "" and ci.has_method("say"):
		ci.say(null, "LIFT", line, [], 1.2)
	if fade and ci.has_method("_fade"):
		await ci._fade(true)
	if not is_instance_valid(hero):
		return
	var sp := {"pos": from}
	hero.global_position = to
	hero.rotation.y = face
	if hero is CharacterBody3D:
		(hero as CharacterBody3D).velocity = Vector3.ZERO
	# bodyguards / Ella's guards come along in the lift
	for g in get_tree().get_nodes_in_group("bodyguards") + get_tree().get_nodes_in_group("bq_agents"):
		if g is Node3D and is_instance_valid(g) and (g as Node3D).global_position.distance_to(sp["pos"]) < 12.0:
			(g as Node3D).global_position = to + Vector3(randf_range(-1.2, 1.2), 0.2, randf_range(-1.2, 1.2))
	if fade:
		await get_tree().create_timer(0.25).timeout
		if ci.has_method("_fade"):
			ci._fade(false)

func _open_store(store: String, hero: Node3D, ci: Node) -> void:
	var keeper := _keeper if is_instance_valid(_keeper) else null
	match store:
		"weapons", "outfits":
			var ar := hero.get_node_or_null("HeroArsenal") if hero != null else null
			if ar != null and ar.has_method("open_store"):
				ar.open_store()
			elif ci.has_method("say"):
				ci.say(keeper, "SHOPKEEPER", "Sorry, the store is closed for this hero right now.")
		"agency":
			var pm := get_tree().get_first_node_in_group("bq_pause_menu")
			if pm != null and pm.has_method("open_agents"):
				pm.open_menu()
				pm.open_agents()
		"cafe":
			if not ci.has_method("say"):
				return
			var opts: Array = []
			for m in CAFE_MENU:
				var nm: String = m[0]
				var price: int = m[1]
				var heal: int = m[2]
				opts.append(["%s • %d" % [nm, price], func():
					if ci.has_method("_spend") and ci._spend(price):
						ci.say(keeper, "CAFÉ", "One %s, coming right up! +%d health." % [nm.to_lower(), heal])
						ci.consume(heal)
					else:
						ci.say(keeper, "CAFÉ", "That's %d coins and you're a little short." % price)])
			opts.append(["NO THANKS", func(): ci.say(keeper, "CAFÉ", "Come back any time!")])
			ci.say(keeper, "CAFÉ", "Welcome to Café Landly! What can I get you?", opts)

## one shopkeeper (a real rigged citizen) stands behind the counter of whichever store the hero walks into
func _update_keeper() -> void:
	if not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group("player") as Node3D
		if _hero == null:
			return
	var i := room_at(_hero.global_position)
	if i < 0 or String(rooms[i]["store"]) == "" or i == _keeper_room:
		return
	_keeper_room = i
	if is_instance_valid(_keeper):
		_keeper.queue_free()
	var packed := load("res://assets/cast/people/" + ["citizen_03", "citizen_05", "business_01", "citizen_07"][i % 4] + ".glb") as PackedScene
	var npc := load("res://scripts/landly_human_npc.gd")
	if packed == null or npc == null:
		return
	var at: Vector3 = rooms[i]["keeper_at"]
	var k := CharacterBody3D.new()
	k.name = "Shopkeeper"
	k.set_script(npc)
	k.set_meta("npc_model", packed)
	k.set_meta("npc_path", [at])
	k.set_meta("npc_mode", "idle")
	k.set_meta("npc_seed", 900 + i)
	k.set_meta("npc_face", rooms[i]["door"])
	add_child(k)
	k.global_position = at
	_keeper = k


# ======================================================================== lazy interiors
## Interiors (inner walls, floors, furniture, stairs, upper floors) are generated only for the 60 m cells
## around the hero, a few per frame - startup stays as fast as the old solid city and memory stays small.
var _jobs := {}           # Vector2i fine cell -> Array[Callable]
var _built_cells := {}
var _lazy_t := 0.0
const LAZY_RADIUS := 110.0

func _fine(at: Vector3) -> Vector2i:
	return Vector2i(1000 + floori((at.x + 300.0) / FINE), 1000 + floori((at.z + 300.0) / FINE))

func _later(at: Vector3, job: Callable) -> void:
	var k := _fine(at)
	if not _jobs.has(k):
		_jobs[k] = []
	(_jobs[k] as Array).append(job)

## build every interior within r metres of p now (tests, teleports, mission starts)
func build_interiors_near(p: Vector3, r := LAZY_RADIUS, max_cells := 999) -> int:
	var n := 0
	var keys: Array = []
	for k in _jobs:
		if _built_cells.has(k):
			continue
		var cc := Vector3((k.x - 1000 + 0.5) * FINE - 300.0, 0, (k.y - 1000 + 0.5) * FINE - 300.0)
		var d := Vector2(cc.x - p.x, cc.z - p.z).length()
		if d < r + FINE * 0.72:
			keys.append([d, k])
	keys.sort_custom(func(a, b): return a[0] < b[0])
	for e in keys:
		if n >= max_cells:
			break
		_build_cell_now(e[1])
		n += 1
	return n

func _build_cell_now(k: Vector2i) -> void:
	_built_cells[k] = true
	var saved_batches := _batches
	var saved_boxes := _boxes
	var saved_labels := _labels
	var saved_st := _st
	_st = {}
	_batches = {}
	_boxes = {}
	_labels = []
	for job in _jobs[k]:
		(job as Callable).call()
	_jobs.erase(k)
	_flush()
	_batches = saved_batches
	_boxes = saved_boxes
	_labels = saved_labels
	_st = saved_st
