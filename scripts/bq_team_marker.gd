extends RefCounted
class_name BQTeamMarker
## FRIEND OR FOE AT A GLANCE (handover item "your agents look different from enemy snipers"):
## your hired agents / bodyguards get a cyan "▼ ALLY <ROLE>" tag + a cyan ring at their feet; enemy snipers get
## a red "◆ SNIPER" tag. Tags are billboard Label3D (no textures, phone-light), hidden beyond 140 m.
const ALLY := Color(0.25, 0.95, 1.0)
const FOE := Color(1.0, 0.25, 0.2)

static func attach(n: Node3D, ally: bool, role: String, head := 2.15) -> Label3D:
	if n == null or n.has_node("TeamMarker"):
		return n.get_node_or_null("TeamMarker") as Label3D if n != null else null
	var l := Label3D.new()
	l.name = "TeamMarker"
	l.text = ("▼ ALLY " if ally else "◆ ") + role.to_upper()
	l.font_size = 44
	l.outline_size = 10
	l.modulate = ALLY if ally else FOE
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.0011
	l.position = Vector3(0, head, 0)
	l.visibility_range_end = 140.0
	n.add_child(l)
	if ally:
		var ring := MeshInstance3D.new()
		ring.name = "AllyRing"
		var t := TorusMesh.new()
		t.inner_radius = 0.55
		t.outer_radius = 0.66
		t.rings = 24
		t.ring_segments = 6
		var m := StandardMaterial3D.new()
		m.albedo_color = ALLY
		m.emission_enabled = true
		m.emission = ALLY
		m.emission_energy_multiplier = 1.4
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		t.material = m
		ring.mesh = t
		ring.scale = Vector3(1, 0.05, 1)
		ring.position = Vector3(0, 0.04, 0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visibility_range_end = 80.0
		n.add_child(ring)
	return l

static func is_ally(n: Node) -> bool:
	var l := n.get_node_or_null("TeamMarker") as Label3D if n != null else null
	return l != null and l.text.begins_with("▼ ALLY")
