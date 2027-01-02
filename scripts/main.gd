extends Node3D

const WORLD_MATERIALS := preload("res://scripts/world_materials.gd")
const OBJECTIVE_MARKER := preload("res://scripts/landly_objective_marker.gd")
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
var weather: BQWeather
var _city_node: Node
var _horizon_node: Node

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
	_build_world()
	_apply_time_of_day("golden")
	_build_live()

## Live layer: shared device-clock day/night + one helicopter on the open ground.
## (Landly City - districts, sounds, batch 3, water, wear, towers - was removed 25 Dec 2026.)
func _build_live() -> void:
	day_night = BQDayNight.new()
	day_night.name = "DayNight"
	add_child(day_night)
	day_night.setup(sun, fill_light, world_environment.environment if world_environment != null else null, player)
	# live weather, the same for every player: clouds, rain, wet streets, thunderstorms (scripts/bq_weather.gd)
	weather = BQWeather.new()
	add_child(weather)
	weather.setup(day_night, _city_node, _horizon_node)
	var heli_root := Node3D.new()
	heli_root.name = "FlyableHelicopters"
	get_node("World").add_child(heli_root)
	BQFlyableHeli.spawn(heli_root, Vector3(30, 0.0, -20), PI)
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


## OPEN GROUND (25 Dec 2026, owner: "flush the entire city, I'm rebuilding it").
## Landly City and all its models / districts / traffic / interiors are gone. What is left is one flat,
## lit ground plane with collision so heroes, bodyguards, cars, helicopters and missions still run.
## The new city gets built on this node ("World").
const GROUND_SIZE := 600.0

func _build_world() -> void:
	var world := Node3D.new()
	world.name = "World"
	add_child(world)

	var ground := StaticBody3D.new()
	ground.name = "Ground"
	world.add_child(ground)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.38, 0.52, 0.30)   # grass round the city
	mat.roughness = 0.95
	mesh.material_override = mat
	ground.add_child(mesh)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(GROUND_SIZE, 1.0, GROUND_SIZE)
	col.shape = box
	col.position = Vector3(0, -0.5, 0)
	ground.add_child(col)

	# LANDLY CITY v2 (26 Dec 2026): free CC0 Kenney kits arranged in code, batched for phones (scripts/bq_city.gd)
	var city := BQCity.new()
	world.add_child(city)
	# the island horizon: beach, sea, mainland mountains, bay bridge, lighthouse, boats (scripts/bq_horizon.gd)
	var horizon = preload("res://scripts/bq_horizon.gd").new()
	world.add_child(horizon)
	if BQCity.wants_stream():
		# phones: the city streams in over a few seconds instead of freezing the phone (no ANR);
		# the horizon's far skyline needs the finished city, so it is built right after
		city.built.connect(func():
			if is_instance_valid(horizon):
				horizon.build_async(), CONNECT_ONE_SHOT)
		city.build_async(player.global_position if player != null else Vector3.ZERO)
		_show_city_progress(city)
	else:
		city.build()
		horizon.build()
	_city_node = city
	_horizon_node = horizon
	var traffic := BQCityTraffic.new()
	world.add_child(traffic)
	traffic.setup(player)

	# Objective marker (mission system) - kept, it is not part of the city
	active_marker = OBJECTIVE_MARKER.new()
	active_marker.name = "LandlyObjectiveMarker"
	active_marker.position = Vector3(26.0, 0.1, -26.0)
	add_child(active_marker)

	boss_hud = BOSS_HUD.new()
	boss_hud.name = "BossHUD"
	add_child(boss_hud)

	overlord_boss = OVERLORD_VORTEX.new()
	overlord_boss.name = "OverlordVortex"
	overlord_boss.position = Vector3(-36.0, 0.1, -36.0)
	world.add_child(overlord_boss)
	boss_hud.connect_boss(overlord_boss)

## small "Building Landly City 45 %" strip while the city streams in (phones); the hero can already move
func _show_city_progress(city: BQCity) -> void:
	var layer := CanvasLayer.new()
	layer.name = "CityProgress"
	layer.layer = 40
	add_child(layer)
	var lbl := Label.new()
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.anchor_left = 0.5
	lbl.anchor_right = 0.5
	lbl.offset_left = -160
	lbl.offset_right = 160
	lbl.offset_top = 54
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(lbl)
	var tick := Timer.new()
	tick.wait_time = 0.2
	tick.autostart = true
	layer.add_child(tick)
	tick.timeout.connect(func():
		if not is_instance_valid(city) or not city.streaming:
			layer.queue_free()
			return
		lbl.text = "Building Landly City  %d %%" % int(city.progress * 100.0))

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
