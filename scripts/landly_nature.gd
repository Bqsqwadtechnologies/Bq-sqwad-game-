extends RefCounted
class_name BQNature
## Real 3D plants for Landly City - Quaternius "Ultimate Stylized Nature" (CC0, same artist as the
## Downtown City MegaKit), baked by tools/nature/bake_nature.gd into assets/world/landly_city/nature/*.res.
## Palms 450-760 triangles, park trees 1.2k-3k with automatic distance LODs (tools/nature/bake_nature.gd), bushes 380-960; textures 512 px. Meshes are shared,
## so each extra tree costs one draw instance, and every plant fades out past its visibility range.
## Replaces the old box-frond palms (BQKit.palm), ball trees (landly_batch3 tree()) and sphere pot plants.
const DIR := "res://assets/world/landly_city/nature/"
const PALMS := ["PalmTree_1", "PalmTree_2", "PalmTree_3", "PalmTree_4"]
const TREES := ["NormalTree_5", "MapleTree_4", "NormalTree_5", "MapleTree_4"]
const BUSHES := ["Bush", "Bush_Flowers", "Bush_Large", "Bush_Large_Flowers", "Bush_Small"]
static var _cache := {}

static func mesh(name: String) -> Mesh:
	if not _cache.has(name):
		_cache[name] = load(DIR + name + ".res") if ResourceLoader.exists(DIR + name + ".res") else null
	return _cache[name]

static func _pick(list: Array, pos: Vector3, salt := 0) -> String:
	var h := absi(int(floor(pos.x * 7.13)) * 73856093 ^ int(floor(pos.z * 3.71)) * 19349663 ^ salt * 83492791)
	return list[h % list.size()]

## Places one plant mesh scaled so it is `height` tall. Returns null when the model is missing.
static func place(parent: Node3D, name: String, pos: Vector3, height: float, yaw := INF, fade := 240.0) -> MeshInstance3D:
	var m := mesh(name)
	if m == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.name = name
	var s := height / maxf(m.get_aabb().size.y, 0.1)
	var y := yaw if yaw != INF else float(absi(int(pos.x * 13.0 + pos.z * 7.0)) % 360) * PI / 180.0
	mi.transform = Transform3D(Basis(Vector3.UP, y).scaled(Vector3.ONE * s), pos - Vector3(0, m.get_aabb().position.y * s, 0))
	mi.visibility_range_end = fade
	mi.visibility_range_end_margin = 12.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if height < 2.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func trunk_collider(parent: Node3D, pos: Vector3, height: float, radius := 0.3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	cs.shape = sh
	body.position = pos + Vector3(0, height * 0.5, 0)
	body.add_child(cs)
	parent.add_child(body)

## A palm (real model). Falls back to false when the nature models are missing, so callers can draw the old one.
static func palm(parent: Node3D, pos: Vector3, height := 7.0) -> bool:
	var mi := place(parent, _pick(PALMS, pos), pos, height * 1.05)
	if mi == null:
		return false
	mi.add_to_group("bq_palms")
	trunk_collider(parent, pos, height * 0.6, 0.28)
	return true

static func tree(parent: Node3D, pos: Vector3, height := 7.0, alt := false) -> bool:
	var mi := place(parent, _pick(TREES, pos, 1 if alt else 0), pos, height)
	if mi == null:
		return false
	mi.add_to_group("bq_trees")
	trunk_collider(parent, pos, height * 0.5, 0.3)
	# a bush at some trunks gives parks real undergrowth
	if absi(int(pos.x * 3.0 + pos.z * 5.0)) % 3 == 0:
		place(parent, _pick(BUSHES, pos, 2), pos + Vector3(1.6, 0, 0.9), 0.9, INF, 120.0)
	return true

static func bush(parent: Node3D, pos: Vector3, height := 1.0) -> MeshInstance3D:
	return place(parent, _pick(BUSHES, pos, 3), pos, height, INF, 140.0)
