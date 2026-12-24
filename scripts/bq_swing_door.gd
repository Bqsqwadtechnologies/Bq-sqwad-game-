extends Node3D
class_name BQSwingDoor
## A light, code-built door that swings on a hinge with a tween — used where a vehicle model has no door of its
## own: the private jet's AIRSTAIR (folds down from the fuselage to the tarmac) and the superyacht's GANGWAY
## (swings from upright down onto the pier). 2-6 box meshes, no lights, no physics -> phone-safe.
## The node itself is the hinge; `closed_rot` / `open_rot` are its local rotations (radians).

var closed_rot := Vector3.ZERO
var open_rot := Vector3.ZERO
var is_open := false
var _tw: Tween

static func _mat(c: Color, metal := 0.3, rough := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

## Jet airstair: hinge at the door sill on the fuselage's LEFT side (-X). Closed it stands flush with the fuselage
## (the door); open it folds out and down so its far end rests on the ground — steps + side rails.
static func jet_airstair(sill: Vector3, sill_height: float, width := 0.9) -> BQSwingDoor:
	var d := BQSwingDoor.new()
	d.name = "JetAirstair"
	d.position = sill
	var length := sill_height / cos(deg_to_rad(40.0)) + 0.05   # open slope 50 deg below horizontal
	var body := _mat(Color(0.93, 0.94, 0.96), 0.4, 0.3)
	var step := _mat(Color(0.2, 0.21, 0.23), 0.6, 0.6)
	d._box(Vector3(0.06, length, width), Vector3(0, length * 0.5, 0), body)            # door / stair board
	var n := maxi(3, int(length / 0.28))
	for i in n:
		d._box(Vector3(0.22, 0.04, width * 0.9), Vector3(-0.1, (i + 0.5) * length / n, 0), step)
	for s in [-1.0, 1.0]:
		d._box(Vector3(0.04, length, 0.04), Vector3(-0.45, length * 0.5, s * width * 0.48), body)   # hand rails
	d.closed_rot = Vector3.ZERO
	d.open_rot = Vector3(0, 0, deg_to_rad(140.0))   # +Y board swings out to -X and down (tip ~ground level)
	d.rotation = d.closed_rot
	return d

## Yacht gangway: hinge on the deck edge at the yacht's +X side. Closed it stands upright (stowed rail); open
## it lowers onto the pier `drop` metres below, `reach` metres out.
static func yacht_gangway(edge: Vector3, reach: float, drop: float, width := 1.0) -> BQSwingDoor:
	var d := BQSwingDoor.new()
	d.name = "YachtGangway"
	d.position = edge
	var length := sqrt(reach * reach + drop * drop)
	var deck := _mat(Color(0.62, 0.45, 0.28), 0.0, 0.7)
	var rail := _mat(Color(0.85, 0.86, 0.88), 0.8, 0.25)
	d._box(Vector3(length, 0.06, width), Vector3(length * 0.5, 0, 0), deck)
	for s in [-1.0, 1.0]:
		d._box(Vector3(length, 0.04, 0.04), Vector3(length * 0.5, 0.85, s * width * 0.48), rail)
		d._box(Vector3(0.04, 0.85, 0.04), Vector3(length - 0.05, 0.42, s * width * 0.48), rail)
	d.closed_rot = Vector3(0, 0, deg_to_rad(88.0))               # stowed upright
	d.open_rot = Vector3(0, 0, -atan2(drop, reach))             # resting on the pier
	d.rotation = d.closed_rot
	return d

## Swing open/closed; returns the tween (await its `finished` to chain the boarding).
func swing(open: bool, seconds := 0.6) -> Tween:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	is_open = open
	_tw = create_tween()
	_tw.tween_property(self, "rotation", open_rot if open else closed_rot, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return _tw
