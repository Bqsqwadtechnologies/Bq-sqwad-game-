extends RefCounted
class_name LandlyModularBuilder

## Optimized procedural modular district builder for Landly City.
## Assembles the district along a 10m grid system with PBR materials,
## culled physics collisions, and distance-faded lighting for maximum Godot performance.

const WORLD_MATERIALS := preload("res://scripts/world_materials.gd")

const GRID_SIZE := 10.0

func build_district(parent: Node3D) -> void:
	var district := Node3D.new()
	district.name = "LandlyModularDistrict"
	parent.add_child(district)

	_build_ground(district)
	_build_road_network(district)
	_build_hq_complex(district)
	_build_commercial_boulevard(district)
	_build_tactical_arena(district)
	_build_street_lighting(district)

# -----------------------------------------------------------------------------
# Foundation Ground Surface
# -----------------------------------------------------------------------------
func _build_ground(parent: Node3D) -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundBase"
	parent.add_child(ground_body)
	# 140m x 140m master city bedrock slab
	_add_box(ground_body, Vector3(0, -0.25, 0), Vector3(140.0, 0.5, 140.0), WORLD_MATERIALS.asphalt_wet(), "CityBedrock", true)

# -----------------------------------------------------------------------------
# Road Network (2-Lane Primary Arterial with Curbs & Sidewalks)
# -----------------------------------------------------------------------------
func _build_road_network(parent: Node3D) -> void:
	var roads := StaticBody3D.new()
	roads.name = "RoadNetwork"
	parent.add_child(roads)

	# Primary East-West Boulevard (Length: 120m, Width: 8.0m)
	_add_box(roads, Vector3(0, 0.02, 0), Vector3(120.0, 0.04, 8.0), WORLD_MATERIALS.asphalt_wet(), "MainBoulevardEastWest", true)
	# Dashed center lane markings (non-colliding)
	for i in range(-5, 6):
		_add_box(roads, Vector3(i * 10.0, 0.03, 0), Vector3(4.5, 0.02, 0.2), WORLD_MATERIALS.lane_markings(), "CenterStripe_%02d" % i, false)

	# North-South Avenue (Length: 120m, Width: 8.0m)
	_add_box(roads, Vector3(0, 0.02, 0), Vector3(8.0, 0.04, 120.0), WORLD_MATERIALS.asphalt_wet(), "AvenueNorthSouth", true)
	for i in range(-5, 6):
		if abs(i) <= 1:
			continue # Skip intersection core
		_add_box(roads, Vector3(0, 0.03, i * 10.0), Vector3(0.2, 0.02, 4.5), WORLD_MATERIALS.lane_markings(), "AvenueStripe_%02d" % i, false)

	# Raised Curbs (0.15m height)
	_add_box(roads, Vector3(0, 0.1, 4.15), Vector3(120.0, 0.16, 0.3), WORLD_MATERIALS.sidewalk_curb(), "CurbSouth", true)
	_add_box(roads, Vector3(0, 0.1, -4.15), Vector3(120.0, 0.16, 0.3), WORLD_MATERIALS.sidewalk_curb(), "CurbNorth", true)
	_add_box(roads, Vector3(4.15, 0.1, 0), Vector3(0.3, 0.16, 120.0), WORLD_MATERIALS.sidewalk_curb(), "CurbEast", true)
	_add_box(roads, Vector3(-4.15, 0.1, 0), Vector3(0.3, 0.16, 120.0), WORLD_MATERIALS.sidewalk_curb(), "CurbWest", true)

	# Pedestrian Sidewalks (Pavers, 3.0m width)
	_add_box(roads, Vector3(0, 0.1, 5.8), Vector3(120.0, 0.16, 3.0), WORLD_MATERIALS.sidewalk_paver(), "SidewalkSouth", true)
	_add_box(roads, Vector3(0, 0.1, -5.8), Vector3(120.0, 0.16, 3.0), WORLD_MATERIALS.sidewalk_paver(), "SidewalkNorth", true)

# -----------------------------------------------------------------------------
# BQ Sqwad HQ Complex (Monolithic Bastion with Glowing Glass Spire)
# -----------------------------------------------------------------------------
func _build_hq_complex(parent: Node3D) -> void:
	var hq := StaticBody3D.new()
	hq.name = "BQSqwadHQComplex"
	parent.add_child(hq)

	var base_pos := Vector3(0, 0, 42.0)

	# Plaza Foundation
	_add_box(hq, base_pos + Vector3(0, 0.12, 0), Vector3(36.0, 0.24, 28.0), WORLD_MATERIALS.sidewalk_paver(), "HQPlaza", true)

	# Heavy Titanium Bastion Wings (Physical hulls collide)
	_add_box(hq, base_pos + Vector3(-11.0, 5.0, 4.0), Vector3(12.0, 10.0, 16.0), WORLD_MATERIALS.hq_armor_plating(), "BastionWest", true)
	_add_box(hq, base_pos + Vector3(11.0, 5.0, 4.0), Vector3(12.0, 10.0, 16.0), WORLD_MATERIALS.hq_armor_plating(), "BastionEast", true)

	# Central Glass Spire Tower (30m high)
	_add_box(hq, base_pos + Vector3(0, 15.0, 4.0), Vector3(8.0, 30.0, 12.0), WORLD_MATERIALS.hq_glass(), "CentralSpire", true)
	# Crown Accent Spire (non-colliding aesthetic detail)
	_add_box(hq, base_pos + Vector3(0, 31.0, 4.0), Vector3(2.0, 4.0, 2.0), WORLD_MATERIALS.neon_cyan(6.0), "CrownSpire", false)

	# Monolithic Entrance Canopy
	_add_box(hq, base_pos + Vector3(0, 4.2, -5.5), Vector3(12.0, 0.6, 6.0), WORLD_MATERIALS.hq_accent_metal(), "EntranceCanopy", true)
	# Emissive cyan under-glow strip (non-colliding)
	_add_box(hq, base_pos + Vector3(0, 3.85, -5.5), Vector3(11.4, 0.1, 5.4), WORLD_MATERIALS.neon_cyan(4.5), "CanopyGlow", false)

	# BQ Sqwad Holographic Sign Plaque (non-colliding)
	_add_box(hq, base_pos + Vector3(0, 6.5, -2.6), Vector3(8.0, 1.4, 0.2), WORLD_MATERIALS.neon_cyan(3.5), "SignGlow", false)

# -----------------------------------------------------------------------------
# Commercial Boulevard (Storefronts with Neon Signage & Warm Interiors)
# -----------------------------------------------------------------------------
func _build_commercial_boulevard(parent: Node3D) -> void:
	var boulevard := StaticBody3D.new()
	boulevard.name = "CommercialBoulevard"
	parent.add_child(boulevard)

	var block_configs := [
		{"pos": Vector3(-26.0, 0, -26.0), "size": Vector3(16.0, 9.0, 16.0), "sign": "CYBERWARE", "color": "cyan"},
		{"pos": Vector3(-8.0, 0, -26.0), "size": Vector3(14.0, 12.0, 16.0), "sign": "DATA RELAY", "color": "gold"},
		{"pos": Vector3(10.0, 0, -26.0), "size": Vector3(16.0, 14.0, 16.0), "sign": "SYNTH LABS", "color": "cyan"},
		{"pos": Vector3(28.0, 0, -26.0), "size": Vector3(14.0, 8.5, 16.0), "sign": "TITAN MOTORS", "color": "gold"}
	]

	for config in block_configs:
		var pos: Vector3 = config["pos"]
		var size: Vector3 = config["size"]
		var sign_color: String = config["color"]
		var height: float = size.y

		# Main Commercial Tower Hull (collides)
		_add_box(boulevard, pos + Vector3(0, height * 0.5, 0), size, WORLD_MATERIALS.commercial_facade(), "StoreBlock", true)

		# Street-level Storefront Glass (collides)
		_add_box(boulevard, pos + Vector3(0, 1.8, size.z * 0.5 + 0.05), Vector3(size.x - 2.0, 3.2, 0.2), WORLD_MATERIALS.storefront_glass(), "GlassFront", true)
		# Warm Interior Glow Depth (non-colliding)
		_add_box(boulevard, pos + Vector3(0, 1.8, size.z * 0.5 - 0.2), Vector3(size.x - 2.4, 3.0, 0.1), WORLD_MATERIALS.storefront_interior_warm(), "WarmInterior", false)

		# Neon Signage Band (non-colliding)
		var neon_mat := WORLD_MATERIALS.neon_cyan(4.0) if sign_color == "cyan" else WORLD_MATERIALS.neon_gold(4.0)
		_add_box(boulevard, pos + Vector3(0, 3.8, size.z * 0.5 + 0.15), Vector3(size.x - 3.0, 0.45, 0.15), neon_mat, "StorefrontGlow", false)

		# Upper Architectural Trims (non-colliding)
		_add_box(boulevard, pos + Vector3(0, height - 0.2, 0), Vector3(size.x + 0.4, 0.4, size.z + 0.4), WORLD_MATERIALS.hq_accent_metal(), "RoofTrim", false)

# -----------------------------------------------------------------------------
# Tactical Arena / Training Perimeter
# -----------------------------------------------------------------------------
func _build_tactical_arena(parent: Node3D) -> void:
	var arena := StaticBody3D.new()
	arena.name = "TacticalArena"
	parent.add_child(arena)

	var arena_pos := Vector3(-36.0, 0, -36.0)

	# Combat Training Floor Pad
	_add_box(arena, arena_pos + Vector3(0, 0.08, 0), Vector3(26.0, 0.16, 26.0), WORLD_MATERIALS.tactical_barrier(), "ArenaFloor", true)

	# Modular Concrete & Steel Cover Barriers (Waist-high 1.2m, collides)
	var barriers := [
		Vector3(-6.0, 0.6, -4.0),
		Vector3(6.0, 0.6, -4.0),
		Vector3(0.0, 0.6, 2.0),
		Vector3(-8.0, 0.6, 6.0),
		Vector3(8.0, 0.6, 6.0)
	]
	for i in range(barriers.size()):
		_add_box(arena, arena_pos + barriers[i], Vector3(3.2, 1.2, 0.6), WORLD_MATERIALS.tactical_barrier(), "CoverBarrier_%02d" % i, true)

	# Heavy Cargo Containers (Collides)
	_add_box(arena, arena_pos + Vector3(-9.0, 1.4, -9.0), Vector3(3.0, 2.8, 6.5), WORLD_MATERIALS.tactical_container(), "ContainerA", true)
	_add_box(arena, arena_pos + Vector3(9.0, 1.4, -9.0), Vector3(3.0, 2.8, 6.5), WORLD_MATERIALS.tactical_container(), "ContainerB", true)

	# Floodlight Mast (mast base collides, fixtures do not)
	_build_floodlight_tower(arena, arena_pos + Vector3(-11.0, 0, 11.0))
	_build_floodlight_tower(arena, arena_pos + Vector3(11.0, 0, 11.0))

func _build_floodlight_tower(parent: Node3D, pos: Vector3) -> void:
	var tower := Node3D.new()
	tower.position = pos
	parent.add_child(tower)

	# Base mast collides
	var body := StaticBody3D.new()
	tower.add_child(body)
	_add_box(body, Vector3(0, 2.5, 0), Vector3(0.5, 5.0, 0.5), WORLD_MATERIALS.streetlamp_pole(), "FloodlightBase", true)
	# Upper mast & fixture do NOT collide (saves physics computation)
	_add_box(tower, Vector3(0, 7.0, 0), Vector3(0.4, 4.0, 0.4), WORLD_MATERIALS.streetlamp_pole(), "FloodlightMastTop", false)
	_add_box(tower, Vector3(0, 9.2, 0), Vector3(1.6, 0.5, 1.0), WORLD_MATERIALS.hq_accent_metal(), "FloodlightHead", false)
	_add_box(tower, Vector3(0, 9.0, -0.45), Vector3(1.4, 0.35, 0.1), WORLD_MATERIALS.neon_cyan(5.0), "FloodlightGlow", false)

	# Performance-tuned dynamic light with distance fade
	var light := OmniLight3D.new()
	light.position = Vector3(0, 9.0, -1.0)
	light.light_color = Color(0.75, 0.92, 1.0)
	light.light_energy = 2.0
	light.omni_range = 18.0
	light.omni_attenuation = 1.4
	light.distance_fade_enabled = true
	light.distance_fade_begin = 35.0
	light.distance_fade_length = 15.0
	tower.add_child(light)

# -----------------------------------------------------------------------------
# Street Lighting (Dual-Head Streetlamps with Distance-Faded Lighting)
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

	# Only lower pole has collision
	var body := StaticBody3D.new()
	lamp.add_child(body)
	_add_box(body, Vector3(0, 1.5, 0), Vector3(0.24, 3.0, 0.24), WORLD_MATERIALS.streetlamp_pole(), "PoleCol", true)

	# Upper decorative elements have NO collision
	var arm_dir := -1.0 if pos.x > 0 else 1.0
	_add_box(lamp, Vector3(0, 4.5, 0), Vector3(0.22, 3.0, 0.22), WORLD_MATERIALS.streetlamp_pole(), "UpperPole", false)
	_add_box(lamp, Vector3(arm_dir * 0.9, 6.0, 0), Vector3(1.8, 0.18, 0.22), WORLD_MATERIALS.streetlamp_pole(), "Arm", false)
	_add_box(lamp, Vector3(arm_dir * 1.7, 5.85, 0), Vector3(0.65, 0.15, 0.35), WORLD_MATERIALS.hq_accent_metal(), "Head", false)
	_add_box(lamp, Vector3(0, 3.8, 0), Vector3(0.26, 0.12, 0.26), WORLD_MATERIALS.neon_cyan(3.0), "AccentGlow", false)
	_add_box(lamp, Vector3(arm_dir * 1.7, 5.75, 0), Vector3(0.55, 0.05, 0.28), WORLD_MATERIALS.neon_cyan(4.0), "Lens", false)

	# Point light with attenuation and distance fade
	var light := OmniLight3D.new()
	light.position = Vector3(arm_dir * 1.7, 5.5, 0)
	light.light_color = Color(0.85, 0.95, 1.0)
	light.light_energy = 1.5
	light.omni_range = 12.0
	light.omni_attenuation = 1.4
	light.distance_fade_enabled = true
	light.distance_fade_begin = 32.0
	light.distance_fade_length = 12.0
	lamp.add_child(light)

# -----------------------------------------------------------------------------
# Primitive Assembly Helper
# -----------------------------------------------------------------------------
func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, node_name: String, with_collision: bool = false) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.position = pos
	if mat != null:
		mesh_inst.material_override = mat
	parent.add_child(mesh_inst)

	if with_collision:
		var body: StaticBody3D
		if parent is StaticBody3D:
			body = parent
		else:
			body = StaticBody3D.new()
			body.name = node_name + "Body"
			parent.add_child(body)
		var col := CollisionShape3D.new()
		col.name = node_name + "Col"
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		col.position = pos
		body.add_child(col)

	return mesh_inst
