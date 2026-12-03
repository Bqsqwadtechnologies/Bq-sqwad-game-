extends RefCounted
class_name LandlyModularBuilder

## Landly City Modular 3D Environment Builder
## Constructs the 10m-grid road network, BQ Sqwad HQ, Commercial Boulevard,
## and Tactical Mission Arena using standardized PBR materials.

const WORLD_MATERIALS := preload("res://scripts/world_materials.gd")

func build_district(parent: Node3D) -> void:
	var district := Node3D.new()
	district.name = "ModularDistrict"
	parent.add_child(district)

	_build_ground(district)
	_build_road_network(district)
	_build_hq_complex(district)
	_build_commercial_boulevard(district)
	_build_tactical_arena(district)
	_build_street_lighting(district)

# -----------------------------------------------------------------------------
# Ground Base
# -----------------------------------------------------------------------------
func _build_ground(parent: Node3D) -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "DistrictBase"
	parent.add_child(ground_body)
	_add_box(ground_body, Vector3(0, -0.5, 0), Vector3(160, 1.0, 160), WORLD_MATERIALS.make(Color(0.06, 0.08, 0.11)), "GroundBase")

# -----------------------------------------------------------------------------
# Road Network (Wet Asphalt + Markings + Sidewalks)
# -----------------------------------------------------------------------------
func _build_road_network(parent: Node3D) -> void:
	var roads := Node3D.new()
	roads.name = "RoadNetwork"
	parent.add_child(roads)

	# Main North-South Avenue (Z: -70 to 70)
	_create_road_segment(roads, Vector3(0, 0.02, 0), Vector3(10.0, 0.1, 140.0), false)
	# Main East-West Boulevard (X: -70 to 70)
	_create_road_segment(roads, Vector3(0, 0.025, 0), Vector3(140.0, 0.1, 10.0), true)

	# Secondary Ring Roads
	for z in [-36.0, 36.0]:
		_create_road_segment(roads, Vector3(0, 0.022, z), Vector3(120.0, 0.1, 8.0), true)
	for x in [-36.0, 36.0]:
		_create_road_segment(roads, Vector3(x, 0.022, 0), Vector3(8.0, 0.1, 120.0), false)

	# Sidewalks with curbs flanking roads
	_create_sidewalks(roads)

func _create_road_segment(parent: Node3D, pos: Vector3, size: Vector3, is_east_west: bool) -> void:
	var body := StaticBody3D.new()
	body.name = "RoadSegment"
	parent.add_child(body)
	_add_box(body, pos, size, WORLD_MATERIALS.asphalt_wet(), "Asphalt")

	# Yellow center striping
	if is_east_west:
		var count := int(size.x / 8.0)
		for i in range(-count, count + 1):
			_add_box(body, Vector3(pos.x + i * 8.0, pos.y + 0.055, pos.z), Vector3(3.5, 0.02, 0.15), WORLD_MATERIALS.asphalt_mark_yellow(), "CenterLine")
	else:
		var count := int(size.z / 8.0)
		for i in range(-count, count + 1):
			_add_box(body, Vector3(pos.x, pos.y + 0.055, pos.z + i * 8.0), Vector3(0.15, 0.02, 3.5), WORLD_MATERIALS.asphalt_mark_yellow(), "CenterLine")

func _create_sidewalks(parent: Node3D) -> void:
	var curb_mat := WORLD_MATERIALS.sidewalk_curb()
	var paver_mat := WORLD_MATERIALS.sidewalk_paver()

	# Sidewalks for N-S main avenue (flanking X = -6.5 and X = 6.5)
	for side in [-1.0, 1.0]:
		var body := StaticBody3D.new()
		body.name = "SidewalkNS"
		parent.add_child(body)
		var x_pos := side * 6.5
		_add_box(body, Vector3(x_pos, 0.1, 0), Vector3(2.6, 0.2, 140.0), paver_mat, "Pavers")
		_add_box(body, Vector3(side * 5.15, 0.12, 0), Vector3(0.18, 0.22, 140.0), curb_mat, "Curb")

	# Sidewalks for E-W boulevard (flanking Z = -6.5 and Z = 6.5)
	for side in [-1.0, 1.0]:
		var body := StaticBody3D.new()
		body.name = "SidewalkEW"
		parent.add_child(body)
		var z_pos := side * 6.5
		_add_box(body, Vector3(0, 0.1, z_pos), Vector3(140.0, 0.2, 2.6), paver_mat, "Pavers")
		_add_box(body, Vector3(0, 0.12, side * 5.15), Vector3(140.0, 0.22, 0.18), curb_mat, "Curb")

# -----------------------------------------------------------------------------
# BQ Sqwad HQ Complex
# -----------------------------------------------------------------------------
func _build_hq_complex(parent: Node3D) -> void:
	var hq := Node3D.new()
	hq.name = "BQSqwadHQComplex"
	hq.position = Vector3(0, 0, 44)
	parent.add_child(hq)

	var body := StaticBody3D.new()
	body.name = "HQGeometry"
	hq.add_child(body)

	# Ground Bastion Monolith (40m x 40m x 12m)
	_add_box(body, Vector3(0, 6.0, 0), Vector3(38.0, 12.0, 24.0), WORLD_MATERIALS.hq_armor_plating(), "HQBastion")
	# Mid-Rise Tower (Tier 1)
	_add_box(body, Vector3(0, 18.0, 2.0), Vector3(28.0, 12.0, 18.0), WORLD_MATERIALS.hq_accent_metal(), "HQMidTower")
	# Spire Tier 2
	_add_box(body, Vector3(0, 27.0, 3.0), Vector3(16.0, 6.0, 12.0), WORLD_MATERIALS.hq_armor_plating(), "HQSpire")

	# Cyan Neon Accent Grooves on HQ Facade
	_add_box(body, Vector3(-13.5, 12.0, -12.1), Vector3(0.3, 22.0, 0.2), WORLD_MATERIALS.neon_cyan(4.0), "HQNeonLeft")
	_add_box(body, Vector3(13.5, 12.0, -12.1), Vector3(0.3, 22.0, 0.2), WORLD_MATERIALS.neon_cyan(4.0), "HQNeonRight")
	_add_box(body, Vector3(0, 24.1, 3.0), Vector3(28.2, 0.35, 18.2), WORLD_MATERIALS.neon_cyan(3.0), "HQCrownGlow")

	# Glass Entrance Portal Canopy
	_add_box(body, Vector3(0, 4.2, -13.5), Vector3(14.0, 0.5, 5.0), WORLD_MATERIALS.hq_glass(), "HQGlassCanopy")
	_add_box(body, Vector3(-6.5, 2.0, -13.5), Vector3(0.4, 4.0, 0.4), WORLD_MATERIALS.hq_accent_metal(), "CanopyPillarL")
	_add_box(body, Vector3(6.5, 2.0, -13.5), Vector3(0.4, 4.0, 0.4), WORLD_MATERIALS.hq_accent_metal(), "CanopyPillarR")

	# BQ Sqwad Emblem / Entrance Logo Sign
	var sign_plate := _add_box(body, Vector3(0, 5.5, -12.2), Vector3(9.0, 1.4, 0.3), WORLD_MATERIALS.hq_accent_metal(), "HQSignPlate")
	_add_box(body, Vector3(0, 5.5, -12.0), Vector3(8.6, 1.1, 0.1), WORLD_MATERIALS.neon_cyan(4.5), "HQSignGlow")

	var label := Label3D.new()
	label.text = "BQ SQWAD HQ"
	label.font_size = 46
	label.outline_size = 8
	label.position = Vector3(0, 5.5, -11.9)
	label.modulate = Color(0.85, 0.95, 1.0)
	body.add_child(label)

	# Plaza Approach
	_add_box(body, Vector3(0, 0.08, -14.0), Vector3(22.0, 0.16, 10.0), WORLD_MATERIALS.sidewalk_paver(), "HQPlazaPaving")

# -----------------------------------------------------------------------------
# Commercial Boulevard
# -----------------------------------------------------------------------------
func _build_commercial_boulevard(parent: Node3D) -> void:
	var commercial := Node3D.new()
	commercial.name = "CommercialBoulevard"
	parent.add_child(commercial)

	var storefronts := [
		Vector3(-22.0, 0, -18.0),
		Vector3(-22.0, 0, 8.0),
		Vector3(22.0, 0, -18.0),
		Vector3(22.0, 0, 8.0)
	]

	for pos in storefronts:
		_create_commercial_block(commercial, pos, pos.x < 0)

func _create_commercial_block(parent: Node3D, pos: Vector3, face_east: bool) -> void:
	var body := StaticBody3D.new()
	body.name = "StorefrontBlock"
	body.position = pos
	parent.add_child(body)

	# Main Structure (18m x 12m x 16m)
	_add_box(body, Vector3(0, 8.0, 0), Vector3(16.0, 16.0, 18.0), WORLD_MATERIALS.commercial_facade(), "BuildingMass")
	# Roof cap / parapet
	_add_box(body, Vector3(0, 16.2, 0), Vector3(16.4, 0.5, 18.4), WORLD_MATERIALS.hq_accent_metal(), "Parapet")
	# HVAC Chiller unit on roof
	_add_box(body, Vector3(2.0, 17.2, 2.0), Vector3(3.5, 1.6, 4.0), WORLD_MATERIALS.tactical_barrier(), "HVACChiller")

	# Storefront Ground Retail Facing the Avenue
	var front_offset := 8.1 if face_east else -8.1
	# Warm illuminated interior box
	_add_box(body, Vector3(front_offset * 0.9, 2.0, 0), Vector3(1.0, 3.6, 14.0), WORLD_MATERIALS.storefront_interior_warm(), "StoreInterior")
	# Front glass surface
	_add_box(body, Vector3(front_offset, 2.0, 0), Vector3(0.2, 3.8, 14.4), WORLD_MATERIALS.storefront_glass(), "StoreGlass")
	# Neon Gold Signage Banner
	_add_box(body, Vector3(front_offset * 1.02, 4.2, 0), Vector3(0.3, 0.65, 12.0), WORLD_MATERIALS.neon_gold(3.5), "NeonGoldSign")

# -----------------------------------------------------------------------------
# Tactical Mission Arena (Cover, Containers, Barriers)
# -----------------------------------------------------------------------------
func _build_tactical_arena(parent: Node3D) -> void:
	var arena := Node3D.new()
	arena.name = "TacticalArena"
	arena.position = Vector3(38, 0, 38)
	parent.add_child(arena)

	var body := StaticBody3D.new()
	body.name = "ArenaObstacles"
	arena.add_child(body)

	# Concrete Perimeter Arena Floor
	_add_box(body, Vector3(0, 0.08, 0), Vector3(28.0, 0.16, 28.0), WORLD_MATERIALS.asphalt_wet(), "ArenaFloor")

	# Tactical 20ft Shipping Containers (6.0m x 2.4m x 2.6m)
	# Container 1 (Ground level)
	_add_box(body, Vector3(-6.0, 1.3, -4.0), Vector3(6.0, 2.6, 2.4), WORLD_MATERIALS.tactical_container(), "ContainerA")
	# Container 2 (Stacked or angled)
	_add_box(body, Vector3(5.0, 1.3, 4.0), Vector3(2.4, 2.6, 6.0), WORLD_MATERIALS.tactical_container(), "ContainerB")
	# Container 3 (High vantage platform)
	_add_box(body, Vector3(-5.5, 3.9, -4.0), Vector3(5.8, 2.6, 2.4), WORLD_MATERIALS.tactical_container(), "ContainerStacked")

	# Jersey Barriers for Combat Low Cover (2.5m x 0.6m x 0.9m)
	var barrier_positions := [
		Vector3(-1.0, 0.45, -7.0),
		Vector3(2.0, 0.45, -7.0),
		Vector3(-8.0, 0.45, 5.0),
		Vector3(8.0, 0.45, -2.0)
	]
	for b_pos in barrier_positions:
		_add_box(body, b_pos, Vector3(2.5, 0.9, 0.6), WORLD_MATERIALS.tactical_barrier(), "JerseyBarrier")

	# Floodlight Tower
	_build_floodlight_tower(arena, Vector3(11.0, 0, 11.0))

func _build_floodlight_tower(parent: Node3D, pos: Vector3) -> void:
	var tower := Node3D.new()
	tower.position = pos
	parent.add_child(tower)

	var body := StaticBody3D.new()
	tower.add_child(body)
	# Steel mast
	_add_box(body, Vector3(0, 4.5, 0), Vector3(0.5, 9.0, 0.5), WORLD_MATERIALS.streetlamp_pole(), "FloodlightMast")
	# Fixture head
	_add_box(body, Vector3(0, 9.2, 0), Vector3(1.6, 0.5, 1.0), WORLD_MATERIALS.hq_accent_metal(), "FloodlightHead")
	# Emissive face
	_add_box(body, Vector3(0, 9.0, -0.45), Vector3(1.4, 0.35, 0.1), WORLD_MATERIALS.neon_cyan(5.0), "FloodlightGlow")

	# Dynamic light casting into the arena
	var light := OmniLight3D.new()
	light.position = Vector3(0, 9.0, -1.0)
	light.light_color = Color(0.75, 0.92, 1.0)
	light.light_energy = 2.4
	light.omni_range = 22.0
	tower.add_child(light)

# -----------------------------------------------------------------------------
# Street Lighting (Dual-Head Streetlamps with Light Sources)
# -----------------------------------------------------------------------------
func _build_street_lighting(parent: Node3D) -> void:
	var lights_node := Node3D.new()
	lights_node.name = "StreetLights"
	parent.add_child(lights_node)

	var lamp_coords := [
		Vector3(8.0, 0, -32.0),
		Vector3(-8.0, 0, -32.0),
		Vector3(8.0, 0, -12.0),
		Vector3(-8.0, 0, -12.0),
		Vector3(8.0, 0, 12.0),
		Vector3(-8.0, 0, 12.0),
		Vector3(8.0, 0, 32.0),
		Vector3(-8.0, 0, 32.0)
	]

	for coord in lamp_coords:
		_create_streetlamp(lights_node, coord)

func _create_streetlamp(parent: Node3D, pos: Vector3) -> void:
	var lamp := Node3D.new()
	lamp.name = "StreetLamp"
	lamp.position = pos
	parent.add_child(lamp)

	var body := StaticBody3D.new()
	lamp.add_child(body)
	# Pole (6.0m high)
	_add_box(body, Vector3(0, 3.0, 0), Vector3(0.22, 6.0, 0.22), WORLD_MATERIALS.streetlamp_pole(), "Pole")
	# Horizontal arm extending over the road
	var arm_dir := -1.0 if pos.x > 0 else 1.0
	_add_box(body, Vector3(arm_dir * 0.9, 6.0, 0), Vector3(1.8, 0.18, 0.22), WORLD_MATERIALS.streetlamp_pole(), "Arm")
	# Light head fixture
	_add_box(body, Vector3(arm_dir * 1.7, 5.85, 0), Vector3(0.65, 0.15, 0.35), WORLD_MATERIALS.hq_accent_metal(), "Head")
	# Cyan glow accent band
	_add_box(body, Vector3(0, 4.5, 0), Vector3(0.26, 0.12, 0.26), WORLD_MATERIALS.neon_cyan(3.0), "AccentGlow")
	# Downward emissive lens
	_add_box(body, Vector3(arm_dir * 1.7, 5.75, 0), Vector3(0.55, 0.05, 0.28), WORLD_MATERIALS.neon_cyan(4.0), "Lens")

	# Actual point light casting onto the wet road
	var light := OmniLight3D.new()
	light.position = Vector3(arm_dir * 1.7, 5.5, 0)
	light.light_color = Color(0.85, 0.95, 1.0)
	light.light_energy = 1.6
	light.omni_range = 14.0
	lamp.add_child(light)

# -----------------------------------------------------------------------------
# Primitive Assembly Helper
# -----------------------------------------------------------------------------
func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, node_name: String) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	if mat != null:
		mesh_inst.material_override = mat
	parent.add_child(mesh_inst)

	# Add box collision if parent is a StaticBody3D
	if parent is StaticBody3D:
		var col := CollisionShape3D.new()
		col.name = node_name + "Col"
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		col.position = pos
		parent.add_child(col)

	return mesh_inst
