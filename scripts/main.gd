extends Node3D

const WORLD_MATERIALS := preload("res://scripts/world_materials.gd")
const MODULAR_BUILDER := preload("res://scripts/landly_modular_builder.gd")
const OBJECTIVE_MARKER := preload("res://scripts/landly_objective_marker.gd")
const CITY_LIFE := preload("res://scripts/city_life.gd")
const OVERLORD_VORTEX := preload("res://scripts/overlord_vortex.gd")
const BOSS_HUD := preload("res://scripts/boss_hud.gd")

@onready var player: CharacterBody3D = $Player
@onready var sun: DirectionalLight3D = $Sun
@onready var fill_light: DirectionalLight3D = $FillLight
@onready var world_environment: WorldEnvironment = (get_node_or_null("WorldEnvironment") if get_node_or_null("WorldEnvironment") != null else get_node_or_null("Environment")) as WorldEnvironment

var active_marker: LandlyObjectiveMarker
var overlord_boss: BQOverlordVortex
var boss_hud: BQBossHUD

var day_night: BQDayNight

func _ready() -> void:
	var settings_node := get_node_or_null("Settings")
	if settings_node != null:
		settings_node.process_mode = Node.PROCESS_MODE_ALWAYS  # usable from the pause menu
	var pause_menu := BQPauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	if get_tree().get_first_node_in_group("bq_controls_guide") == null:
		var guide := BQControlsGuide.new()
		guide.name = "ControlsGuide"
		add_child(guide)
	var tutorial := BQTutorial.new()
	tutorial.name = "Tutorial"
	add_child(tutorial)
	_build_landly_city()
	_apply_time_of_day("golden")
	_build_live_landly()

## Live Landly City from the owner's photos (docs/LANDLY_LIVE_CITY.md): device-clock day/night,
## photo districts with moving people and vehicles, location sounds, full map.
func _build_live_landly() -> void:
	day_night = BQDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	day_night.setup(sun, fill_light, world_environment.environment if world_environment != null else null, player)
	var districts := BQPhotoDistricts.new()
	districts.name = "LandlyPhotoDistricts"
	get_node("LandlyCity").add_child(districts)
	districts.build(player, get_node_or_null("LandlyCity/CityLifeManager"))
	var sounds := BQCitySounds.new()
	get_node("LandlyCity").add_child(sounds)
	var flyers: Array = [districts.jet]
	for h in districts.helicopters:
		flyers.append(h["node"])
	sounds.build(day_night, districts.train, flyers)
	# Photo batch 3: airport, stadium, City Hall + Fire Station, harbour, park, rail yard, Neon Strip
	var batch3 := BQLandlyBatch3.new()
	batch3.name = "LandlyBatch3"
	get_node("LandlyCity").add_child(batch3)
	batch3.build(player, get_node("LandlyCity"))
	# 23 Dec: lifts + roofs on the last sealed tall buildings (park edge + Neon Strip) - scripts/landly_tower_lifts.gd
	BQTowerLifts.build(get_node("LandlyCity"))
	sounds.build_batch3(batch3.airliner, batch3.find_child("FireEngineOnCall", true, false) as Node3D)
	# helicopters any hero can fly (scripts/flyable_helicopter.gd): airfield pad H3 and the Defence helipad
	var heli_root := Node3D.new()
	heli_root.name = "FlyableHelicopters"
	get_node("LandlyCity").add_child(heli_root)
	BQFlyableHeli.spawn(heli_root, Vector3(102, 0.0, 106), PI)
	BQFlyableHeli.spawn(heli_root, Vector3(55, 0.4, -36), PI * 0.5)
	# real-looking water on the sea, harbour, waterfront, fountains and pools (scripts/water_look.gd)
	var water := BQWaterLook.new()
	water.name = "WaterLook"
	add_child(water)
	water.setup(get_node("LandlyCity"), day_night)
	# oil stains, tyre marks, cracks and puddles on the ground (scripts/city_wear.gd; MEDIUM/HIGH only)
	get_node("LandlyCity").add_child(preload("res://scripts/city_wear.gd").new())
	# (21 Dec) the old 24 s / 8 s first-entry city flyover is deleted — it streamed far districts and
	# hung phones. Each hero's own Aura entrance (below) is the only intro, in career AND live.
	# Hero aura: each hero's entrance + signature moments (scripts/hero_aura.gd)
	var aura := BQHeroAura.new()
	aura.name = "HeroAura"
	player.add_child(aura)
	# Hero presence: long-idle poses, bench sitting (no aura buttons), finisher poses (scripts/hero_presence.gd)
	var presence := BQHeroPresence.new()
	presence.name = "HeroPresence"
	player.add_child(presence)
	# TIER 50 LIVE — protect / hunt the president (scripts/tier50_mission.gd); only when seated in Tier 50
	var online := get_node_or_null("/root/BQOnline")
	if online != null and online.has_method("is_tier50") and online.is_tier50():
		var t50 := BQTier50Mission.new()
		t50.name = "Tier50Mission"
		add_child(t50)
		t50.setup(player, online)
	# TIER 49 LIVE — take down the Commander (scripts/tier49_mission.gd); only for promoted, seated players
	if online != null and online.has_method("is_tier49") and online.is_tier49():
		var t49 := BQTier49Mission.new()
		t49.name = "Tier49Mission"
		add_child(t49)
		t49.setup(player, online)
	# TIER 48 LIVE — GOLD RUSH (scripts/tier48_mission.gd); only for players promoted from Tier 49
	if online != null and online.has_method("is_tier48") and online.is_tier48():
		var t48 := BQTier48Mission.new()
		t48.name = "Tier48Mission"
		add_child(t48)
		t48.setup(player, online)
	# TIER 47 LIVE — CASINO HOSTAGES (scripts/tier47_mission.gd); only for players promoted from Tier 48
	if online != null and online.has_method("is_tier47") and online.is_tier47():
		var t47 := BQTier47Mission.new()
		t47.name = "Tier47Mission"
		add_child(t47)
		t47.setup(player, online)
	# TIER 46 LIVE — AIRPORT LOCKDOWN (scripts/tier46_mission.gd); only for players promoted from Tier 47
	if online != null and online.has_method("is_tier46") and online.is_tier46():
		var t46 := BQTier46Mission.new()
		t46.name = "Tier46Mission"
		add_child(t46)
		t46.setup(player, online)
	# TIER 45 LIVE — KING OF LANDLY (scripts/tier45_mission.gd); only for players promoted from Tier 46
	if online != null and online.has_method("is_tier45") and online.is_tier45():
		var t45 := BQTier45Mission.new()
		t45.name = "Tier45Mission"
		add_child(t45)
		t45.setup(player, online)
	# TIER 44 LIVE — SIEGE OF PRECINCT 12 (scripts/tier44_mission.gd); only for players promoted from Tier 45
	if online != null and online.has_method("is_tier44") and online.is_tier44():
		var t44 := BQTier44Mission.new()
		t44.name = "Tier44Mission"
		add_child(t44)
		t44.setup(player, online)
	# TIER 43 LIVE — BLACKOUT PROTOCOL (scripts/tier43_mission.gd); only for players promoted from Tier 44
	if online != null and online.has_method("is_tier43") and online.is_tier43():
		var t43 := BQTier43Mission.new()
		t43.name = "Tier43Mission"
		add_child(t43)
		t43.setup(player, online)
	# TIER 42 LIVE — WARLORD'S DAWN (scripts/tier42_mission.gd); only for players promoted from Tier 43
	if online != null and online.has_method("is_tier42") and online.is_tier42():
		var t42 := BQTier42Mission.new()
		t42.name = "Tier42Mission"
		add_child(t42)
		t42.setup(player, online)
	# TIER 41 LIVE — IRON CONVOY (scripts/tier41_mission.gd); only for players promoted from Tier 42
	if online != null and online.has_method("is_tier41") and online.is_tier41():
		var t41 := BQTier41Mission.new()
		t41.name = "Tier41Mission"
		add_child(t41)
		t41.setup(player, online)
	# TIER 40 LIVE — HARBOUR OF GHOSTS (scripts/tier40_mission.gd); only for players promoted from Tier 41
	if online != null and online.has_method("is_tier40") and online.is_tier40():
		var t40 := BQTier40Mission.new()
		t40.name = "Tier40Mission"
		add_child(t40)
		t40.setup(player, online)
	# TIER 39 LIVE — RED QUARANTINE (scripts/tier39_mission.gd); only for players promoted from Tier 40
	if online != null and online.has_method("is_tier39") and online.is_tier39():
		var t39 := BQTier39Mission.new()
		t39.name = "Tier39Mission"
		add_child(t39)
		t39.setup(player, online)
	# TIER 38 LIVE — SKYFALL (scripts/tier38_mission.gd); only for players promoted from Tier 39
	if online != null and online.has_method("is_tier38") and online.is_tier38():
		var t38 := BQTier38Mission.new()
		t38.name = "Tier38Mission"
		add_child(t38)
		t38.setup(player, online)
	# TIER 37 LIVE — MIRROR SQWAD (scripts/tier37_mission.gd); only for players promoted from Tier 38
	if online != null and online.has_method("is_tier37") and online.is_tier37():
		var t37 := BQTier37Mission.new()
		t37.name = "Tier37Mission"
		add_child(t37)
		t37.setup(player, online)
	# TIER 36 LIVE — JUDGMENT NIGHT (scripts/tier36_mission.gd); only for players promoted from Tier 37
	if online != null and online.has_method("is_tier36") and online.is_tier36():
		var t36 := BQTier36Mission.new()
		t36.name = "Tier36Mission"
		add_child(t36)
		t36.setup(player, online)
	# TIER 35 LIVE — CROWN OF LANDLY (scripts/tier35_mission.gd); only for players promoted from Tier 36
	if online != null and online.has_method("is_tier35") and online.is_tier35():
		var t35 := BQTier35Mission.new()
		t35.name = "Tier35Mission"
		add_child(t35)
		t35.setup(player, online)
	# TIER PARTS (scripts/bq_tier_parts.gd): every live tier is split into 2-6 PARTS that get harder;
	# the first live match also opens HOW TIERS WORK (scripts/bq_tier_guide.gd).
	for t in range(50, 34, -1):
		var tm := get_node_or_null("Tier%dMission" % t)
		if tm != null:
			var parts := BQTierParts.new()
			parts.name = "TierParts"
			tm.add_child(parts)
			parts.setup(t, tm)
			if not BQTierGuide.seen() and DisplayServer.get_name() != "headless":
				add_child(BQTierGuide.new())

func _physics_process(_delta: float) -> void:
	var mission_system := get_node_or_null("MissionSystem")
	if mission_system != null and player != null:
		mission_system.update_player_position(player.global_position)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		var bench := get_node_or_null("MobileTestBench")
		if bench != null:
			bench.visible = not bench.visible
		else:
			var bench_scene := load("res://scenes/mobile_test_bench.tscn") as PackedScene
			if bench_scene != null:
				var instance := bench_scene.instantiate()
				instance.name = "MobileTestBench"
				add_child(instance)


const CITY_MODEL_PATH := "res://assets/world/landly_city/models/landly_city.glb"
const EXPANSION_MODEL_PATH := "res://assets/world/landly_city/models/landly_expansion.glb"

func _build_landly_city() -> void:
	var city := Node3D.new()
	city.name = "LandlyCity"
	add_child(city)

	# Landly City district modelled in Blender (tools/city_builder): roads, blocks, buildings,
	# landmarks, trees and props. Collision comes from the "-colonly" meshes inside the file.
	var city_scene := load(CITY_MODEL_PATH) as PackedScene
	if city_scene != null:
		var model := city_scene.instantiate()
		model.name = "LandlyCityModel"
		city.add_child(model)
		# 24 Dec 2026: the 18 cars baked into the city model become real parked cars you can drive
		BQCityGlbCars.apply(model, city)
		# 20 Dec 2026: the apartment blocks and glass towers are built from the Quaternius Downtown City
		# MegaKit (CC0) on the same plots — see scripts/landly_megakit_city.gd / data/landly_city_plots.json.
		var kit_city := LandlyMegakitCity.new()
		city.add_child(kit_city)
		kit_city.build()
		# Batch 2 (Dec 2026): the city grew to +-270 m: new ground, roads, sea, harbour and photo districts
		# (tools/city_builder/build_expansion.py). The outer walls live in this file.
		# Dec 2026 expansion (photo batch 2): west half (+ parked cars) and east half, see build_expansion.py
		for ep in [EXPANSION_MODEL_PATH, EXPANSION_MODEL_PATH.replace(".glb", "_east.glb")]:
			var exp_scene := load(ep) as PackedScene
			if exp_scene != null:
				var exp_model := exp_scene.instantiate()
				exp_model.name = "LandlyExpansionModel" if not ep.ends_with("_east.glb") else "LandlyExpansionEast"
				city.add_child(exp_model)
		# 9b-3: real CC0 road / pavement / plaza materials (Poly Haven) over the generated flat colours
		LandlyGroundMaterials.apply(city)
		# 23 Dec 2026: real walk-in Casino & Hotel podium and College Library replace the old painted boxes
		# (old proxy triangles + collision cut at load, no Blender) - scripts/landly_casino_hotel.gd / landly_library.gd
		var lm := Node3D.new()
		lm.name = "LandlyLandmarksWalkIn"
		city.add_child(lm)
		var lm_glass := StandardMaterial3D.new()
		lm_glass.albedo_color = Color(0.55, 0.72, 0.85, 0.32)
		lm_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lm_glass.metallic = 0.6
		lm_glass.roughness = 0.08
		lm_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		BQCasinoHotel.clear_old(city)
		BQCasinoHotel.new().build(lm, lm_glass)
		BQLibrary.clear_old(city)
		BQLibrary.new().build(lm, lm_glass)
		BQIntlTerminal.clear_old(city)
		BQIntlTerminal.new().build(lm, lm_glass)
	else:
		push_error("Landly City model missing: " + CITY_MODEL_PATH)
		# Fallback so the level stays playable: the old procedural district
		MODULAR_BUILDER.new().build_district(city)

	# Interactive 3D Objective Marker for Landly City Missions
	active_marker = OBJECTIVE_MARKER.new()
	active_marker.name = "LandlyObjectiveMarker"
	active_marker.position = Vector3(26.0, 0.1, -26.0)
	add_child(active_marker)

	# Boss HUD overlay
	boss_hud = BOSS_HUD.new()
	boss_hud.name = "BossHUD"
	add_child(boss_hud)

	# Overlord Vortex 3-Stage Boss in Tactical Arena
	overlord_boss = OVERLORD_VORTEX.new()
	overlord_boss.name = "OverlordVortex"
	overlord_boss.position = Vector3(-36.0, 0.1, -36.0)
	city.add_child(overlord_boss)
	boss_hud.connect_boss(overlord_boss)

	# BQ HQ plaza: safe place where the other heroes show their powers and weapons
	city.add_child(BQHQHeroDisplay.new())

	# Traffic and pedestrians (Blender-made cars and people)
	var city_life := CITY_LIFE.new()
	city_life.name = "CityLifeManager"
	city.add_child(city_life)
	city_life.build(city)

	# District Identification World Labels
	_add_world_markers(city)

func _apply_time_of_day(time_name: String) -> void:
	if sun == null or world_environment == null:
		return

	var env := world_environment.environment
	if env == null:
		return

	match time_name:
		"golden":
			# Default look: warm late-afternoon light like the Landly City reference photos
			sun.light_color = Color(1.0, 0.86, 0.68)
			sun.light_energy = 1.45
			sun.rotation_degrees = Vector3(-32.0, -38.0, 0.0)
			if fill_light != null:
				fill_light.light_color = Color(0.55, 0.68, 0.9)
				fill_light.light_energy = 0.45
			_set_sky(env, Color(0.27, 0.48, 0.78), Color(0.96, 0.78, 0.58), Color(0.42, 0.38, 0.34))
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.55
			env.ambient_light_color = Color(0.62, 0.62, 0.66)
			env.ambient_light_energy = 0.75
			env.tonemap_exposure = 0.92
			env.fog_light_color = Color(0.86, 0.78, 0.68)
			env.fog_density = 0.0016

		"dusk":
			env.background_mode = Environment.BG_COLOR
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			sun.light_color = Color(1.0, 0.72, 0.45)
			sun.light_energy = 1.6
			sun.rotation_degrees = Vector3(-18.0, -42.0, 0.0)
			if fill_light != null:
				fill_light.light_color = Color(0.24, 0.48, 0.75)
				fill_light.light_energy = 0.55
			env.background_color = Color(0.08, 0.12, 0.22)
			env.ambient_light_color = Color(0.18, 0.24, 0.38)
			env.ambient_light_energy = 0.95
			env.fog_light_color = Color(0.16, 0.22, 0.34)
			env.fog_density = 0.0035

		"night":
			env.background_mode = Environment.BG_COLOR
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			sun.light_color = Color(0.35, 0.55, 0.85)
			sun.light_energy = 0.4
			sun.rotation_degrees = Vector3(-65.0, -15.0, 0.0)
			if fill_light != null:
				fill_light.light_energy = 0.25
			env.background_color = Color(0.02, 0.04, 0.08)
			env.ambient_light_color = Color(0.06, 0.09, 0.16)
			env.ambient_light_energy = 0.65
			env.fog_light_color = Color(0.04, 0.06, 0.12)
			env.fog_density = 0.005

		"day":
			env.background_mode = Environment.BG_COLOR
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			sun.light_color = Color(1.0, 0.96, 0.88)
			sun.light_energy = 2.4
			sun.rotation_degrees = Vector3(-45.0, -30.0, 0.0)
			if fill_light != null:
				fill_light.light_energy = 0.7
			env.background_color = Color(0.35, 0.55, 0.75)
			env.ambient_light_color = Color(0.4, 0.48, 0.58)
			env.ambient_light_energy = 1.0
			env.fog_light_color = Color(0.4, 0.5, 0.6)
			env.fog_density = 0.002

func _set_sky(env: Environment, top: Color, horizon: Color, ground: Color) -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon
	sky_mat.ground_bottom_color = ground
	sky_mat.sun_angle_max = 20.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY

## Called by the Settings screen's Night Mode switch (it was missing, so the switch did nothing).
func set_night_mode(enabled: bool) -> void:
	if day_night != null:
		day_night.set_force_night(enabled)   # off = back to the player's real clock
		return
	_apply_time_of_day("night" if enabled else "golden")

func _add_world_markers(parent: Node3D) -> void:
	_add_floating_label(parent, Vector3(0, 24.0, 52.0), "BQ SQWAD HQ", Color(0.2, 0.85, 1.0))
	_add_floating_label(parent, Vector3(26.0, 8.0, -26.0), "BOULEVARD MARKET", Color(1.0, 0.82, 0.25))
	_add_floating_label(parent, Vector3(-36.0, 8.0, -36.0), "TACTICAL ARENA", Color(0.35, 0.95, 0.55))
	_add_floating_label(parent, Vector3(-38.0, 6.0, 38.0), "TRAINING GROUND", Color(0.9, 0.9, 0.9))
	_add_floating_label(parent, Vector3(48.0, 7.0, -48.0), "LANDLY DEFENCE", Color(0.8, 0.9, 0.8))

func _add_floating_label(parent: Node3D, pos: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.name = text.replace(" ", "_") + "_Label"
	label.text = text
	label.position = pos
	label.font_size = 36
	label.outline_size = 8
	label.outline_modulate = Color(0.02, 0.05, 0.08, 0.95)
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	parent.add_child(label)

func _add_spawn_marker(parent: Node3D, position: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "SafeSpawn"
	parent.add_child(body)
	_add_box(body, position, Vector3(8, 0.12, 8), WORLD_MATERIALS.spawn_pad(), "Safe Spawn")

func _add_box(parent: Node3D, position: Vector3, size: Vector3, mat: Material, label: String) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = position
	mesh.material_override = mat
	mesh.name = label
	parent.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.position = position
	parent.add_child(collision)
