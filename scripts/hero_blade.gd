extends Node
class_name BQHeroBlade
## Visible swords for the heroes that got one in Step 3 (Ella's Tech Saber, Goodshina's Volt Katana).
## The blade sits in the right hand while that sword is the weapon in hand, and hides otherwise.

const NODE := "HeroBladeGear"
const LOOKS := {
	"Tech Saber": {"metal": Color(0.75, 0.8, 0.85), "edge": Color(0.9, 1.0, 0.95), "glow": Color(0.2, 1.0, 0.55)},
	"Volt Katana": {"metal": Color(0.25, 0.25, 0.3), "edge": Color(1.0, 0.95, 0.7), "glow": Color(1.0, 0.85, 0.2)}
}

@onready var player: Node = get_parent()
var _built_for := ""

func _abilities() -> Node:
	return player.get_node_or_null("AbilitySystem")

func _skeleton() -> Skeleton3D:
	var pres := player.get_node_or_null("CharacterPresentation")
	var m = pres.get("imported_model") if pres != null else null
	if not (m is Node3D and is_instance_valid(m)):
		return null
	var list := (m as Node3D).find_children("*", "Skeleton3D", true, false)
	return list[0] as Skeleton3D if not list.is_empty() else null

static func _right_hand(sk: Skeleton3D) -> int:
	for n in ["hand.R", "hand_r", "RightHand", "mixamorig:RightHand", "Hand.R", "hand_R"]:
		var i := sk.find_bone(n)
		if i >= 0:
			return i
	for i in sk.get_bone_count():
		var b := sk.get_bone_name(i).to_lower()
		if b.contains("hand") and (b.ends_with("r") or b.contains("right")):
			return i
	return -1

func _physics_process(_delta: float) -> void:
	var a := _abilities()
	if a == null:
		return
	var weapon := String(a.current_weapon())
	var want := weapon if LOOKS.has(weapon) else ""
	var sk := _skeleton()
	var gear := sk.get_node_or_null(NODE) if sk != null else null
	if want.is_empty():
		if gear != null:
			gear.queue_free()
		_built_for = ""
		return
	if gear != null and _built_for == want:
		return
	if gear != null:
		gear.free()
	if sk == null:
		return
	var idx := _right_hand(sk)
	if idx < 0:
		return
	var att := BoneAttachment3D.new()
	att.name = NODE
	att.bone_name = sk.get_bone_name(idx)
	sk.add_child(att)
	var blade := build_blade(LOOKS[want], want == "Volt Katana")
	att.add_child(blade)
	var rest := sk.get_bone_global_rest(idx)
	blade.transform = rest.affine_inverse() * Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.25), rest.origin)
	_built_for = want

func blade_visible() -> bool:
	var sk := _skeleton()
	return sk != null and sk.get_node_or_null(NODE) != null

static func build_blade(look: Dictionary, katana: bool) -> Node3D:
	var root := Node3D.new()
	var metal := _mat(look["metal"], 0.85, 0.0)
	var edge := _mat(look["edge"], 0.9, 0.0)
	var glow := _mat(look["glow"], 0.0, 3.0)
	var grip := _mat(Color(0.08, 0.08, 0.1), 0.1, 0.0)
	var length := 0.9 if katana else 0.75
	root.add_child(_box(Vector3(0.035, 0.2 if katana else 0.15, 0.035), Vector3(0, -0.03, 0), grip))
	root.add_child(_box(Vector3(0.11 if katana else 0.16, 0.02, 0.11 if katana else 0.04), Vector3(0, 0.07, 0), glow if not katana else metal))
	root.add_child(_box(Vector3(0.045, length, 0.012), Vector3(0, 0.08 + length * 0.5, 0), metal))
	root.add_child(_box(Vector3(0.012, length, 0.014), Vector3(0.024, 0.08 + length * 0.5, 0), edge))
	root.add_child(_box(Vector3(0.012, length * 0.85, 0.016), Vector3(0, 0.08 + length * 0.45, 0), glow))
	return root

static func _mat(c: Color, metal: float, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = 0.3
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	return m

static func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	return mi
