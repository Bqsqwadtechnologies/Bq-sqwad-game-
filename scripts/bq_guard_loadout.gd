extends RefCounted
class_name BQGuardLoadout
## Ella's bodyguards each carry their own real-looking gun (owner, 19 Dec: "some have AK-47, some have
## different type of guns") and the shield bearers carry a ballistic riot shield that really stops enemy
## bullets aimed at Ella (BQTeams.bullet treats it as a wall for enemies, friendly shots pass through).
## Guns are built from simple parts here (no extra downloads): wood / steel / polymer materials.

## index -> loadout (guards are hired in this order, see BQEllaEntourage.GUARD_OFFSETS)
const LOADOUTS := [
	{"gun": "ak47", "name": "AK-47", "rate": 0.75, "damage": 10, "tracer": Color(1.0, 0.75, 0.3)},
	{"gun": "pistol", "name": "Pistol + Shield", "rate": 0.9, "damage": 8, "tracer": Color(1.0, 0.85, 0.45), "shield": true},
	{"gun": "carbine", "name": "M4 Carbine", "rate": 0.6, "damage": 9, "tracer": Color(1.0, 0.8, 0.35)},
	{"gun": "smg", "name": "SMG + Shield", "rate": 0.45, "damage": 6, "tracer": Color(1.0, 0.85, 0.4), "shield": true},
	{"gun": "shotgun", "name": "Shotgun", "rate": 1.2, "damage": 16, "tracer": Color(1.0, 0.65, 0.25)},
	{"gun": "ak47", "name": "AK-47", "rate": 0.75, "damage": 10, "tracer": Color(1.0, 0.75, 0.3)},
]
const SHIELD_LAYER := 1 << 19   # own physics layer: rays (all layers) hit it, people walking (layer 1) do not

static func for_index(i: int) -> Dictionary:
	return LOADOUTS[i % LOADOUTS.size()]

static func _mat(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _tube(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 10
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

## A gun with the grip at the origin and the barrel along +Y (same convention as BQArsenalModels).
## Adds a "Muzzle" marker at the barrel tip.
static func build_gun(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "GuardGun_" + kind
	var steel := _mat(Color(0.12, 0.12, 0.13), 0.85, 0.35)
	var black := _mat(Color(0.06, 0.06, 0.07), 0.2, 0.7)
	var wood := _mat(Color(0.42, 0.24, 0.12), 0.0, 0.65)
	var L := 0.0
	match kind:
		"ak47":
			L = 0.72
			_box(root, Vector3(0.05, 0.34, 0.07), Vector3(0, 0.16, 0.06), steel)                 # receiver
			_box(root, Vector3(0.055, 0.2, 0.06), Vector3(0, 0.42, 0.05), wood)                   # handguard
			_tube(root, 0.011, 0.28, Vector3(0, 0.62, 0.06), steel)                               # barrel
			_tube(root, 0.008, 0.2, Vector3(0, 0.5, 0.095), steel)                                # gas tube
			_box(root, Vector3(0.04, 0.05, 0.13), Vector3(0, 0.08, -0.06), steel, Vector3(0.5, 0, 0))   # curved mag, top
			_box(root, Vector3(0.04, 0.06, 0.12), Vector3(0, 0.13, -0.15), steel, Vector3(0.9, 0, 0))   # curved mag, bottom
			_box(root, Vector3(0.05, 0.26, 0.07), Vector3(0, -0.14, 0.04), wood, Vector3(-0.12, 0, 0))  # wood stock
			_box(root, Vector3(0.035, 0.05, 0.09), Vector3(0, -0.01, -0.03), wood, Vector3(-0.3, 0, 0)) # pistol grip
		"carbine":
			L = 0.66
			_box(root, Vector3(0.05, 0.3, 0.07), Vector3(0, 0.16, 0.06), black)
			_box(root, Vector3(0.06, 0.2, 0.065), Vector3(0, 0.41, 0.06), black)
			_tube(root, 0.01, 0.22, Vector3(0, 0.6, 0.06), steel)
			_box(root, Vector3(0.03, 0.12, 0.03), Vector3(0, 0.2, 0.115), black)                  # sight rail / optic
			_tube(root, 0.018, 0.09, Vector3(0, 0.22, 0.14), steel)
			_box(root, Vector3(0.038, 0.05, 0.12), Vector3(0, 0.1, -0.06), steel, Vector3(0.2, 0, 0))   # straight mag
			_box(root, Vector3(0.05, 0.2, 0.06), Vector3(0, -0.12, 0.05), black)
			_box(root, Vector3(0.035, 0.05, 0.09), Vector3(0, -0.01, -0.03), black, Vector3(-0.3, 0, 0))
		"smg":
			L = 0.42
			_box(root, Vector3(0.05, 0.24, 0.07), Vector3(0, 0.12, 0.05), black)
			_tube(root, 0.012, 0.14, Vector3(0, 0.3, 0.06), steel)
			_box(root, Vector3(0.035, 0.05, 0.16), Vector3(0, 0.03, -0.08), steel)
			_box(root, Vector3(0.035, 0.05, 0.09), Vector3(0, -0.01, -0.03), black, Vector3(-0.3, 0, 0))
		"shotgun":
			L = 0.8
			_box(root, Vector3(0.05, 0.26, 0.07), Vector3(0, 0.12, 0.06), steel)
			_tube(root, 0.014, 0.48, Vector3(0, 0.5, 0.07), steel)
			_tube(root, 0.013, 0.36, Vector3(0, 0.44, 0.035), steel)                              # tube magazine
			_box(root, Vector3(0.05, 0.12, 0.06), Vector3(0, 0.38, 0.035), black)                 # pump
			_box(root, Vector3(0.05, 0.26, 0.07), Vector3(0, -0.14, 0.04), wood, Vector3(-0.12, 0, 0))
			_box(root, Vector3(0.035, 0.05, 0.09), Vector3(0, -0.01, -0.03), wood, Vector3(-0.3, 0, 0))
		"sniper":
			L = 1.05
			_box(root, Vector3(0.05, 0.36, 0.07), Vector3(0, 0.16, 0.06), black)                  # receiver
			_tube(root, 0.012, 0.62, Vector3(0, 0.66, 0.06), steel)                               # long barrel
			_tube(root, 0.02, 0.08, Vector3(0, 0.98, 0.06), black)                                # suppressor / brake
			_tube(root, 0.024, 0.26, Vector3(0, 0.2, 0.135), black)                               # scope
			_box(root, Vector3(0.02, 0.03, 0.03), Vector3(0, 0.12, 0.105), steel)                 # scope rings
			_box(root, Vector3(0.02, 0.03, 0.03), Vector3(0, 0.28, 0.105), steel)
			_box(root, Vector3(0.012, 0.18, 0.012), Vector3(0.03, 0.5, -0.02), steel, Vector3(0.5, 0, 0))   # bipod legs
			_box(root, Vector3(0.012, 0.18, 0.012), Vector3(-0.03, 0.5, -0.02), steel, Vector3(0.5, 0, 0))
			_box(root, Vector3(0.05, 0.3, 0.08), Vector3(0, -0.16, 0.04), black, Vector3(-0.1, 0, 0))  # stock
			_box(root, Vector3(0.035, 0.05, 0.09), Vector3(0, -0.01, -0.03), black, Vector3(-0.3, 0, 0))
		_:   # pistol
			L = 0.2
			_box(root, Vector3(0.03, 0.19, 0.045), Vector3(0, 0.08, 0.05), black)
			_box(root, Vector3(0.028, 0.05, 0.1), Vector3(0, 0.0, -0.01), black, Vector3(-0.25, 0, 0))
	var mz := Marker3D.new()
	mz.name = "Muzzle"
	mz.position = Vector3(0, L + 0.03, 0.06)
	root.add_child(mz)
	return root

## Ballistic riot shield with a view port, POLICE-style strip and handle. Has a StaticBody3D so bullets stop.
static func build_shield(guard: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "GuardShield"
	var face := _mat(Color(0.08, 0.09, 0.11), 0.55, 0.4)
	var glass := _mat(Color(0.5, 0.65, 0.8, 0.45), 0.2, 0.05)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var strip := _mat(Color(0.95, 0.95, 0.95), 0.0, 0.5)
	_box(root, Vector3(0.56, 1.05, 0.035), Vector3.ZERO, face)
	_box(root, Vector3(0.36, 0.1, 0.04), Vector3(0, 0.36, 0.003), glass)
	_box(root, Vector3(0.5, 0.06, 0.04), Vector3(0, 0.08, 0.004), strip)
	var body := StaticBody3D.new()
	body.name = "ShieldBody"
	body.collision_layer = SHIELD_LAYER
	body.collision_mask = 0
	body.add_to_group("bq_shield")
	body.set_meta("guard", guard)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.6, 1.1, 0.08)
	cs.shape = bs
	body.add_child(cs)
	root.add_child(body)
	return root
